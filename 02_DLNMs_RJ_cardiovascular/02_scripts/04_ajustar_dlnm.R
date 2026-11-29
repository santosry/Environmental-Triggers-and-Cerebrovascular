#!/usr/bin/env Rscript
# 04_ajustar_dlnm.R — Ajuste dos modelos DLNM
# Uso:
# Rscript 04_ajustar_dlnm.R cardio    # frente cardiovascular
# Rscript 04_ajustar_dlnm.R cerebro   # reconstrução cerebrovascular p/ comparação
# Rscript 04_ajustar_dlnm.R ambos     # ambas (padrão)
#
# Especificação (idêntica à frente 01):
# outcome ~ crossbasis(exposição, lag14, ns(df4) × ns(logknots, df3))
# + ns(tempo, df7×n_anos) + dow + feriado + pandemia
# + ns(exposição complementar, df3)
# + offset(log(população))
# Família: Quasi-Poisson; binomial negativa se dispersão > 3.
# Centramento: P50 (referência primária); MMT apenas diagnóstico.
# IC: modelo e Newey-West HAC (21 lags), quando estimável.
#
# Saídas:
# 03_resultados/modelos/modelos_dlnm_<dominio>.rds
# 03_resultados/tabelas/tabela_resumo_dlnm_<dominio>.csv
# 03_resultados/tabelas/tabela_auc_dlnm_<dominio>.csv
# 03_resultados/tabelas/diagnosticos_dlnm_<dominio>.csv
# 03_resultados/tabelas/especificacao_dlnm_<dominio>.csv
# 03_resultados/modelos/curvas_dlnm_<dominio>.rds
# 04_auditoria/ajustes_<dominio>.csv

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))
source(file.path(script_dir, "R", "dlnm_core.R"))

check_packages(c("dplyr", "readr", "lubridate", "tibble", "tidyr",
                 "purrr", "stringr", "dlnm", "MASS", "sandwich", "janitor"))

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(lubridate)
  library(tibble)
  library(tidyr)
  library(purrr)
  library(stringr)
  library(janitor)
})

args_only <- commandArgs(trailingOnly = TRUE)
dominio_arg <- if (length(args_only) >= 1) tolower(args_only[1]) else "ambos"
if (!dominio_arg %in% c("cardio", "cerebro", "ambos")) {
  stop("Argumento inválido. Use cardio, cerebro ou ambos.")
}

log_msg("INFO", "ETAPA 3: AJUSTE DOS MODELOS DLNM (", dominio_arg, ") ")

fit_dominio <- function(dominio) {
  if (dominio == "cardio") {
    dat <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"))
    grupos <- CARDIO_OUTCOMES_PRIMARY
    outcomes <- as.vector(rbind(
      paste0("internacoes_", grupos),
      paste0("obitos_", grupos)
    ))
    exposures <- c("temp_med", "ur_med")
    prefixo <- "cardio"
  } else {
    dat <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.rds"))
    outcomes <- c(
      "internacoes_cerebro_total", "obitos_cerebro_total",
      "internacoes_cerebro_isquemico", "obitos_cerebro_isquemico",
      "internacoes_cerebro_hemorragico", "obitos_cerebro_hemorragico"
    )
    exposures <- c("temp_med", "ur_med")
    prefixo <- "cerebro"
  }

  outcomes <- outcomes[outcomes %in% names(dat)]
  log_msg("INFO", "Domínio: ", dominio, " | desfechos: ", length(outcomes),
          " | exposições: ", paste(exposures, collapse = ", "),
          " | macrorregiões: ", n_distinct(dat$macro_regiao))

  t0 <- Sys.time()
  resultado <- run_dlnm_grid(
    dat = dat, dominio = dominio,
    outcomes = outcomes, exposures = exposures,
    regions = MACRORREGIOES,
    df_exp = DLNM_DF_EXP, df_lag = DLNM_DF_LAG,
    lag_max = DLNM_LAG_MAX,
    min_events = MIN_EVENTS_MODEL,
    min_nonzero = MIN_NONZERO_DAYS,
    verbose = TRUE
  )
  t1 <- Sys.time()
  log_msg("INFO", "Modelos ajustados: ", length(resultado$fits),
          " em ", round(as.numeric(difftime(t1, t0, units = "mins")), 1),
          " min")

# Salvar tabelas
  write_csv_audit(resultado$resumo,
                  file.path(DIRS$tabelas, paste0("tabela_resumo_dlnm_", prefixo, ".csv")))
  write_csv_audit(resultado$auc,
                  file.path(DIRS$tabelas, paste0("tabela_auc_dlnm_", prefixo, ".csv")))
  write_csv_audit(resultado$diagnosticos,
                  file.path(DIRS$tabelas, paste0("diagnosticos_dlnm_", prefixo, ".csv")))
  write_csv_audit(resultado$especificacoes,
                  file.path(DIRS$tabelas, paste0("especificacao_dlnm_", prefixo, ".csv")))

# Salvar curvas (RDS; inclui superfícies exposição × lag)
  save_rds_audit(resultado$curvas,
                 file.path(DIRS$modelos, paste0("curvas_dlnm_", prefixo, ".rds")))

# Compactar modelos (sem glm/pred completos)
  compacto <- purrr::imap(resultado$fits, function(fit, key) {
    res <- resultado$resumo[resultado$resumo$modelo_id == key, , drop = FALSE]
    cv <- resultado$curvas[resultado$curvas$modelo_id == key, , drop = FALSE]
    sp <- resultado$especificacoes[resultado$especificacoes$modelo_id == key,
                                   , drop = FALSE]
    if (nrow(res) == 0) return(NULL)
    list(
      meta = list(
        dominio = res$dominio[1],
        macro_regiao = res$macro_regiao[1],
        desfecho = res$desfecho[1],
        exposicao = res$exposicao[1],
        familia = res$familia[1],
        p_associacao = res$p_associacao[1],
        p_fdr = res$p_fdr[1],
        cen = res$cen[1],
        cen_mmt = res$cen_mmt[1],
        lag_max = res$lag_max[1],
        n_eventos = res$n_eventos[1],
        alerta_convergencia = res$alerta_convergencia[1]
      ),
      resumo = res,
      curvas = cv,
      especificacao = sp
    )
  })
  compacto <- compacto[!vapply(compacto, is.null, logical(1))]

  save_rds_audit(compacto,
                 file.path(DIRS$modelos, paste0("modelos_dlnm_", prefixo, ".rds")))

# Auditoria de ajustes
  ajustes <- resultado$resumo |>
    transmute(
      dominio, modelo_id, macro_regiao, desfecho, exposicao, familia,
      dispersao, p_associacao, p_fdr, alerta_convergencia,
      n_eventos, n_dias_com_evento,
      rr_cumulativo, rr_cumulativo_low, rr_cumulativo_high
    )
  write_csv_audit(ajustes,
                  file.path(DIRS$auditoria, paste0("ajustes_", prefixo, ".csv")))

  log_msg("INFO", "Produtos salvos para ", prefixo, " em ", DIRS$tabelas)
  invisible(resultado)
}

resultados <- list()
if (dominio_arg %in% c("cardio", "ambos")) {
  resultados$cardio <- fit_dominio("cardio")
  gc()
}
if (dominio_arg %in% c("cerebro", "ambos")) {
  resultados$cerebro <- fit_dominio("cerebro")
  gc()
}

log_msg("INFO", "FIM DO AJUSTE DLNM ")