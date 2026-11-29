#!/usr/bin/env Rscript
# 05b_sensibilidade_fdr.R — Sensibilidade direcionada aos modelos com FDR < 0,05
# Para os modelos cardiovasculares (e cerebrovasculares) que passaram no FDR,
# refaz-se:
# - lag_max  7, 14, 21;
# - exclusão do período pandêmico;
# - dia da semana numérico (especificação alternativa; a frente 01 usa fator).
#
# Objetivo: classificar a robustez de cada achado antes da priorização.

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))
source(file.path(script_dir, "R", "dlnm_core.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "purrr", "stringr"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(purrr); library(stringr)
})

log_msg("INFO", "ETAPA 4b: SENSIBILIDADE DIRECIONADA (FDR < 0,05) ")

card <- readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
                        show_col_types = FALSE)
cere <- readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cerebro.csv"),
                        show_col_types = FALSE)

grade_cardio <- card |>
  dplyr::filter(fdr_significante) |>
  dplyr::distinct(dominio, macro_regiao, desfecho, exposicao)
grade_cerebro <- cere |>
  dplyr::filter(fdr_significante) |>
  dplyr::distinct(dominio, macro_regiao, desfecho, exposicao)

log_msg("INFO", "Modelos FDR significativos: cardio=", nrow(grade_cardio),
        " cerebro=", nrow(grade_cerebro))

dat_cardio <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"))
dat_cerebro <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.rds"))

rodar_grade <- function(dat, grade) {
  dplyr::bind_rows(
    purrr::map_dfr(LAG_SENS_GRID, function(lag) {
      run_sensitivity_models(dat, grade, paste0("lag_", lag), lag_max = lag)
    }),
    run_sensitivity_models(dat, grade, "sem_pandemia",
                           excluir_pandemia = TRUE),
    run_sensitivity_models(dat, grade, "dow_numerico",
                           dow_numerico = TRUE)
  )
}

t0 <- Sys.time()
sens_cardio <- rodar_grade(dat_cardio, grade_cardio)
sens_cerebro <- rodar_grade(dat_cerebro, grade_cerebro)
sens <- dplyr::bind_rows(sens_cardio, sens_cerebro)
write_csv_audit(sens, file.path(DIRS$tabelas, "sensibilidade_fdr_modelos.csv"))

# Arquivo compatível com a validação da Frente 01 (apenas cenário dow numérico)
write_csv_audit(
  sens |> dplyr::filter(cenario == "dow_numerico"),
  file.path(DIRS$tabelas, "sensibilidade_dow_numerico.csv")
)
log_msg("INFO", "Sensibilidade direcionada concluída em ",
        round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 1), " min")

# Consolidar estabilidade
base <- dplyr::bind_rows(
  card |> dplyr::filter(fdr_significante),
  cere |> dplyr::filter(fdr_significante)
) |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p01_base = rr_p01, rr_p99_base = rr_p99,
                p_fdr_base = p_fdr, familia_base = familia)

lag_estab <- sens |>
  dplyr::filter(grepl("^lag_", cenario)) |>
  dplyr::group_by(dominio, macro_regiao, desfecho, exposicao) |>
  dplyr::summarise(
    lag_rr_p99_min = min(rr_p99, na.rm = TRUE),
    lag_rr_p99_max = max(rr_p99, na.rm = TRUE),
    lag_rr_p99_ratio = lag_rr_p99_max / pmax(lag_rr_p99_min, 1e-9),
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

pand <- sens |>
  dplyr::filter(cenario == "sem_pandemia") |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p99_sem_pandemia = rr_p99,
                p_sem_pandemia = p_associacao) |>
  dplyr::left_join(base, by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::mutate(
    ratio_pandemia = rr_p99_sem_pandemia / pmax(rr_p99_base, 1e-9),
    flag_dependencia_pandemia = abs(log(ratio_pandemia)) > log(1.5) |
      (rr_p99_sem_pandemia - 1) * (rr_p99_base - 1) < 0
  ) |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p99_sem_pandemia, p_sem_pandemia, ratio_pandemia,
                flag_dependencia_pandemia)

dow <- sens |>
  dplyr::filter(cenario == "dow_numerico") |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p99_dow_numerico = rr_p99,
                p_dow_numerico = p_associacao) |>
  dplyr::left_join(base, by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::mutate(
    ratio_dow = rr_p99_dow_numerico / pmax(rr_p99_base, 1e-9),
    flag_dow_numerico = abs(log(ratio_dow)) > log(1.5) |
      (rr_p99_dow_numerico - 1) * (rr_p99_base - 1) < 0
  ) |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                rr_p99_dow_numerico, p_dow_numerico, ratio_dow,
                flag_dow_numerico)

estabilidade <- base |>
  dplyr::left_join(lag_estab, by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::left_join(pand, by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::left_join(dow, by = c("dominio", "macro_regiao", "desfecho", "exposicao")) |>
  dplyr::mutate(
    n_flags_sensibilidade = rowSums(
      cbind(flag_sensibilidade_lag, flag_dependencia_pandemia, flag_dow_numerico),
      na.rm = TRUE
    )
  )

write_csv_audit(estabilidade,
                file.path(DIRS$tabelas, "sensibilidade_resumo_estabilidade_fdr.csv"))

log_msg("INFO", "Estabilidade dos modelos FDR salva. Modelos: ", nrow(estabilidade))