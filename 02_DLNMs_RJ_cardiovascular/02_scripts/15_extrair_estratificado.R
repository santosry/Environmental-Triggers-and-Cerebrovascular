#!/usr/bin/env Rscript
# 15_extrair_estratificado.R — extrai contagens diárias estratificadas por
# sexo, faixa etária e raça/cor a partir dos microdados brutos do SIH e SIM.
#
# Este script NÃO altera a base principal. Ele cria produtos auxiliares para
# análise estratificada de sensibilidade:
#   01_dados/processados/estratificado_sih.csv
#   01_dados/processados/estratificado_sim.csv
#   04_auditoria/auditoria_estratificacao.csv
#
# CIDs: I00–I99; cardiovascular = I00–I59 + I70–I99; cerebrovascular = I60–I69.
# Sexo SIH: 1 = masculino, 2/3 = feminino. Sexo SIM: 1 = masculino, 2 = feminino.
# Raça/cor SIH: 01 branca, 02 preta, 03 parda, 04 amarela, 05 indígena, 99 ignorado.
# Raça/cor SIM: 1 branca, 2 preta, 3 amarela, 4 parda, 5 indígena.

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "lubridate", "tibble", "purrr", "stringr"))

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(lubridate)
  library(tibble)
  library(purrr)
  library(stringr)
})

log_msg("INFO", "ETAPA 15: EXTRAÇÃO ESTRATIFICADA POR SEXO, IDADE E RAÇA/COR ")

lookup <- readr::read_csv(PATHS_IN$lookup_macro, show_col_types = FALSE) |>
  mutate(ibge6 = normalize_ibge6(ibge6))
stopifnot(nrow(lookup) == 92, !anyDuplicated(lookup$ibge6))

sih_files <- sort(list.files(PATHS_IN$sih_raw, "\\.rds$", full.names = TRUE))
sim_files <- sort(list.files(PATHS_IN$sim_raw, "^sim_do_rj_year_\\d{4}\\.rds$", full.names = TRUE))
if (length(sih_files) == 0 || length(sim_files) == 0) {
  stop("Arquivos brutos SIH/SIM não encontrados.")
}

# ---------------------------------------------------------------------------
# Auxiliares de codificação
# ---------------------------------------------------------------------------
sexo_sih <- function(x) {
  x <- as.character(x)
  dplyr::case_when(
    x == "1" ~ "Masculino",
    x %in% c("2", "3") ~ "Feminino",
    TRUE ~ NA_character_
  )
}
sexo_sim <- function(x) {
  x <- as.character(x)
  dplyr::case_when(
    x == "1" ~ "Masculino",
    x == "2" ~ "Feminino",
    TRUE ~ NA_character_
  )
}
raca_sih <- function(x) {
  x <- sprintf("%02d", suppressWarnings(as.integer(as.character(x))))
  dplyr::case_when(
    x == "01" ~ "Branca",
    x == "02" ~ "Preta",
    x == "03" ~ "Parda",
    x %in% c("04", "05") ~ "Amarela/indígena",
    TRUE ~ "Ignorado"
  )
}
raca_sim <- function(x) {
  x <- as.character(x)
  dplyr::case_when(
    x == "1" ~ "Branca",
    x == "2" ~ "Preta",
    x == "4" ~ "Parda",
    x %in% c("3", "5") ~ "Amarela/indígena",
    TRUE ~ "Ignorado"
  )
}
idade_sih_anos <- function(idade, cod_idade) {
  idade <- suppressWarnings(as.numeric(as.character(idade)))
  cod <- as.character(cod_idade)
  dplyr::case_when(
    cod == "1" ~ idade / (24 * 365),
    cod == "2" ~ idade / 365,
    cod == "3" ~ idade / 12,
    cod == "4" ~ idade,
    cod == "5" ~ 100,
    TRUE ~ NA_real_
  )
}
idade_sim_anos <- function(idade) {
  x <- as.character(idade)
  x[!nzchar(x) | is.na(x) | x %in% c("000", "999")] <- NA_character_
  cod <- substr(x, 1, 1)
  val <- suppressWarnings(as.numeric(substr(x, 2, 3)))
  dplyr::case_when(
    cod == "0" ~ val / (60 * 24 * 365),
    cod == "1" ~ val / (24 * 365),
    cod == "2" ~ val / 365,
    cod == "3" ~ val / 12,
    cod == "4" ~ val,
    cod == "5" ~ 100,
    TRUE ~ NA_real_
  )
}
faixa_etaria <- function(idade_anos) {
  cut(
    idade_anos,
    breaks = c(-Inf, 40, 60, 80, Inf),
    labels = c("0-39", "40-59", "60-79", "80+"),
    right = FALSE
  ) |> as.character()
}
dominio_grupo <- function(grupo) {
  dplyr::case_when(
    grupo == "cerebrovascular" ~ "cerebrovascular",
    stringr::str_starts(grupo, "cardio_") ~ "cardiovascular",
    TRUE ~ NA_character_
  )
}

# ---------------------------------------------------------------------------
# SIH
# ---------------------------------------------------------------------------
log_msg("INFO", "Lendo SIH: ", length(sih_files), " arquivos")
sih_list <- vector("list", length(sih_files))
sih_audit <- vector("list", length(sih_files))

for (i in seq_along(sih_files)) {
  x <- readRDS(sih_files[i])
  cid <- cid3(x$DIAG_PRINC)
  grupo <- group_cardiovascular(cid)
  dat <- parse_date_sih(x$DT_INTER)
  mun <- normalize_ibge6(x$MUNIC_RES)
  keep <- !is.na(grupo) & !is.na(dat) & dat >= DATE_START & dat <= DATE_END &
    !is.na(mun) & startsWith(mun, "33")

  d <- tibble::tibble(
    data = dat[keep],
    ibge6 = mun[keep],
    grupo = grupo[keep],
    obito_hosp = suppressWarnings(as.integer(as.character(x$MORTE[keep]) %in% c("1", "Sim", "sim"))),
    sexo = sexo_sih(x$SEXO[keep]),
    idade_anos = idade_sih_anos(x$IDADE[keep], x$COD_IDADE[keep]),
    raca = raca_sih(x$RACA_COR[keep])
  )
  d$macro_regiao <- lookup$macro_regiao[match(d$ibge6, lookup$ibge6)]
  d <- d[!is.na(d$macro_regiao), ]
  d$dominio <- dominio_grupo(d$grupo)
  d$faixa_etaria <- faixa_etaria(d$idade_anos)

  sih_list[[i]] <- d |>
    dplyr::filter(!is.na(dominio)) |>
    dplyr::count(data, macro_regiao, dominio, sexo, faixa_etaria, raca,
                 obito_hosp, name = "n")

  sih_audit[[i]] <- tibble::tibble(
    fonte = "SIH",
    arquivo = basename(sih_files[i]),
    n_eventos = nrow(d),
    n_sexo_ignorado = sum(is.na(d$sexo)),
    n_idade_ignorada = sum(is.na(d$idade_anos)),
    n_raca_ignorada = sum(is.na(d$raca) | d$raca == "Ignorado"),
    n_macro_ignorada = sum(is.na(d$macro_regiao))
  )
  if (i %% 20 == 0 || i == length(sih_files)) {
    log_msg("INFO", "SIH ", i, "/", length(sih_files))
  }
}

sih_estrat <- dplyr::bind_rows(sih_list)
sih_audit <- dplyr::bind_rows(sih_audit)
rm(sih_list); gc()

# ---------------------------------------------------------------------------
# SIM
# ---------------------------------------------------------------------------
log_msg("INFO", "Lendo SIM: ", length(sim_files), " arquivos")
sim_list <- vector("list", length(sim_files))
sim_audit <- vector("list", length(sim_files))

for (i in seq_along(sim_files)) {
  x <- readRDS(sim_files[i])
  cid <- cid3(x$CAUSABAS)
  grupo <- group_cardiovascular(cid)
  dat <- parse_date_sim(x$DTOBITO)
  mun <- normalize_ibge6(x$CODMUNRES)
  keep <- !is.na(grupo) & !is.na(dat) & dat >= DATE_START & dat <= DATE_END &
    !is.na(mun) & startsWith(mun, "33")

  d <- tibble::tibble(
    data = dat[keep],
    ibge6 = mun[keep],
    grupo = grupo[keep],
    sexo = sexo_sim(x$SEXO[keep]),
    idade_anos = idade_sim_anos(x$IDADE[keep]),
    raca = raca_sim(x$RACACOR[keep])
  )
  d$macro_regiao <- lookup$macro_regiao[match(d$ibge6, lookup$ibge6)]
  d <- d[!is.na(d$macro_regiao), ]
  d$dominio <- dominio_grupo(d$grupo)
  d$faixa_etaria <- faixa_etaria(d$idade_anos)

  sim_list[[i]] <- d |>
    dplyr::filter(!is.na(dominio)) |>
    dplyr::count(data, macro_regiao, dominio, sexo, faixa_etaria, raca,
                 name = "n")

  sim_audit[[i]] <- tibble::tibble(
    fonte = "SIM",
    arquivo = basename(sim_files[i]),
    n_eventos = nrow(d),
    n_sexo_ignorado = sum(is.na(d$sexo)),
    n_idade_ignorada = sum(is.na(d$idade_anos)),
    n_raca_ignorada = sum(is.na(d$raca) | d$raca == "Ignorado"),
    n_macro_ignorada = sum(is.na(d$macro_regiao))
  )
  log_msg("INFO", "SIM ", basename(sim_files[i]), ": ", nrow(d), " eventos")
}

sim_estrat <- dplyr::bind_rows(sim_list)
sim_audit <- dplyr::bind_rows(sim_audit)
rm(sim_list); gc()

# ---------------------------------------------------------------------------
# Salvar e validar contra os totais principais
# ---------------------------------------------------------------------------
readr::write_csv(sih_estrat, file.path(DIRS$dados_proc, "estratificado_sih.csv"))
readr::write_csv(sim_estrat, file.path(DIRS$dados_proc, "estratificado_sim.csv"))

audit <- dplyr::bind_rows(sih_audit, sim_audit)
readr::write_csv(audit, file.path(DIRS$auditoria, "auditoria_estratificacao.csv"))

validacao <- tibble::tibble(
  fonte = c("SIH", "SIH", "SIM", "SIM"),
  dominio = c("cardiovascular", "cerebrovascular", "cardiovascular", "cerebrovascular"),
  n = c(
    sum(sih_estrat$n[sih_estrat$dominio == "cardiovascular"]),
    sum(sih_estrat$n[sih_estrat$dominio == "cerebrovascular"]),
    sum(sim_estrat$n[sim_estrat$dominio == "cardiovascular"]),
    sum(sim_estrat$n[sim_estrat$dominio == "cerebrovascular"])
  )
)
readr::write_csv(validacao, file.path(DIRS$auditoria, "validacao_estratificacao.csv"))

log_msg("INFO", "SIH estratificado: ", nrow(sih_estrat), " linhas")
log_msg("INFO", "SIM estratificado: ", nrow(sim_estrat), " linhas")
log_msg("INFO", "Totais SIH/SIM por domínio:")
print(validacao)
log_msg("INFO", "FIM DA EXTRAÇÃO ESTRATIFICADA")
