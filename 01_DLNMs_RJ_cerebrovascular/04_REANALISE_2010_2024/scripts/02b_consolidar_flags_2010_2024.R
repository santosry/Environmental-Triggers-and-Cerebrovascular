#!/usr/bin/env Rscript
# 02b_consolidar_flags_2010_2024.R — corrige o agrupamento das sensibilidades.
# Os arquivos brutos de sensibilidade têm sufixos no modelo_id; aqui o id base
# é recuperado antes de consolidar as flags.

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tibble)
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

base <- readr::read_csv(
  file.path(OUT_TABLES, "tabela_modelos_resumo_2010_2024.csv"),
  show_col_types = FALSE
)

lag_raw <- readr::read_csv(
  file.path(OUT_TABLES, "sensibilidade_lag_2010_2024.csv"),
  show_col_types = FALSE
) |>
  dplyr::mutate(modelo_id_base = sub("__.*$", "", modelo_id))

lag_estab <- lag_raw |>
  dplyr::filter(!is.na(p_associacao)) |>
  dplyr::group_by(modelo_id_base) |>
  dplyr::summarise(
    lag_rr_max_min = min(rr_max, na.rm = TRUE),
    lag_rr_max_max = max(rr_max, na.rm = TRUE),
    lag_rr_max_ratio = lag_rr_max_max / pmax(lag_rr_max_min, 1e-9),
    lag_p_max = max(p_associacao, na.rm = TRUE),
    n_lags_significativos = sum(p_associacao < 0.05, na.rm = TRUE),
    n_lags = dplyr::n(),
    direcao_consistente = all(rr_max > 1, na.rm = TRUE) ||
      all(rr_max < 1, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::mutate(
    flag_sensibilidade_lag = n_lags_significativos < n_lags |
      lag_rr_max_ratio > 1.5 | !direcao_consistente
  ) |>
  dplyr::rename(modelo_id = modelo_id_base)
readr::write_csv(lag_estab,
                 file.path(OUT_TABLES, "sensibilidade_lag_resumo_2010_2024.csv"),
                 na = "")

pand_raw <- readr::read_csv(
  file.path(OUT_TABLES, "sensibilidade_sem_pandemia_2010_2024.csv"),
  show_col_types = FALSE
) |>
  dplyr::mutate(modelo_id_base = sub("__.*$", "", modelo_id))

pand_estab <- pand_raw |>
  dplyr::select(modelo_id_base, rr_max_sem_pandemia = rr_max,
                p_sem_pandemia = p_associacao) |>
  dplyr::rename(modelo_id = modelo_id_base) |>
  dplyr::left_join(
    base |> dplyr::select(modelo_id, rr_max_base = rr_max,
                          fdr_significativo),
    by = "modelo_id"
  ) |>
  dplyr::mutate(
    ratio_pandemia = rr_max_sem_pandemia / pmax(rr_max_base, 1e-9),
    flag_dependencia_pandemia = fdr_significativo & (
      abs(log(ratio_pandemia)) > log(1.5) |
        (rr_max_sem_pandemia - 1) * (rr_max_base - 1) < 0
    )
  )
readr::write_csv(pand_estab,
                 file.path(OUT_TABLES, "sensibilidade_pandemia_resumo_2010_2024.csv"),
                 na = "")

flags <- base |>
  dplyr::left_join(
    lag_estab |>
      dplyr::select(modelo_id, lag_rr_max_ratio, lag_p_max,
                    n_lags_significativos, n_lags, flag_sensibilidade_lag),
    by = "modelo_id"
  ) |>
  dplyr::left_join(
    pand_estab |>
      dplyr::select(modelo_id, ratio_pandemia, flag_dependencia_pandemia),
    by = "modelo_id"
  ) |>
  dplyr::mutate(
    flag_sensibilidade_lag = tidyr::replace_na(flag_sensibilidade_lag, FALSE),
    flag_dependencia_pandemia = tidyr::replace_na(flag_dependencia_pandemia, FALSE),
    flag_mmt_extremo = cen_percentil_mmt < 5 | cen_percentil_mmt > 95
  )
readr::write_csv(flags,
                 file.path(OUT_TABLES, "tabela_modelos_com_flags_2010_2024.csv"),
                 na = "")

cat("Lag: ", sum(lag_estab$flag_sensibilidade_lag), " de ", nrow(lag_estab),
    " modelos sinalizados.\n")
cat("Pandemia: ", sum(pand_estab$flag_dependencia_pandemia, na.rm = TRUE),
    " de ", nrow(pand_estab), " modelos sinalizados.\n")
cat("Entre FDR significativos: lag ",
    sum(flags$flag_sensibilidade_lag & flags$fdr_significativo, na.rm = TRUE),
    "; pandemia ",
    sum(flags$flag_dependencia_pandemia & flags$fdr_significativo, na.rm = TRUE),
    ".\n")
