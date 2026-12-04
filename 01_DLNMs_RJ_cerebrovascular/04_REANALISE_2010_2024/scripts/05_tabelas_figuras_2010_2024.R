#!/usr/bin/env Rscript
# 05_tabelas_figuras_2010_2024.R — Tabelas finais, validação bayesiana,
# figuras principais e mapa suplementar com geobr.
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tibble)
  library(tidyr)
  library(purrr)
  library(ggplot2)
  library(patchwork)
  library(scales)
  library(stringr)
  library(sf)
  library(geobr)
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

# ── Dados ────────────────────────────────────────────────────────────────────
resumo <- readr::read_csv(file.path(OUT_TABLES, "tabela_modelos_resumo_2010_2024.csv"),
                          show_col_types = FALSE)
prio <- readr::read_csv(file.path(OUT_TABLES, "priorizacao_2010_2024.csv"),
                        show_col_types = FALSE)
fits <- readRDS(file.path(OUT_ROOT, "outputs", "models",
                          "modelos_compactos_2010_2024.rds"))
dat <- readRDS(DATA_PATH)
dat24 <- dplyr::filter(dat, data >= DATE_START, data <= DATE_END)
dat25 <- dplyr::filter(dat, ano == 2025)

# ── Tabela 1: contagens 2010–2024, mesma fonte e período ─────────────────────
tab1 <- tibble::tibble(
  grupo = c("Cerebrovascular total", "Hemorragia intracraniana",
            "AVC isquêmico", "AVC não especificado", "Outras doenças e sequelas"),
  codigos = c("I60–I69", "I60–I62", "I63", "I64", "I65–I69"),
  internacoes = c(
    sum(dat24$internacoes_i60_i69),
    sum(dat24$internacoes_i60_i62),
    sum(dat24$internacoes_i63),
    sum(dat24$internacoes_i60_i64 - dat24$internacoes_i60_i62 - dat24$internacoes_i63),
    sum(dat24$internacoes_i60_i69 - dat24$internacoes_i60_i64)
  ),
  obitos = c(
    sum(dat24$obitos_i60_i69),
    sum(dat24$obitos_i60_i62),
    sum(dat24$obitos_i63),
    sum(dat24$obitos_i60_i64 - dat24$obitos_i60_i62 - dat24$obitos_i63),
    sum(dat24$obitos_i60_i69 - dat24$obitos_i60_i64)
  )
)
readr::write_csv(tab1, file.path(OUT_TABLES, "tabela1_contagens_2010_2024.csv"),
                 na = "")
log_msg("INFO", "Tabela 1: SIH ", sum(tab1$internacoes),
        " internações; SIM ", sum(tab1$obitos), " óbitos")

tab1_2025 <- tibble::tibble(
  grupo = c("Cerebrovascular total", "Hemorragia intracraniana",
            "AVC isquêmico", "AVC não especificado", "Outras doenças e sequelas"),
  codigos = c("I60–I69", "I60–I62", "I63", "I64", "I65–I69"),
  internacoes_2025 = c(
    sum(dat25$internacoes_i60_i69), sum(dat25$internacoes_i60_i62),
    sum(dat25$internacoes_i63),
    sum(dat25$internacoes_i60_i64 - dat25$internacoes_i60_i62 - dat25$internacoes_i63),
    sum(dat25$internacoes_i60_i69 - dat25$internacoes_i60_i64)
  ),
  obitos_hospitalares_sih_2025 = c(
    sum(dat25$obitos_sih_i60_i69), NA_real_, NA_real_, NA_real_, NA_real_
  )
)
readr::write_csv(tab1_2025, file.path(OUT_TABLES, "tabelaS1_2025_fallback.csv"),
                 na = "")

# ── Tabela 2: priorizados com IC95% ─────────────────────────────────────────
prioritarios <- prio |>
  dplyr::filter(categoria_final %in% c("achado_principal_robusto",
                                       "achado_principal_com_cautela")) |>
  dplyr::mutate(
    desfecho_rotulo = dplyr::case_when(
      desfecho == "internacoes_i60_i69" ~ "Internações totais (I60–I69)",
      desfecho == "obitos_i60_i69" ~ "Óbitos totais (I60–I69)",
      desfecho == "internacoes_i60_i64" ~ "Internações I60–I64",
      desfecho == "obitos_i60_i64" ~ "Óbitos I60–I64",
      desfecho == "internacoes_i60_i62" ~ "Internações hemorrágicas",
      desfecho == "obitos_i60_i62" ~ "Óbitos hemorrágicos",
      desfecho == "internacoes_i63" ~ "Internações isquêmicas",
      desfecho == "obitos_i63" ~ "Óbitos isquêmicos",
      TRUE ~ desfecho
    ),
    exposicao_rotulo = dplyr::if_else(exposicao == "temp_med",
                                      "Temperatura média", "Umidade relativa"),
    categoria_rotulo = dplyr::case_when(
      categoria_final == "achado_principal_robusto" ~ "Robusto",
      categoria_final == "achado_principal_com_cautela" ~ "Cautela",
      TRUE ~ categoria_final
    )
  ) |>
  dplyr::arrange(factor(categoria_final,
                        levels = c("achado_principal_robusto",
                                   "achado_principal_com_cautela")),
                 p_fdr)

readr::write_csv(prioritarios,
                 file.path(OUT_TABLES, "tabela2_priorizados_2010_2024.csv"),
                 na = "")

fmt <- function(x, d = 2) formatC(x, format = "f", digits = d,
                                  big.mark = ".", decimal.mark = ",")
tab2_md <- c(
  "| Desfecho | Exposição | Macrorregião | RR máximo (IC95%) | Exposição no máximo | MMT (percentil) | FDR | Categoria |",
  "|---|---|---|---:|---:|---:|---:|---|"
)
for (i in seq_len(nrow(prioritarios))) {
  r <- prioritarios[i, ]
  tab2_md <- c(tab2_md, paste0(
    "| ", r$desfecho_rotulo, " | ", r$exposicao_rotulo, " | ", r$macro_regiao,
    " | ", fmt(r$rr_max), " (", fmt(r$rr_max_low), "–", fmt(r$rr_max_high), ")",
    " | ", fmt(r$exposicao_rr_max, 1),
    ifelse(r$exposicao == "ur_med", "%", "°C"),
    " | ", fmt(r$cen_mmt, 1),
    ifelse(r$exposicao == "ur_med", "%", "°C"),
    " (P", fmt(r$cen_percentil_mmt, 1), ")",
    " | ", ifelse(r$p_fdr < 0.001, "<0,001", fmt(r$p_fdr, 3)),
    " | ", r$categoria_rotulo, " |"
  ))
}
writeLines(tab2_md, file.path(OUT_TABLES, "tabela2_formatada.md"))

# ── Tabela 3: frentes e lacunas ─────────────────────────────────────────────
tab3 <- tibble::tibble(
  frente = c("Subtipos I63, I60–I62, I64 e I65–I69",
             "Morbidade versus mortalidade",
             "Defasagens",
             "Umidade e índice de calor",
             "Poluição do ar diária",
             "Heterogeneidade regional",
             "Sexo e idade",
             "Raça/cor e escolaridade",
             "Carga atribuível",
             "Projeções climáticas",
             "Validação de códigos CID-10",
             "Case-crossover e bayesiano",
             "Mortalidade fora do hospital",
             "Avaliação de políticas"),
  situacao = c(
    "Descritos; I63 e I60–I62 com estimativas instáveis e IC amplos",
    "Comparadas em 2010–2024, com fontes distintas e sem vinculação individual",
    "Sensibilidade em 72 modelos (7, 14 e 21 dias)",
    "Umidade avaliada; índice de calor em 18 modelos",
    "Não disponível em escala diária; MP2,5 mensal não entrou na análise principal",
    "Nove macrorregiões; mapa suplementar com geobr",
    "144 modelos estratificados; 39 com FDR < 0,05",
    "Raça/cor não foi preservada na base analítica; escolaridade não analisada",
    "Estimativas descritivas, não causais",
    "Não realizadas",
    "Não realizada",
    "Case-crossover e bayesiano usados como validação exploratória",
    "Não disponível no SIM; 2025 excluído da análise principal",
    "Não realizada"
  )
)
readr::write_csv(tab3, file.path(OUT_TABLES, "tabela3_frentes_lacunas_2010_2024.csv"),
                 na = "")

# ── Validação bayesiana hierárquica normal-normal ───────────────────────────
bayes_group <- function(tbl) {
  purrr::map_dfr(dplyr::group_split(tbl, desfecho, exposicao), function(g) {
    y <- g$log_rr; s <- g$se_log_rr
    ok <- is.finite(y) & is.finite(s) & s > 0
    if (sum(ok) < 2) {
      g$posterior_mean <- y; g$posterior_sd <- s
      g$prob_rr_gt_1_10 <- stats::pnorm((y - log(1.10)) / s)
      g$cr_low <- y - 1.96 * s; g$cr_high <- y + 1.96 * s
      g$tau_hat <- NA_real_; g$mu_hat <- NA_real_
      return(g)
    }
    yv <- y[ok]; sv <- s[ok]
    mu_grid <- seq(min(yv) - 2 * max(sv), max(yv) + 2 * max(sv), length.out = 160)
    tau_grid <- seq(0.001, max(sv) * 2, length.out = 160)
    best <- c(mu = mean(yv), tau = 0.1, ll = -Inf)
    for (mu in mu_grid) for (tau in tau_grid) {
      ll <- sum(stats::dnorm(yv, mu, sqrt(sv^2 + tau^2), log = TRUE))
      if (ll > best["ll"]) best <- c(mu = mu, tau = tau, ll = ll)
    }
    g$mu_hat <- best["mu"]; g$tau_hat <- best["tau"]
    g$posterior_mean <- NA_real_; g$posterior_sd <- NA_real_
    g$prob_rr_gt_1_10 <- NA_real_; g$cr_low <- NA_real_; g$cr_high <- NA_real_
    for (i in seq_len(nrow(g))) {
      if (ok[i]) {
        pv <- 1 / s[i]^2; pp <- 1 / best["tau"]^2
        pv_post <- 1 / (pv + pp)
        pm <- pv_post * (pv * y[i] + pp * best["mu"])
        g$posterior_mean[i] <- pm; g$posterior_sd[i] <- sqrt(pv_post)
      } else {
        g$posterior_mean[i] <- best["mu"]; g$posterior_sd[i] <- best["tau"]
      }
      g$prob_rr_gt_1_10[i] <- stats::pnorm(
        (g$posterior_mean[i] - log(1.10)) / g$posterior_sd[i])
      g$cr_low[i] <- g$posterior_mean[i] - 1.96 * g$posterior_sd[i]
      g$cr_high[i] <- g$posterior_mean[i] + 1.96 * g$posterior_sd[i]
    }
    g
  })
}

bayes_input <- resumo |>
  dplyr::mutate(
    log_rr = log(rr_max),
    se_log_rr = (log(rr_max_high) - log(rr_max_low)) / (2 * 1.96)
  ) |>
  dplyr::filter(is.finite(log_rr), is.finite(se_log_rr), se_log_rr > 0)

bayes_tbl <- bayes_group(bayes_input) |>
  dplyr::mutate(
    rr_posterior = exp(posterior_mean),
    rr_cr_low = exp(cr_low),
    rr_cr_high = exp(cr_high)
  )
readr::write_csv(bayes_tbl, file.path(OUT_TABLES, "validacao_bayesiana_2010_2024.csv"),
                 na = "")

# ── Figuras ─────────────────────────────────────────────────────────────────
dir.create(OUT_FIGURES, recursive = TRUE, showWarnings = FALSE)
tema <- theme_bw(base_size = 10) +
  theme(panel.grid.minor = element_blank(),
        strip.background = element_rect(fill = "grey92", colour = NA),
        legend.position = "bottom",
        plot.title = element_text(face = "bold"))

# Figura 1: curvas exposição-resposta cumulativas dos achados priorizados
sel <- c("serrana_internacoes_i60_i69_ur_med",
         "metropolitana_i_obitos_i60_i69_temp_med",
         "metropolitana_i_obitos_i60_i64_temp_med",
         "norte_internacoes_i60_i69_temp_med")
curvas <- purrr::map_dfr(sel, function(id) {
  f <- fits[[id]]
  if (is.null(f)) return(NULL)
  pv <- f$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  tibble::tibble(
    modelo_id = id,
    macro_regiao = f$macro_regiao,
    desfecho = f$outcome,
    exposicao = f$exposure,
    exposicao_valor = pv,
    rr = f$pred$allRRfit,
    rr_low = f$pred$allRRlow,
    rr_high = f$pred$allRRhigh,
    mmt = f$cen_mmt
  )
}) |>
  dplyr::mutate(
    painel = paste0(macro_regiao, " — ",
                    dplyr::case_when(
                      desfecho == "internacoes_i60_i69" ~ "internações totais",
                      desfecho == "obitos_i60_i69" ~ "óbitos totais",
                      desfecho == "obitos_i60_i64" ~ "óbitos I60–I64",
                      TRUE ~ desfecho
                    ), " — ",
                    dplyr::if_else(exposicao == "temp_med",
                                   "temperatura", "umidade")),
    exposicao_unidade = dplyr::if_else(exposicao == "temp_med", "°C", "%")
  )

p1 <- ggplot(curvas, aes(x = exposicao_valor, y = rr)) +
  geom_ribbon(aes(ymin = rr_low, ymax = rr_high), alpha = 0.22,
              fill = "#2A788E") +
  geom_line(linewidth = 0.9, colour = "#2A788E") +
  geom_hline(yintercept = 1, linetype = 2, colour = "grey45") +
  geom_vline(aes(xintercept = mmt), linetype = 3, colour = "#7F0000") +
  facet_wrap(~ painel, scales = "free", ncol = 2) +
  labs(x = "Exposição diária", y = "RR cumulativo (IC95%)",
       title = "Curvas de exposição-resposta cumulativas, 2010–2024") +
  tema
ggsave(file.path(OUT_FIGURES, "figura1_exposicao_resposta.png"), p1,
       width = 9, height = 7, dpi = 300)

# Figura 2: forest plot bayesiano dos achados priorizados
bayes_prio <- prioritarios |>
  dplyr::select(modelo_id, macro_regiao, desfecho, exposicao,
                categoria_rotulo, rr_max) |>
  dplyr::left_join(
    bayes_tbl |> dplyr::select(modelo_id, rr_posterior, rr_cr_low,
                               rr_cr_high, prob_rr_gt_1_10),
    by = "modelo_id"
  ) |>
  dplyr::mutate(
    rotulo = paste0(macro_regiao, " | ",
                    dplyr::if_else(exposicao == "temp_med", "temp", "umidade")),
    desfecho_rotulo = dplyr::case_when(
      desfecho == "internacoes_i60_i69" ~ "Internações I60–I69",
      desfecho == "obitos_i60_i69" ~ "Óbitos I60–I69",
      desfecho == "internacoes_i60_i64" ~ "Internações I60–I64",
      desfecho == "obitos_i60_i64" ~ "Óbitos I60–I64",
      TRUE ~ desfecho
    )
  )

p2 <- ggplot(bayes_prio, aes(x = rr_posterior, y = reorder(rotulo, rr_posterior),
                             colour = categoria_rotulo)) +
  geom_vline(xintercept = 1, linetype = 2, colour = "grey45") +
  geom_pointrange(aes(xmin = rr_cr_low, xmax = rr_cr_high),
                  size = 0.45, linewidth = 0.7) +
  facet_wrap(~ desfecho_rotulo, scales = "free_y", ncol = 2) +
  scale_x_log10() +
  scale_colour_manual(values = c(Robusto = "#1B7837", Cautela = "#D95F02")) +
  labs(x = "RR posterior (ICr95%), escala log", y = NULL,
       colour = "Categoria",
       title = "Validação bayesiana hierárquica dos achados priorizados") +
  tema
ggsave(file.path(OUT_FIGURES, "figura2_bayes.png"), p2,
       width = 9, height = 6.5, dpi = 300)

# Figura 3: distribuição dos subtipos
tab1_long <- tab1 |>
  dplyr::select(grupo, internacoes, obitos) |>
  tidyr::pivot_longer(c(internacoes, obitos), names_to = "fonte",
                      values_to = "n") |>
  dplyr::mutate(
    fonte = dplyr::recode(fonte, internacoes = "Internações (SIH)",
                          obitos = "Óbitos (SIM)"),
    grupo = factor(grupo, levels = rev(tab1$grupo))
  )
p3 <- ggplot(tab1_long, aes(x = grupo, y = n, fill = fonte)) +
  geom_col(width = 0.72, show.legend = FALSE) +
  geom_text(aes(label = scales::comma(n)), hjust = -0.05, size = 3) +
  coord_flip() +
  facet_wrap(~ fonte, scales = "free_x") +
  scale_y_continuous(labels = scales::comma, expand = expansion(mult = c(0, 0.15))) +
  scale_fill_manual(values = c("Internações (SIH)" = "#2A788E",
                               "Óbitos (SIM)" = "#7F0000")) +
  labs(x = NULL, y = "Número de eventos", title = "Distribuição dos grupos CID-10, 2010–2024") +
  tema
ggsave(file.path(OUT_FIGURES, "figura3_subtipos.png"), p3,
       width = 9, height = 5.5, dpi = 300)

# Figura 4: heatmap de RR máximo para os desfechos totais
heat <- resumo |>
  dplyr::filter(desfecho == "internacoes_i60_i69" | desfecho == "obitos_i60_i69") |>
  dplyr::mutate(
    combinacao = paste0(
      dplyr::if_else(desfecho == "internacoes_i60_i69", "Internações", "Óbitos"),
      " — ",
      dplyr::if_else(exposicao == "temp_med", "temperatura", "umidade")
    )
  )
p4 <- ggplot(heat, aes(x = combinacao, y = macro_regiao, fill = pmin(rr_max, 4))) +
  geom_tile(colour = "white", linewidth = 0.5) +
  geom_text(aes(label = sprintf("%.2f", rr_max)), size = 3) +
  scale_fill_viridis_c(option = "viridis", limits = c(1, 4),
                       name = "RR máximo\n(>4 truncado)") +
  labs(x = NULL, y = NULL,
       title = "RR máximo por macrorregião, desfecho e exposição (I60–I69)") +
  theme_bw(base_size = 10) +
  theme(panel.grid = element_blank(),
        axis.text.x = element_text(angle = 25, hjust = 1))
ggsave(file.path(OUT_FIGURES, "figura4_extremos.png"), p4,
       width = 9, height = 6, dpi = 300)

# ── Mapa suplementar com geobr ──────────────────────────────────────────────
lookup <- readr::read_csv(
  file.path(PROJECT_ROOT, "data_processed", "lookup_municipio_macrorregiao.csv"),
  show_col_types = FALSE
) |>
  dplyr::mutate(ibge6 = stringr::str_pad(as.character(ibge6), 6, pad = "0"))

malha <- geobr::read_municipality(year = 2022, code_muni = 33, simplified = TRUE) |>
  dplyr::mutate(ibge6 = substr(as.character(code_muni), 1, 6)) |>
  dplyr::left_join(lookup |> dplyr::select(ibge6, macro_regiao), by = "ibge6") |>
  dplyr::filter(!is.na(macro_regiao))

malha_macro <- malha |>
  dplyr::group_by(macro_regiao) |>
  dplyr::summarise(geometry = sf::st_union(geometry), .groups = "drop")

mapa_dados <- resumo |>
  dplyr::filter(desfecho %in% c("internacoes_i60_i69", "obitos_i60_i69")) |>
  dplyr::mutate(
    combinacao = paste0(
      dplyr::if_else(desfecho == "internacoes_i60_i69", "Internações", "Óbitos"),
      " — ",
      dplyr::if_else(exposicao == "temp_med", "temperatura", "umidade")
    )
  ) |>
  dplyr::select(macro_regiao, combinacao, rr_max)

mapa <- malha_macro |>
  dplyr::inner_join(mapa_dados, by = "macro_regiao", relationship = "many-to-many")

pS1 <- ggplot(mapa) +
  geom_sf(aes(fill = pmin(rr_max, 4)), colour = "white", linewidth = 0.3) +
  facet_wrap(~ combinacao, ncol = 2) +
  scale_fill_viridis_c(option = "viridis", limits = c(1, 4),
                       name = "RR máximo\n(>4 truncado)") +
  labs(title = "RR máximo por macrorregião de saúde do Rio de Janeiro, 2010–2024",
       caption = "Malha municipal do IBGE/geobr, agregada nas nove macrorregiões de saúde.") +
  theme_void(base_size = 10) +
  theme(strip.text = element_text(face = "bold"),
        legend.position = "right")
ggsave(file.path(OUT_FIGURES, "figuraS1_mapa_rr_macrorregioes.png"), pS1,
       width = 10, height = 8, dpi = 300)

# ── Corrigir comparação 2025 (ids com sufixo) ───────────────────────────────
s2025 <- readr::read_csv(file.path(OUT_TABLES, "sensibilidade_2025_fallback.csv"),
                         show_col_types = FALSE) |>
  dplyr::mutate(modelo_id = sub("__com_fallback_2025__lag14$", "", modelo_id))
comp <- s2025 |>
  dplyr::select(modelo_id, rr_2025 = rr_max, rr_2025_low = rr_max_low,
                rr_2025_high = rr_max_high, p_2025 = p_associacao,
                mmt_2025 = cen_mmt, pct_2025 = cen_percentil_mmt) |>
  dplyr::inner_join(
    resumo |> dplyr::select(modelo_id, macro_regiao, desfecho, exposicao,
                            rr_2024 = rr_max, rr_2024_low = rr_max_low,
                            rr_2024_high = rr_max_high, p_2024 = p_associacao,
                            mmt_2024 = cen_mmt, pct_2024 = cen_percentil_mmt),
    by = "modelo_id"
  ) |>
  dplyr::mutate(
    delta_rr = rr_2025 - rr_2024,
    ratio_rr = rr_2025 / pmax(rr_2024, 1e-9),
    mudanca_relevante = abs(log(ratio_rr)) > log(1.2)
  )
readr::write_csv(comp, file.path(OUT_TABLES, "sensibilidade_2025_comparacao.csv"),
                 na = "")

# ── Manifesto SHA-256 ──────────────────────────────────────────────────────
arquivos <- c(
  DATA_PATH,
  COMBOS_PATH,
  list.files(OUT_TABLES, full.names = TRUE),
  list.files(OUT_FIGURES, full.names = TRUE)
)
arquivos <- arquivos[file.exists(arquivos)]
manifest <- tibble::tibble(
  arquivo = arquivos,
  sha256 = tools::md5sum(arquivos)  # md5 nativo; sha256 via digest se disponível
)
if (requireNamespace("digest", quietly = TRUE)) {
  manifest$sha256 <- vapply(arquivos, function(x)
    digest::digest(file = x, algo = "sha256"), character(1))
}
readr::write_csv(manifest, file.path(OUT_TABLES, "manifest_sha256.csv"), na = "")

writeLines(capture.output(sessionInfo()),
           file.path(OUT_LOGS, "sessionInfo_tabelas_figuras_2010_2024.txt"))
log_msg("INFO", "Tabelas e figuras concluídas")
