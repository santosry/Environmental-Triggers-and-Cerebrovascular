# 00_config.R — Configuração global da frente DLNM cardiovascular
# Projeto: Gatilhos ambientais e doenças cardiovasculares no Rio de Janeiro
# Escopo: análise DLNM (2010–2025), 9 macrorregiões de saúde, exposições
# climáticas diárias (temperatura média e umidade relativa média).
#
# Esta frente é deliberadamente separada da frente cerebrovascular:
# - não altera scripts, dados ou resultados de 01_DLNMs_RJ_cerebrovascular;
# - lê os microdados brutos e as séries climáticas/populacionais daquela
# frente em modo SOMENTE LEITURA;
# - grava todos os produtos em 02_DLNMs_RJ_cardiovascular.
#
# Definição epidemiológica adotada:
# Cardiovascular  doenças do aparelho circulatório (CID-10 I00–I99)
# EXCLUINDO o bloco cerebrovascular I60–I69. Assim, não há sobreposição
# com o desfecho da frente 01. Os subgrupos são analisados separadamente.

# Localização do projeto
# Detecta o diretório deste script para funcionar tanto via Rscript quanto
# via source(), sem depender do diretório de trabalho.
.script_file <- local({
  args <- commandArgs(trailingOnly = FALSE)
  hit <- grep("^--file=", args, value = TRUE)
  if (length(hit) > 0) sub("^--file=", "", hit[1]) else NA_character_
})
.env_root <- Sys.getenv("DLNM_PROJECT_ROOT", unset = "")
if (nzchar(.env_root)) {
  PROJECT_ROOT <- normalizePath(.env_root, winslash = "/", mustWork = TRUE)
} else if (!is.na(.script_file) && nzchar(.script_file)) {
  PROJECT_ROOT <- normalizePath(file.path(dirname(.script_file), ".."),
                                winslash = "/", mustWork = TRUE)
} else {
  PROJECT_ROOT <- normalizePath(getwd(), winslash = "/", mustWork = TRUE)
  if (basename(PROJECT_ROOT) == "02_scripts") {
    PROJECT_ROOT <- normalizePath(file.path(PROJECT_ROOT, ".."),
                                  winslash = "/", mustWork = TRUE)
  }
}

MONOREPO_ROOT <- normalizePath(file.path(PROJECT_ROOT, ".."),
                               winslash = "/", mustWork = TRUE)
CEREBRO_ROOT  <- file.path(MONOREPO_ROOT, "01_DLNMs_RJ_cerebrovascular")
ESTUDO_RAS_ROOT <- file.path(MONOREPO_ROOT, "03_estudo_IA_RAS_RJ")

# Semente e opções
SEED <- 20260619
set.seed(SEED)
options(
  stringsAsFactors = FALSE,
  encoding = "UTF-8",
  warn = 1,
  timeout = 1800,
  scipen = 999
)

# Escopo temporal e geográfico
DATE_START <- as.Date("2010-01-01")
DATE_END   <- as.Date("2025-12-31")
YEARS      <- 2010:2025
PERIOD_LABEL <- paste0(min(YEARS), "-", max(YEARS))

MACRORREGIOES <- c(
  "Baia da Ilha Grande", "Baixada Litoranea", "Centro-Sul",
  "Medio Paraiba", "Metropolitana I", "Metropolitana II",
  "Noroeste", "Norte", "Serrana"
)

# Definições CID-10
CID_CEREBRO <- sprintf("I%02d", 60:69)

# Grupos cardiovasculares não cerebrovasculares. A lista cardio_total é
# derivada de I00–I99 menos I60–I69. Os subgrupos são mutuamente exclusivos
# e cobrem todos os códigos I00–I59 e I70–I99.
CARDIO_GRUPOS <- list(
  cardio_I00_I09 = sprintf("I%02d", c(0:2, 5:9)),   # febre reumática / valvopatia reumática
  cardio_I10_I15 = sprintf("I%02d", 10:15),         # doenças hipertensivas
  cardio_I20_I25 = sprintf("I%02d", 20:25),         # doenças isquêmicas do coração
  cardio_I26_I28 = sprintf("I%02d", 26:28),         # cor pulmonale / circulação pulmonar
  cardio_I30_I33 = sprintf("I%02d", 30:33),         # pericardite / endocardite aguda
  cardio_I34_I37 = sprintf("I%02d", 34:37),         # valvopatias não reumáticas
  cardio_I38_I41 = sprintf("I%02d", 38:41),         # endocardite/miocardite em outras doenças
  cardio_I44_I49 = sprintf("I%02d", 44:49),         # arritmias e distúrbios de condução
  cardio_I50     = "I50",                           # insuficiência cardíaca
  cardio_I51_I52 = c("I51", "I52"),                 # complicações e outras doenças cardíacas
  cardio_I70_I79 = sprintf("I%02d", 70:79),         # artérias, arteríolas e capilares
  cardio_I80_I89 = sprintf("I%02d", 80:89),         # veias e vasos linfáticos
  cardio_I95_I99 = sprintf("I%02d", 95:99)          # outras doenças do aparelho circulatório
)

# Ordem de apresentação e rótulos legíveis
CARDIO_LABELS <- c(
  cardio_total   = "Cardiovascular total (I00–I59, I70–I99)",
  cardio_I20_I25 = "Doenças isquêmicas do coração (I20–I25)",
  cardio_I50     = "Insuficiência cardíaca (I50)",
  cardio_I10_I15 = "Doenças hipertensivas (I10–I15)",
  cardio_I44_I49 = "Arritmias e distúrbios de condução (I44–I49)",
  cardio_I70_I79 = "Doenças das artérias/arteríolas/capilares (I70–I79)",
  cardio_I80_I89 = "Doenças das veias e linfáticos (I80–I89)",
  cardio_I00_I09 = "Febre reumática e valvopatias reumáticas (I00–I09)",
  cardio_I26_I28 = "Cor pulmonale e circulação pulmonar (I26–I28)",
  cardio_I30_I33 = "Pericardite/endocardite aguda (I30–I33)",
  cardio_I34_I37 = "Valvopatias não reumáticas (I34–I37)",
  cardio_I38_I41 = "Endocardite/miocardite em outras doenças (I38–I41)",
  cardio_I51_I52 = "Complicações e outras doenças cardíacas (I51–I52)",
  cardio_I95_I99 = "Outras doenças do aparelho circulatório (I95–I99)"
)

# Desfechos primários para modelagem DLNM (todos com contagens verificadas
# na auditoria; subgrupos muito raros são mantidos na base, mas não entram
# automaticamente no conjunto primário).
CARDIO_OUTCOMES_PRIMARY <- c(
  "cardio_total",
  "cardio_I20_I25",
  "cardio_I50",
  "cardio_I10_I15",
  "cardio_I44_I49",
  "cardio_I70_I79",
  "cardio_I80_I89"
)

# Desfechos cerebrovasculares usados na comparação (definições idênticas à
# frente 01). I60–I69  todos; I63  isquêmico; I60–I62  hemorrágico.
CEREBRO_OUTCOMES_COMPARACAO <- c(
  cerebro_total = "I60_I69",
  cerebro_isquemico = "I63",
  cerebro_hemorragico = "I60_I62"
)

# Especificação DLNM (idêntica à frente 01)
DLNM_DF_EXP   <- 4
DLNM_DF_LAG   <- 3
DLNM_LAG_MAX  <- 14
DLNM_TIME_DF_PER_YEAR <- 7
DLNM_COMPLEMENTAR_DF  <- 3
DLNM_NW_LAGS  <- 21
DLNM_NW_HAC_ENABLE <- TRUE
DLNM_MMT_ENABLE <- FALSE  # FALSE = referência P50 (primária); MMT apenas diagnóstico
DLNM_CEN_REF <- if (isTRUE(DLNM_MMT_ENABLE)) "mmt" else "p50"
DLNM_PRED_POINTS <- 80
DLNM_PRED_QUANTILES <- c(0.001, 0.999)

# Regra de elegibilidade para ajuste (evita modelos estruturalmente
# instáveis em células com poucos eventos). Aplicada igualmente aos dois
# grupos na comparação.
MIN_EVENTS_MODEL <- 50
MIN_NONZERO_DAYS <- 30

# Sensibilidade
LAG_SENS_GRID <- c(7, 14, 21)
PANDEMIC_START <- as.Date("2020-03-01")
PANDEMIC_END   <- as.Date("2022-12-31")

# Caminhos de entrada (somente leitura)
PATHS_IN <- list(
  sih_raw       = file.path(CEREBRO_ROOT, "data_raw", "sih"),
  sim_raw       = file.path(CEREBRO_ROOT, "data_raw", "sim"),
  clima_macro   = file.path(CEREBRO_ROOT, "data_processed",
                            "inmet_diario_macrorregiao.csv"),
  clima_macro_rds = file.path(CEREBRO_ROOT, "data_processed",
                              "inmet_diario_macrorregiao.rds"),
  lookup_macro  = file.path(CEREBRO_ROOT, "data_processed",
                            "lookup_municipio_macrorregiao.csv"),
  populacao     = file.path(CEREBRO_ROOT, "data_processed",
                            "populacao_sidra_municipio_rj_2010-2025.csv"),
  cerebro_muni  = file.path(CEREBRO_ROOT, "data_processed",
                            "dataset_dlnm_municipio.rds"),
  cerebro_rr    = file.path(CEREBRO_ROOT, "outputs", "tables",
                            "tabela_rr_dlnm_macrorregiao.csv"),
  cerebro_auc   = file.path(CEREBRO_ROOT, "outputs", "tables",
                            "tabela_auc_rr_dlnm_macrorregiao.csv"),
  cerebro_diag  = file.path(CEREBRO_ROOT, "03_AUDITORIA",
                            "diagnosticos_autocorrelacao_dlnm.csv")
)

# Caminhos de saída
DIRS <- list(
  dados_interim = file.path(PROJECT_ROOT, "01_dados", "intermediarios"),
  dados_proc    = file.path(PROJECT_ROOT, "01_dados", "processados"),
  modelos       = file.path(PROJECT_ROOT, "03_resultados", "modelos"),
  tabelas       = file.path(PROJECT_ROOT, "03_resultados", "tabelas"),
  figuras       = file.path(PROJECT_ROOT, "03_resultados", "figuras"),
  figuras_int   = file.path(PROJECT_ROOT, "03_resultados", "figuras", "interactive"),
  relatorios    = file.path(PROJECT_ROOT, "03_resultados", "relatorios"),
  logs          = file.path(PROJECT_ROOT, "03_resultados", "logs"),
  auditoria     = file.path(PROJECT_ROOT, "04_auditoria"),
  documentacao  = file.path(PROJECT_ROOT, "05_documentacao")
)
for (d in unlist(DIRS, use.names = FALSE)) {
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
}

LOG_FILE <- file.path(DIRS$logs, "pipeline_cardiovascular.log")

# Utilitário de log
log_msg <- function(level = "INFO", ...) {
  txt <- paste0(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), " [", level, "] ",
                paste(..., collapse = ""))
  cat(txt, "\n")
  cat(txt, "\n", file = LOG_FILE, append = TRUE)
  invisible(txt)
}

log_msg("INFO", "Configuração carregada.")
log_msg("INFO", "PROJECT_ROOT: ", PROJECT_ROOT)
log_msg("INFO", "Período: ", PERIOD_LABEL, " | Semente: ", SEED)
log_msg("INFO", "DLNM: df_exp=", DLNM_DF_EXP, ", df_lag=", DLNM_DF_LAG,
        ", lag_max=", DLNM_LAG_MAX, ", HAC=", DLNM_NW_HAC_ENABLE)