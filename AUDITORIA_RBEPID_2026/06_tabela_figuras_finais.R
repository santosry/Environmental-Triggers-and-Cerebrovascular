#!/usr/bin/env Rscript
# 06_tabela_figuras_finais.R — Tabela 1 final e figuras dos achados robustos.
# Gera: Tabela 1 (CSV + Markdown) e Figura de curvas exposição-resposta +
# forest plot com IC modelo e HAC para os modelos FDR<0,05 (MMT P10–P90).
# =============================================================================
suppressPackageStartupMessages({
  library(dlnm); library(splines); library(MASS); library(sandwich)
  library(dplyr); library(readr); library(tibble); library(tidyr)
  library(ggplot2); library(patchwork)
})

SCRIPT_DIR <- dirname(normalizePath(sub("^--file=", "",
  grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
  winslash = "/", mustWork = TRUE))
ROOT <- normalizePath(file.path(SCRIPT_DIR, ".."), winslash = "/", mustWork = TRUE)
source(file.path(SCRIPT_DIR, "correcoes", "dlnm_core_corrigido.R"))
OUT <- file.path(SCRIPT_DIR, "resultados")
dir.create(file.path(SCRIPT_DIR, "figuras"), recursive = TRUE, showWarnings = FALSE)

dat_all <- readRDS(file.path(ROOT, "01_DLNMs_RJ_cerebrovascular", "data_processed",
                             "dataset_dlnm_macrorregiao.rds"))
dat <- dat_all |>
  dplyr::filter(data >= as.Date("2010-01-01"), data <= as.Date("2024-12-31")) |>
  dplyr::mutate(dow = factor(dow), feriado = as.logical(feriado),
                pandemia = as.logical(pandemia))

prio <- readr::read_csv(file.path(OUT, "priorizacao_refinada_2010_2024.csv"),
                        show_col_types = FALSE)

# ---------- Tabela 1 final ----------
rotulos <- c(
  obitos_i60_i69 = "Óbitos totais (I60–I69)",
  obitos_i60_i64 = "Óbitos I60–I64",
  internacoes_i60_i69 = "Internações totais (I60–I69)",
  internacoes_i60_i64 = "Internações I60–I64",
  internacoes_i60_i62 = "Internações I60–I62",
  obitos_i60_i62 = "Óbitos I60–I62",
  internacoes_i63 = "Internações I63",
  obitos_i63 = "Óbitos I63"
)
rot_exp <- c(temp_med = "Temperatura média", ur_med = "Umidade relativa")

tab1 <- prio |>
  dplyr::filter(fdr_significativo) |>
  dplyr::arrange(dplyr::case_when(
    categoria == "robusto" ~ 1,
    categoria == "significativo_com_cautela" ~ 2,
    categoria == "inconclusivo" ~ 3, TRUE ~ 4), p_fdr) |>
  dplyr::transmute(
    Desfecho = rotulos[desfecho],
    Exposicao = rot_exp[exposicao],
    Regiao = macro_regiao,
    RR_maximo = sprintf("%.2f", rr_max),
    IC95_modelo = sprintf("%.2f–%.2f", rr_max_low, rr_max_high),
    IC95_HAC = sprintf("%.2f–%.2f", rr_max_hac_low, rr_max_hac_high),
    MMT_percentil = sprintf("P%.1f", cen_percentil),
    FDR = ifelse(p_fdr < 0.001, "<0,001", sprintf("%.3f", p_fdr)),
    Categoria = dplyr::case_when(
      categoria == "robusto" ~ "Robusto",
      categoria == "significativo_com_cautela" ~ "Cautela",
      categoria == "inconclusivo" ~ "Inconclusivo",
      TRUE ~ categoria
    )
  )
readr::write_csv(tab1, file.path(OUT, "tabela1_final.csv"), na = "")

md <- c("| Desfecho | Exposição | Região | RR máximo | IC95% modelo | IC95% HAC | MMT | FDR | Categoria |",
        "|---|---|---|---:|---:|---:|---:|---:|---|")
for (i in seq_len(nrow(tab1))) {
  r <- tab1[i, ]
  md <- c(md, paste0("| ", r$Desfecho, " | ", r$Exposicao, " | ", r$Regiao,
                     " | ", r$RR_maximo, " | ", r$IC95_modelo, " | ", r$IC95_HAC,
                     " | ", r$MMT_percentil, " | ", r$FDR, " | ", r$Categoria, " |"))
}
writeLines(md, file.path(OUT, "tabela1_final.md"))
cat("Tabela 1 final escrita.\n")

# ---------- Curvas exposição-resposta dos 3 robustos ----------
robustos <- prio |>
  dplyr::filter(categoria == "robusto", macro_regiao == "Metropolitana I",
                exposicao == "temp_med") |>
  dplyr::select(modelo_id, desfecho, exposicao, cen, cen_percentil)

curvas <- purrr::map_dfr(seq_len(nrow(robustos)), function(i) {
  r <- robustos[i, ]
  dd <- dat |> dplyr::filter(macro_regiao == "Metropolitana I")
  fit <- fit_dlnm_corrigido(dd, r$desfecho, r$exposicao, cen_ref = "mmt_p10_p90")
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  tibble::tibble(
    desfecho = r$desfecho, exp = pv, rr = fit$rr,
    low = fit$rr_low, high = fit$rr_high, mmt = fit$cen
  )
}) |>
  dplyr::mutate(desfecho = rotulos[desfecho])

p1 <- ggplot(curvas, aes(exp, rr)) +
  geom_hline(yintercept = 1, linetype = 2, colour = "grey50") +
  geom_ribbon(aes(ymin = low, ymax = high), alpha = 0.25, fill = "#2A788E") +
  geom_line(colour = "#2A788E", linewidth = 1) +
  geom_vline(aes(xintercept = mmt), linetype = 3, colour = "#7F0000") +
  facet_wrap(~ desfecho, ncol = 1, scales = "free_y") +
  labs(x = "Temperatura média (°C)", y = "RR cumulativo (IC95% modelo)",
       title = "Achados robustos — Metropolitana I (MMT P10–P90)") +
  theme_bw(base_size = 11)
ggsave(file.path(SCRIPT_DIR, "figuras", "figura_curvas_robustos.png"),
       p1, width = 7, height = 8, dpi = 300)
cat("Figura de curvas gerada.\n")

# ---------- Forest plot com IC modelo e HAC (FDR<0,05) ----------
forest <- prio |>
  dplyr::filter(fdr_significativo) |>
  dplyr::mutate(
    rotulo = paste0(macro_regiao, " | ", rot_exp[exposicao]),
    rotulo = paste0(rotulo, " | ", rotulos[desfecho]),
    cat_rot = dplyr::case_when(
      categoria == "robusto" ~ "Robusto",
      categoria == "significativo_com_cautela" ~ "Cautela",
      categoria == "inconclusivo" ~ "Inconclusivo", TRUE ~ categoria)
  )

p2 <- ggplot(forest, aes(x = rr_max, y = reorder(rotulo, rr_max), colour = cat_rot)) +
  geom_vline(xintercept = 1, linetype = 2, colour = "grey50") +
  geom_pointrange(aes(xmin = rr_max_low, xmax = rr_max_high), size = 0.4,
                  linewidth = 0.7, alpha = 0.85) +
  geom_pointrange(aes(xmin = rr_max_hac_low, xmax = rr_max_hac_high), size = 0.5,
                  linewidth = 0.5, shape = 15) +
  scale_x_log10() +
  scale_colour_manual(values = c(Robusto = "#1B7837", Cautela = "#D95F02",
                                 Inconclusivo = "#762A83")) +
  labs(x = "RR máximo (escala log) — pontos: IC modelo; quadrados: IC HAC",
       y = NULL, colour = NULL,
       title = "Modelos com FDR < 0,05 (referência MMT P10–P90)") +
  theme_bw(base_size = 9) +
  theme(legend.position = "bottom")
ggsave(file.path(SCRIPT_DIR, "figuras", "figura_forest_fdr005.png"),
       p2, width = 10, height = 6, dpi = 300)
cat("Figura forest gerada.\n")
