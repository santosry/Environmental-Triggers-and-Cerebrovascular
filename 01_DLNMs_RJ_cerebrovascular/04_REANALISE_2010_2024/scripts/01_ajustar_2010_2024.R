#!/usr/bin/env Rscript
# 01_ajustar_2010_2024.R — Ajuste dos 128 modelos DLNM, 2010–2024, MMT.
# =============================================================================
# Entrada: dataset_dlnm_macrorregiao.rds (2010–2025) filtrado para 2010–2024.
# Saída:
#   outputs/tables/tabela_modelos_resumo_2010_2024.csv
#   outputs/tables/tabela_rr_percentis_2010_2024.csv
#   outputs/tables/tabela_auc_2010_2024.csv
#   outputs/tables/falhas_ajuste_2010_2024.csv
#   outputs/models/modelos_compactos_2010_2024.rds

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tibble)
  library(tidyr)
  library(purrr)
  library(stringr)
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
if (!exists("%||%")) `%||%` <- function(x, y) if (is.null(x)) y else x
trapezoid_auc <- function(x, y) {
  y_excess <- pmax(y - 1, 0)
  if (length(x) < 2) return(0)
  sum((x[2:length(x)] - x[1:(length(x) - 1)]) *
        (y_excess[2:length(x)] + y_excess[1:(length(x) - 1)])) / 2
}

dir.create(file.path(OUT_ROOT, "outputs", "models"), recursive = TRUE,
           showWarnings = FALSE)

log_msg("INFO", "Lendo base analítica")
dat_all <- readRDS(DATA_PATH)
dat <- dat_all |>
  dplyr::filter(data >= DATE_START, data <= DATE_END) |>
  dplyr::mutate(
    dow = factor(dow),
    feriado = as.logical(feriado),
    pandemia = as.logical(pandemia)
  )
stopifnot(nrow(dat) == 9 * as.integer(DATE_END - DATE_START + 1))
log_msg("INFO", "Linhas 2010–2024: ", nrow(dat),
        " | óbitos SIM: ", sum(dat$obitos_i60_i69))

combos <- readr::read_csv(COMBOS_PATH, show_col_types = FALSE)
stopifnot(nrow(combos) == 128)
log_msg("INFO", "Combinações a ajustar: ", nrow(combos))

# Resumo com IC no ponto de RR máximo (necessário para a Tabela 2).
resumir_fit <- function(fit, key, region, outcome, exposure) {
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  rr <- fit$pred$allRRfit
  lo <- fit$pred$allRRlow
  hi <- fit$pred$allRRhigh
  i_max <- which.max(rr)
  idx <- function(p) which.min(abs(pv - p))

  q <- stats::quantile(dat[[exposure]], c(0.01, 0.05, 0.50, 0.95, 0.99),
                       na.rm = TRUE)
  i01 <- idx(q[[1]]); i05 <- idx(q[[2]]); i50 <- idx(q[[3]])
  i95 <- idx(q[[4]]); i99 <- idx(q[[5]])

  tibble::tibble(
    modelo_id = key,
    macro_regiao = region,
    desfecho = outcome,
    exposicao = exposure,
    familia = fit$family,
    dispersao = fit$dispersion,
    p_associacao = fit$p_association,
    metodo_p = fit$p_method,
    alerta_convergencia = fit$alerta_convergencia,
    avisos_modelo = paste(unique(fit$model_warnings), collapse = " | "),
    n_obs = fit$n_obs,
    n_eventos = fit$n_events,
    n_dias_com_evento = fit$n_nonzero,
    df_exposicao = fit$df_exp,
    df_lag = fit$df_lag,
    lag_max = fit$lag_max,
    cen = fit$cen,
    cen_mmt = fit$cen_mmt,
    cen_percentil_mmt = fit$cen_percentil_mmt,
    se_log_rr_hac = fit$se_log_rr_hac,
    rr_p01 = rr[i01], rr_p01_low = lo[i01], rr_p01_high = hi[i01],
    rr_p05 = rr[i05], rr_p05_low = lo[i05], rr_p05_high = hi[i05],
    rr_p50 = rr[i50], rr_p50_low = lo[i50], rr_p50_high = hi[i50],
    rr_p95 = rr[i95], rr_p95_low = lo[i95], rr_p95_high = hi[i95],
    rr_p99 = rr[i99], rr_p99_low = lo[i99], rr_p99_high = hi[i99],
    rr_max = rr[i_max],
    exposicao_rr_max = pv[i_max],
    rr_max_low = lo[i_max],
    rr_max_high = hi[i_max],
    rr_max_lag = i_max - 1L,
    auc_excesso_rr = trapezoid_auc(pv, rr),
    auc_protecao_rr = trapezoid_auc(pv, 2 - rr)
  )
}

fits <- list()
resumos <- list()
falhas <- list()

for (i in seq_len(nrow(combos))) {
  cc <- combos[i, ]
  key <- cc$modelo_id
  dd <- dplyr::filter(dat, macro_regiao == cc$macro_regiao)
  log_msg("INFO", "Ajustando ", i, "/", nrow(combos), ": ", key)
  fit <- tryCatch(
    fit_dlnm_one(
      dat = dd, outcome = cc$desfecho, exposure = cc$exposicao,
      df_exp = DLNM_DF_EXP, df_lag = DLNM_DF_LAG, lag_max = DLNM_LAG_MAX,
      use_mmt = TRUE, nw_hac = DLNM_NW_HAC_ENABLE, nw_lags = DLNM_NW_LAGS,
      min_events = MIN_EVENTS_MODEL, min_nonzero = MIN_NONZERO_DAYS
    ),
    error = function(e) {
      falhas[[key]] <<- tibble::tibble(
        modelo_id = key, macro_regiao = cc$macro_regiao,
        desfecho = cc$desfecho, exposicao = cc$exposicao,
        erro = conditionMessage(e)
      )
      NULL
    }
  )
  if (is.null(fit)) {
    if (is.null(falhas[[key]])) {
      falhas[[key]] <- tibble::tibble(
        modelo_id = key, macro_regiao = cc$macro_regiao,
        desfecho = cc$desfecho, exposicao = cc$exposicao,
        erro = "modelo não elegível ou não estimável"
      )
    }
    next
  }
  fits[[key]] <- list(
    pred = fit$pred,
    macro_regiao = cc$macro_regiao,
    outcome = fit$outcome,
    exposure = fit$exposure,
    family = fit$family,
    dispersion = fit$dispersion,
    p_association = fit$p_association,
    cen = fit$cen,
    cen_mmt = fit$cen_mmt,
    cen_percentil_mmt = fit$cen_percentil_mmt,
    se_log_rr_hac = fit$se_log_rr_hac,
    n_obs = fit$n_obs,
    n_events = fit$n_events,
    n_nonzero = fit$n_nonzero,
    df_exp = fit$df_exp,
    df_lag = fit$df_lag,
    lag_max = fit$lag_max,
    alerta_convergencia = fit$alerta_convergencia,
    model_warnings = fit$model_warnings,
    exposure_q = fit$exposure_q
  )
  resumos[[key]] <- resumir_fit(fit, key, cc$macro_regiao,
                                cc$desfecho, cc$exposicao)
}

tbl <- dplyr::bind_rows(resumos)
if (nrow(tbl) == 0) stop("Nenhum modelo ajustado.")
tbl <- tbl |>
  dplyr::mutate(
    p_fdr = stats::p.adjust(p_associacao, method = "fdr"),
    fdr_significativo = p_fdr < 0.05
  ) |>
  dplyr::arrange(p_fdr, dplyr::desc(rr_max))

readr::write_csv(tbl, file.path(OUT_TABLES, "tabela_modelos_resumo_2010_2024.csv"),
                 na = "")

long <- purrr::map_dfr(c("p01", "p05", "p50", "p95", "p99"), function(p) {
  tibble::tibble(
    modelo_id = tbl$modelo_id,
    macro_regiao = tbl$macro_regiao,
    desfecho = tbl$desfecho,
    exposicao = tbl$exposicao,
    cen = tbl$cen,
    cen_mmt = tbl$cen_mmt,
    cen_percentil_mmt = tbl$cen_percentil_mmt,
    p_associacao = tbl$p_associacao,
    p_fdr = tbl$p_fdr,
    percentil = toupper(p),
    rr_cumulativo = tbl[[paste0("rr_", p)]],
    ic95_inf = tbl[[paste0("rr_", p, "_low")]],
    ic95_sup = tbl[[paste0("rr_", p, "_high")]]
  )
})
readr::write_csv(long, file.path(OUT_TABLES, "tabela_rr_percentis_2010_2024.csv"),
                 na = "")

auc <- tbl |>
  dplyr::select(modelo_id, macro_regiao, desfecho, exposicao, familia,
                p_associacao, p_fdr, fdr_significativo,
                auc_excesso_rr, auc_protecao_rr, rr_max,
                exposicao_rr_max, alerta_convergencia)
readr::write_csv(auc, file.path(OUT_TABLES, "tabela_auc_2010_2024.csv"),
                 na = "")

falhas_tbl <- dplyr::bind_rows(falhas)
if (nrow(falhas_tbl) == 0) {
  falhas_tbl <- tibble::tibble(
    modelo_id = character(), macro_regiao = character(),
    desfecho = character(), exposicao = character(), erro = character()
  )
}
readr::write_csv(falhas_tbl, file.path(OUT_TABLES, "falhas_ajuste_2010_2024.csv"),
                 na = "")

saveRDS(fits, file.path(OUT_ROOT, "outputs", "models",
                        "modelos_compactos_2010_2024.rds"))
saveRDS(tbl, file.path(OUT_ROOT, "outputs", "models",
                       "resumo_modelos_2010_2024.rds"))

writeLines(capture.output(sessionInfo()),
           file.path(OUT_LOGS, "sessionInfo_ajuste_2010_2024.txt"))

log_msg("INFO", "Modelos ajustados: ", nrow(tbl), " de ", nrow(combos))
log_msg("INFO", "FDR < 0,05: ", sum(tbl$fdr_significativo))
log_msg("INFO", "Falhas: ", nrow(falhas_tbl))
log_msg("INFO", "Fim do ajuste")
