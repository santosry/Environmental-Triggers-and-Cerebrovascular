#!/usr/bin/env Rscript
# 14_pm25_tres_formas.R
# Aplica PM2,5 de três formas aos desfechos totais cardio e cerebro:
#   1. DLNM de dois poluentes (temperatura + PM2,5 com cross-basis)
#   2. PM2,5 com defasagem linear distribuída (concentração linear, lag spline)
#   3. PM2,5 como termo linear com lags fixos/médias móveis
# A série de PM2,5 é mensal (VIGIAR) atribuída aos dias. Isso é uma limitação
# importante: as formas 1 e 2 não representam exposição diária real e apresentam
# colinearidade alta. Os resultados são de sensibilidade, não de efeito agudo.

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))
source(file.path(script_dir, "R", "dlnm_core.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "purrr", "zoo"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(purrr)
})

log_msg("INFO", "Etapa 13: PM2.5 em três formas")

preparar <- function(dat) {
  dat |>
    dplyr::arrange(macro_regiao, data) |>
    dplyr::group_by(macro_regiao) |>
    dplyr::mutate(
      pm25_lag0 = pm25_mensal,
      pm25_ma0_3 = as.numeric(zoo::rollmeanr(pm25_mensal, 4, fill = NA)),
      pm25_ma0_7 = as.numeric(zoo::rollmeanr(pm25_mensal, 8, fill = NA)),
      pm25_ma0_14 = as.numeric(zoo::rollmeanr(pm25_mensal, 15, fill = NA))
    ) |>
    dplyr::ungroup()
}

base_cardio <- preparar(readRDS(file.path(DIRS$dados_proc,
                                          "dataset_dlnm_cardio_macro_pm25.rds")))
base_cerebro <- preparar(readRDS(file.path(DIRS$dados_proc,
                                          "dataset_dlnm_cerebro_macro_pm25.rds")))

outcomes <- list(
  cardio = c("internacoes_cardio_total", "obitos_cardio_total"),
  cerebro = c("internacoes_cerebro_total", "obitos_cerebro_total")
)

primario <- dplyr::bind_rows(
  readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
                  show_col_types = FALSE),
  readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cerebro.csv"),
                  show_col_types = FALSE)
) |>
  dplyr::select(modelo_id, dominio, macro_regiao, desfecho, exposicao,
                rr_p01_primario = rr_p01, rr_p99_primario = rr_p99)

linhas <- list()

for (dominio in names(outcomes)) {
  dados <- if (dominio == "cardio") base_cardio else base_cerebro
  for (regiao in MACRORREGIOES) {
    d <- dplyr::filter(dados, macro_regiao == regiao)
    for (outcome in outcomes[[dominio]]) {
      if (!outcome %in% names(d)) next
      # Formas 1 e 2: exposição principal temperatura
      for (forma in c("forma1_dois_poluentes", "forma2_lag_linear")) {
        argvar <- if (forma == "forma1_dois_poluentes") "ns" else "lin"
        fit <- tryCatch(
          fit_two_pollutant_dlnm(d, outcome, temp = "temp_med",
                                 pm = "pm25_mensal", pm_argvar = argvar,
                                 nw_hac = FALSE),
          error = function(e) {
            log_msg("ERROR", forma, " ", regiao, " / ", outcome,
                    " — ", conditionMessage(e))
            NULL
          }
        )
        if (is.null(fit)) next
        linhas[[length(linhas) + 1]] <- tibble::tibble(
          forma = forma,
          variante = if (argvar == "ns") "PM2.5 ns(df=3), lag spline" else
            "PM2.5 linear, lag spline",
          dominio = dominio,
          macro_regiao = regiao,
          desfecho = outcome,
          exposicao = "temp_med",
          rr_p01 = fit$rr_p01, rr_p01_low = fit$rr_p01_low,
          rr_p01_high = fit$rr_p01_high,
          rr_p99 = fit$rr_p99, rr_p99_low = fit$rr_p99_low,
          rr_p99_high = fit$rr_p99_high,
          p_exposicao = fit$p_temp,
          dispersao = fit$dispersion,
          kappa_modelo = fit$kappa_model,
          kappa_crossbasis = fit$kappa_crossbasis,
          cor_temp_pm25 = fit$cor_temp_pm,
          aliased = fit$aliased,
          n_eventos = fit$n_events
        )
      }
      # Forma 3: termo linear com lags fixos/médias móveis
      for (var_pm in c("pm25_lag0", "pm25_ma0_3", "pm25_ma0_7", "pm25_ma0_14")) {
        fit <- tryCatch(
          fit_dlnm_one(d, outcome, "temp_med",
                       extra_covariates = var_pm, nw_hac = FALSE),
          error = function(e) NULL
        )
        if (is.null(fit)) next
        s <- summarise_dlnm(fit, regiao, dominio)
        linhas[[length(linhas) + 1]] <- tibble::tibble(
          forma = "forma3_lags_fixos",
          variante = var_pm,
          dominio = dominio,
          macro_regiao = regiao,
          desfecho = outcome,
          exposicao = "temp_med",
          rr_p01 = s$rr_p01, rr_p01_low = s$rr_p01_low,
          rr_p01_high = s$rr_p01_high,
          rr_p99 = s$rr_p99, rr_p99_low = s$rr_p99_low,
          rr_p99_high = s$rr_p99_high,
          p_exposicao = s$p_associacao,
          dispersao = s$dispersao,
          kappa_modelo = NA_real_,
          kappa_crossbasis = NA_real_,
          cor_temp_pm25 = stats::cor(d[["temp_med"]], d[["pm25_mensal"]],
                                     use = "complete.obs"),
          aliased = s$alerta_convergencia,
          n_eventos = s$n_eventos
        )
      }
    }
  }
}

res <- dplyr::bind_rows(linhas)
res$modelo_id <- vapply(seq_len(nrow(res)), function(i) {
  janitor::make_clean_names(paste(res$macro_regiao[i], res$desfecho[i],
                                  res$exposicao[i], sep = "__"))
}, character(1))
res <- res |>
  dplyr::left_join(primario, by = c("modelo_id", "dominio", "macro_regiao",
                                    "desfecho", "exposicao")) |>
  dplyr::mutate(
    ratio_p01 = rr_p01 / rr_p01_primario,
    ratio_p99 = rr_p99 / rr_p99_primario,
    mudanca_p01 = abs(log(ratio_p01)) > log(1.10),
    mudanca_p99 = abs(log(ratio_p99)) > log(1.10)
  )

write_csv_audit(res, file.path(DIRS$tabelas, "pm25_tres_formas.csv"))

resumo <- res |>
  dplyr::group_by(forma, variante, dominio, desfecho) |>
  dplyr::summarise(
    n_modelos = dplyr::n(),
    n_mudanca_p01 = sum(mudanca_p01, na.rm = TRUE),
    n_mudanca_p99 = sum(mudanca_p99, na.rm = TRUE),
    mediana_ratio_p01 = median(ratio_p01, na.rm = TRUE),
    mediana_ratio_p99 = median(ratio_p99, na.rm = TRUE),
    max_ratio_p01 = max(ratio_p01, na.rm = TRUE),
    min_ratio_p01 = min(ratio_p01, na.rm = TRUE),
    kappa_mediana = median(kappa_modelo, na.rm = TRUE),
    cor_mediana = median(cor_temp_pm25, na.rm = TRUE),
    n_aliased = sum(aliased %in% TRUE, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::arrange(forma, dominio, desfecho)

write_csv_audit(resumo, file.path(DIRS$tabelas,
                                  "pm25_tres_formas_resumo.csv"))

colin <- res |>
  dplyr::select(forma, variante, dominio, macro_regiao, desfecho,
                kappa_modelo, kappa_crossbasis, cor_temp_pm25, aliased) |>
  dplyr::distinct()
write_csv_audit(colin, file.path(DIRS$tabelas,
                                 "pm25_colinearidade.csv"))

cat("\nResumo PM2.5 em três formas\n")
print(as.data.frame(resumo), row.names = FALSE)
log_msg("INFO", "Concluído. Modelos: ", nrow(res))
