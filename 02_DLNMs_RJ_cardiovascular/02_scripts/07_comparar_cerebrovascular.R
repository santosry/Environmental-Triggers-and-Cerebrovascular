#!/usr/bin/env Rscript
# 07_comparar_cerebrovascular.R — Comparação cardiovascular × cerebrovascular
# Decisão metodológica central:
# Os RR absolutos de um DLNM dependem do valor de referência (cen) usado no
# crosspred. Como o MMT empírico pode variar entre grupos e macrorregiões,
# a comparação direta de RR absolutos seria confundida pela centragem.
# Por isso, a comparação usa CONTRASTES INVARIANTES À CENTRAGEM:
# RR(P01)/RR(P50) e RR(P99)/RR(P50)
# que representam o efeito de frio/calor em relação à mediana da exposição.
# O teste formal de interação é feito em 08_comparacao_interacao.R.
#
# Produtos:
# 1. Comparação aproximada de contrastes P01/P99 vs P50 entre pares pareados.
# 2. Resumos por par e por domínio.
# 3. Figuras comparativas com curvas recentradas no P50.
# 4. Validação do refit cerebrovascular contra a tabela original da frente 01:
# - RR bruto (centrado no P50) vs original;
# - RR recentrado no `cen` original (deve reproduzir a tabela original).

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "stringr",
                 "ggplot2", "scales", "patchwork", "forcats"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(stringr); library(ggplot2)
  library(scales); library(patchwork); library(forcats)
})

log_msg("INFO", "ETAPA 6: COMPARAÇÃO CARDIOVASCULAR × CEREBROVASCULAR ")

card <- readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
                        show_col_types = FALSE)
cere <- readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cerebro.csv"),
                        show_col_types = FALSE)
auc_card <- readr::read_csv(file.path(DIRS$tabelas, "tabela_auc_dlnm_cardio.csv"),
                            show_col_types = FALSE)
auc_cere <- readr::read_csv(file.path(DIRS$tabelas, "tabela_auc_dlnm_cerebro.csv"),
                            show_col_types = FALSE)
meta <- readr::read_csv(file.path(DIRS$dados_proc, "metadados_desfechos.csv"),
                        show_col_types = FALSE)

# Pares de desfechos comparáveis
pares <- tibble::tribble(
  ~par_id, ~desfecho_cardio, ~desfecho_cerebro, ~rotulo_par, ~justificativa,
  "total_morbidade", "internacoes_cardio_total", "internacoes_cerebro_total",
    "Total: internações", "Carga total não cerebrovascular vs. cerebrovascular",
  "total_mortalidade", "obitos_cardio_total", "obitos_cerebro_total",
    "Total: óbitos", "Mortalidade total não cerebrovascular vs. cerebrovascular",
  "isquemia_morbidade", "internacoes_cardio_I20_I25", "internacoes_cerebro_isquemico",
    "Isquemia: internações", "Doença isquêmica do coração vs. AVC isquêmico",
  "isquemia_mortalidade", "obitos_cardio_I20_I25", "obitos_cerebro_isquemico",
    "Isquemia: óbitos", "Morte por doença isquêmica do coração vs. AVC isquêmico",
  "hipertensao_hemorragia_morbidade", "internacoes_cardio_I10_I15",
    "internacoes_cerebro_hemorragico",
    "Hipertensão vs. hemorragia: internações",
    "Doenças hipertensivas vs. hemorragia intracraniana",
  "hipertensao_hemorragia_mortalidade", "obitos_cardio_I10_I15",
    "obitos_cerebro_hemorragico",
    "Hipertensão vs. hemorragia: óbitos",
    "Morte por doenças hipertensivas vs. hemorragia intracraniana",
  "insuficiencia_vs_cerebro_morbidade", "internacoes_cardio_I50",
    "internacoes_cerebro_total",
    "Insuficiência cardíaca vs. cerebrovascular: internações",
    "Insuficiência cardíaca vs. todo o grupo cerebrovascular",
  "insuficiencia_vs_cerebro_mortalidade", "obitos_cardio_I50",
    "obitos_cerebro_total",
    "Insuficiência cardíaca vs. cerebrovascular: óbitos",
    "Morte por insuficiência cardíaca vs. todo o grupo cerebrovascular"
)

# Helpers
se_log_from_ci <- function(low, high) {
  ifelse(is.na(low) | is.na(high) | low <= 0 | high <= 0, NA_real_,
         (log(high) - log(low)) / (2 * 1.96))
}

comparar_par <- function(par, exposicao) {
  c1 <- card |>
    dplyr::filter(desfecho == par$desfecho_cardio,
                  exposicao == .env$exposicao) |>
    dplyr::transmute(
      macro_regiao, exposicao,
      rr_p01_cardio = rr_p01, rr_p01_low_cardio = rr_p01_low,
      rr_p01_high_cardio = rr_p01_high,
      rr_p50_cardio = rr_p50, rr_p50_low_cardio = rr_p50_low,
      rr_p50_high_cardio = rr_p50_high,
      rr_p99_cardio = rr_p99, rr_p99_low_cardio = rr_p99_low,
      rr_p99_high_cardio = rr_p99_high,
      rr_max_cardio = rr_max, lag_cardio = lag_rr_max_p99,
      p_fdr_cardio = p_fdr, n_eventos_cardio = n_eventos
    )
  c2 <- cere |>
    dplyr::filter(desfecho == par$desfecho_cerebro,
                  exposicao == .env$exposicao) |>
    dplyr::transmute(
      macro_regiao, exposicao,
      rr_p01_cerebro = rr_p01, rr_p01_low_cerebro = rr_p01_low,
      rr_p01_high_cerebro = rr_p01_high,
      rr_p50_cerebro = rr_p50, rr_p50_low_cerebro = rr_p50_low,
      rr_p50_high_cerebro = rr_p50_high,
      rr_p99_cerebro = rr_p99, rr_p99_low_cerebro = rr_p99_low,
      rr_p99_high_cerebro = rr_p99_high,
      rr_max_cerebro = rr_max, lag_cerebro = lag_rr_max_p99,
      p_fdr_cerebro = p_fdr, n_eventos_cerebro = n_eventos
    )

  d <- dplyr::inner_join(c1, c2, by = c("macro_regiao", "exposicao"))
  if (nrow(d) == 0) return(NULL)

  d |>
    dplyr::mutate(
      par_id = par$par_id,
      rotulo_par = par$rotulo_par,

      # Contrastes invariantes à centragem (referência  P50)
      rr_rel_p01_cardio = rr_p01_cardio / rr_p50_cardio,
      rr_rel_p99_cardio = rr_p99_cardio / rr_p50_cardio,
      rr_rel_p01_cerebro = rr_p01_cerebro / rr_p50_cerebro,
      rr_rel_p99_cerebro = rr_p99_cerebro / rr_p50_cerebro,

      diff_log_rel_p01 = log(rr_rel_p01_cardio) - log(rr_rel_p01_cerebro),
      diff_log_rel_p99 = log(rr_rel_p99_cardio) - log(rr_rel_p99_cerebro),

      # SE aproximado (modelos independentes; conservador)
      se_p01_cardio = se_log_from_ci(rr_p01_low_cardio, rr_p01_high_cardio),
      se_p50_cardio = se_log_from_ci(rr_p50_low_cardio, rr_p50_high_cardio),
      se_p99_cardio = se_log_from_ci(rr_p99_low_cardio, rr_p99_high_cardio),
      se_p01_cerebro = se_log_from_ci(rr_p01_low_cerebro, rr_p01_high_cerebro),
      se_p50_cerebro = se_log_from_ci(rr_p50_low_cerebro, rr_p50_high_cerebro),
      se_p99_cerebro = se_log_from_ci(rr_p99_low_cerebro, rr_p99_high_cerebro),

      se_diff_rel_p01 = sqrt(se_p01_cardio^2 + se_p50_cardio^2 +
                               se_p01_cerebro^2 + se_p50_cerebro^2),
      se_diff_rel_p99 = sqrt(se_p99_cardio^2 + se_p50_cardio^2 +
                               se_p99_cerebro^2 + se_p50_cerebro^2),

      z_rel_p01 = diff_log_rel_p01 / se_diff_rel_p01,
      z_rel_p99 = diff_log_rel_p99 / se_diff_rel_p99,
      p_diff_rel_p01 = 2 * stats::pnorm(-abs(z_rel_p01)),
      p_diff_rel_p99 = 2 * stats::pnorm(-abs(z_rel_p99)),

      ratio_rel_p01 = exp(diff_log_rel_p01),
      ratio_rel_p01_low = exp(diff_log_rel_p01 - 1.96 * se_diff_rel_p01),
      ratio_rel_p01_high = exp(diff_log_rel_p01 + 1.96 * se_diff_rel_p01),
      ratio_rel_p99 = exp(diff_log_rel_p99),
      ratio_rel_p99_low = exp(diff_log_rel_p99 - 1.96 * se_diff_rel_p99),
      ratio_rel_p99_high = exp(diff_log_rel_p99 + 1.96 * se_diff_rel_p99),

      # Razão bruta P50-centrada (apenas descritiva; não usada para inferência)
      ratio_bruto_p01 = rr_p01_cardio / rr_p01_cerebro,
      ratio_bruto_p99 = rr_p99_cardio / rr_p99_cerebro,

      diff_lag_max = lag_cardio - lag_cerebro,
      direcao_rel_p01_concordante =
        (rr_rel_p01_cardio - 1) * (rr_rel_p01_cerebro - 1) > 0,
      direcao_rel_p99_concordante =
        (rr_rel_p99_cardio - 1) * (rr_rel_p99_cerebro - 1) > 0
    )
}

comp <- purrr::map_dfr(seq_len(nrow(pares)), function(i) {
  purrr::map_dfr(c("temp_med", "ur_med"), function(ex) {
    comparar_par(pares[i, ], ex)
  })
})

# AUC relativa ao P50 (invariante à centragem) — calculada a partir das curvas
curvas_card <- readRDS(file.path(DIRS$modelos, "curvas_dlnm_cardio.rds"))
curvas_cere <- readRDS(file.path(DIRS$modelos, "curvas_dlnm_cerebro.rds"))
curvas <- dplyr::bind_rows(curvas_card, curvas_cere)

auc_rel <- curvas |>
  dplyr::filter(tipo == "exposicao_resposta_cumulativa") |>
  dplyr::left_join(
    dplyr::bind_rows(card, cere) |>
      dplyr::select(dominio, macro_regiao, desfecho, exposicao, rr_p50),
    by = c("dominio", "macro_regiao", "desfecho", "exposicao")
  ) |>
  dplyr::mutate(rr_rel = rr / rr_p50) |>
  dplyr::group_by(dominio, macro_regiao, desfecho, exposicao) |>
  dplyr::summarise(
    auc_rel_excesso = trapezoid_auc(exposicao_valor, rr_rel),
    auc_rel_protecao = trapezoid_auc(exposicao_valor, 2 - rr_rel),
    .groups = "drop"
  )

auc_cardio_rel <- auc_rel |>
  dplyr::filter(dominio == "cardio") |>
  dplyr::rename(auc_rel_cardio = auc_rel_excesso) |>
  dplyr::select(-dominio, -auc_rel_protecao)
auc_cerebro_rel <- auc_rel |>
  dplyr::filter(dominio == "cerebro") |>
  dplyr::rename(auc_rel_cerebro = auc_rel_excesso) |>
  dplyr::select(-dominio, -auc_rel_protecao)

comp <- comp |>
  dplyr::left_join(
    pares |> dplyr::select(par_id, desfecho_cardio, desfecho_cerebro),
    by = "par_id"
  ) |>
  dplyr::left_join(
    auc_cardio_rel,
    by = c("macro_regiao", "desfecho_cardio" = "desfecho", "exposicao")
  ) |>
  dplyr::left_join(
    auc_cerebro_rel,
    by = c("macro_regiao", "desfecho_cerebro" = "desfecho", "exposicao")
  ) |>
  dplyr::mutate(
    diff_auc_rel = auc_rel_cardio - auc_rel_cerebro,
    p_diff_rel_p01_fdr = stats::p.adjust(p_diff_rel_p01, method = "fdr"),
    p_diff_rel_p99_fdr = stats::p.adjust(p_diff_rel_p99, method = "fdr")
  )

write_csv_audit(comp, file.path(DIRS$tabelas, "comparacao_aproximada_rr.csv"))

# Resumos
resumo_par <- comp |>
  dplyr::group_by(par_id, rotulo_par, exposicao) |>
  dplyr::summarise(
    n_regioes = dplyr::n(),
    n_p01_rel_fdr = sum(p_diff_rel_p01_fdr < 0.05, na.rm = TRUE),
    n_p99_rel_fdr = sum(p_diff_rel_p99_fdr < 0.05, na.rm = TRUE),
    mediana_ratio_rel_p01 = median(ratio_rel_p01, na.rm = TRUE),
    min_ratio_rel_p01 = min(ratio_rel_p01, na.rm = TRUE),
    max_ratio_rel_p01 = max(ratio_rel_p01, na.rm = TRUE),
    mediana_ratio_rel_p99 = median(ratio_rel_p99, na.rm = TRUE),
    min_ratio_rel_p99 = min(ratio_rel_p99, na.rm = TRUE),
    max_ratio_rel_p99 = max(ratio_rel_p99, na.rm = TRUE),
    n_direcao_concordante_p01 = sum(direcao_rel_p01_concordante, na.rm = TRUE),
    n_direcao_concordante_p99 = sum(direcao_rel_p99_concordante, na.rm = TRUE),
    mediana_diff_auc_rel = median(diff_auc_rel, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::arrange(par_id, exposicao)
write_csv_audit(resumo_par, file.path(DIRS$tabelas,
                                      "comparacao_resumo_por_par.csv"))

resumo_dominio <- dplyr::bind_rows(
  card |> dplyr::mutate(dominio = "cardio"),
  cere |> dplyr::mutate(dominio = "cerebro")
) |>
  dplyr::group_by(dominio, desfecho) |>
  dplyr::summarise(
    n_modelos = dplyr::n(),
    n_fdr = sum(fdr_significante, na.rm = TRUE),
    mediana_rr_p01 = median(rr_p01, na.rm = TRUE),
    mediana_rr_p99 = median(rr_p99, na.rm = TRUE),
    mediana_rr_max = median(rr_max, na.rm = TRUE),
    mediana_lag_rr_max_p99 = median(lag_rr_max_p99, na.rm = TRUE),
    .groups = "drop"
  )
write_csv_audit(resumo_dominio,
                file.path(DIRS$tabelas, "comparacao_resumo_por_dominio.csv"))

# Figuras comparativas
log_msg("INFO", "Gerando figuras comparativas (curvas recentradas no P50)...")

# 1. Curvas exposição-resposta recentradas no P50: Metropolitana I, temperatura
d_curvas <- curvas |>
  dplyr::filter(
    macro_regiao == "Metropolitana I",
    exposicao == "temp_med",
    tipo == "exposicao_resposta_cumulativa",
    desfecho %in% c(
      "internacoes_cardio_total", "internacoes_cerebro_total",
      "obitos_cardio_total", "obitos_cerebro_total",
      "internacoes_cardio_I20_I25", "internacoes_cerebro_isquemico",
      "obitos_cardio_I20_I25", "obitos_cerebro_isquemico"
    )
  ) |>
  dplyr::left_join(
    dplyr::bind_rows(card, cere) |>
      dplyr::select(dominio, macro_regiao, desfecho, exposicao, rr_p50),
    by = c("dominio", "macro_regiao", "desfecho", "exposicao")
  ) |>
  dplyr::mutate(
    rr_rel = rr / rr_p50,
    rr_rel_low = rr_low / rr_p50,
    rr_rel_high = rr_high / rr_p50,
    grupo = dplyr::case_when(
      grepl("cardio", desfecho) ~ "Cardiovascular",
      grepl("cerebro", desfecho) ~ "Cerebrovascular",
      TRUE ~ "Outro"
    ),
    painel = dplyr::case_when(
      desfecho %in% c("internacoes_cardio_total", "internacoes_cerebro_total") ~
        "Internações: total",
      desfecho %in% c("obitos_cardio_total", "obitos_cerebro_total") ~
        "Óbitos: total",
      desfecho %in% c("internacoes_cardio_I20_I25", "internacoes_cerebro_isquemico") ~
        "Internações: isquemia",
      desfecho %in% c("obitos_cardio_I20_I25", "obitos_cerebro_isquemico") ~
        "Óbitos: isquemia",
      TRUE ~ desfecho
    )
  )

p1 <- ggplot2::ggplot(
  d_curvas,
  ggplot2::aes(x = exposicao_valor, y = rr_rel, color = grupo, fill = grupo)
) +
  ggplot2::geom_ribbon(ggplot2::aes(ymin = rr_rel_low, ymax = rr_rel_high),
                       alpha = 0.12, color = NA) +
  ggplot2::geom_line(linewidth = 0.8) +
  ggplot2::geom_hline(yintercept = 1, linetype = "dashed", color = "gray45") +
  ggplot2::facet_wrap(~painel, scales = "free_x", ncol = 2) +
  ggplot2::scale_y_continuous(trans = "log",
                              labels = scales::number_format(accuracy = 0.01,
                                                             decimal.mark = ",")) +
  ggplot2::scale_color_manual(values = c(Cardiovascular = "#FDE725",
                                         Cerebrovascular = "#3B528B")) +
  ggplot2::scale_fill_manual(values = c(Cardiovascular = "#FDE725",
                                        Cerebrovascular = "#3B528B")) +
  ggplot2::labs(
    title = "Curvas exposição-resposta comparáveis: cardiovascular vs. cerebrovascular",
    subtitle = paste0("Metropolitana I — temperatura média — RR relativo ao P50 ",
                      "da exposição; defasagem acumulada 0–14 dias"),
    x = "Temperatura média (°C)",
    y = "RR relativo ao P50 (IC95%)",
    color = "Grupo", fill = "Grupo"
  ) +
  ggplot2::theme_minimal(base_size = 11) +
  ggplot2::theme(legend.position = "bottom")

ggplot2::ggsave(
  file.path(DIRS$figuras, "comparacao_curvas_exposicao_resposta_metropolitana_temp.png"),
  p1, width = 12, height = 8, dpi = 200, bg = "white"
)

# 2. Curvas lag-resposta comparáveis: P01/P99 relativos ao P50 no mesmo lag
p50_lag <- curvas |>
  dplyr::filter(tipo == "lag_resposta", percentil == "P50") |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao, lag,
                rr_p50_lag = rr)

d_lag <- curvas |>
  dplyr::filter(
    macro_regiao == "Metropolitana I",
    exposicao == "temp_med",
    tipo == "lag_resposta",
    desfecho %in% c("internacoes_cardio_total", "internacoes_cerebro_total",
                    "obitos_cardio_total", "obitos_cerebro_total"),
    percentil %in% c("P01", "P99")
  ) |>
  dplyr::left_join(p50_lag,
                   by = c("dominio", "macro_regiao", "desfecho", "exposicao",
                          "lag")) |>
  dplyr::mutate(
    rr_rel = rr / rr_p50_lag,
    rr_rel_low = rr_low / rr_p50_lag,
    rr_rel_high = rr_high / rr_p50_lag,
    grupo = dplyr::if_else(grepl("cardio", desfecho),
                           "Cardiovascular", "Cerebrovascular"),
    desfecho_rotulo = dplyr::case_when(
      desfecho == "internacoes_cardio_total" ~ "Internações cardio",
      desfecho == "internacoes_cerebro_total" ~ "Internações cerebro",
      desfecho == "obitos_cardio_total" ~ "Óbitos cardio",
      desfecho == "obitos_cerebro_total" ~ "Óbitos cerebro",
      TRUE ~ desfecho
    )
  )

p2 <- ggplot2::ggplot(
  d_lag,
  ggplot2::aes(x = lag, y = rr_rel, color = grupo)
) +
  ggplot2::geom_ribbon(ggplot2::aes(ymin = rr_rel_low, ymax = rr_rel_high,
                                    fill = grupo), alpha = 0.12, color = NA) +
  ggplot2::geom_line(linewidth = 0.8) +
  ggplot2::geom_hline(yintercept = 1, linetype = "dashed", color = "gray45") +
  ggplot2::facet_grid(percentil ~ desfecho_rotulo, scales = "free_y") +
  ggplot2::scale_color_manual(values = c(Cardiovascular = "#FDE725",
                                         Cerebrovascular = "#3B528B")) +
  ggplot2::scale_fill_manual(values = c(Cardiovascular = "#FDE725",
                                        Cerebrovascular = "#3B528B")) +
  ggplot2::labs(
    title = "Curvas lag-resposta comparáveis: cardiovascular vs. cerebrovascular",
    subtitle = paste0("Metropolitana I — temperatura média — RR relativo ao P50 ",
                      "no mesmo lag"),
    x = "Defasagem (dias)", y = "RR relativo ao P50 (IC95%)",
    color = "Grupo", fill = "Grupo"
  ) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(legend.position = "bottom")

ggplot2::ggsave(
  file.path(DIRS$figuras, "comparacao_curvas_lag_resposta_metropolitana_temp.png"),
  p2, width = 14, height = 8, dpi = 200, bg = "white"
)

# 3. Scatter dos contrastes relativos ao P50
d_scatter <- comp |>
  dplyr::filter(par_id %in% c("total_morbidade", "total_mortalidade",
                              "isquemia_morbidade", "isquemia_mortalidade")) |>
  dplyr::select(par_id, rotulo_par, exposicao, macro_regiao,
                rr_rel_p01_cardio, rr_rel_p01_cerebro,
                rr_rel_p99_cardio, rr_rel_p99_cerebro) |>
  tidyr::pivot_longer(
    cols = c(rr_rel_p01_cardio, rr_rel_p01_cerebro,
             rr_rel_p99_cardio, rr_rel_p99_cerebro),
    names_to = c("percentil", "grupo"),
    names_pattern = "rr_rel_(p01|p99)_(cardio|cerebro)",
    values_to = "rr_rel"
  ) |>
  tidyr::pivot_wider(names_from = grupo, values_from = rr_rel) |>
  dplyr::mutate(
    exposicao_rotulo = dplyr::if_else(exposicao == "temp_med",
                                      "Temperatura média", "Umidade relativa"),
    percentil = dplyr::if_else(percentil == "p01", "P01", "P99")
  )

p3 <- ggplot2::ggplot(
  d_scatter,
  ggplot2::aes(x = cerebro, y = cardio, color = percentil)
) +
  ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed",
                       color = "gray45") +
  ggplot2::geom_hline(yintercept = 1, linetype = "dotted", color = "gray75") +
  ggplot2::geom_vline(xintercept = 1, linetype = "dotted", color = "gray75") +
  ggplot2::geom_point(size = 1.8, alpha = 0.7) +
  ggplot2::facet_grid(exposicao_rotulo ~ rotulo_par, scales = "free") +
  ggplot2::scale_x_log10(labels = scales::number_format(accuracy = 0.1,
                                                        decimal.mark = ",")) +
  ggplot2::scale_y_log10(labels = scales::number_format(accuracy = 0.1,
                                                        decimal.mark = ",")) +
  ggplot2::labs(
    title = "Contrastes relativos ao P50: cardiovascular vs. cerebrovascular",
    subtitle = "Cada ponto é uma macrorregião; linha tracejada = igualdade",
    x = "RR relativo ao P50 — cerebrovascular",
    y = "RR relativo ao P50 — cardiovascular",
    color = "Percentil"
  ) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(legend.position = "bottom")

ggplot2::ggsave(
  file.path(DIRS$figuras, "comparacao_scatter_rr_cardio_cerebro.png"),
  p3, width = 12, height = 9, dpi = 200, bg = "white"
)

# 4. Forest da razão de contrastes cardio/cérebro no P01 e P99
d_forest <- comp |>
  dplyr::filter(par_id %in% c("total_morbidade", "total_mortalidade")) |>
  dplyr::select(par_id, rotulo_par, exposicao, macro_regiao,
                ratio_rel_p01, ratio_rel_p01_low, ratio_rel_p01_high,
                ratio_rel_p99, ratio_rel_p99_low, ratio_rel_p99_high) |>
  tidyr::pivot_longer(
    cols = c(ratio_rel_p01, ratio_rel_p99),
    names_to = "contraste", values_to = "ratio"
  ) |>
  dplyr::mutate(
    low = dplyr::if_else(contraste == "ratio_rel_p01", ratio_rel_p01_low,
                         ratio_rel_p99_low),
    high = dplyr::if_else(contraste == "ratio_rel_p01", ratio_rel_p01_high,
                          ratio_rel_p99_high),
    contraste = dplyr::if_else(contraste == "ratio_rel_p01", "P01 vs P50",
                               "P99 vs P50"),
    exposicao_rotulo = dplyr::if_else(exposicao == "temp_med",
                                      "Temperatura média", "Umidade relativa"),
    macro_regiao = forcats::fct_reorder(macro_regiao, ratio)
  )

p4 <- ggplot2::ggplot(
  d_forest,
  ggplot2::aes(x = ratio, y = macro_regiao, color = contraste)
) +
  ggplot2::geom_vline(xintercept = 1, linetype = "dashed", color = "gray45") +
  ggplot2::geom_pointrange(
    ggplot2::aes(xmin = low, xmax = high),
    position = ggplot2::position_dodge(width = 0.5), size = 0.4
  ) +
  ggplot2::facet_grid(exposicao_rotulo ~ rotulo_par) +
  ggplot2::scale_x_log10(labels = scales::number_format(accuracy = 0.1,
                                                        decimal.mark = ",")) +
  ggplot2::labs(
    title = "Razão dos contrastes P01/P50 e P99/P50: cardio/cérebro",
    subtitle = paste0("Valores > 1 indicam contraste mais intenso no grupo ",
                      "cardiovascular; P50 como referência"),
    x = "Razão dos contrastes (cardio/cérebro)", y = NULL, color = "Contraste"
  ) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(legend.position = "bottom")

ggplot2::ggsave(
  file.path(DIRS$figuras, "comparacao_forest_ratio_rr.png"),
  p4, width = 12, height = 8, dpi = 200, bg = "white"
)

# Validação do refit cerebrovascular contra a frente 01
log_msg("INFO", "Validando refit cerebrovascular contra a tabela original...")

orig_path <- file.path(CEREBRO_ROOT, "outputs", "tables",
                       "tabela_rr_dlnm_macrorregiao.csv")
if (file.exists(orig_path)) {
  orig <- readr::read_csv(orig_path, show_col_types = FALSE) |>
    dplyr::filter(percentil %in% c("P01", "P05", "P50", "P95", "P99"))

  # (a) RR bruto (centrado no P50) vs original
  our_long <- cere |>
    dplyr::mutate(
      desfecho_orig = dplyr::recode(
        desfecho,
        internacoes_cerebro_total = "internacoes_i60_i69",
        obitos_cerebro_total = "obitos_i60_i69",
        internacoes_cerebro_isquemico = "internacoes_i63",
        obitos_cerebro_isquemico = "obitos_i63",
        internacoes_cerebro_hemorragico = "internacoes_i60_i62",
        obitos_cerebro_hemorragico = "obitos_i60_i62"
      )
    ) |>
    dplyr::transmute(
      macro_regiao, desfecho = desfecho_orig, exposicao,
      P01 = rr_p01, P50 = rr_p50, P99 = rr_p99
    ) |>
    tidyr::pivot_longer(c(P01, P50, P99), names_to = "percentil",
                        values_to = "rr_refit")

  valid_bruto <- dplyr::inner_join(
    orig |> dplyr::select(macro_regiao, desfecho, exposicao, percentil,
                          rr_orig = rr_cumulativo,
                          p_orig = p_associacao,
                          familia_orig = familia),
    our_long,
    by = c("macro_regiao", "desfecho", "exposicao", "percentil")
  ) |>
    dplyr::mutate(diff_refit_original = rr_refit - rr_orig,
                  ratio_refit_original = rr_refit / rr_orig)

  write_csv_audit(valid_bruto,
                  file.path(DIRS$tabelas,
                            "validacao_refit_cerebro_vs_original_bruto.csv"))

  # (b) RR recentrado no `cen` original (reprodução da tabela original)
  map_orig_new <- c(
    internacoes_i60_i69 = "internacoes_cerebro_total",
    obitos_i60_i69 = "obitos_cerebro_total",
    internacoes_i63 = "internacoes_cerebro_isquemico",
    obitos_i63 = "obitos_cerebro_isquemico",
    internacoes_i60_i62 = "internacoes_cerebro_hemorragico",
    obitos_i60_i62 = "obitos_cerebro_hemorragico"
  )

  valid_recentered <- purrr::map_dfr(seq_len(nrow(orig)), function(i) {
    r <- orig[i, ]
    de <- unname(map_orig_new[r$desfecho])
    if (is.na(de)) return(NULL)
    cv <- curvas |>
      dplyr::filter(dominio == "cerebro",
                    macro_regiao == r$macro_regiao,
                    desfecho == de,
                    exposicao == r$exposicao,
                    tipo == "exposicao_resposta_cumulativa")
    if (nrow(cv) == 0) return(NULL)
    rr_cen <- stats::approx(cv$exposicao_valor, cv$rr,
                            xout = r$cen, rule = 2)$y
    rr_target <- stats::approx(cv$exposicao_valor, cv$rr,
                               xout = r$valor, rule = 2)$y
    tibble::tibble(
      macro_regiao = r$macro_regiao,
      desfecho = r$desfecho,
      exposicao = r$exposicao,
      percentil = r$percentil,
      cen_original = r$cen,
      valor = r$valor,
      rr_orig = r$rr_cumulativo,
      rr_recentered = rr_target / rr_cen
    )
  }) |>
    dplyr::mutate(diff = rr_recentered - rr_orig,
                  ratio = rr_recentered / rr_orig)

  write_csv_audit(valid_recentered,
                  file.path(DIRS$tabelas,
                            "validacao_refit_cerebro_vs_original_recentrado.csv"))

  cat("\nVALIDAÇÃO DO REFIT CEREBROVASCULAR \n")
  cat("RR bruto (P50) vs original — correlação: ",
      round(stats::cor(valid_bruto$rr_refit, valid_bruto$rr_orig,
                       use = "complete.obs"), 3), "\n")
  cat("RR recentrado no cen original vs original — correlação: ",
      round(stats::cor(valid_recentered$rr_recentered,
                       valid_recentered$rr_orig,
                       use = "complete.obs"), 4), "\n")
  cat("Diferença absoluta mediana (recentrado - original): ",
      round(stats::median(abs(valid_recentered$diff), na.rm = TRUE), 4), "\n")
  cat("N pares validados: ", nrow(valid_recentered), "\n")

  # Comparação da sensibilidade com dow numérico (total I60-I69)
  sens_dow <- readr::read_csv(
    file.path(DIRS$tabelas, "sensibilidade_dow_numerico.csv"),
    show_col_types = FALSE
  ) |>
    dplyr::filter(dominio == "cerebro",
                  desfecho %in% c("internacoes_cerebro_total",
                                  "obitos_cerebro_total")) |>
    dplyr::transmute(
      macro_regiao, exposicao,
      desfecho = dplyr::if_else(desfecho == "internacoes_cerebro_total",
                                "internacoes_i60_i69", "obitos_i60_i69"),
      rr_dow_numerico = rr_p99
    )

  valid_dow <- orig |>
    dplyr::filter(percentil == "P99") |>
    dplyr::inner_join(sens_dow,
                      by = c("macro_regiao", "desfecho", "exposicao")) |>
    dplyr::mutate(diff = rr_dow_numerico - rr_cumulativo)

  write_csv_audit(valid_dow,
                  file.path(DIRS$tabelas,
                            "validacao_refit_dow_numerico_vs_original.csv"))

  cat("Correlação RR P99 (dow numérico, P50) vs original: ",
      round(stats::cor(valid_dow$rr_dow_numerico, valid_dow$rr_cumulativo,
                       use = "complete.obs"), 3), "\n")
}

log_msg("INFO", "Comparação concluída. Tabelas e figuras em ",
        DIRS$tabelas, " e ", DIRS$figuras)