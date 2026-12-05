#!/usr/bin/env Rscript
# 07_classificacao_final.R — Classificação definitiva integrando sensibilidade
# de defasagem/pandemia aos critérios FDR + IC + HAC + MMT P10–P90.
# =============================================================================
suppressPackageStartupMessages({library(dplyr); library(readr); library(tibble)})

SCRIPT_DIR <- dirname(normalizePath(sub("^--file=", "",
  grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
  winslash = "/", mustWork = TRUE))
OUT <- file.path(SCRIPT_DIR, "resultados")

prio <- readr::read_csv(file.path(OUT, "priorizacao_refinada_2010_2024.csv"),
                        show_col_types = FALSE)
sens <- readr::read_csv(file.path(OUT, "sensibilidade_priorizados_resumo.csv"),
                        show_col_types = FALSE) |>
  dplyr::select(modelo_id, flag_lag, flag_pandemia, razao_pandemia)

final <- prio |>
  dplyr::left_join(sens, by = "modelo_id") |>
  dplyr::mutate(
    flag_lag = tidyr::replace_na(flag_lag, FALSE),
    flag_pandemia = tidyr::replace_na(flag_pandemia, FALSE),
    flag_mmt_extremo = cen_percentil < 10 | cen_percentil > 90,
    flag_rr_extremo = rr_max > 5 | rr_max < 0.20,
    flag_ic_amplo = log(pmax(rr_max_high, 1e-9) / pmax(rr_max_low, 1e-9)) > log(20),
    flag_ic_modelo_exclui_1 = is.finite(rr_max_low) & rr_max_low > 1,
    flag_ic_hac_exclui_1 = is.finite(rr_max_hac_low) & rr_max_hac_low > 1,
    flag_poucos_eventos = n_eventos < 500 | n_nonzero < 365,
    categoria_final = dplyr::case_when(
      fdr_significativo & flag_ic_modelo_exclui_1 & flag_ic_hac_exclui_1 &
        !flag_mmt_extremo & !flag_rr_extremo & !flag_ic_amplo &
        !flag_poucos_eventos & !flag_lag & !flag_pandemia ~ "robusto",
      fdr_significativo & flag_ic_modelo_exclui_1 ~ "significativo_com_cautela",
      fdr_significativo ~ "inconclusivo",
      !fdr_significativo & rr_max >= 1.5 & !flag_rr_extremo &
        !flag_poucos_eventos & !flag_ic_amplo ~ "exploratorio_magnitude",
      TRUE ~ "nao_prioritario"
    )
  )

readr::write_csv(final, file.path(OUT, "classificacao_final_2010_2024.csv"), na = "")

cat("=== Classificação definitiva ===\n")
print(dplyr::count(final, categoria_final) |> as.data.frame(), row.names = FALSE)

cat("\n=== ROBUSTO ===\n")
print(final |> dplyr::filter(categoria_final == "robusto") |>
        dplyr::select(modelo_id, desfecho, exposicao, rr_max, rr_max_hac_low,
                      rr_max_hac_high, cen_percentil, p_fdr) |>
        as.data.frame(), row.names = FALSE)

cat("\n=== SIGNIFICATIVO COM CAUTELA ===\n")
print(final |> dplyr::filter(categoria_final == "significativo_com_cautela") |>
        dplyr::select(modelo_id, desfecho, exposicao, rr_max, rr_max_hac_low,
                      rr_max_hac_high, cen_percentil, p_fdr,
                      flag_lag, flag_pandemia, flag_rr_extremo) |>
        as.data.frame(), row.names = FALSE)

cat("\n=== INCONCLUSIVO ===\n")
print(final |> dplyr::filter(categoria_final == "inconclusivo") |>
        dplyr::select(modelo_id, desfecho, exposicao, rr_max, rr_max_low,
                      rr_max_high, cen_percentil, p_fdr) |>
        as.data.frame(), row.names = FALSE)
