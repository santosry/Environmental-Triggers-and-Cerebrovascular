#!/usr/bin/env Rscript
# 08b_sintese_comparacao.R — Síntese das diferenças cardio × cerebro
# Combina:
# - contrastes invariantes à centragem (P01/P50 e P99/P50), com IC aproximado;
# - teste formal de interação grupo × cross-basis (modelo empilhado).
#
# Saídas:
# 03_resultados/tabelas/comparacao_sintese.csv
# 03_resultados/tabelas/comparacao_sintese_resumo.csv
# 03_resultados/figuras/comparacao_heatmap_ratio_contrastes.png

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "ggplot2",
                 "scales", "forcats"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(ggplot2); library(scales); library(forcats)
})

log_msg("INFO", "ETAPA 7b: SÍNTESE DAS DIFERENÇAS ")

comp <- readr::read_csv(file.path(DIRS$tabelas, "comparacao_aproximada_rr.csv"),
                        show_col_types = FALSE)
inter <- readr::read_csv(
  file.path(DIRS$tabelas, "comparacao_interacao_empilhada.csv"),
  show_col_types = FALSE
)

sintese <- comp |>
  dplyr::left_join(
    inter |>
      dplyr::select(par_id, macro_regiao, exposicao,
                    wald_interacao = wald, df_interacao = df,
                    p_interacao, p_interacao_fdr, significativo_fdr),
    by = c("par_id", "macro_regiao", "exposicao")
  ) |>
  dplyr::mutate(
    log_ratio_rel_p01 = log(ratio_rel_p01),
    log_ratio_rel_p99 = log(ratio_rel_p99),
    abs_log_ratio_rel_p01 = abs(log_ratio_rel_p01),
    abs_log_ratio_rel_p99 = abs(log_ratio_rel_p99),
    diferenca_relevante_p01 = significativo_fdr &
      abs_log_ratio_rel_p01 > log(1.20),
    diferenca_relevante_p99 = significativo_fdr &
      abs_log_ratio_rel_p99 > log(1.20),
    direcao_p01 = dplyr::case_when(
      ratio_rel_p01 > 1 ~ "Mais forte no cardiovascular",
      ratio_rel_p01 < 1 ~ "Mais forte no cerebrovascular",
      TRUE ~ "Sem diferença"
    ),
    direcao_p99 = dplyr::case_when(
      ratio_rel_p99 > 1 ~ "Mais forte no cardiovascular",
      ratio_rel_p99 < 1 ~ "Mais forte no cerebrovascular",
      TRUE ~ "Sem diferença"
    )
  ) |>
  dplyr::arrange(dplyr::desc(diferenca_relevante_p01),
                 dplyr::desc(diferenca_relevante_p99),
                 p_interacao_fdr,
                 dplyr::desc(abs_log_ratio_rel_p01))

write_csv_audit(sintese, file.path(DIRS$tabelas, "comparacao_sintese.csv"))

resumo <- sintese |>
  dplyr::group_by(par_id, rotulo_par, exposicao) |>
  dplyr::summarise(
    n_regioes = dplyr::n(),
    n_interacao_fdr = sum(significativo_fdr %in% TRUE, na.rm = TRUE),
    n_dif_relevante_p01 = sum(diferenca_relevante_p01 %in% TRUE, na.rm = TRUE),
    n_dif_relevante_p99 = sum(diferenca_relevante_p99 %in% TRUE, na.rm = TRUE),
    mediana_ratio_rel_p01 = median(ratio_rel_p01, na.rm = TRUE),
    mediana_ratio_rel_p99 = median(ratio_rel_p99, na.rm = TRUE),
    faixa_ratio_rel_p01 = paste0(
      sprintf("%.2f", min(ratio_rel_p01, na.rm = TRUE)), "–",
      sprintf("%.2f", max(ratio_rel_p01, na.rm = TRUE))
    ),
    faixa_ratio_rel_p99 = paste0(
      sprintf("%.2f", min(ratio_rel_p99, na.rm = TRUE)), "–",
      sprintf("%.2f", max(ratio_rel_p99, na.rm = TRUE))
    ),
    .groups = "drop"
  ) |>
  dplyr::arrange(par_id, exposicao)

write_csv_audit(resumo, file.path(DIRS$tabelas,
                                  "comparacao_sintese_resumo.csv"))

cat("\nSÍNTESE POR PAR/EXPOSIÇÃO \n")
print(as.data.frame(resumo), row.names = FALSE)

cat("\nDIFERENÇAS RELEVANTES (>20% E INTERAÇÃO FDR < 0,05) \n")
print(
  sintese |>
    dplyr::filter(diferenca_relevante_p01 | diferenca_relevante_p99) |>
    dplyr::select(par_id, exposicao, macro_regiao,
                  ratio_rel_p01, ratio_rel_p99,
                  p_interacao, p_interacao_fdr,
                  diferenca_relevante_p01, diferenca_relevante_p99) |>
    dplyr::mutate(dplyr::across(c(ratio_rel_p01, ratio_rel_p99),
                                ~round(.x, 3))) |>
    as.data.frame(),
  row.names = FALSE
)

# Heatmap das razões de contraste
d_heat <- sintese |>
  dplyr::filter(par_id %in% c("total_morbidade", "total_mortalidade",
                              "isquemia_morbidade", "isquemia_mortalidade")) |>
  dplyr::select(par_id, rotulo_par, exposicao, macro_regiao,
                ratio_rel_p01, ratio_rel_p99, p_interacao_fdr) |>
  tidyr::pivot_longer(
    cols = c(ratio_rel_p01, ratio_rel_p99),
    names_to = "contraste", values_to = "ratio"
  ) |>
  dplyr::mutate(
    contraste = dplyr::if_else(contraste == "ratio_rel_p01",
                               "P01 vs P50 (frio)", "P99 vs P50 (calor)"),
    exposicao_rotulo = dplyr::if_else(exposicao == "temp_med",
                                      "Temperatura média", "Umidade relativa"),
    log_ratio = log(ratio),
    sig = dplyr::if_else(!is.na(p_interacao_fdr) & p_interacao_fdr < 0.05,
                         "*", ""),
    macro_regiao = forcats::fct_reorder(macro_regiao, log_ratio)
  )

p <- ggplot2::ggplot(
  d_heat,
  ggplot2::aes(x = macro_regiao, y = contraste, fill = log_ratio)
) +
  ggplot2::geom_tile(color = "white", linewidth = 0.4) +
  ggplot2::geom_text(ggplot2::aes(label = sig), vjust = 0.75, size = 4) +
  ggplot2::facet_grid(exposicao_rotulo ~ rotulo_par) +
  ggplot2::scale_fill_gradient2(
    low = "#3B528B", mid = "white", high = "#FDE725", midpoint = 0,
    labels = scales::number_format(accuracy = 0.1, decimal.mark = ",")
  ) +
  ggplot2::labs(
    title = "Diferença relativa dos contrastes: cardiovascular vs. cerebrovascular",
    subtitle = paste0("log(razão cardio/cérebro); * = interação FDR < 0,05. ",
                      "Valores > 0: contraste mais intenso no cardiovascular."),
    x = NULL, y = NULL, fill = "log(razão)"
  ) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(
    axis.text.x = ggplot2::element_text(angle = 45, hjust = 1),
    legend.position = "bottom"
  )

ggplot2::ggsave(
  file.path(DIRS$figuras, "comparacao_heatmap_ratio_contrastes.png"),
  p, width = 13, height = 8, dpi = 200, bg = "white"
)

log_msg("INFO", "Síntese concluída.")