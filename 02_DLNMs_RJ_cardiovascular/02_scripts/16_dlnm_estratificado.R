#!/usr/bin/env Rscript
# 16_dlnm_estratificado.R — análise DLNM estratificada de sensibilidade
#
# Estratégias:
#   - Sexo e faixa etária: internações (SIH) e óbitos (SIM 2010–2024 +
#     fallback SIH 2025), desfechos totais cardiovascular e cerebrovascular,
#     temperatura e umidade, na Metropolitana I.
#   - Raça/cor: óbitos totais (SIM + fallback 2025), excluindo "Ignorado",
#     porque a raça/cor no SIH tem incompletude elevada.
#
# A especificação DLNM é a mesma do modelo principal. O offset é a população
# total da macrorregião; diferenças basais entre estratos são absorvidas pelo
# intercepto. O objetivo é estimar RR relativos dentro de cada estrato, não
# taxas absolutas padronizadas por estrato.

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))
source(file.path(script_dir, "R", "dlnm_core.R"))

check_packages(c("dplyr", "readr", "lubridate", "tibble", "tidyr",
                 "purrr", "stringr", "dlnm", "MASS", "sandwich"))

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(lubridate)
  library(tibble)
  library(tidyr)
  library(purrr)
  library(stringr)
})

args_only <- commandArgs(trailingOnly = TRUE)
mode <- if (length(args_only) >= 1) tolower(args_only[1]) else "todos"
region_arg <- if (length(args_only) >= 2) args_only[2] else "Metropolitana I"
if (!mode %in% c("todos", "sexo_idade", "raca")) {
  stop("Use: sexo_idade, raca ou todos")
}
if (!region_arg %in% MACRORREGIOES) {
  stop("Macrorregião inválida: ", region_arg)
}
region_slug <- stringr::str_to_lower(region_arg) |>
  stringr::str_replace_all("[^a-z0-9]+", "_") |>
  stringr::str_replace_all("^_|_$", "")
log_msg("INFO", "ETAPA 16: DLNM ESTRATIFICADO — ", region_arg, " (", mode, ")")

sih <- readr::read_csv(file.path(DIRS$dados_proc, "estratificado_sih.csv"),
                       show_col_types = FALSE) |>
  mutate(data = as.Date(data))
sim <- readr::read_csv(file.path(DIRS$dados_proc, "estratificado_sim.csv"),
                       show_col_types = FALSE) |>
  mutate(data = as.Date(data))

base <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds")) |>
  filter(macro_regiao == region_arg) |>
  select(data, ano, temp_med, ur_med, tempo, dow, feriado, pandemia,
         offset_log_populacao) |>
  arrange(data)

datas <- seq.Date(DATE_START, DATE_END, by = "day")
stopifnot(nrow(base) == length(datas))

sih_m <- sih |> filter(macro_regiao == region_arg)
sim_m <- sim |> filter(macro_regiao == region_arg)

sih_2025 <- sih_m |>
  filter(obito_hosp == 1L, lubridate::year(data) == 2025)

# ---------------------------------------------------------------------------
# Montar séries por estrato
# ---------------------------------------------------------------------------
montar_serie <- function(counts, stratum_col, stratum_levels, outcome_name) {
  contagem <- counts |>
    group_by(data, stratum = .data[[stratum_col]]) |>
    summarise(n = sum(n, na.rm = TRUE), .groups = "drop")
  tidyr::expand_grid(data = datas, stratum = stratum_levels) |>
    left_join(contagem, by = c("data", "stratum")) |>
    mutate(n = tidyr::replace_na(n, 0L), outcome = outcome_name)
}

series <- list()

for (dom in c("cardiovascular", "cerebrovascular")) {
  admiss <- sih_m |>
    filter(dominio == dom) |>
    group_by(data, sexo, faixa_etaria) |>
    summarise(n = sum(n, na.rm = TRUE), .groups = "drop")

  deaths <- dplyr::bind_rows(
    sim_m |> filter(dominio == dom) |>
      group_by(data, sexo, faixa_etaria) |>
      summarise(n = sum(n, na.rm = TRUE), .groups = "drop"),
    sih_2025 |> filter(dominio == dom) |>
      group_by(data, sexo, faixa_etaria) |>
      summarise(n = sum(n, na.rm = TRUE), .groups = "drop")
  ) |>
    group_by(data, sexo, faixa_etaria) |>
    summarise(n = sum(n, na.rm = TRUE), .groups = "drop")

  # Sexo
  for (outcome_name in c("internacoes", "obitos")) {
    counts <- if (outcome_name == "internacoes") admiss else deaths
    series[[paste(dom, outcome_name, "sexo", sep = "_")]] <-
      montar_serie(counts, "sexo", c("Masculino", "Feminino"),
                   paste(dom, outcome_name, sep = "_")) |>
      mutate(stratum_type = "sexo", domain = dom, outcome_type = outcome_name)
  }

  # Faixa etária
  for (outcome_name in c("internacoes", "obitos")) {
    counts <- if (outcome_name == "internacoes") admiss else deaths
    series[[paste(dom, outcome_name, "idade", sep = "_")]] <-
      montar_serie(counts, "faixa_etaria", c("0-39", "40-59", "60-79", "80+"),
                   paste(dom, outcome_name, sep = "_")) |>
      mutate(stratum_type = "faixa_etaria", domain = dom, outcome_type = outcome_name)
  }

  # Raça/cor: somente óbitos, excluindo ignorado
  race_deaths <- dplyr::bind_rows(
    sim_m |> filter(dominio == dom, raca != "Ignorado") |>
      group_by(data, raca) |>
      summarise(n = sum(n, na.rm = TRUE), .groups = "drop"),
    sih_2025 |> filter(dominio == dom, raca != "Ignorado") |>
      group_by(data, raca) |>
      summarise(n = sum(n, na.rm = TRUE), .groups = "drop")
  ) |>
    group_by(data, raca) |>
    summarise(n = sum(n, na.rm = TRUE), .groups = "drop")

  series[[paste(dom, "obitos", "raca", sep = "_")]] <-
    montar_serie(race_deaths, "raca",
                 c("Branca", "Preta", "Parda", "Amarela/indígena"),
                 paste(dom, "obitos", sep = "_")) |>
    mutate(stratum_type = "raca", domain = dom, outcome_type = "obitos")
}

series <- dplyr::bind_rows(series)

if (mode == "sexo_idade") {
  series <- series |> filter(stratum_type %in% c("sexo", "faixa_etaria"))
} else if (mode == "raca") {
  series <- series |> filter(stratum_type == "raca")
}

series <- series |>
  left_join(base, by = "data") |>
  arrange(outcome, stratum_type, stratum, data)

# ---------------------------------------------------------------------------
# Ajustar DLNM por estrato
# ---------------------------------------------------------------------------
ajustar <- function(dat, stratum_type, stratum, outcome, exposure) {
  fit <- fit_dlnm_one(
    dat = dat, outcome = "y", exposure = exposure,
    df_exp = DLNM_DF_EXP, df_lag = DLNM_DF_LAG,
    lag_max = DLNM_LAG_MAX, use_mmt = FALSE,
    nw_hac = FALSE, nw_lags = DLNM_NW_LAGS,
    min_events = MIN_EVENTS_MODEL, min_nonzero = MIN_NONZERO_DAYS
  )
  if (is.null(fit)) {
    return(tibble::tibble(
      stratum_type = stratum_type, stratum = stratum,
      outcome = outcome, exposure = exposure,
      n_events = sum(dat$y, na.rm = TRUE),
      n_nonzero = sum(dat$y > 0, na.rm = TRUE),
      rr_p01 = NA_real_, rr_p01_low = NA_real_, rr_p01_high = NA_real_,
      rr_p99 = NA_real_, rr_p99_low = NA_real_, rr_p99_high = NA_real_,
      p_association = NA_real_, familia = NA_character_,
      dispersao = NA_real_, alerta_convergencia = NA
    ))
  }
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  idx <- function(q) which.min(abs(pv - q))
  i01 <- idx(fit$exposure_q[["1%"]])
  i99 <- idx(fit$exposure_q[["99%"]])
  tibble::tibble(
    stratum_type = stratum_type, stratum = stratum,
    outcome = outcome, exposure = exposure,
    n_events = fit$n_events,
    n_nonzero = fit$n_nonzero,
    rr_p01 = fit$pred$allRRfit[i01],
    rr_p01_low = fit$pred$allRRlow[i01],
    rr_p01_high = fit$pred$allRRhigh[i01],
    rr_p99 = fit$pred$allRRfit[i99],
    rr_p99_low = fit$pred$allRRlow[i99],
    rr_p99_high = fit$pred$allRRhigh[i99],
    p_association = fit$p_association,
    familia = fit$family,
    dispersao = fit$dispersion,
    alerta_convergencia = fit$alerta_convergencia
  )
}

resultados <- list()
i <- 0L
for (outcome_i in unique(series$outcome)) {
  for (stype_i in unique(series$stratum_type[series$outcome == outcome_i])) {
    dsub <- series |> filter(outcome == .env$outcome_i,
                             stratum_type == .env$stype_i)
    for (stratum_i in unique(dsub$stratum)) {
      for (exposure in c("temp_med", "ur_med")) {
        i <- i + 1L
        dat <- dsub |>
          filter(stratum == .env$stratum_i) |>
          mutate(y = as.integer(n), dow = factor(dow)) |>
          arrange(data)
        resultados[[i]] <- ajustar(dat, stype_i, stratum_i, outcome_i, exposure)
        log_msg("INFO", "Modelo ", i, ": ", outcome_i, " | ", stype_i, " | ",
                stratum_i, " | ", exposure)
      }
    }
  }
}

res <- dplyr::bind_rows(resultados) |>
  group_by(outcome, exposure, stratum_type) |>
  mutate(p_fdr = p.adjust(p_association, method = "BH")) |>
  ungroup() |>
  arrange(outcome, stratum_type, stratum, exposure)

readr::write_csv(res, file.path(DIRS$tabelas,
                                paste0("tabela_dlnm_estratificado_", region_slug, "_", mode, ".csv")))

log_msg("INFO", "Modelos ajustados: ", nrow(res))
log_msg("INFO", "FIM DO DLNM ESTRATIFICADO")
