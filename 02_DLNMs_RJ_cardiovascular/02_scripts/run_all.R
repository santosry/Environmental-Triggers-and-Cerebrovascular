#!/usr/bin/env Rscript
# run_all.R — Execução completa da frente DLNM cardiovascular
# Uso:
# Rscript 02_scripts/run_all.R
#
# Variáveis de ambiente:
# REBUILD_AUDITtrue   relê os microdados brutos do SIH/SIM (padrão: false,
# usa cache intermediário se existir)
# DLNM_PROJECT_ROOT     caminho da frente (detectado automaticamente)
#
# A cadeia é sequencial e para no primeiro erro.

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
setwd(PROJECT_ROOT)
Sys.setenv(DLNM_PROJECT_ROOT = PROJECT_ROOT)

rscript_path <- file.path(R.home("bin"),
                          if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
if (!file.exists(rscript_path)) rscript_path <- "Rscript"
rscript <- rscript_path

run_step <- function(script, args = character(), label = script) {
  log_msg("INFO", "INÍCIO: ", label)
  t0 <- Sys.time()
  status <- system2(
    rscript,
    args = c(shQuote(file.path(script_dir, script)), args),
    stdout = "",
    stderr = ""
  )
  dt <- round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 2)
  if (status != 0) {
    log_msg("ERROR", "FALHA: ", label, " (status ", status, ", ", dt, " min)")
    stop("Etapa falhou: ", label, call. = FALSE)
  }
  log_msg("INFO", "FIM: ", label, " (", dt, " min)")
  invisible(status)
}

log_msg("INFO", "PIPELINE COMPLETO — DLNM CARDIOVASCULAR ")
log_msg("INFO", "Projeto: ", PROJECT_ROOT)
log_msg("INFO", "Rscript: ", rscript_path)
log_msg("INFO", "REBUILD_AUDIT: ",
        Sys.getenv("REBUILD_AUDIT", unset = "false"))

t0 <- Sys.time()

run_step("02_auditar_dados.R", label = "Auditoria dos microdados")
run_step("03_construir_base_analitica.R", label = "Base analítica")
run_step("04_ajustar_dlnm.R", args = "cardio", label = "Modelos DLNM cardiovascular")
run_step("04_ajustar_dlnm.R", args = "cerebro", label = "Modelos DLNM cerebrovascular")
run_step("05_sensibilidade.R", label = "Sensibilidade (totais)")
run_step("05b_sensibilidade_fdr.R", label = "Sensibilidade (FDR)")
run_step("06_priorizacao.R", label = "Priorização")
run_step("07_comparar_cerebrovascular.R", label = "Comparação cardio × cerebro")
run_step("08_comparacao_interacao.R", label = "Interação (modelo empilhado)")
run_step("08b_sintese_comparacao.R", label = "Síntese comparativa")
run_step("09_gerar_figuras.R", label = "Figuras")
run_step("10_relatorio_tecnico.R", label = "Relatório técnico")
run_step("12_baixar_pm25_vigiar.R", label = "PM2.5 VIGIAR")
run_step("13_sensibilidade_pm25.R", label = "Sensibilidade PM2.5 mensal")
run_step("14_pm25_tres_formas.R", label = "PM2.5 em três formas")
run_step("11_validar_benchmark.R", label = "Validação e benchmark")

dt <- round(as.numeric(difftime(Sys.time(), t0, units = "mins")), 1)
log_msg("INFO", "PIPELINE CONCLUÍDO EM ", dt, " MIN ")
log_msg("INFO", "Resultados: ", file.path(PROJECT_ROOT, "03_resultados"))