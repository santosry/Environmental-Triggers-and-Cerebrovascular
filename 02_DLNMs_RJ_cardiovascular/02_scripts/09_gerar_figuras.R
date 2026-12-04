#!/usr/bin/env Rscript
# 09_gerar_figuras.R — Figuras dos modelos DLNM cardiovasculares
# Produtos:
# - curvas exposição-resposta por desfecho/exposição (9 macrorregiões);
# - curvas lag-resposta em P01 e P99;
# - heatmaps exposição × lag dos modelos prioritários;
# - superfícies 3D interativas (HTML) dos modelos prioritários;
# - forest dos achados priorizados;
# - ranking por AUC;
# - séries mensais e sazonalidade climática;
# - diagnósticos dos modelos.
#
# As curvas são apresentadas como RR relativo ao P50 da exposição em cada
# macrorregião. Isso evita que diferenças no MMT empírico dificultem a leitura
# e mantém a figura alinhada à comparação cardio × cerebro.

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "ggplot2",
                 "scales", "forcats", "plotly", "htmlwidgets",
                 "patchwork", "lubridate", "purrr"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(ggplot2); library(scales); library(forcats)
  library(patchwork); library(lubridate); library(purrr)
})

log_msg("INFO", "ETAPA 8: FIGURAS ")

curvas <- readRDS(file.path(DIRS$modelos, "curvas_dlnm_cardio.rds"))
resumo <- readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
                          show_col_types = FALSE)
prio <- readr::read_csv(file.path(DIRS$tabelas, "priorizacao_modelos_cardio.csv"),
                        show_col_types = FALSE)
auc <- readr::read_csv(file.path(DIRS$tabelas, "tabela_auc_dlnm_cardio.csv"),
                       show_col_types = FALSE)
dat <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"))

# Juntar rr_p50 para recentrar as curvas no P50
curvas <- curvas |>
  dplyr::left_join(
    resumo |> dplyr::select(dominio, macro_regiao, desfecho, exposicao, rr_p50),
    by = c("dominio", "macro_regiao", "desfecho", "exposicao")
  ) |>
  dplyr::mutate(
    rr_rel = rr / rr_p50,
    rr_rel_low = rr_low / rr_p50,
    rr_rel_high = rr_high / rr_p50
  )

rotulo_desfecho <- function(x) {
  dplyr::case_when(
    x == "internacoes_cardio_total" ~ "Internações cardio (total)",
    x == "obitos_cardio_total" ~ "Óbitos cardio (total)",
    x == "internacoes_cardio_I20_I25" ~ "Internações: isquemia cardíaca",
    x == "obitos_cardio_I20_I25" ~ "Óbitos: isquemia cardíaca",
    x == "internacoes_cardio_I50" ~ "Internações: insuficiência cardíaca",
    x == "obitos_cardio_I50" ~ "Óbitos: insuficiência cardíaca",
    x == "internacoes_cardio_I10_I15" ~ "Internações: hipertensão",
    x == "obitos_cardio_I10_I15" ~ "Óbitos: hipertensão",
    x == "internacoes_cardio_I44_I49" ~ "Internações: arritmias",
    x == "obitos_cardio_I44_I49" ~ "Óbitos: arritmias",
    x == "internacoes_cardio_I70_I79" ~ "Internações: artérias",
    x == "obitos_cardio_I70_I79" ~ "Óbitos: artérias",
    x == "internacoes_cardio_I80_I89" ~ "Internações: veias/linfáticos",
    x == "obitos_cardio_I80_I89" ~ "Óbitos: veias/linfáticos",
    TRUE ~ x
  )
}

rotulo_exposicao <- function(x) {
  dplyr::if_else(x == "temp_med", "Temperatura média (°C)",
                 "Umidade relativa (%)")
}

# 1. Curvas exposição-resposta por desfecho/exposição
log_msg("INFO", "Curvas exposição-resposta...")

outcomes_plot <- unique(resumo$desfecho)

for (outc in outcomes_plot) {
  for (expo in c("temp_med", "ur_med")) {
    d <- curvas |>
      dplyr::filter(desfecho == outc, exposicao == expo,
                    tipo == "exposicao_resposta_cumulativa")
    if (nrow(d) == 0) next

    p <- ggplot2::ggplot(
      d,
      ggplot2::aes(x = exposicao_valor, y = rr_rel)
    ) +
      ggplot2::geom_ribbon(ggplot2::aes(ymin = rr_rel_low,
                                        ymax = rr_rel_high),
                           fill = "#3B528B", alpha = 0.15) +
      ggplot2::geom_line(color = "#3B528B", linewidth = 0.7) +
      ggplot2::geom_hline(yintercept = 1, linetype = "dashed",
                          color = "gray45") +
      ggplot2::facet_wrap(~macro_regiao, scales = "free_x", ncol = 3) +
      ggplot2::scale_y_continuous(
        trans = "log",
        labels = scales::number_format(accuracy = 0.01, decimal.mark = ",")
      ) +
      ggplot2::coord_cartesian(ylim = c(0.5, 3)) +
      ggplot2::labs(
        title = paste0("Exposição-resposta: ", rotulo_desfecho(outc)),
        subtitle = paste0(rotulo_exposicao(expo),
                          " — RR relativo ao P50; defasagem acumulada 0–14 d; ",
                          "eixo y truncado em 0,5–3,0"),
        x = rotulo_exposicao(expo), y = "RR relativo ao P50 (IC95%)"
      ) +
      ggplot2::theme_minimal(base_size = 9) +
      ggplot2::theme(strip.text = ggplot2::element_text(size = 8))

    arq <- paste0("fig_exposicao_resposta_", janitor::make_clean_names(outc),
                  "_", expo, ".png")
    ggplot2::ggsave(file.path(DIRS$figuras, arq), p,
                    width = 13, height = 9, dpi = 180, bg = "white")
  }
}

# 2. Curvas lag-resposta em P01 e P99
log_msg("INFO", "Curvas lag-resposta...")

outcomes_lag <- c(
  "internacoes_cardio_total", "obitos_cardio_total",
  "internacoes_cardio_I20_I25", "obitos_cardio_I20_I25",
  "internacoes_cardio_I50", "obitos_cardio_I50",
  "internacoes_cardio_I10_I15", "obitos_cardio_I10_I15"
)

p50_lag <- curvas |>
  dplyr::filter(tipo == "lag_resposta", percentil == "P50") |>
  dplyr::select(dominio, macro_regiao, desfecho, exposicao, lag,
                rr_p50_lag = rr)

for (outc in outcomes_lag) {
  for (expo in c("temp_med", "ur_med")) {
    d <- curvas |>
      dplyr::filter(desfecho == outc, exposicao == expo,
                    tipo == "lag_resposta",
                    percentil %in% c("P01", "P99")) |>
      dplyr::left_join(p50_lag,
                       by = c("dominio", "macro_regiao", "desfecho",
                              "exposicao", "lag")) |>
      dplyr::mutate(
        rr_rel = rr / rr_p50_lag,
        rr_rel_low = rr_low / rr_p50_lag,
        rr_rel_high = rr_high / rr_p50_lag
      )
    if (nrow(d) == 0) next

    p <- ggplot2::ggplot(
      d,
      ggplot2::aes(x = lag, y = rr_rel, color = percentil)
    ) +
      ggplot2::geom_ribbon(ggplot2::aes(ymin = rr_rel_low,
                                        ymax = rr_rel_high,
                                        fill = percentil),
                           alpha = 0.10, color = NA) +
      ggplot2::geom_line(linewidth = 0.7) +
      ggplot2::geom_hline(yintercept = 1, linetype = "dashed",
                          color = "gray45") +
      ggplot2::facet_wrap(~macro_regiao, ncol = 3) +
      ggplot2::scale_y_continuous(
        trans = "log",
        labels = scales::number_format(accuracy = 0.01, decimal.mark = ",")
      ) +
      ggplot2::coord_cartesian(ylim = c(0.5, 3)) +
      ggplot2::scale_color_manual(values = c(P01 = "#3B528B", P99 = "#FDE725")) +
      ggplot2::scale_fill_manual(values = c(P01 = "#3B528B", P99 = "#FDE725")) +
      ggplot2::labs(
        title = paste0("Lag-resposta: ", rotulo_desfecho(outc)),
        subtitle = paste0(rotulo_exposicao(expo),
                          " — RR relativo ao P50 no mesmo lag; ",
                          "eixo y truncado em 0,5–3,0"),
        x = "Defasagem (dias)", y = "RR relativo ao P50 (IC95%)",
        color = "Percentil", fill = "Percentil"
      ) +
      ggplot2::theme_minimal(base_size = 9) +
      ggplot2::theme(strip.text = ggplot2::element_text(size = 8),
                     legend.position = "bottom")

    arq <- paste0("fig_lag_resposta_", janitor::make_clean_names(outc),
                  "_", expo, ".png")
    ggplot2::ggsave(file.path(DIRS$figuras, arq), p,
                    width = 13, height = 9, dpi = 180, bg = "white")
  }
}

# 3. Modelos prioritários para heatmaps e 3D
log_msg("INFO", "Modelos prioritários, heatmaps e superfícies 3D...")

top_modelos <- prio |>
  dplyr::filter(categoria_final %in% c("achado_principal_robusto",
                                       "achado_principal_com_cautela")) |>
  dplyr::arrange(dplyr::desc(escore_robustez), p_fdr) |>
  dplyr::slice_head(n = 20)

if (nrow(top_modelos) < 20) {
  extra <- prio |>
    dplyr::filter(!modelo_id %in% top_modelos$modelo_id,
                  categoria_final == "exploratorio_magnitude_alta") |>
    dplyr::arrange(dplyr::desc(escore_robustez), p_fdr) |>
    dplyr::slice_head(n = 20 - nrow(top_modelos))
  top_modelos <- dplyr::bind_rows(top_modelos, extra)
}

# 3a. Heatmaps estáticos
for (i in seq_len(nrow(top_modelos))) {
  m <- top_modelos[i, ]
  d <- curvas |>
    dplyr::filter(modelo_id == m$modelo_id, tipo == "superficie") |>
    dplyr::mutate(log_rr_rel = log(pmax(rr_rel, 1e-6)))
  if (nrow(d) == 0) next

  p <- ggplot2::ggplot(
    d,
    ggplot2::aes(x = exposicao_valor, y = lag, fill = log_rr_rel)
  ) +
    ggplot2::geom_tile() +
    ggplot2::scale_fill_gradient2(
      low = "#3B528B", mid = "white", high = "#FDE725", midpoint = 0,
      limits = c(-0.7, 0.7), oob = scales::squish,
      labels = scales::number_format(accuracy = 0.1, decimal.mark = ",")
    ) +
    ggplot2::labs(
      title = paste0("Superfície exposição × lag: ", m$macro_regiao),
      subtitle = paste0(rotulo_desfecho(m$desfecho), " ~ ",
                        rotulo_exposicao(m$exposicao),
                        " — log(RR relativo ao P50); cores truncadas em ±0,7"),
      x = rotulo_exposicao(m$exposicao), y = "Defasagem (dias)",
      fill = "log(RR rel.)"
    ) +
    ggplot2::theme_minimal(base_size = 10)

  arq <- paste0("fig_heatmap_", m$modelo_id, ".png")
  ggplot2::ggsave(file.path(DIRS$figuras, arq), p,
                  width = 9, height = 6.5, dpi = 180, bg = "white")
}

# 3b. Superfícies 3D interativas
for (i in seq_len(nrow(top_modelos))) {
  m <- top_modelos[i, ]
  d <- curvas |>
    dplyr::filter(modelo_id == m$modelo_id, tipo == "superficie")
  if (nrow(d) == 0) next

  d <- d |>
    dplyr::arrange(exposicao_valor, lag)
  n_exp <- dplyr::n_distinct(d$exposicao_valor)
  n_lag <- dplyr::n_distinct(d$lag)
  z <- matrix(d$rr_rel, nrow = n_exp, ncol = n_lag, byrow = TRUE)

  p <- plotly::plot_ly(
    x = sort(unique(d$exposicao_valor)),
    y = sort(unique(d$lag)),
    z = t(z),
    type = "surface",
    colorscale = list(c(0, "#3B528B"), c(0.5, "#F7F7F7"), c(1, "#FDE725")),
    contours = list(z = list(show = TRUE, project = list(z = TRUE)))
  ) |>
    plotly::layout(
      title = paste0("RR relativo ao P50: ", m$macro_regiao, " — ",
                     rotulo_desfecho(m$desfecho), " ~ ",
                     rotulo_exposicao(m$exposicao)),
      scene = list(
        xaxis = list(title = rotulo_exposicao(m$exposicao)),
        yaxis = list(title = "Defasagem (dias)"),
        zaxis = list(title = "RR relativo ao P50")
      )
    )

  arq <- paste0("rr_surface_3d_", m$modelo_id, ".html")
  libdir_comum <- file.path(DIRS$figuras_int, "libs")
  dir.create(libdir_comum, recursive = TRUE, showWarnings = FALSE)
  htmlwidgets::saveWidget(
    p, file.path(DIRS$figuras_int, arq),
    selfcontained = FALSE,
    libdir = libdir_comum
  )
}

# 4. Forest dos achados priorizados
log_msg("INFO", "Forest dos achados priorizados...")

d_forest <- prio |>
  dplyr::filter(categoria_final %in% c("achado_principal_robusto",
                                       "achado_principal_com_cautela")) |>
  dplyr::mutate(
    rotulo = paste0(rotulo_desfecho(desfecho), " | ",
                    exposicao, " | ", macro_regiao),
    rotulo = forcats::fct_reorder(rotulo, escore_robustez),
    categoria_final = factor(categoria_final,
                             levels = c("achado_principal_robusto",
                                        "achado_principal_com_cautela"))
  ) |>
  tidyr::pivot_longer(
    cols = c(rr_p01, rr_p99),
    names_to = "contraste", values_to = "rr"
  ) |>
  dplyr::mutate(
    low = dplyr::if_else(contraste == "rr_p01", rr_p01_low, rr_p99_low),
    high = dplyr::if_else(contraste == "rr_p01", rr_p01_high, rr_p99_high),
    contraste = dplyr::if_else(contraste == "rr_p01", "P01", "P99")
  )

p_forest <- ggplot2::ggplot(
  d_forest,
  ggplot2::aes(x = rr, y = rotulo, color = contraste, shape = categoria_final)
) +
  ggplot2::geom_vline(xintercept = 1, linetype = "dashed", color = "gray45") +
  ggplot2::geom_pointrange(
    ggplot2::aes(xmin = low, xmax = high),
    position = ggplot2::position_dodge(width = 0.5), size = 0.35
  ) +
  ggplot2::scale_x_log10(
    labels = scales::number_format(accuracy = 0.1, decimal.mark = ",")
  ) +
  ggplot2::scale_color_manual(values = c(P01 = "#3B528B", P99 = "#FDE725")) +
  ggplot2::labs(
    title = "Resultados cardiovasculares priorizados (FDR < 0,05)",
    subtitle = "RR em P01 e P99 (centrado no MMT); forma = categoria de robustez",
    x = "RR (IC95%)", y = NULL, color = "Percentil", shape = "Categoria"
  ) +
  ggplot2::theme_minimal(base_size = 9) +
  ggplot2::theme(legend.position = "bottom")

ggplot2::ggsave(
  file.path(DIRS$figuras, "fig_forest_resultados_priorizados_cardio.png"),
  p_forest, width = 13, height = 9, dpi = 200, bg = "white"
)

# 5. Ranking por AUC
p_auc <- auc |>
  dplyr::mutate(
    rotulo = paste0(rotulo_desfecho(desfecho), " | ", exposicao,
                    " | ", macro_regiao),
    rotulo = forcats::fct_reorder(rotulo, auc_excesso_rr)
  ) |>
  dplyr::arrange(dplyr::desc(auc_excesso_rr)) |>
  dplyr::slice_head(n = 25) |>
  ggplot2::ggplot(ggplot2::aes(x = auc_excesso_rr, y = rotulo,
                               fill = exposicao)) +
  ggplot2::geom_col(width = 0.7) +
  ggplot2::scale_fill_manual(values = c(temp_med = "#FDE725",
                                        ur_med = "#3B528B")) +
  ggplot2::labs(
    title = "Top 25 modelos por AUC de excesso de RR",
    subtitle = "AUC do excesso de RR ao longo da faixa de exposição",
    x = "AUC de excesso de RR", y = NULL, fill = "Exposição"
  ) +
  ggplot2::theme_minimal(base_size = 9)

ggplot2::ggsave(
  file.path(DIRS$figuras, "fig_auc_ranking_cardio.png"),
  p_auc, width = 13, height = 8, dpi = 180, bg = "white"
)

# 6. Séries mensais e sazonalidade
log_msg("INFO", "Séries mensais e sazonalidade...")

mensal <- dat |>
  dplyr::mutate(mes_ano = lubridate::floor_date(data, "month")) |>
  dplyr::group_by(mes_ano) |>
  dplyr::summarise(
    internacoes_total = sum(internacoes_cardio_total, na.rm = TRUE),
    obitos_total = sum(obitos_cardio_total, na.rm = TRUE),
    internacoes_isq = sum(internacoes_cardio_I20_I25, na.rm = TRUE),
    obitos_isq = sum(obitos_cardio_I20_I25, na.rm = TRUE),
    internacoes_ic = sum(internacoes_cardio_I50, na.rm = TRUE),
    obitos_ic = sum(obitos_cardio_I50, na.rm = TRUE),
    .groups = "drop"
  ) |>
  tidyr::pivot_longer(-mes_ano, names_to = "serie", values_to = "n")

p_mensal <- ggplot2::ggplot(
  mensal,
  ggplot2::aes(x = mes_ano, y = n, color = serie)
) +
  ggplot2::geom_line(linewidth = 0.6) +
  ggplot2::facet_wrap(~serie, scales = "free_y", ncol = 2) +
  ggplot2::labs(
    title = "Série mensal dos desfechos cardiovasculares",
    subtitle = "Estado do Rio de Janeiro, 2010–2025",
    x = NULL, y = "Número de eventos", color = "Série"
  ) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(legend.position = "none")

ggplot2::ggsave(
  file.path(DIRS$figuras, "fig_serie_mensal_cardio.png"),
  p_mensal, width = 12, height = 8, dpi = 180, bg = "white"
)

saz <- dat |>
  dplyr::mutate(mes = lubridate::month(data, label = TRUE, abbr = TRUE)) |>
  dplyr::group_by(macro_regiao, mes) |>
  dplyr::summarise(
    temp_med = mean(temp_med, na.rm = TRUE),
    ur_med = mean(ur_med, na.rm = TRUE),
    .groups = "drop"
  )

p_saz <- ggplot2::ggplot(
  saz,
  ggplot2::aes(x = mes, y = temp_med, color = macro_regiao, group = macro_regiao)
) +
  ggplot2::geom_line(linewidth = 0.6) +
  ggplot2::labs(
    title = "Sazonalidade da temperatura média por macrorregião",
    x = "Mês", y = "Temperatura média (°C)", color = "Macrorregião"
  ) +
  ggplot2::theme_minimal(base_size = 10) +
  ggplot2::theme(legend.position = "bottom")

ggplot2::ggsave(
  file.path(DIRS$figuras, "fig_sazonalidade_clima.png"),
  p_saz, width = 10, height = 6, dpi = 180, bg = "white"
)

# 7. Diagnósticos dos modelos
diag <- readr::read_csv(file.path(DIRS$tabelas, "diagnosticos_dlnm_cardio.csv"),
                        show_col_types = FALSE)

p_diag <- ggplot2::ggplot(
  diag,
  ggplot2::aes(x = dispersao)
) +
  ggplot2::geom_histogram(bins = 30, fill = "#3B528B", color = "white") +
  ggplot2::geom_vline(xintercept = 3, linetype = "dashed", color = "#FDE725") +
  ggplot2::labs(
    title = "Distribuição da dispersão dos modelos Quasi-Poisson",
    subtitle = "Linha tracejada: limiar de 3 para fallback binomial negativa",
    x = "Dispersão", y = "Número de modelos"
  ) +
  ggplot2::theme_minimal(base_size = 10)

ggplot2::ggsave(
  file.path(DIRS$figuras, "fig_diagnosticos_dispersao.png"),
  p_diag, width = 8, height = 5, dpi = 180, bg = "white"
)

log_msg("INFO", "Figuras concluídas em ", DIRS$figuras)