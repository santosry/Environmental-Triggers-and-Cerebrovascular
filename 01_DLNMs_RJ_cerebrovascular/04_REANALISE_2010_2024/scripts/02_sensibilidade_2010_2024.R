#!/usr/bin/env Rscript
# 02_sensibilidade_2010_2024.R — Sensibilidade de lag, pandemia, heat index
# e sensibilidade separada com o fallback SIH de 2025.
# =============================================================================
# A análise principal (01_ajustar_2010_2024.R) vai até 2024. Aqui, 2025 é
# usado apenas como cenário de sensibilidade explicitamente separado.

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(tibble)
  library(tidyr)
  library(purrr)
  library(stringr)
  library(dlnm)
  library(splines)
  library(MASS)
  library(sandwich)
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
source(file.path(SCRIPT_DIR, "R", "dlnm_core.R"))

log_msg("INFO", "Lendo base analítica")
dat_all <- readRDS(DATA_PATH) |>
  dplyr::mutate(
    dow = factor(dow),
    feriado = as.logical(feriado),
    pandemia = as.logical(pandemia)
  )
dat <- dat_all |>
  dplyr::filter(data >= DATE_START, data <= DATE_END)
dat_sem_pand <- dat |>
  dplyr::filter(!(data >= PANDEMIC_START & data <= PANDEMIC_END))

resumo_base <- readr::read_csv(
  file.path(OUT_TABLES, "tabela_modelos_resumo_2010_2024.csv"),
  show_col_types = FALSE
)

extrair <- function(fit, key, region, outcome, exposure, cenario,
                    lag_max = DLNM_LAG_MAX) {
  if (is.null(fit)) {
    return(tibble::tibble(
      modelo_id = key, cenario = cenario, macro_regiao = region,
      desfecho = outcome, exposicao = exposure, lag_max = lag_max,
      p_associacao = NA_real_, rr_max = NA_real_,
      exposicao_rr_max = NA_real_, rr_max_low = NA_real_,
      rr_max_high = NA_real_, cen_mmt = NA_real_,
      cen_percentil_mmt = NA_real_, familia = NA_character_,
      n_eventos = NA_integer_, alerta_convergencia = NA
    ))
  }
  pv <- fit$pred$predvar
  if (is.list(pv)) pv <- pv[[1]]
  rr <- fit$pred$allRRfit
  lo <- fit$pred$allRRlow
  hi <- fit$pred$allRRhigh
  i <- which.max(rr)
  tibble::tibble(
    modelo_id = key, cenario = cenario, macro_regiao = region,
    desfecho = outcome, exposicao = exposure, lag_max = lag_max,
    p_associacao = fit$p_association,
    rr_max = rr[i], exposicao_rr_max = pv[i],
    rr_max_low = lo[i], rr_max_high = hi[i],
    cen_mmt = fit$cen_mmt,
    cen_percentil_mmt = fit$cen_percentil_mmt,
    familia = fit$family,
    n_eventos = fit$n_events,
    alerta_convergencia = fit$alerta_convergencia
  )
}

ajustar_cenario <- function(dat_base, modelos, cenario,
                            lag_max = DLNM_LAG_MAX,
                            exposure_override = NULL) {
  purrr::map_dfr(seq_len(nrow(modelos)), function(i) {
    m <- modelos[i, ]
    exposure <- if (is.null(exposure_override)) m$exposicao else exposure_override
    dd <- dplyr::filter(dat_base, macro_regiao == m$macro_regiao)
    log_msg("INFO", "  [", cenario, "] ", m$macro_regiao, " / ",
            m$desfecho, " / ", exposure)
    fit <- tryCatch(
      fit_dlnm_one(
        dat = dd, outcome = m$desfecho, exposure = exposure,
        df_exp = DLNM_DF_EXP, df_lag = DLNM_DF_LAG, lag_max = lag_max,
        use_mmt = TRUE, nw_hac = FALSE, nw_lags = DLNM_NW_LAGS,
        min_events = MIN_EVENTS_MODEL, min_nonzero = MIN_NONZERO_DAYS
      ),
      error = function(e) NULL
    )
    extrair(fit, paste0(m$modelo_id, "__", cenario, "__lag", lag_max),
            m$macro_regiao, m$desfecho, exposure, cenario, lag_max)
  })
}

# ── 1. Sensibilidade de lag (7, 14, 21) para I60–I69 e I60–I64 ──────────────
modelos_sens <- resumo_base |>
  dplyr::filter(desfecho %in% SENS_OUTCOMES) |>
  dplyr::select(modelo_id, macro_regiao, desfecho, exposicao)
log_msg("INFO", "Modelos no conjunto de sensibilidade: ", nrow(modelos_sens))

sens_lag <- purrr::map_dfr(LAG_SENS_GRID, function(lag) {
  log_msg("INFO", "Sensibilidade de lag: ", lag)
  ajustar_cenario(dat, modelos_sens, paste0("lag_", lag), lag_max = lag)
})
readr::write_csv(sens_lag, file.path(OUT_TABLES, "sensibilidade_lag_2010_2024.csv"),
                 na = "")

lag_estab <- sens_lag |>
  dplyr::filter(!is.na(p_associacao)) |>
  dplyr::group_by(modelo_id, macro_regiao, desfecho, exposicao) |>
  dplyr::summarise(
    lag_rr_max_min = min(rr_max, na.rm = TRUE),
    lag_rr_max_max = max(rr_max, na.rm = TRUE),
    lag_rr_max_ratio = lag_rr_max_max / pmax(lag_rr_max_min, 1e-9),
    lag_p_max = max(p_associacao, na.rm = TRUE),
    n_lags_significativos = sum(p_associacao < 0.05, na.rm = TRUE),
    n_lags = dplyr::n(),
    direcao_consistente = all(rr_max > 1, na.rm = TRUE) ||
      all(rr_max < 1, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::mutate(
    flag_sensibilidade_lag = n_lags_significativos < n_lags |
      lag_rr_max_ratio > 1.5 | !direcao_consistente
  )
readr::write_csv(lag_estab, file.path(OUT_TABLES, "sensibilidade_lag_resumo_2010_2024.csv"),
                 na = "")

# ── 2. Exclusão da pandemia ──────────────────────────────────────────────────
log_msg("INFO", "Sensibilidade: exclusão da pandemia")
sens_pand <- ajustar_cenario(dat_sem_pand, modelos_sens, "sem_pandemia")
readr::write_csv(sens_pand, file.path(OUT_TABLES, "sensibilidade_sem_pandemia_2010_2024.csv"),
                 na = "")

base_join <- resumo_base |>
  dplyr::select(modelo_id, rr_max_base = rr_max, p_fdr_base = p_fdr,
                fdr_significativo)
pand_estab <- sens_pand |>
  dplyr::select(modelo_id, rr_max_sem_pandemia = rr_max,
                p_sem_pandemia = p_associacao) |>
  dplyr::left_join(base_join, by = "modelo_id") |>
  dplyr::mutate(
    ratio_pandemia = rr_max_sem_pandemia / pmax(rr_max_base, 1e-9),
    flag_dependencia_pandemia = fdr_significativo & (
      abs(log(ratio_pandemia)) > log(1.5) |
        (rr_max_sem_pandemia - 1) * (rr_max_base - 1) < 0
    )
  )
readr::write_csv(pand_estab, file.path(OUT_TABLES, "sensibilidade_pandemia_resumo_2010_2024.csv"),
                 na = "")

# ── 3. Índice de calor (18 modelos) ─────────────────────────────────────────
modelos_heat <- resumo_base |>
  dplyr::filter(desfecho %in% c("internacoes_i60_i69", "obitos_i60_i69"),
                exposicao == "temp_med") |>
  dplyr::select(modelo_id, macro_regiao, desfecho, exposicao)
log_msg("INFO", "Índice de calor: ", nrow(modelos_heat), " modelos")
sens_heat <- ajustar_cenario(dat, modelos_heat, "heat_index",
                             exposure_override = "heat_index")
readr::write_csv(sens_heat, file.path(OUT_TABLES, "sensibilidade_heat_index_2010_2024.csv"),
                 na = "")

# ── 4. Sensibilidade separada com fallback SIH 2025 ────────────────────────
# NÃO entra na análise principal. Serve apenas para mostrar o impacto do
# preenchimento de 2025 por óbitos hospitalares do SIH.
modelos_2025 <- resumo_base |>
  dplyr::filter(desfecho %in% c("obitos_i60_i69", "obitos_i60_i64")) |>
  dplyr::select(modelo_id, macro_regiao, desfecho, exposicao)
log_msg("INFO", "Sensibilidade 2025 (fallback SIH): ", nrow(modelos_2025), " modelos")
sens_2025 <- ajustar_cenario(dat_all, modelos_2025, "com_fallback_2025")
readr::write_csv(sens_2025, file.path(OUT_TABLES, "sensibilidade_2025_fallback.csv"),
                 na = "")

comp_2025 <- sens_2025 |>
  dplyr::select(modelo_id, cenario, rr_max_2025 = rr_max,
                rr_max_low_2025 = rr_max_low, rr_max_high_2025 = rr_max_high,
                p_2025 = p_associacao, cen_mmt_2025 = cen_mmt,
                cen_percentil_mmt_2025 = cen_percentil_mmt) |>
  dplyr::left_join(
    resumo_base |>
      dplyr::select(modelo_id, macro_regiao, desfecho, exposicao,
                    rr_max_2024 = rr_max, rr_max_low_2024 = rr_max_low,
                    rr_max_high_2024 = rr_max_high, p_2024 = p_associacao,
                    cen_mmt_2024 = cen_mmt,
                    cen_percentil_mmt_2024 = cen_percentil_mmt),
    by = "modelo_id"
  ) |>
  dplyr::mutate(
    delta_rr = rr_max_2025 - rr_max_2024,
    ratio_rr = rr_max_2025 / pmax(rr_max_2024, 1e-9),
    mudanca_relevante = abs(log(ratio_rr)) > log(1.2)
  )
readr::write_csv(comp_2025, file.path(OUT_TABLES, "sensibilidade_2025_comparacao.csv"),
                 na = "")

# ── 5. Consolidar flags de sensibilidade na tabela principal ────────────────
flags <- resumo_base |>
  dplyr::left_join(
    lag_estab |>
      dplyr::select(modelo_id, lag_rr_max_ratio, lag_p_max,
                    n_lags_significativos, n_lags, flag_sensibilidade_lag),
    by = "modelo_id"
  ) |>
  dplyr::left_join(
    pand_estab |>
      dplyr::select(modelo_id, ratio_pandemia, flag_dependencia_pandemia),
    by = "modelo_id"
  ) |>
  dplyr::mutate(
    flag_sensibilidade_lag = tidyr::replace_na(flag_sensibilidade_lag, FALSE),
    flag_dependencia_pandemia = tidyr::replace_na(flag_dependencia_pandemia, FALSE),
    flag_mmt_extremo = cen_percentil_mmt < 5 | cen_percentil_mmt > 95
  )
readr::write_csv(flags, file.path(OUT_TABLES, "tabela_modelos_com_flags_2010_2024.csv"),
                 na = "")

writeLines(capture.output(sessionInfo()),
           file.path(OUT_LOGS, "sessionInfo_sensibilidade_2010_2024.txt"))
log_msg("INFO", "Fim da sensibilidade")
