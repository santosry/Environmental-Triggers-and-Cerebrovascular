# 00_config.R — Reanálise DLNM cerebrovascular 2010–2024
# =============================================================================
# Objetivo: refazer a análise principal sem o fallback SIH de 2025, usando
# referência no MMT e a mesma especificação DLNM documentada no manuscrito.
#
# Esta configuração é autocontida e grava todos os produtos em
# 04_REANALISE_2010_2024/. Os resultados antigos de 2010–2025 são preservados.

# ── Caminhos ─────────────────────────────────────────────────────────────────
.script_file <- local({
  args <- commandArgs(trailingOnly = FALSE)
  hit <- grep("^--file=", args, value = TRUE)
  if (length(hit) > 0) sub("^--file=", "", hit[1]) else NA_character_
})
if (!is.na(.script_file) && nzchar(.script_file)) {
  SCRIPT_DIR <- normalizePath(dirname(.script_file), winslash = "/", mustWork = TRUE)
} else {
  SCRIPT_DIR <- normalizePath(getwd(), winslash = "/", mustWork = TRUE)
}
PROJECT_ROOT <- normalizePath(file.path(SCRIPT_DIR, "..", ".."),
                              winslash = "/", mustWork = TRUE)
DATA_PATH <- file.path(PROJECT_ROOT, "data_processed",
                       "dataset_dlnm_macrorregiao.rds")
OLD_MODELS_PATH <- file.path(PROJECT_ROOT, "data_processed",
                             "modelos_dlnm_macrorregiao.rds")
COMBOS_PATH <- file.path(SCRIPT_DIR, "combinacoes_128_modelos_originais.csv")
OUT_ROOT <- file.path(PROJECT_ROOT, "04_REANALISE_2010_2024")
OUT_TABLES <- file.path(OUT_ROOT, "outputs", "tables")
OUT_FIGURES <- file.path(OUT_ROOT, "outputs", "figures")
OUT_LOGS <- file.path(OUT_ROOT, "outputs", "logs")
for (d in c(OUT_TABLES, OUT_FIGURES, OUT_LOGS)) {
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
}

# ── Reproductibilidade ───────────────────────────────────────────────────────
SEED <- 20261204
set.seed(SEED)
options(
  stringsAsFactors = FALSE,
  encoding = "UTF-8",
  warn = 1,
  timeout = 3600,
  scipen = 999
)

# ── Escopo temporal ──────────────────────────────────────────────────────────
DATE_START <- as.Date("2010-01-01")
DATE_END   <- as.Date("2024-12-31")   # análise principal: sem fallback de 2025
YEARS      <- 2010:2024
PERIOD_LABEL <- "2010-2024"
PANDEMIC_START <- as.Date("2020-03-01")
PANDEMIC_END   <- as.Date("2022-12-31")

# ── Geografia e desfechos ────────────────────────────────────────────────────
MACRORREGIOES <- c(
  "Baia da Ilha Grande", "Baixada Litoranea", "Centro-Sul",
  "Medio Paraiba", "Metropolitana I", "Metropolitana II",
  "Noroeste", "Norte", "Serrana"
)
CEREBRO_OUTCOMES <- c(
  "internacoes_i60_i69", "obitos_i60_i69",
  "internacoes_i60_i64", "obitos_i60_i64",
  "internacoes_i60_i62", "obitos_i60_i62",
  "internacoes_i63", "obitos_i63"
)
EXPOSURES <- c("temp_med", "ur_med")

# ── Especificação DLNM (idêntica à análise original) ─────────────────────────
DLNM_DF_EXP   <- 4
DLNM_DF_LAG   <- 3
DLNM_LAG_MAX  <- 14
DLNM_TIME_DF_PER_YEAR <- 7
DLNM_COMPLEMENTAR_DF  <- 3
DLNM_NW_LAGS  <- 21
DLNM_NW_HAC_ENABLE <- TRUE
DLNM_MMT_ENABLE <- TRUE          # decisão explícita: referência = MMT
DLNM_CEN_REF <- "mmt"
DLNM_PRED_POINTS <- 80
DLNM_PRED_QUANTILES <- c(0.001, 0.999)

# Elegibilidade mínima. Mantemos os 128 modelos para comparabilidade, mas
# sinalizamos células com poucos eventos e não as priorizamos.
MIN_EVENTS_MODEL <- 50
MIN_NONZERO_DAYS <- 30

# Sensibilidade
LAG_SENS_GRID <- c(7, 14, 21)
SENS_OUTCOMES <- c("internacoes_i60_i69", "obitos_i60_i69",
                   "internacoes_i60_i64", "obitos_i60_i64")

# ── Log ──────────────────────────────────────────────────────────────────────
LOG_FILE <- file.path(OUT_LOGS, "reanalise_2010_2024.log")
log_msg <- function(level = "INFO", ...) {
  txt <- paste0(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), " [", level, "] ",
                paste(..., collapse = ""))
  cat(txt, "\n")
  cat(txt, "\n", file = LOG_FILE, append = TRUE)
  invisible(txt)
}

log_msg("INFO", "Configuração carregada")
log_msg("INFO", "PROJECT_ROOT: ", PROJECT_ROOT)
log_msg("INFO", "Período principal: ", PERIOD_LABEL)
log_msg("INFO", "Referência: MMT | HAC: ", DLNM_NW_HAC_ENABLE,
        " | lag_max: ", DLNM_LAG_MAX)
