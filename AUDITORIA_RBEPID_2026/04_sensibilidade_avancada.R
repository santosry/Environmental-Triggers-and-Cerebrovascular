#!/usr/bin/env Rscript
# 04_sensibilidade_avancada.R — Sensibilidade avançada para os 3 achados robustos
# (Metropolitana I, temperatura: óbitos totais, óbitos I60–I64, internações I60–I64).
# Cenários: df exposição, df lag, df tendência, remoção da exposição complementar,
# família (NB vs QP), leave-one-year-out e leave-one-station-out.
# =============================================================================
suppressPackageStartupMessages({
  library(dlnm); library(splines); library(MASS); library(sandwich)
  library(dplyr); library(readr); library(tibble); library(purrr)
})

SCRIPT_DIR <- dirname(normalizePath(sub("^--file=", "",
  grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
  winslash = "/", mustWork = TRUE))
ROOT <- normalizePath(file.path(SCRIPT_DIR, ".."), winslash = "/", mustWork = TRUE)
source(file.path(SCRIPT_DIR, "correcoes", "dlnm_core_corrigido.R"))
OUT <- file.path(SCRIPT_DIR, "resultados")

dat_all <- readRDS(file.path(ROOT, "01_DLNMs_RJ_cerebrovascular", "data_processed",
                             "dataset_dlnm_macrorregiao.rds"))
dat <- dat_all |>
  dplyr::filter(data >= as.Date("2010-01-01"), data <= as.Date("2024-12-31")) |>
  dplyr::mutate(dow = factor(dow), feriado = as.logical(feriado),
                pandemia = as.logical(pandemia))

robustos <- tibble::tribble(
  ~modelo_id, ~outcome, ~exposure,
  "metropolitana_i_obitos_i60_i69_temp_med",     "obitos_i60_i69",     "temp_med",
  "metropolitana_i_obitos_i60_i64_temp_med",     "obitos_i60_i64",     "temp_med",
  "metropolitana_i_internacoes_i60_i64_temp_med","internacoes_i60_i64","temp_med"
)

extrai <- function(fit, cenario, variante = NA_character_) {
  if (is.null(fit)) {
    return(tibble::tibble(cenario = cenario, variante = variante,
                          rr_max = NA_real_, rr_max_low = NA_real_,
                          rr_max_high = NA_real_, hac_low = NA_real_,
                          hac_high = NA_real_, cen_percentil = NA_real_,
                          p_associacao = NA_real_, familia = NA_character_))
  }
  tibble::tibble(cenario = cenario, variante = variante,
                 rr_max = fit$rr_max, rr_max_low = fit$rr_max_low,
                 rr_max_high = fit$rr_max_high,
                 hac_low = fit$rr_max_hac_low, hac_high = fit$rr_max_hac_high,
                 cen_percentil = fit$cen_percentil,
                 p_associacao = fit$p_association, familia = fit$family)
}

res <- list(); k <- 0L
add <- function(modelo, fit, cenario, variante = NA_character_) {
  k <<- k + 1L
  res[[k]] <<- extrai(fit, cenario, variante) |>
    dplyr::mutate(modelo_id = modelo, .before = 1)
}

cat("Início:", format(Sys.time()), "\n")
for (i in seq_len(nrow(robustos))) {
  m <- robustos[i, ]
  dd <- dat |> dplyr::filter(macro_regiao == "Metropolitana I")
  cat("Modelo:", m$modelo_id, "\n")

  # referência (df 4/3, tendência 7/ano, com complementar, QP/NB automático)
  base <- fit_dlnm_corrigido(dd, m$outcome, m$exposure, cen_ref = "mmt_p10_p90")
  add(m$modelo_id, base, "referencia")

  # df exposição
  for (dfe in c(3, 5)) add(m$modelo_id,
    fit_dlnm_corrigido(dd, m$outcome, m$exposure, df_exp = dfe, cen_ref = "mmt_p10_p90"),
    "df_exposicao", as.character(dfe))
  # df lag
  add(m$modelo_id,
    fit_dlnm_corrigido(dd, m$outcome, m$exposure, df_lag = 4, cen_ref = "mmt_p10_p90"),
    "df_lag", "4")
  # df tendência
  for (tdf in c(6, 8)) add(m$modelo_id,
    fit_dlnm_corrigido(dd, m$outcome, m$exposure, time_df_per_year = tdf, cen_ref = "mmt_p10_p90"),
    "df_tendencia", as.character(tdf))
  # remoção da exposição complementar
  add(m$modelo_id,
    fit_dlnm_corrigido(dd, m$outcome, m$exposure, include_complementar = FALSE, cen_ref = "mmt_p10_p90"),
    "sem_complementar")
  # família NB forçada
  add(m$modelo_id,
    fit_dlnm_corrigido(dd, m$outcome, m$exposure, force_family = "negative_binomial", cen_ref = "mmt_p10_p90"),
    "familia_nb")

  # leave-one-year-out
  anos <- 2010:2024
  for (a in anos) {
    dsub <- dd |> dplyr::filter(ano != a)
    add(m$modelo_id,
      fit_dlnm_corrigido(dsub, m$outcome, m$exposure, cen_ref = "mmt_p10_p90"),
      "leave_one_year_out", as.character(a))
  }
}

sens <- dplyr::bind_rows(res)
readr::write_csv(sens, file.path(OUT, "sensibilidade_avancada_robustos.csv"), na = "")

# resumo
resumo <- sens |>
  dplyr::group_by(modelo_id, cenario) |>
  dplyr::summarise(
    n = dplyr::n(),
    rr_min = min(rr_max, na.rm = TRUE), rr_max = max(rr_max, na.rm = TRUE),
    rr_med = median(rr_max, na.rm = TRUE),
    hac_exclui_1_sempre = all(hac_low > 1, na.rm = TRUE),
    hac_exclui_1_nenhum = all(hac_low <= 1, na.rm = TRUE),
    mmp_min = min(cen_percentil, na.rm = TRUE),
    mmp_max = max(cen_percentil, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::mutate(razao_rr = rr_max / pmax(rr_min, 1e-9))
readr::write_csv(resumo, file.path(OUT, "sensibilidade_avancada_resumo.csv"), na = "")

cat("\n=== Resumo de sensibilidade avançada (3 achados robustos) ===\n")
print(as.data.frame(resumo), row.names = FALSE)

cat("\nFim:", format(Sys.time()), "\n")
