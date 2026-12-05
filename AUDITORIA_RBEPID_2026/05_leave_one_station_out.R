#!/usr/bin/env Rscript
# 05_leave_one_station_out.R — Influência de cada estação INMET sobre os 3
# achados robustos da Metropolitana I (temperatura).
# Recalcula a média regional excluindo uma estação por vez e reajusta.
# =============================================================================
suppressPackageStartupMessages({
  library(dlnm); library(splines); library(MASS); library(sandwich)
  library(dplyr); library(readr); library(tibble)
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
  dplyr::filter(data >= as.Date("2010-01-01"), data <= as.Date("2024-12-31"),
                macro_regiao == "Metropolitana I") |>
  dplyr::mutate(dow = factor(dow), feriado = as.logical(feriado),
                pandemia = as.logical(pandemia))

est <- readRDS(file.path(ROOT, "01_DLNMs_RJ_cerebrovascular", "data_interim",
                         "inmet_diario_estacoes.rds"))
est <- est |>
  dplyr::filter(data >= as.Date("2010-01-01"), data <= as.Date("2024-12-31"),
                macro_regiao == "Metropolitana I") |>
  dplyr::select(data, station_code, temp_med, ur_med)

stations <- sort(unique(est$station_code))
cat("Estações Metropolitana I:", paste(stations, collapse = ", "), "\n")

robustos <- tibble::tribble(
  ~modelo_id, ~outcome,
  "metropolitana_i_obitos_i60_i69_temp_med",      "obitos_i60_i69",
  "metropolitana_i_obitos_i60_i64_temp_med",      "obitos_i60_i64",
  "metropolitana_i_internacoes_i60_i64_temp_med", "internacoes_i60_i64"
)

extrai <- function(fit, station) {
  if (is.null(fit)) return(tibble::tibble(station_excluida = station,
    rr_max = NA_real_, hac_low = NA_real_, hac_high = NA_real_,
    cen_percentil = NA_real_))
  tibble::tibble(station_excluida = station, rr_max = fit$rr_max,
                 hac_low = fit$rr_max_hac_low, hac_high = fit$rr_max_hac_high,
                 cen_percentil = fit$cen_percentil)
}

res <- list(); k <- 0L
for (i in seq_len(nrow(robustos))) {
  m <- robustos[i, ]
  cat("Modelo:", m$modelo_id, "\n")
  for (s in c("NENHUMA", stations)) {
    if (s == "NENHUMA") {
      dsub <- dat
    } else {
      # média regional excluindo a estação s
      reg <- est |>
        dplyr::filter(station_code != s) |>
        dplyr::group_by(data) |>
        dplyr::summarise(temp_med_loso = mean(temp_med, na.rm = TRUE),
                         ur_med_loso = mean(ur_med, na.rm = TRUE), .groups = "drop")
      dsub <- dat |>
        dplyr::left_join(reg, by = "data") |>
        dplyr::mutate(temp_med = temp_med_loso, ur_med = ur_med_loso)
    }
    fit <- tryCatch(
      fit_dlnm_corrigido(dsub, m$outcome, "temp_med", cen_ref = "mmt_p10_p90"),
      error = function(e) NULL
    )
    k <- k + 1L
    res[[k]] <- extrai(fit, s) |> dplyr::mutate(modelo_id = m$modelo_id, .before = 1)
  }
}

loso <- dplyr::bind_rows(res)
readr::write_csv(loso, file.path(OUT, "leave_one_station_out_metropolitana_i.csv"), na = "")

cat("\n=== Leave-one-station-out (Metropolitana I) ===\n")
print(as.data.frame(loso), row.names = FALSE)

# desvio em relação à referência (nenhuma estação excluída)
ref <- loso |> dplyr::filter(station_excluida == "NENHUMA") |>
  dplyr::select(modelo_id, rr_ref = rr_max)
comp <- loso |>
  dplyr::filter(station_excluida != "NENHUMA") |>
  dplyr::left_join(ref, by = "modelo_id") |>
  dplyr::mutate(razao_rr = rr_max / rr_ref,
                delta_pct = 100 * (rr_max / rr_ref - 1))
readr::write_csv(comp, file.path(OUT, "leave_one_station_out_comparacao.csv"), na = "")
cat("\nVariação máxima do RR (%) ao excluir cada estação:\n")
print(comp |> dplyr::group_by(modelo_id) |>
        dplyr::summarise(delta_min = min(delta_pct), delta_max = max(delta_pct),
                         .groups = "drop") |> as.data.frame(), row.names = FALSE)
