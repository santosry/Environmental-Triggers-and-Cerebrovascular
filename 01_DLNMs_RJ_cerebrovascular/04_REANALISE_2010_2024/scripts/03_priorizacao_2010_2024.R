#!/usr/bin/env Rscript
# 03_priorizacao_2010_2024.R — Classificação conservadora dos achados.
# =============================================================================
# Critérios explícitos:
#   - FDR < 0,05;
#   - IC95% do RR máximo exclui 1;
#   - RR máximo >= 1,10;
#   - sem alerta de convergência, estimativa extrema, IC muito amplo,
#     poucos eventos, MMT em cauda extrema ou instabilidade nas sensibilidades.
# Categorias: robusto, cautela, exploratório por magnitude, não prioritário,
# falha de modelo.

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

f <- readr::read_csv(
  file.path(OUT_TABLES, "tabela_modelos_com_flags_2010_2024.csv"),
  show_col_types = FALSE
)

prio <- f |>
  dplyr::mutate(
    flag_fdr_nao_significativo = !fdr_significativo,
    flag_convergencia = isTRUE(alerta_convergencia) | alerta_convergencia,
    flag_estimativa_extrema = rr_max > 5 | rr_max < 0.20,
    flag_ic_amplo = log(pmax(rr_max_high, 1e-9) / pmax(rr_max_low, 1e-9)) > log(20),
    flag_ic_exclui_1 = is.finite(rr_max_low) & rr_max_low > 1,
    flag_poucos_eventos = n_eventos < 500 | n_dias_com_evento < 365,
    flag_magnitude = rr_max >= 1.10,
    flag_auc_excesso = auc_excesso_rr > 1,
    flag_mmt_extremo = tidyr::replace_na(flag_mmt_extremo, FALSE),
    flag_sensibilidade_lag = tidyr::replace_na(flag_sensibilidade_lag, FALSE),
    flag_dependencia_pandemia = tidyr::replace_na(flag_dependencia_pandemia, FALSE),
    n_flags_cautela = rowSums(cbind(
      flag_convergencia, flag_estimativa_extrema, flag_ic_amplo,
      flag_poucos_eventos, flag_mmt_extremo,
      flag_sensibilidade_lag, flag_dependencia_pandemia
    ), na.rm = TRUE),
    flag_critica = flag_fdr_nao_significativo | flag_convergencia |
      flag_estimativa_extrema | flag_poucos_eventos | flag_ic_amplo |
      !flag_ic_exclui_1 | flag_mmt_extremo,
    categoria_final = dplyr::case_when(
      flag_convergencia ~ "falha_modelo",
      flag_fdr_nao_significativo & rr_max >= 1.50 &
        !flag_estimativa_extrema & !flag_poucos_eventos &
        !flag_ic_amplo & flag_auc_excesso ~ "exploratorio_magnitude_alta",
      fdr_significativo & flag_ic_exclui_1 & flag_magnitude &
        !flag_critica & n_flags_cautela == 0 ~ "achado_principal_robusto",
      fdr_significativo & flag_ic_exclui_1 & flag_magnitude ~
        "achado_principal_com_cautela",
      TRUE ~ "nao_prioritario"
    ),
    escore_robustez =
      2 * as.integer(fdr_significativo) +
      2 * as.integer(flag_ic_exclui_1) +
      1 * as.integer(flag_magnitude) +
      1 * as.integer(flag_auc_excesso) +
      2 * as.integer(!flag_critica) +
      2 * as.integer(n_flags_cautela == 0),
    interpretacao = dplyr::case_when(
      categoria_final == "achado_principal_robusto" ~
        "FDR < 0,05, IC95% do RR máximo exclui 1, MMT não extrema e sensibilidades estáveis.",
      categoria_final == "achado_principal_com_cautela" ~
        "FDR < 0,05 e IC95% exclui 1, mas há fragilidade de MMT, IC, eventos ou sensibilidade.",
      categoria_final == "exploratorio_magnitude_alta" ~
        "Sem FDR < 0,05, porém magnitude alta; não tratar como achado principal.",
      categoria_final == "falha_modelo" ~
        "Alerta de convergência; não interpretar.",
      TRUE ~ "Sem critérios de prioridade narrativa."
    )
  ) |>
  dplyr::arrange(dplyr::desc(escore_robustez), p_fdr)

readr::write_csv(prio, file.path(OUT_TABLES, "priorizacao_2010_2024.csv"), na = "")

resumo_cat <- prio |>
  dplyr::count(categoria_final, name = "n") |>
  dplyr::arrange(dplyr::desc(n))
readr::write_csv(resumo_cat, file.path(OUT_TABLES, "resumo_categorias_2010_2024.csv"),
                 na = "")

cat("\nCategorias:\n"); print(as.data.frame(resumo_cat), row.names = FALSE)
cat("\nAchados robustos:\n")
print(prio |>
  dplyr::filter(categoria_final == "achado_principal_robusto") |>
  dplyr::select(modelo_id, p_fdr, rr_max, rr_max_low, rr_max_high,
                cen_percentil_mmt, n_eventos) |>
  as.data.frame(), row.names = FALSE)
cat("\nAchados com cautela:\n")
print(prio |>
  dplyr::filter(categoria_final == "achado_principal_com_cautela") |>
  dplyr::select(modelo_id, p_fdr, rr_max, rr_max_low, rr_max_high,
                cen_percentil_mmt, n_flags_cautela) |>
  as.data.frame(), row.names = FALSE)
cat("\nExploratórios por magnitude:\n")
print(prio |>
  dplyr::filter(categoria_final == "exploratorio_magnitude_alta") |>
  dplyr::select(modelo_id, p_fdr, rr_max, rr_max_low, rr_max_high,
                cen_percentil_mmt) |>
  as.data.frame(), row.names = FALSE)

log_msg("INFO", "Priorização concluída")
