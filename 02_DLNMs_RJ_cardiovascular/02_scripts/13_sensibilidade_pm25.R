#!/usr/bin/env Rscript
# 13_sensibilidade_pm25.R
# Sensibilidade com PM2.5 mensal como covariate de ajuste de longo prazo.
#
# O VIGIAR fornece PM2.5 mensal/anual por município, não diário. Portanto,
# não é possível tratá-lo como exposição diária em um DLNM de lag 0–14.
# Nesta sensibilidade, o PM2.5 mensal é atribuído a todos os dias do mês e
# incluído como termo linear. Isso ajusta o nível de poluição de longo prazo,
# mas NÃO estima efeitos agudos diários de PM2.5. Para isso seria necessária
# uma série diária de PM2.5 (ver 05_documentacao/PM25_DLNM_METODOLOGIA.md).
#
# Saídas:
# 03_resultados/tabelas/sensibilidade_pm25.csv
# 03_resultados/tabelas/sensibilidade_pm25_resumo.csv
# 04_auditoria/pm25_merge_auditoria.csv

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))
source(file.path(script_dir, "R", "dlnm_core.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "purrr"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(purrr)
})

log_msg("INFO", "Etapa 12: sensibilidade com PM2.5 mensal")

pm25 <- readr::read_csv(file.path(DIRS$dados_proc, "pm25_macro_mensal.csv"),
                        show_col_types = FALSE) |>
  dplyr::mutate(macro_regiao = as.character(macro_regiao),
                ano = as.integer(ano), mes = as.integer(mes),
                pm25_mensal = as.numeric(pm25)) |>
  dplyr::select(macro_regiao, ano, mes, pm25_mensal)

if (any(is.na(pm25$pm25_mensal))) stop("PM2.5 mensal contém NA.")

base_cardio <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"))
base_cerebro <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.rds"))

base_cardio <- base_cardio |>
  dplyr::left_join(pm25, by = c("macro_regiao", "ano", "mes"))
base_cerebro <- base_cerebro |>
  dplyr::left_join(pm25, by = c("macro_regiao", "ano", "mes"))

if (any(is.na(base_cardio$pm25_mensal)) || any(is.na(base_cerebro$pm25_mensal))) {
  stop("PM2.5 mensal não cobriu todas as datas/macrorregiões.")
}

saveRDS(base_cardio, file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro_pm25.rds"))
saveRDS(base_cerebro, file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro_pm25.rds"))

auditoria_merge <- dplyr::bind_rows(
  base_cardio |> dplyr::count(macro_regiao, name = "dias") |>
    dplyr::mutate(dominio = "cardio"),
  base_cerebro |> dplyr::count(macro_regiao, name = "dias") |>
    dplyr::mutate(dominio = "cerebro")
) |>
  dplyr::mutate(pm25_min = min(base_cardio$pm25_mensal, na.rm = TRUE),
                pm25_max = max(base_cardio$pm25_mensal, na.rm = TRUE))
write_csv_audit(auditoria_merge,
                file.path(DIRS$auditoria, "pm25_merge_auditoria.csv"))

selecionados <- list(
  cardio = c("internacoes_cardio_total", "obitos_cardio_total"),
  cerebro = c("internacoes_cerebro_total", "obitos_cerebro_total")
)

base_resumo <- dplyr::bind_rows(
  readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
                  show_col_types = FALSE),
  readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cerebro.csv"),
                  show_col_types = FALSE)
) |>
  dplyr::select(modelo_id,
                rr_p01_base = rr_p01, rr_p99_base = rr_p99,
                rr_p50_base = rr_p50, p_base = p_associacao,
                familia_base = familia)

resultados <- list()
for (dominio in names(selecionados)) {
  dados <- if (dominio == "cardio") base_cardio else base_cerebro
  for (regiao in MACRORREGIOES) {
    d <- dplyr::filter(dados, macro_regiao == regiao)
    for (outcome in selecionados[[dominio]]) {
      if (!outcome %in% names(d)) next
      for (exposure in c("temp_med", "ur_med")) {
        fit <- tryCatch(
          fit_dlnm_one(d, outcome, exposure,
                       extra_covariates = "pm25_mensal",
                       nw_hac = FALSE),
          error = function(e) {
            log_msg("ERROR", "PM2.5: ", regiao, " / ", outcome, " / ",
                    exposure, " — ", conditionMessage(e))
            NULL
          }
        )
        if (is.null(fit)) next
        s <- tryCatch(summarise_dlnm(fit, regiao, dominio),
                      error = function(e) {
                        log_msg("ERROR", "Resumo PM2.5: ", regiao, " / ",
                                outcome, " / ", exposure, " — ",
                                conditionMessage(e))
                        NULL
                      })
        if (is.null(s)) next
        key <- paste(regiao, outcome, exposure, sep = "__") |>
          janitor::make_clean_names()
        resultados[[key]] <- tibble::tibble(
          modelo_id = key,
          dominio = dominio,
          macro_regiao = regiao,
          desfecho = outcome,
          exposicao = exposure,
          rr_p01_pm25 = s$rr_p01,
          rr_p99_pm25 = s$rr_p99,
          rr_p50_pm25 = s$rr_p50,
          p_pm25 = s$p_associacao,
          familia_pm25 = s$familia,
          n_eventos = s$n_eventos,
          alerta_convergencia = s$alerta_convergencia
        )
      }
    }
  }
}

log_msg("INFO", "Modelos com PM2.5 ajustados: ", length(resultados))
sens <- dplyr::bind_rows(resultados) |>
  dplyr::left_join(base_resumo, by = "modelo_id") |>
  dplyr::mutate(
    ratio_p01 = rr_p01_pm25 / rr_p01_base,
    ratio_p99 = rr_p99_pm25 / rr_p99_base,
    delta_p01 = rr_p01_pm25 - rr_p01_base,
    delta_p99 = rr_p99_pm25 - rr_p99_base,
    mudanca_relevante_p01 = abs(log(ratio_p01)) > log(1.10),
    mudanca_relevante_p99 = abs(log(ratio_p99)) > log(1.10),
    direcao_p01_muda = (rr_p01_pm25 - 1) * (rr_p01_base - 1) < 0,
    direcao_p99_muda = (rr_p99_pm25 - 1) * (rr_p99_base - 1) < 0,
    p_base_sig = p_base < 0.05,
    p_pm25_sig = p_pm25 < 0.05,
    p_muda_significancia = p_base_sig != p_pm25_sig
  )

write_csv_audit(sens, file.path(DIRS$tabelas, "sensibilidade_pm25.csv"))

resumo <- sens |>
  dplyr::group_by(dominio, desfecho, exposicao) |>
  dplyr::summarise(
    n_modelos = dplyr::n(),
    n_mudanca_p01 = sum(mudanca_relevante_p01, na.rm = TRUE),
    n_mudanca_p99 = sum(mudanca_relevante_p99, na.rm = TRUE),
    n_direcao_p01 = sum(direcao_p01_muda, na.rm = TRUE),
    n_direcao_p99 = sum(direcao_p99_muda, na.rm = TRUE),
    n_muda_significancia = sum(p_muda_significancia, na.rm = TRUE),
    mediana_ratio_p01 = median(ratio_p01, na.rm = TRUE),
    mediana_ratio_p99 = median(ratio_p99, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::arrange(dominio, desfecho, exposicao)
write_csv_audit(resumo, file.path(DIRS$tabelas,
                                  "sensibilidade_pm25_resumo.csv"))

cat("\nSENSIBILIDADE PM2.5 (mensal, termo linear) \n")
print(as.data.frame(resumo), row.names = FALSE)
log_msg("INFO", "Modelos ajustados com PM2.5: ", nrow(sens))
log_msg("INFO", "Concluído.")
