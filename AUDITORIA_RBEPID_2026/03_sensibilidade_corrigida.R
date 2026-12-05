#!/usr/bin/env Rscript
# 03_sensibilidade_corrigida.R — Sensibilidade de defasagem e pandemia com
# centragem MMT P10–P90 e HAC correto, para os 10 modelos priorizados
# (6 robustos + 4 com cautela) da reexecução corrigida.
# =============================================================================
suppressPackageStartupMessages({
  library(dlnm); library(splines); library(MASS); library(sandwich)
  library(dplyr); library(readr); library(tibble); library(purrr); library(stringr)
})

SCRIPT_DIR <- dirname(normalizePath(sub("^--file=", "",
  grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1]),
  winslash = "/", mustWork = TRUE))
ROOT <- normalizePath(file.path(SCRIPT_DIR, ".."), winslash = "/", mustWork = TRUE)
source(file.path(SCRIPT_DIR, "correcoes", "dlnm_core_corrigido.R"))
OUT <- file.path(SCRIPT_DIR, "resultados")

dat_all <- readRDS(file.path(ROOT, "01_DLNMs_RJ_cerebrovascular", "data_processed",
                             "dataset_dlnm_macrorregiao.rds"))
dat <- dat_all |>
  dplyr::filter(data >= as.Date("2010-01-01"), data <= as.Date("2024-12-31")) |>
  dplyr::mutate(dow = factor(dow), feriado = as.logical(feriado),
                pandemia = as.logical(pandemia))

# modelos priorizados (robustos + cautela) da reexecução
prio <- readr::read_csv(file.path(OUT, "priorizacao_refinada_2010_2024.csv"),
                        show_col_types = FALSE)
alvos <- prio |>
  dplyr::filter(categoria %in% c("robusto", "significativo_com_cautela")) |>
  dplyr::select(modelo_id, macro_regiao, desfecho, exposicao, categoria)

# função de ajuste reaproveitando fit_dlnm_corrigido (centragem P10-P90)
extrai <- function(dd, outcome, exposure, lag_max, excluir_pandemia) {
  if (excluir_pandemia) {
    dd <- dd |> dplyr::filter(!(data >= as.Date("2020-03-01") & data <= as.Date("2022-12-31")))
  }
  fit <- fit_dlnm_corrigido(dd, outcome, exposure, lag_max = lag_max,
                            cen_ref = "mmt_p10_p90", nw_hac = TRUE, nw_lags = 21)
  if (is.null(fit)) return(NULL)
  tibble::tibble(rr_max = fit$rr_max, rr_max_low = fit$rr_max_low,
                 rr_max_high = fit$rr_max_high,
                 rr_max_hac_low = fit$rr_max_hac_low,
                 rr_max_hac_high = fit$rr_max_hac_high,
                 cen_percentil = fit$cen_percentil, p_associacao = fit$p_association,
                 n_eventos = fit$n_events, familia = fit$family)
}

linhas <- list()
k <- 0L
for (i in seq_len(nrow(alvos))) {
  a <- alvos[i, ]
  dd <- dat |> dplyr::filter(macro_regiao == a$macro_regiao)
  for (lag in c(7, 14, 21)) {
    k <- k + 1L
    r <- tryCatch(extrai(dd, a$desfecho, a$exposicao, lag, FALSE), error = function(e) NULL)
    if (!is.null(r)) linhas[[k]] <- r |> dplyr::mutate(
      modelo_id = a$modelo_id, macro_regiao = a$macro_regiao,
      desfecho = a$desfecho, exposicao = a$exposicao,
      categoria = a$categoria, cenario = paste0("lag", lag), lag = lag)
  }
  # exclusão da pandemia apenas para lag 14 (cenário principal)
  k <- k + 1L
  r <- tryCatch(extrai(dd, a$desfecho, a$exposicao, 14, TRUE), error = function(e) NULL)
  if (!is.null(r)) linhas[[k]] <- r |> dplyr::mutate(
    modelo_id = a$modelo_id, macro_regiao = a$macro_regiao,
    desfecho = a$desfecho, exposicao = a$exposicao,
    categoria = a$categoria, cenario = "sem_pandemia", lag = 14)
}

sens <- dplyr::bind_rows(linhas)
readr::write_csv(sens, file.path(OUT, "sensibilidade_priorizados_corrigida.csv"), na = "")

# estabilidade de lag: razão máx/min do RR entre 7, 14, 21 dias
lag_resumo <- sens |>
  dplyr::filter(cenario %in% c("lag7", "lag14", "lag21")) |>
  dplyr::group_by(modelo_id, macro_regiao, desfecho, exposicao, categoria) |>
  dplyr::summarise(rr_min = min(rr_max), rr_max_lag = max(rr_max),
                   razao = rr_max_lag / pmax(rr_min, 1e-9),
                   n_hac_exclui_1 = sum(rr_max_hac_low > 1, na.rm = TRUE),
                   p_min = min(p_associacao), .groups = "drop") |>
  dplyr::mutate(flag_lag = razao > 1.5 | n_hac_exclui_1 < 3)

pand_resumo <- sens |>
  dplyr::filter(cenario %in% c("lag14", "sem_pandemia")) |>
  dplyr::select(modelo_id, cenario, rr_max, rr_max_hac_low, rr_max_hac_high) |>
  tidyr::pivot_wider(names_from = cenario,
                     values_from = c(rr_max, rr_max_hac_low, rr_max_hac_high)) |>
  dplyr::mutate(razao_pandemia = rr_max_sem_pandemia / pmax(rr_max_lag14, 1e-9),
                flag_pandemia = abs(log(razao_pandemia)) > log(1.5))

resumo <- lag_resumo |>
  dplyr::left_join(pand_resumo |> dplyr::select(modelo_id, razao_pandemia, flag_pandemia),
                   by = "modelo_id")

readr::write_csv(resumo, file.path(OUT, "sensibilidade_priorizados_resumo.csv"), na = "")

cat("\n=== Sensibilidade de defasagem e pandemia (MMT P10–P90) ===\n")
print(as.data.frame(resumo), row.names = FALSE)

cat("\nModelos sem flag de lag E sem flag de pandemia:\n")
print(resumo |> dplyr::filter(!flag_lag, !flag_pandemia) |>
        dplyr::select(modelo_id, categoria) |> as.data.frame(), row.names = FALSE)
