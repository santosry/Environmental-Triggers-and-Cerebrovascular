#!/usr/bin/env Rscript
# 07_figura_forest_2010_2024.R — forest plot dos achados priorizados.
# Entrada: outputs/tables/tabela2_priorizados_2010_2024.csv
# Saída: outputs/figures/figura2_forest.png

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(ggplot2)
  library(scales)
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

p <- readr::read_csv(
  file.path(OUT_TABLES, "tabela2_priorizados_2010_2024.csv"),
  show_col_types = FALSE
)

fmt <- function(x, d = 2) {
  formatC(x, format = "f", digits = d, big.mark = ".", decimal.mark = ",")
}

p <- p |>
  dplyr::mutate(
    desfecho_rotulo = dplyr::case_when(
      desfecho == "internacoes_i60_i69" ~ "Internações totais (I60–I69)",
      desfecho == "obitos_i60_i69" ~ "Óbitos totais (I60–I69)",
      desfecho == "internacoes_i60_i64" ~ "Internações I60–I64",
      desfecho == "obitos_i60_i64" ~ "Óbitos I60–I64",
      TRUE ~ desfecho
    ),
    exposicao_rotulo = dplyr::if_else(exposicao == "temp_med",
                                      "temperatura", "umidade"),
    categoria_rotulo = dplyr::case_when(
      categoria_final == "achado_principal_robusto" ~ "Robusto",
      categoria_final == "achado_principal_com_cautela" ~ "Cautela",
      TRUE ~ categoria_final
    ),
    rotulo = paste0(macro_regiao, " — ", exposicao_rotulo),
    estimativa = paste0(fmt(rr_max), " (", fmt(rr_max_low), "–",
                        fmt(rr_max_high), ")")
  ) |>
  dplyr::mutate(
    desfecho_rotulo = factor(
      desfecho_rotulo,
      levels = c("Óbitos totais (I60–I69)", "Óbitos I60–I64",
                 "Internações totais (I60–I69)", "Internações I60–I64")
    )
  ) |>
  dplyr::group_by(desfecho_rotulo) |>
  dplyr::mutate(
    text_x = max(rr_max_high, na.rm = TRUE) * 1.06,
    rotulo = factor(rotulo, levels = rev(rotulo[order(rr_max)]))
  ) |>
  dplyr::ungroup()

p_forest <- ggplot(p, aes(x = rr_max, y = rotulo, colour = categoria_rotulo)) +
  geom_vline(xintercept = 1, linetype = 2, colour = "grey40") +
  geom_pointrange(aes(xmin = rr_max_low, xmax = rr_max_high),
                  size = 0.45, linewidth = 0.7) +
  geom_text(aes(x = text_x, label = estimativa), hjust = 0, size = 3,
            colour = "grey20", show.legend = FALSE) +
  facet_wrap(~ desfecho_rotulo, scales = "free", ncol = 2) +
  scale_x_log10(labels = label_number(accuracy = 0.1),
                expand = expansion(mult = c(0.05, 0.85))) +
  scale_colour_manual(values = c(Robusto = "#1B7837", Cautela = "#D95F02")) +
  labs(
    x = "RR máximo (escala log, IC95%)",
    y = NULL,
    colour = "Categoria",
    title = "Forest plot dos achados priorizados, 2010–2024",
    subtitle = "RR máximo relativo ao MMT; FDR < 0,05 em todos os modelos"
  ) +
  theme_bw(base_size = 10) +
  theme(
    panel.grid.minor = element_blank(),
    strip.background = element_rect(fill = "grey92", colour = NA),
    legend.position = "bottom",
    plot.title = element_text(face = "bold")
  )

dir.create(OUT_FIGURES, recursive = TRUE, showWarnings = FALSE)
ggsave(file.path(OUT_FIGURES, "figura2_forest.png"), p_forest,
       width = 10, height = 7, dpi = 300)
log_msg("INFO", "Forest plot gerado em outputs/figures/figura2_forest.png")
