#!/usr/bin/env Rscript
# 02_posprocessar_resultados.R — Priorização refinada e Tabela 1 corrigida
# =============================================================================
# Lê resultados_128_modelos_3_centragens.csv (gerado por rerun_principal_corrigido.R)
# e aplica uma priorização que DISTINGUE (Etapa 4):
#   - robusto: FDR<0,05, IC modelo E IC HAC excluindo 1, MMT em [P10,P90],
#              RR não extremo, IC não excessivamente amplo, eventos suficientes;
#   - significativo_com_cautela: FDR<0,05 e IC modelo exclui 1, mas com
#              fragilidade (HAC inclui 1, RR extremo, IC amplo ou poucos eventos);
#   - inconclusivo: FDR<0,05 porém IC modelo inclui 1;
#   - exploratorio_magnitude: sem FDR<0,05, mas RR máximo >= 1,5;
#   - nao_estimavel: célula sem ajuste.

suppressPackageStartupMessages({library(dplyr); library(readr); library(tibble); library(tidyr)})

SCRIPT_DIR <- dirname(normalizePath(sub("^--file=", "",
  grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
  winslash = "/", mustWork = TRUE))
OUT <- file.path(SCRIPT_DIR, "resultados")

res <- readr::read_csv(file.path(OUT, "resultados_128_modelos_3_centragens.csv"),
                       show_col_types = FALSE)
res <- res |> dplyr::mutate(cen_ref = ifelse(cen_ref == "p50.50%", "p50", cen_ref))

prim <- res |> dplyr::filter(cen_ref == "mmt_p10_p90")
irr  <- res |> dplyr::filter(cen_ref == "mmt_irrestrito")
p50  <- res |> dplyr::filter(cen_ref == "p50")

stopifnot(nrow(prim) == 120)

# ---- juntar as três estratégias para comparar RR máximo ----
comp <- prim |>
  dplyr::select(modelo_id, rr_max_p1090 = rr_max, cen_pct_p1090 = cen_percentil,
                hac_lo_p1090 = rr_max_hac_low, hac_hi_p1090 = rr_max_hac_high) |>
  dplyr::left_join(
    irr |> dplyr::select(modelo_id, rr_max_irr = rr_max, cen_pct_irr = cen_percentil),
    by = "modelo_id") |>
  dplyr::left_join(
    p50 |> dplyr::select(modelo_id, rr_max_p50 = rr_max, cen_pct_p50 = cen_percentil),
    by = "modelo_id") |>
  dplyr::mutate(razao_irr_p1090 = rr_max_irr / pmax(rr_max_p1090, 1e-9),
                razao_p50_p1090 = rr_max_p50 / pmax(rr_max_p1090, 1e-9))

# ---- priorização refinada ----
prio <- prim |>
  dplyr::mutate(
    flag_mmt_extremo = cen_percentil < 10 | cen_percentil > 90,
    flag_rr_extremo = rr_max > 5 | rr_max < 0.20,
    flag_ic_amplo = log(pmax(rr_max_high, 1e-9) / pmax(rr_max_low, 1e-9)) > log(20),
    flag_ic_modelo_exclui_1 = is.finite(rr_max_low) & rr_max_low > 1,
    flag_ic_hac_exclui_1 = is.finite(rr_max_hac_low) & rr_max_hac_low > 1,
    flag_poucos_eventos = n_eventos < 500 | n_nonzero < 365,
    flag_magnitude = rr_max >= 1.10,
    categoria = dplyr::case_when(
      fdr_significativo & flag_ic_modelo_exclui_1 & flag_ic_hac_exclui_1 &
        !flag_mmt_extremo & !flag_rr_extremo & !flag_ic_amplo &
        !flag_poucos_eventos ~ "robusto",
      fdr_significativo & flag_ic_modelo_exclui_1 ~ "significativo_com_cautela",
      fdr_significativo ~ "inconclusivo",
      !fdr_significativo & rr_max >= 1.5 & !flag_rr_extremo &
        !flag_poucos_eventos & !flag_ic_amplo ~ "exploratorio_magnitude",
      TRUE ~ "nao_prioritario"
    )
  )

prio <- prio |>
  dplyr::left_join(comp |> dplyr::select(modelo_id, rr_max_irr, cen_pct_irr,
                                         rr_max_p50, razao_irr_p1090,
                                         razao_p50_p1090),
                   by = "modelo_id")

readr::write_csv(prio, file.path(OUT, "priorizacao_refinada_2010_2024.csv"), na = "")
readr::write_csv(comp, file.path(OUT, "comparacao_3_centragens_120_modelos.csv"), na = "")

cat("\n=== Categorias refinadas (referência MMT P10–P90) ===\n")
print(dplyr::count(prio, categoria) |> as.data.frame(), row.names = FALSE)

cat("\n=== ROBUSTO ===\n")
print(prio |> dplyr::filter(categoria == "robusto") |>
        dplyr::select(modelo_id, desfecho, exposicao, rr_max, rr_max_low, rr_max_high,
                      rr_max_hac_low, rr_max_hac_high, cen_percentil, p_fdr) |>
        as.data.frame(), row.names = FALSE)

cat("\n=== SIGNIFICATIVO COM CAUTELA ===\n")
print(prio |> dplyr::filter(categoria == "significativo_com_cautela") |>
        dplyr::select(modelo_id, desfecho, exposicao, rr_max, rr_max_low, rr_max_high,
                      rr_max_hac_low, rr_max_hac_high, cen_percentil, p_fdr,
                      flag_rr_extremo, flag_ic_amplo, flag_poucos_eventos) |>
        as.data.frame(), row.names = FALSE)

cat("\n=== INCONCLUSIVO (FDR<0,05 mas IC modelo inclui 1) ===\n")
print(prio |> dplyr::filter(categoria == "inconclusivo") |>
        dplyr::select(modelo_id, desfecho, exposicao, rr_max, rr_max_low, rr_max_high,
                      cen_percentil, p_fdr) |>
        as.data.frame(), row.names = FALSE)

cat("\n=== Atenuação irrestrito -> P10-P90 (FDR<0,05) ===\n")
sig <- prio |> dplyr::filter(fdr_significativo) |>
  dplyr::select(modelo_id, rr_max_irr, cen_pct_irr, rr_max_p1090 = rr_max,
                cen_pct_p1090 = cen_percentil, razao_irr_p1090)
print(as.data.frame(sig), row.names = FALSE)
cat("\nMediana da razão irrestrito/P10-P90:", median(sig$razao_irr_p1090, na.rm = TRUE), "\n")

cat("\n=== HAC vs modelo (razão de SE) nos FDR<0,05 ===\n")
print(prio |> dplyr::filter(fdr_significativo) |>
        dplyr::transmute(modelo_id, se_modelo = se_log_rr_model, se_hac = se_log_rr_hac,
                         razao_hac_modelo = se_log_rr_hac / se_log_rr_model) |>
        as.data.frame(), row.names = FALSE)
cat("Mediana razão HAC/modelo:", median((prio |> dplyr::filter(fdr_significativo) |>
  dplyr::pull(se_log_rr_hac) / prio |> dplyr::filter(fdr_significativo) |>
  dplyr::pull(se_log_rr_model)), na.rm = TRUE), "\n")
