#!/usr/bin/env Rscript
# 05_sensibilidade.R — Análises de sensibilidade e robustez
# 1. Sensibilidade de defasagem (lag_max  7, 14, 21) para os desfechos totais.
# 2. Exclusão do período pandêmico (2020-03 a 2022-12).
# 3. A sensibilidade com dia da semana numérico é feita de forma direcionada
# aos modelos com FDR < 0,05 no script 05b_sensibilidade_fdr.R.
# 4. Índice de calor como exposição secundária (além de temperatura e umidade).
# 5. Spline df: df_exposicao  3 e 5 para os modelos com FDR significativo.
#
# Saídas em 03_resultados/tabelas/sensibilidade_*.csv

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

log_msg("INFO", "ETAPA 4: SENSIBILIDADE E ROBUSTEZ ")

dat_cardio <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"))
dat_cerebro <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.rds"))

outcomes_cardio <- c("internacoes_cardio_total", "obitos_cardio_total")
outcomes_cerebro <- c("internacoes_cerebro_total", "obitos_cerebro_total")
exposures <- c("temp_med", "ur_med")

extrair_resumo_sens <- function(fit, dominio, region, outcome, exposure,
                                cenario, lag_max, df_exp, df_lag) {
  if (is.null(fit)) return(NULL)
  s <- summarise_dlnm(fit, region, dominio)
  tibble::tibble(
    dominio = dominio,
    cenario = cenario,
    macro_regiao = region,
    desfecho = outcome,
    exposicao = exposure,
    lag_max = lag_max,
    df_exposicao = df_exp,
    df_lag = df_lag,
    familia = s$familia,
    p_associacao = s$p_associacao,
    rr_p01 = s$rr_p01, rr_p01_low = s$rr_p01_low, rr_p01_high = s$rr_p01_high,
    rr_p99 = s$rr_p99, rr_p99_low = s$rr_p99_low, rr_p99_high = s$rr_p99_high,
    rr_max = s$rr_max,
    alerta_convergencia = s$alerta_convergencia
  )
}

rodar_cenario <- function(dat, dominio, outcomes, exposures, cenario,
                          lag_max = DLNM_LAG_MAX,
                          df_exp = DLNM_DF_EXP, df_lag = DLNM_DF_LAG,
                          excluir_pandemia = FALSE,
                          dow_numerico = FALSE,
                          nw_hac = FALSE) {
  if (excluir_pandemia) {
    dat <- dplyr::filter(dat, !(data >= PANDEMIC_START & data <= PANDEMIC_END))
  }
  if (dow_numerico) {
    dat <- dplyr::mutate(dat, dow = as.integer(dow))
  }

  resultados <- list()
  for (regiao in MACRORREGIOES) {
    d <- dplyr::filter(dat, macro_regiao == regiao)
    for (outcome in outcomes) {
      if (!outcome %in% names(d)) next
      for (exposure in exposures) {
        if (!exposure %in% names(d)) next
        fit <- tryCatch(
          fit_dlnm_one(d, outcome, exposure,
                       df_exp = df_exp, df_lag = df_lag,
                       lag_max = lag_max, nw_hac = nw_hac),
          error = function(e) NULL
        )
        res <- extrair_resumo_sens(fit, dominio, regiao, outcome, exposure,
                                   cenario, lag_max, df_exp, df_lag)
        if (!is.null(res)) {
          key <- paste(dominio, cenario, regiao, outcome, exposure,
                       lag_max, df_exp, df_lag, sep = "__")
          resultados[[key]] <- res
        }
      }
    }
  }
  dplyr::bind_rows(resultados)
}

# 1. Sensibilidade de defasagem
log_msg("INFO", "Sensibilidade de defasagem (7/14/21)...")
t0 <- Sys.time()
sens_lag <- purrr::map_dfr(LAG_SENS_GRID, function(lag) {
  log_msg("INFO", "  lag_max = ", lag)
  dplyr::bind_rows(
    rodar_cenario(dat_cardio, "cardio", outcomes_cardio, exposures,
                  paste0("lag_", lag), lag_max = lag),
    rodar_cenario(dat_cerebro, "cerebro", outcomes_cerebro, exposures,
                  paste0("lag_", lag), lag_max = lag)
  )
})
write_csv_audit(sens_lag, file.path(DIRS$tabelas, "sensibilidade_lag_max.csv"))
log_msg("INFO", "  concluído em ",
        round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 1), " min")

# 2. Exclusão da pandemia
log_msg("INFO", "Sensibilidade: exclusão da pandemia...")
t0 <- Sys.time()
sens_pandemia <- dplyr::bind_rows(
  rodar_cenario(dat_cardio, "cardio", outcomes_cardio, exposures,
                "sem_pandemia", excluir_pandemia = TRUE),
  rodar_cenario(dat_cerebro, "cerebro", outcomes_cerebro, exposures,
                "sem_pandemia", excluir_pandemia = TRUE)
)
write_csv_audit(sens_pandemia,
                file.path(DIRS$tabelas, "sensibilidade_sem_pandemia.csv"))
log_msg("INFO", "  concluído em ",
        round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 1), " min")

# 4. Índice de calor (exposição secundária)
log_msg("INFO", "Modelos secundários com índice de calor...")
t0 <- Sys.time()
sens_heat <- dplyr::bind_rows(
  rodar_cenario(dat_cardio, "cardio", outcomes_cardio, "heat_index",
                "heat_index"),
  rodar_cenario(dat_cerebro, "cerebro", outcomes_cerebro, "heat_index",
                "heat_index")
)
write_csv_audit(sens_heat,
                file.path(DIRS$tabelas, "sensibilidade_heat_index.csv"))
log_msg("INFO", "  concluído em ",
        round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 1), " min")

# 5. Spline df para modelos com FDR significativo
log_msg("INFO", "Sensibilidade de df do spline de exposição...")
resumo_cardio <- readr::read_csv(
  file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
  show_col_types = FALSE
)
top_fdr <- resumo_cardio |>
  dplyr::filter(fdr_significante) |>
  dplyr::arrange(p_fdr) |>
  dplyr::slice_head(n = 10) |>
  dplyr::distinct(desfecho, exposicao, macro_regiao)

sens_df <- purrr::map_dfr(seq_len(nrow(top_fdr)), function(i) {
  r <- top_fdr[i, ]
  dados <- dplyr::filter(dat_cardio, macro_regiao == r$macro_regiao)
  purrr::map_dfr(c(3, 5), function(dfe) {
    fit <- tryCatch(
      fit_dlnm_one(dados, r$desfecho, r$exposicao,
                   df_exp = dfe, df_lag = DLNM_DF_LAG,
                   lag_max = DLNM_LAG_MAX, nw_hac = FALSE),
      error = function(e) NULL
    )
    if (is.null(fit)) return(NULL)
    s <- summarise_dlnm(fit, r$macro_regiao, "cardio")
    tibble::tibble(
      cenario = "df_exposicao",
      macro_regiao = r$macro_regiao,
      desfecho = r$desfecho,
      exposicao = r$exposicao,
      df_exposicao = dfe,
      p_associacao = s$p_associacao,
      rr_p01 = s$rr_p01, rr_p99 = s$rr_p99,
      rr_max = s$rr_max,
      alerta_convergencia = s$alerta_convergencia
    )
  })
})
write_csv_audit(sens_df, file.path(DIRS$tabelas, "sensibilidade_df_exposicao.csv"))

# Resumo de estabilidade
log_msg("INFO", "Consolidando estabilidade...")

base <- resumo_cardio |>
  dplyr::filter(desfecho %in% outcomes_cardio) |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p01_base = rr_p01, rr_p99_base = rr_p99,
                p_fdr_base = p_fdr, fdr_significante)

lag_estab <- sens_lag |>
  dplyr::filter(desfecho %in% outcomes_cardio) |>
  dplyr::group_by(dominio, macro_regiao, desfecho, exposicao) |>
  dplyr::summarise(
    lag_rr_p99_min = min(rr_p99, na.rm = TRUE),
    lag_rr_p99_max = max(rr_p99, na.rm = TRUE),
    lag_rr_p99_ratio = lag_rr_p99_max / pmax(lag_rr_p99_min, 1e-9),
    lag_p_min = min(p_associacao, na.rm = TRUE),
    lag_p_max = max(p_associacao, na.rm = TRUE),
    n_lags_p_005 = sum(p_associacao < 0.05, na.rm = TRUE),
    n_lags = dplyr::n(),
    direcao_p99_consistente = all(rr_p99 > 1, na.rm = TRUE) ||
      all(rr_p99 < 1, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::mutate(
    flag_sensibilidade_lag = !(n_lags_p_005 == n_lags) |
      lag_rr_p99_ratio > 1.5
  )

base_join <- base |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p99_base, fdr_significante)

pand_estab <- sens_pandemia |>
  dplyr::filter(desfecho %in% outcomes_cardio) |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p99_sem_pandemia = rr_p99,
                p_sem_pandemia = p_associacao) |>
  dplyr::left_join(base_join,
                   by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::mutate(
    ratio_pandemia = rr_p99_sem_pandemia / pmax(rr_p99_base, 1e-9),
    flag_dependencia_pandemia = fdr_significante & (
      abs(log(ratio_pandemia)) > log(1.5) |
        (rr_p99_sem_pandemia - 1) * (rr_p99_base - 1) < 0
    )
  ) |>
  dplyr::select(-rr_p99_base, -fdr_significante)

estabilidade <- base |>
  dplyr::left_join(lag_estab,
                   by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::left_join(pand_estab,
                   by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::mutate(
    flag_sensibilidade_lag = fdr_significante & flag_sensibilidade_lag,
    n_flags_sensibilidade = rowSums(
      cbind(flag_sensibilidade_lag, flag_dependencia_pandemia),
      na.rm = TRUE
    )
  )

write_csv_audit(estabilidade,
                file.path(DIRS$tabelas, "sensibilidade_resumo_estabilidade.csv"))

log_msg("INFO", "Sensibilidade concluída.")
log_msg("INFO", "Tabelas salvas em ", DIRS$tabelas)