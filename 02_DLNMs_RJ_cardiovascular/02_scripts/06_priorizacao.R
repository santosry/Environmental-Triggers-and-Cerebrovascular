#!/usr/bin/env Rscript
# 06_priorizacao.R — Priorização e classificação de robustez dos achados
# Combina:
# - estimativas DLNM (RR em P01/P50/P99, p, FDR);
# - AUC de excesso de RR;
# - diagnósticos (convergência, dispersão, família);
# - sensibilidade de lag, pandemia e codificação do dia da semana.
#
# Categorias:
# achado_principal_robusto   — FDR, IC exclui 1, magnitude, sem flags,
# sensibilidade estável.
# achado_principal_com_cautela — FDR e IC, mas com flags de fragilidade.
# exploratorio_magnitude_alta — sem FDR, mas RR/AUC altos sem falha crítica.
# nao_prioritario             — demais.
# falha_modelo                — convergência/extrapolação grave.
#
# Saídas:
# 03_resultados/tabelas/priorizacao_modelos_cardio.csv
# 03_resultados/tabelas/priorizacao_modelos_cerebro.csv
# 03_resultados/tabelas/priorizacao_resumo_categorias.csv

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "stringr"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(stringr)
})

log_msg("INFO", "ETAPA 5: PRIORIZAÇÃO DOS ACHADOS ")

ler <- function(arquivo) {
  readr::read_csv(file.path(DIRS$tabelas, arquivo), show_col_types = FALSE)
}

resumo_cardio <- ler("tabela_resumo_dlnm_cardio.csv")
resumo_cerebro <- ler("tabela_resumo_dlnm_cerebro.csv")
auc_cardio <- ler("tabela_auc_dlnm_cardio.csv")
auc_cerebro <- ler("tabela_auc_dlnm_cerebro.csv")
diag_cardio <- ler("diagnosticos_dlnm_cardio.csv")
diag_cerebro <- ler("diagnosticos_dlnm_cerebro.csv")
estab <- ler("sensibilidade_resumo_estabilidade_fdr.csv")

priorizar <- function(resumo, auc, diag, dominio) {
  d <- resumo |>
    dplyr::left_join(
      auc |> dplyr::select(modelo_id, auc_excesso_rr, auc_protecao_rr),
      by = "modelo_id"
    ) |>
    dplyr::left_join(
      diag |> dplyr::select(modelo_id, dw_pvalue, lb_pvalue,
                            acf_lag1, acf_lag7),
      by = "modelo_id"
    ) |>
    dplyr::left_join(
      estab |> dplyr::filter(dominio == .env$dominio) |>
        dplyr::select(dominio, macro_regiao, desfecho, exposicao,
                      flag_sensibilidade_lag,
                      flag_dependencia_pandemia, flag_dow_numerico,
                      n_flags_sensibilidade,
                      lag_rr_p99_ratio, ratio_pandemia, ratio_dow),
      by = c("dominio", "macro_regiao", "desfecho", "exposicao")
    ) |>
    dplyr::mutate(
      flag_sensibilidade_lag = tidyr::replace_na(flag_sensibilidade_lag, FALSE),
      flag_dependencia_pandemia = tidyr::replace_na(flag_dependencia_pandemia, FALSE),
      flag_dow_numerico = tidyr::replace_na(flag_dow_numerico, FALSE),
      n_flags_sensibilidade = tidyr::replace_na(n_flags_sensibilidade, 0),

      # Flags primárias
      flag_fdr_nao_significativo = !fdr_significante,
      flag_convergencia = isTRUE(alerta_convergencia),
      flag_familia_nb = familia == "negative_binomial",
      flag_estimativa_extrema = rr_max > 10 |
        rr_p01 > 5 | rr_p99 > 5 | rr_max < 0.10,
      flag_ic_amplo = (log(pmax(rr_p01_high, 1e-9)) -
                         log(pmax(rr_p01_low, 1e-9)) > log(20)) |
        (log(pmax(rr_p99_high, 1e-9)) -
           log(pmax(rr_p99_low, 1e-9)) > log(20)),
      flag_poucos_eventos = n_eventos < 500 | n_dias_com_evento < 365,
      flag_ci_exclui_1 = !is.na(rr_p01_low) & !is.na(rr_p01_high) &
        !is.na(rr_p99_low) & !is.na(rr_p99_high) &
        (rr_p01_low > 1 | rr_p01_high < 1 |
           rr_p99_low > 1 | rr_p99_high < 1),
      flag_magnitude = !is.na(rr_p01) & !is.na(rr_p99) &
        (rr_p01 >= 1.10 | rr_p99 >= 1.10 |
           rr_p01 <= 0.90 | rr_p99 <= 0.90),
      flag_magnitude_alta = !is.na(rr_p01) & !is.na(rr_p99) & !is.na(rr_max) &
        (rr_p01 >= 1.25 | rr_p99 >= 1.25 | rr_max >= 1.50 |
           rr_p01 <= 0.80 | rr_p99 <= 0.80),
      flag_auc_excesso = auc_excesso_rr > 0.05,
      flag_sensibilidade_nao_avaliada = is.na(lag_rr_p99_ratio),

      flag_critica = flag_fdr_nao_significativo | flag_convergencia |
        flag_estimativa_extrema | flag_poucos_eventos | flag_ic_amplo |
        !flag_ci_exclui_1,

      n_flags_cautela = rowSums(cbind(
        flag_convergencia, flag_familia_nb, flag_estimativa_extrema,
        flag_ic_amplo, flag_poucos_eventos,
        flag_sensibilidade_lag, flag_dependencia_pandemia,
        flag_dow_numerico
      ), na.rm = TRUE),

      categoria_final = dplyr::case_when(
        flag_convergencia ~ "falha_modelo",
        flag_fdr_nao_significativo & flag_magnitude_alta &
          !flag_estimativa_extrema & !flag_poucos_eventos &
          !flag_ic_amplo & flag_auc_excesso ~
          "exploratorio_magnitude_alta",
        fdr_significante & flag_ci_exclui_1 & flag_magnitude &
          !flag_critica & n_flags_cautela == 0 &
          !flag_sensibilidade_nao_avaliada ~ "achado_principal_robusto",
        fdr_significante & flag_ci_exclui_1 & flag_magnitude ~
          "achado_principal_com_cautela",
        TRUE ~ "nao_prioritario"
      ),

      escore_robustez =
        2 * as.integer(fdr_significante) +
        2 * as.integer(flag_ci_exclui_1) +
        1 * as.integer(flag_magnitude) +
        1 * as.integer(flag_auc_excesso) +
        2 * as.integer(!flag_critica) +
        2 * as.integer(n_flags_cautela == 0) +
        2 * as.integer(!flag_sensibilidade_nao_avaliada &
                         n_flags_sensibilidade == 0),

      interpretacao = dplyr::case_when(
        categoria_final == "achado_principal_robusto" ~
          "FDR < 0,05, IC95% exclui 1, magnitude relevante e sensibilidade estável.",
        categoria_final == "achado_principal_com_cautela" ~
          "FDR < 0,05 e IC95% exclui 1, mas há flags de fragilidade; interpretar com cautela.",
        categoria_final == "exploratorio_magnitude_alta" ~
          "Sem FDR < 0,05, porém magnitude alta; não tratar como achado principal.",
        categoria_final == "falha_modelo" ~
          "Modelo com alerta de convergência; não interpretar.",
        TRUE ~ "Sem critérios de prioridade narrativa."
      )
    ) |>
    dplyr::arrange(dplyr::desc(escore_robustez), p_fdr)

  d
}

prio_cardio <- priorizar(resumo_cardio, auc_cardio, diag_cardio, "cardio")
prio_cerebro <- priorizar(resumo_cerebro, auc_cerebro, diag_cerebro, "cerebro")

write_csv_audit(prio_cardio,
                file.path(DIRS$tabelas, "priorizacao_modelos_cardio.csv"))
write_csv_audit(prio_cerebro,
                file.path(DIRS$tabelas, "priorizacao_modelos_cerebro.csv"))

resumo_cat <- dplyr::bind_rows(
  prio_cardio |> dplyr::count(dominio, categoria_final, name = "n"),
  prio_cerebro |> dplyr::count(dominio, categoria_final, name = "n")
) |>
  tidyr::complete(dominio, categoria_final, fill = list(n = 0)) |>
  dplyr::arrange(dominio, dplyr::desc(n))
write_csv_audit(resumo_cat,
                file.path(DIRS$tabelas, "priorizacao_resumo_categorias.csv"))

cat("\nCATEGORIAS \n")
print(as.data.frame(resumo_cat))

cat("\nACHADOS PRINCIPAIS ROBUSTOS (CARDIO) \n")
print(
  prio_cardio |>
    dplyr::filter(categoria_final == "achado_principal_robusto") |>
    dplyr::select(desfecho, exposicao, macro_regiao, p_fdr,
                  rr_p01, rr_p01_low, rr_p01_high,
                  rr_p99, rr_p99_low, rr_p99_high,
                  categoria_final) |>
    as.data.frame(),
  row.names = FALSE
)

cat("\nACHADOS PRINCIPAIS ROBUSTOS (CEREBRO) \n")
print(
  prio_cerebro |>
    dplyr::filter(categoria_final == "achado_principal_robusto") |>
    dplyr::select(desfecho, exposicao, macro_regiao, p_fdr,
                  rr_p01, rr_p01_low, rr_p01_high,
                  rr_p99, rr_p99_low, rr_p99_high,
                  categoria_final) |>
    as.data.frame(),
  row.names = FALSE
)

log_msg("INFO", "Priorização concluída.")