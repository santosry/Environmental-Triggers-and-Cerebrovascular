#!/usr/bin/env Rscript
# run_all.R — executa a reanálise de 2010–2024 na ordem correta.
# Uso: Rscript scripts/run_all.R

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

scripts <- c(
  "01_ajustar_2010_2024.R",
  "02_sensibilidade_2010_2024.R",
  "02b_consolidar_flags_2010_2024.R",
  "03_priorizacao_2010_2024.R",
  "04_estratificado_sexo_idade_2010_2024.R",
  "07_figura_forest_2010_2024.R",
  "08_sensibilidade_pm25_2010_2024.R",
  "09_sensibilidade_mmt_2010_2024.R",
  "10_painel_d_pm25.R",
  "05_tabelas_figuras_2010_2024.R",
  "06_auditoria_territorial_raca_vinculacao.R"
)

for (f in scripts) {
  message("\n===== Executando ", f, " =====")
  source(file.path(SCRIPT_DIR, f), local = new.env(parent = globalenv()))
}
message("\nReanálise concluída.")
