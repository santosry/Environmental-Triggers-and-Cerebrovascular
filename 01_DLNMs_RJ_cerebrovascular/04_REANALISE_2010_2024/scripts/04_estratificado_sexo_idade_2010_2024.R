#!/usr/bin/env Rscript
# 04_estratificado_sexo_idade_2010_2024.R — DLNM estratificado por sexo e idade.
# =============================================================================
# Reconstrói as contagens diárias a partir dos microdados individuais da
# Frente 01, restringe a 2010–2024 e reajusta os modelos estratificados com a
# mesma especificação da análise principal (MMT, quasi-Poisson/NB, lag 14).

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tibble)
  library(tidyr)
  library(purrr)
  library(dlnm)
  library(splines)
  library(MASS)
  library(sandwich)
})

.script_file <- local({
  args <- commandArgs(trailingOnly = FALSE)
  hit <- grep("^--file=", args, value = TRUE)
  if (length(hit) > 0) sub("^--file=", "", hit[1]) else NA_character_
})
SCRIPT_DIR <- if (!is.na(.script_file) && nzchar(.script_file)) {
  normalizePath(dirname(.script_file), winslash = "/", mustWork = TRUE)
} else {
  normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}
source(file.path(SCRIPT_DIR, "00_config.R"))
source(file.path(SCRIPT_DIR, "R", "dlnm_core.R"))

sih <- readRDS(file.path(PROJECT_ROOT, "data_interim",
                         "sih_cerebrovascular_individual.rds"))
sim <- readRDS(file.path(PROJECT_ROOT, "data_interim",
                         "sim_cerebrovascular_individual.rds"))

sih <- sih |>
  dplyr::filter(data >= DATE_START, data <= DATE_END, !is.na(macro_regiao)) |>
  dplyr::mutate(
    sexo = dplyr::case_when(
      as.character(sexo) == "1" ~ "Masculino",
      as.character(sexo) %in% c("2", "3") ~ "Feminino",
      TRUE ~ NA_character_
    ),
    idade_anos = suppressWarnings(as.numeric(as.character(idade))),
    fonte = "SIH"
  ) |>
  dplyr::filter(!is.na(sexo), !is.na(idade_anos))

idade_sim_anos <- function(x) {
  x <- as.character(x)
  x[!nzchar(x) | is.na(x) | x %in% c("000", "999")] <- NA_character_
  cod <- substr(x, 1, 1)
  val <- suppressWarnings(as.numeric(substr(x, 2, 3)))
  dplyr::case_when(
    cod == "0" ~ val / (60 * 24 * 365),
    cod == "1" ~ val / (24 * 365),
    cod == "2" ~ val / 365,
    cod == "3" ~ val / 12,
    cod == "4" ~ val,
    cod == "5" ~ 100,
    TRUE ~ NA_real_
  )
}

sim <- sim |>
  dplyr::filter(data >= DATE_START, data <= DATE_END, !is.na(macro_regiao)) |>
  dplyr::mutate(
    sexo = dplyr::case_when(
      as.character(sexo) == "1" ~ "Masculino",
      as.character(sexo) == "2" ~ "Feminino",
      TRUE ~ NA_character_
    ),
    idade_anos = idade_sim_anos(idade),
    fonte = "SIM"
  ) |>
  dplyr::filter(!is.na(sexo), !is.na(idade_anos))

base <- readRDS(DATA_PATH) |>
  dplyr::filter(data >= DATE_START, data <= DATE_END) |>
  dplyr::select(data, macro_regiao, ano, tempo, dow, feriado, pandemia,
                temp_med, ur_med, offset_log_populacao) |>
  dplyr::mutate(dow = factor(dow), feriado = as.logical(feriado),
                pandemia = as.logical(pandemia))

datas <- seq.Date(DATE_START, DATE_END, by = "day")

montar <- function(df, outcome_name, stratum_type, levels) {
  if (stratum_type == "sexo") {
    counts <- df |>
      dplyr::count(data, macro_regiao, stratum = sexo, name = "n")
  } else {
    df <- df |>
      dplyr::mutate(stratum = ifelse(idade_anos >= 65, "65+", "<=64"))
    counts <- df |>
      dplyr::count(data, macro_regiao, stratum, name = "n")
  }
  expand_grid <- tidyr::expand_grid(
    data = datas,
    macro_regiao = MACRORREGIOES,
    stratum = levels
  )
  expand_grid |>
    dplyr::left_join(counts, by = c("data", "macro_regiao", "stratum")) |>
    dplyr::mutate(
      n = tidyr::replace_na(n, 0L),
      outcome = outcome_name,
      stratum_type = stratum_type
    )
}

series <- dplyr::bind_rows(
  montar(sih, "internacoes", "sexo", c("Masculino", "Feminino")),
  montar(sim, "obitos", "sexo", c("Masculino", "Feminino")),
  montar(sih, "internacoes", "idade", c("<=64", "65+")),
  montar(sim, "obitos", "idade", c("<=64", "65+"))
) |>
  dplyr::left_join(base, by = c("data", "macro_regiao")) |>
  dplyr::arrange(outcome, stratum_type, stratum, macro_regiao, data)

log_msg("INFO", "Séries estratificadas: ", nrow(series), " linhas")
log_msg("INFO", "Totais SIH/SIM no período:")
print(series |> dplyr::group_by(outcome) |>
        dplyr::summarise(n = sum(n), .groups = "drop") |> as.data.frame())

extrair <- function(fit, modelo_id, macro, outcome, exposure, stratum_type,
                    stratum) {
  if (is.null(fit)) {
    return(tibble::tibble(
      modelo_id = modelo_id, macro_regiao = macro, desfecho = outcome,
      exposicao = exposure, stratum_type = stratum_type, stratum = stratum,
      n_eventos = NA_integer_, n_dias_com_evento = NA_integer_,
      p_associacao = NA_real_, rr_max = NA_real_, rr_max_low = NA_real_,
      rr_max_high = NA_real_, cen_mmt = NA_real_,
      cen_percentil_mmt = NA_real_, familia = NA_character_,
      alerta_convergencia = NA
    ))
  }
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  rr <- fit$pred$allRRfit
  lo <- fit$pred$allRRlow
  hi <- fit$pred$allRRhigh
  i <- which.max(rr)
  tibble::tibble(
    modelo_id = modelo_id, macro_regiao = macro, desfecho = outcome,
    exposicao = exposure, stratum_type = stratum_type, stratum = stratum,
    n_eventos = fit$n_events, n_dias_com_evento = fit$n_nonzero,
    p_associacao = fit$p_association, rr_max = rr[i],
    rr_max_low = lo[i], rr_max_high = hi[i],
    cen_mmt = fit$cen_mmt, cen_percentil_mmt = fit$cen_percentil_mmt,
    familia = fit$family, alerta_convergencia = fit$alerta_convergencia
  )
}

res <- list()
k <- 0L
for (macro in MACRORREGIOES) {
  for (outcome in c("internacoes", "obitos")) {
    for (stype in c("sexo", "idade")) {
      dsub <- series |>
        dplyr::filter(macro_regiao == macro, outcome == .env$outcome,
                      stratum_type == .env$stype)
      for (st in unique(dsub$stratum)) {
        for (exposure in EXPOSURES) {
          k <- k + 1L
          dd <- dsub |>
            dplyr::filter(stratum == .env$st) |>
            dplyr::mutate(y = as.integer(n)) |>
            dplyr::arrange(data)
          log_msg("INFO", "Estratificado ", k, ": ", macro, " / ", outcome,
                  " / ", stype, " ", st, " / ", exposure)
          fit <- tryCatch(
            fit_dlnm_one(
              dat = dd, outcome = "y", exposure = exposure,
              df_exp = DLNM_DF_EXP, df_lag = DLNM_DF_LAG,
              lag_max = DLNM_LAG_MAX, use_mmt = TRUE,
              nw_hac = FALSE, min_events = MIN_EVENTS_MODEL,
              min_nonzero = MIN_NONZERO_DAYS
            ),
            error = function(e) NULL
          )
          key <- paste(macro, outcome, stype, st, exposure, sep = "__")
          res[[key]] <- extrair(fit, key, macro, outcome, exposure, stype, st)
        }
      }
    }
  }
}

res_tbl <- dplyr::bind_rows(res) |>
  dplyr::group_by(desfecho, exposicao, stratum_type) |>
  dplyr::mutate(p_fdr = stats::p.adjust(p_associacao, method = "fdr"),
                fdr_significativo = p_fdr < 0.05) |>
  dplyr::ungroup() |>
  dplyr::arrange(desfecho, stratum_type, stratum, macro_regiao, exposicao)

readr::write_csv(res_tbl,
                 file.path(OUT_TABLES, "dlnm_estratificado_sexo_idade_2010_2024.csv"),
                 na = "")

cat("\nResumo estratificado:\n")
print(res_tbl |>
  dplyr::filter(!is.na(p_associacao)) |>
  dplyr::count(desfecho, stratum_type, fdr_significativo) |>
  as.data.frame(), row.names = FALSE)
log_msg("INFO", "Modelos estratificados com estimativa: ",
        sum(!is.na(res_tbl$p_associacao)), " de ", nrow(res_tbl))
log_msg("INFO", "FDR < 0,05: ", sum(res_tbl$fdr_significativo, na.rm = TRUE))
