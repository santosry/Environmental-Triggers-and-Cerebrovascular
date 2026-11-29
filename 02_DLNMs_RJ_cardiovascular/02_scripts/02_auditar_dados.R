#!/usr/bin/env Rscript
# 02_auditar_dados.R — Auditoria e extração dos eventos cardiovasculares
# Objetivo:
# 1. Ler os microdados brutos do SIH-RD e do SIM-DO já baixados (frente 01,
# somente leitura).
# 2. Identificar todos os eventos com CID-10 I00–I99, separando o bloco
# cerebrovascular I60–I69 (NÃO incluído no desfecho cardiovascular).
# 3. Mapear município de residência → macrorregião de saúde.
# 4. Auditar cobertura temporal, qualidade, contagens e elegibilidade.
# 5. Salvar uma base intermediária de eventos para as etapas seguintes.
#
# Entradas:
# ../01_DLNMs_RJ_cerebrovascular/data_raw/sih/*.rds
# ../01_DLNMs_RJ_cerebrovascular/data_raw/sim/sim_do_rj_year_*.rds
# ../01_DLNMs_RJ_cerebrovascular/data_processed/lookup_municipio_macrorregiao.csv
#
# Saídas:
# 01_dados/intermediarios/eventos_sih_cardio.rds
# 01_dados/intermediarios/eventos_sim_cardio.rds
# 04_auditoria/*.csv
#
# Cache: se as bases intermediárias existirem e REBUILD_AUDIT ! "true",
# a leitura pesada dos microdados é evitada.

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "lubridate", "tibble", "purrr",
                 "stringr", "tidyr"))

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(lubridate)
  library(tibble)
  library(purrr)
  library(stringr)
  library(tidyr)
})

log_msg("INFO", "ETAPA 1: AUDITORIA DOS DADOS CARDIOVASCULARES ")

REBUILD_AUDIT <- tolower(Sys.getenv("REBUILD_AUDIT", unset = "false")) %in%
  c("1", "true", "sim", "yes")

sih_cache <- file.path(DIRS$dados_interim, "eventos_sih_cardio.rds")
sim_cache <- file.path(DIRS$dados_interim, "eventos_sim_cardio.rds")
qual_cache <- file.path(DIRS$dados_interim, "qualidade_arquivos_brutos.rds")

# Lookup municipal
lookup <- readr::read_csv(PATHS_IN$lookup_macro, show_col_types = FALSE) |>
  mutate(ibge6 = normalize_ibge6(ibge6))
stopifnot(nrow(lookup) == 92, !anyDuplicated(lookup$ibge6))

# Arquivos brutos
sih_files <- sort(list.files(PATHS_IN$sih_raw, "\\.rds$", full.names = TRUE))
sim_files <- sort(list.files(PATHS_IN$sim_raw,
                             "^sim_do_rj_year_\\d{4}\\.rds$", full.names = TRUE))
if (length(sih_files) == 0) stop("Nenhum arquivo SIH encontrado.")
if (length(sim_files) == 0) stop("Nenhum arquivo SIM anual encontrado.")
log_msg("INFO", "Arquivos SIH: ", length(sih_files),
        " | Arquivos SIM anuais: ", length(sim_files))

use_cache <- !REBUILD_AUDIT && file.exists(sih_cache) &&
  file.exists(sim_cache)

if (use_cache) {
  log_msg("INFO", "Carregando bases intermediárias em cache (REBUILD_AUDIT=false).")
  sih <- readRDS(sih_cache)
  sim <- readRDS(sim_cache)
  qualidade_total <- if (file.exists(qual_cache)) {
    readRDS(qual_cache)
  } else {
    log_msg("WARN", "Cache de qualidade ausente; tabela detalhada será omitida.")
    tibble::tibble()
  }
} else {
# Processar SIH
  qualidade <- vector("list", length(sih_files))
  sih_eventos <- vector("list", length(sih_files))

  for (i in seq_along(sih_files)) {
    f <- sih_files[i]
    x <- readRDS(f)
    n_raw <- nrow(x)

    cid <- cid3(x$DIAG_PRINC)
    mun <- normalize_ibge6(x$MUNIC_RES)
    dt <- parse_date_sih(x$DT_INTER)
    grupo <- group_cardiovascular(cid)

    keep <- !is.na(grupo) & !is.na(dt) & dt >= DATE_START & dt <= DATE_END &
      !is.na(mun) & startsWith(mun, "33")

    d <- tibble::tibble(
      fonte = "SIH",
      data = dt[keep],
      ano = as.integer(format(dt[keep], "%Y")),
      mes = as.integer(format(dt[keep], "%m")),
      ibge6 = mun[keep],
      cid3 = cid[keep],
      grupo = grupo[keep],
      obito_hosp = suppressWarnings(
        as.integer(as.character(x$MORTE[keep]) %in% c("1", "Sim", "sim"))
      ),
      arquivo = basename(f)
    )
    d$macro_regiao <- lookup$macro_regiao[match(d$ibge6, lookup$ibge6)]
    d <- d[!is.na(d$macro_regiao), ]

    sih_eventos[[i]] <- d
    qualidade[[i]] <- tibble::tibble(
      arquivo = basename(f), fonte = "SIH", n_bruto = n_raw,
      n_cid_i00_i99 = sum(!is.na(grupo)),
      n_fora_rj = sum(!is.na(grupo) & !is.na(mun) &
                        !startsWith(mun, "33")),
      n_data_ausente = sum(!is.na(grupo) & is.na(dt)),
      n_data_fora_periodo = sum(!is.na(grupo) & !is.na(dt) &
                                  (dt < DATE_START | dt > DATE_END)),
      n_municipio_invalido = sum(!is.na(grupo) & is.na(mun)),
      n_incluidos = nrow(d)
    )

    if (i %% 20 == 0 || i == length(sih_files)) {
      log_msg("INFO", "SIH ", i, "/", length(sih_files), " processado")
    }
  }

  sih <- dplyr::bind_rows(sih_eventos)
  qualidade_sih <- dplyr::bind_rows(qualidade)
  rm(sih_eventos, qualidade); gc()
  log_msg("INFO", "Eventos SIH incluídos: ", format(nrow(sih), big.mark = " "))

# Processar SIM
  sim_eventos <- vector("list", length(sim_files))
  qualidade_sim <- vector("list", length(sim_files))

  for (i in seq_along(sim_files)) {
    f <- sim_files[i]
    x <- readRDS(f)
    n_raw <- nrow(x)

    cid <- cid3(x$CAUSABAS)
    mun <- normalize_ibge6(x$CODMUNRES)
    dt <- parse_date_sim(x$DTOBITO)
    grupo <- group_cardiovascular(cid)

    keep <- !is.na(grupo) & !is.na(dt) & dt >= DATE_START & dt <= DATE_END &
      !is.na(mun) & startsWith(mun, "33")

    d <- tibble::tibble(
      fonte = "SIM",
      data = dt[keep],
      ano = as.integer(format(dt[keep], "%Y")),
      mes = as.integer(format(dt[keep], "%m")),
      ibge6 = mun[keep],
      cid3 = cid[keep],
      grupo = grupo[keep],
      obito_hosp = NA_integer_,
      arquivo = basename(f)
    )
    d$macro_regiao <- lookup$macro_regiao[match(d$ibge6, lookup$ibge6)]
    d <- d[!is.na(d$macro_regiao), ]

    sim_eventos[[i]] <- d
    qualidade_sim[[i]] <- tibble::tibble(
      arquivo = basename(f), fonte = "SIM", n_bruto = n_raw,
      n_cid_i00_i99 = sum(!is.na(grupo)),
      n_fora_rj = sum(!is.na(grupo) & !is.na(mun) &
                        !startsWith(mun, "33")),
      n_data_ausente = sum(!is.na(grupo) & is.na(dt)),
      n_data_fora_periodo = sum(!is.na(grupo) & !is.na(dt) &
                                  (dt < DATE_START | dt > DATE_END)),
      n_municipio_invalido = sum(!is.na(grupo) & is.na(mun)),
      n_incluidos = nrow(d)
    )
    log_msg("INFO", "SIM ", basename(f), ": ", nrow(d), " eventos incluídos")
  }

  sim <- dplyr::bind_rows(sim_eventos)
  qualidade_total <- dplyr::bind_rows(qualidade_sih, qualidade_sim)
  rm(sim_eventos, qualidade_sim, qualidade_sih); gc()
  log_msg("INFO", "Eventos SIM incluídos: ", format(nrow(sim), big.mark = " "))

  save_rds_audit(qualidade_total, qual_cache)
  save_rds_audit(sih, sih_cache)
  save_rds_audit(sim, sim_cache)
}

# Definição dos grupos
definicao <- tibble::tibble(
  grupo = c(names(CARDIO_GRUPOS), "cardio_total", "cerebrovascular"),
  rotulo = c(unname(CARDIO_LABELS[names(CARDIO_GRUPOS)]),
             CARDIO_LABELS[["cardio_total"]],
             "Cerebrovascular (I60–I69; referência, não incluído no total)"),
  cids = c(
    vapply(CARDIO_GRUPOS, function(z) {
      r <- range(z); paste(r[1], r[2], sep = "–")
    }, character(1)),
    "I00–I59 + I70–I99",
    "I60–I69"
  )
)
write_csv_audit(definicao, file.path(DIRS$auditoria,
                                     "definicao_grupos_cardiovascular.csv"))

# Contagens agregadas (apenas grupos cardiovasculares)
contagem_sih <- sih |>
  filter(grupo %in% names(CARDIO_GRUPOS)) |>
  group_by(grupo) |>
  summarise(
    internacoes = n(),
    obitos_hospitalares_sih = sum(obito_hosp, na.rm = TRUE),
    municipios = n_distinct(ibge6),
    macrorregioes = n_distinct(macro_regiao),
    primeiro_dia = min(data), ultimo_dia = max(data),
    .groups = "drop"
  )

contagem_sim <- sim |>
  filter(grupo %in% names(CARDIO_GRUPOS)) |>
  group_by(grupo) |>
  summarise(
    obitos_sim = n(),
    municipios = n_distinct(ibge6),
    macrorregioes = n_distinct(macro_regiao),
    primeiro_dia = min(data), ultimo_dia = max(data),
    .groups = "drop"
  )

contagem <- full_join(contagem_sih, contagem_sim, by = "grupo",
                      suffix = c("_sih", "_sim")) |>
  mutate(
    grupo = factor(grupo, levels = names(CARDIO_LABELS)),
    rotulo = CARDIO_LABELS[as.character(grupo)]
  ) |>
  arrange(grupo)

write_csv_audit(contagem, file.path(DIRS$auditoria,
                                    "contagens_cardiovascular_por_grupo.csv"))

contagem_ano_sih <- sih |>
  filter(grupo %in% names(CARDIO_GRUPOS)) |>
  group_by(grupo, ano) |>
  summarise(internacoes = n(),
            obitos_hospitalares_sih = sum(obito_hosp, na.rm = TRUE),
            .groups = "drop")
contagem_ano_sim <- sim |>
  filter(grupo %in% names(CARDIO_GRUPOS)) |>
  group_by(grupo, ano) |>
  summarise(obitos_sim = n(), .groups = "drop")
contagem_ano <- full_join(contagem_ano_sih, contagem_ano_sim,
                          by = c("grupo", "ano")) |>
  arrange(grupo, ano)
write_csv_audit(contagem_ano, file.path(DIRS$auditoria,
                                        "contagens_cardiovascular_por_ano.csv"))

# Contagens diárias por grupo/macro
anos_sim <- sort(unique(sim$ano))

grade_diaria <- tidyr::expand_grid(
  data = seq.Date(DATE_START, DATE_END, by = "day"),
  macro_regiao = MACRORREGIOES,
  grupo = names(CARDIO_GRUPOS)
)

diario_sih <- grade_diaria |>
  left_join(
    sih |>
      filter(grupo %in% names(CARDIO_GRUPOS)) |>
      count(data, macro_regiao, grupo, name = "internacoes"),
    by = c("data", "macro_regiao", "grupo")
  ) |>
  mutate(internacoes = tidyr::replace_na(internacoes, 0L))

diario_sim <- grade_diaria |>
  left_join(
    sim |>
      filter(grupo %in% names(CARDIO_GRUPOS)) |>
      count(data, macro_regiao, grupo, name = "obitos_sim"),
    by = c("data", "macro_regiao", "grupo")
  ) |>
  mutate(obitos_sim = tidyr::replace_na(obitos_sim, 0L))

diario_sih_obitos <- grade_diaria |>
  left_join(
    sih |>
      filter(grupo %in% names(CARDIO_GRUPOS), obito_hosp == 1L) |>
      count(data, macro_regiao, grupo, name = "obitos_sih"),
    by = c("data", "macro_regiao", "grupo")
  ) |>
  mutate(obitos_sih = tidyr::replace_na(obitos_sih, 0L))

diario <- diario_sih |>
  left_join(diario_sim, by = c("data", "macro_regiao", "grupo")) |>
  left_join(diario_sih_obitos, by = c("data", "macro_regiao", "grupo")) |>
  mutate(
    internacoes = tidyr::replace_na(internacoes, 0L),
    obitos_sim = tidyr::replace_na(obitos_sim, 0L),
    obitos_sih = tidyr::replace_na(obitos_sih, 0L),
    ano = lubridate::year(data),
    obitos = dplyr::if_else(ano %in% anos_sim, obitos_sim, obitos_sih),
    fonte_obitos = dplyr::if_else(ano %in% anos_sim, "SIM",
                                  "SIH (fallback 2025)")
  ) |>
  arrange(grupo, macro_regiao, data)

write_csv_audit(
  tibble::tibble(anos_com_sim = paste(anos_sim, collapse = ", "),
                 anos_com_fallback_sih = paste(setdiff(YEARS, anos_sim),
                                               collapse = ", ")),
  file.path(DIRS$auditoria, "cobertura_sim_por_ano.csv")
)

# Resumo por grupo/macro
resumo_macro <- diario |>
  group_by(grupo, macro_regiao) |>
  summarise(
    n_internacoes = sum(internacoes),
    dias_com_internacao = sum(internacoes > 0),
    max_internacoes_dia = max(internacoes),
    media_internacoes_dia = mean(internacoes),
    pct_dias_zero_internacao = 100 * mean(internacoes == 0),
    n_obitos = sum(obitos),
    dias_com_obito = sum(obitos > 0),
    max_obitos_dia = max(obitos),
    media_obitos_dia = mean(obitos),
    pct_dias_zero_obito = 100 * mean(obitos == 0),
    .groups = "drop"
  ) |>
  mutate(
    elegivel_internacoes = n_internacoes >= MIN_EVENTS_MODEL &
      dias_com_internacao >= MIN_NONZERO_DAYS,
    elegivel_obitos = n_obitos >= MIN_EVENTS_MODEL &
      dias_com_obito >= MIN_NONZERO_DAYS,
    rotulo = CARDIO_LABELS[grupo]
  ) |>
  arrange(grupo, macro_regiao)

write_csv_audit(resumo_macro, file.path(DIRS$auditoria,
                                        "resumo_elegibilidade_por_grupo_macro.csv"))

# Resumo estadual por grupo
resumo_estadual <- diario |>
  group_by(grupo) |>
  summarise(
    n_internacoes = sum(internacoes),
    n_obitos = sum(obitos),
    dias_com_internacao = sum(internacoes > 0),
    dias_com_obito = sum(obitos > 0),
    max_internacoes_dia = max(internacoes),
    max_obitos_dia = max(obitos),
    .groups = "drop"
  ) |>
  mutate(
    rotulo = CARDIO_LABELS[grupo],
    elegivel_internacoes = n_internacoes >= MIN_EVENTS_MODEL,
    elegivel_obitos = n_obitos >= MIN_EVENTS_MODEL
  ) |>
  arrange(desc(n_internacoes))
write_csv_audit(resumo_estadual, file.path(DIRS$auditoria,
                                           "resumo_elegibilidade_estadual.csv"))

# Qualidade e cobertura
if (nrow(qualidade_total) > 0) {
  write_csv_audit(qualidade_total, file.path(DIRS$auditoria,
                                             "qualidade_arquivos_brutos.csv"))

  cobertura_ano <- qualidade_total |>
    mutate(ano = as.integer(str_extract(arquivo, "\\d{4}"))) |>
    group_by(ano, fonte) |>
    summarise(arquivos = n(), registros_incluidos = sum(n_incluidos),
              .groups = "drop") |>
    tidyr::pivot_wider(names_from = fonte,
                       values_from = c(arquivos, registros_incluidos),
                       values_fill = 0) |>
    arrange(ano)
  write_csv_audit(cobertura_ano, file.path(DIRS$auditoria,
                                           "cobertura_temporal_por_ano.csv"))
} else {
  log_msg("WARN", "Tabela detalhada de qualidade não disponível neste run.")
}

mun_sem_macro <- bind_rows(sih |> distinct(ibge6), sim |> distinct(ibge6)) |>
  distinct(ibge6) |>
  filter(!ibge6 %in% lookup$ibge6)
write_csv_audit(mun_sem_macro, file.path(DIRS$auditoria,
                                         "municipios_sem_macrorregiao.csv"))

check <- tibble::tibble(
  item = c(
    "municipios_no_lookup", "macrorregioes_no_lookup",
    "eventos_sih_totais", "eventos_sim_totais",
    "sim_2025_ausente", "eventos_cerebrovascular_referencia",
    "municipios_sem_macro"
  ),
  valor = c(
    nrow(lookup), n_distinct(lookup$macro_regiao),
    nrow(sih), nrow(sim), as.integer(!2025 %in% anos_sim),
    sum(sih$grupo == "cerebrovascular"),
    nrow(mun_sem_macro)
  )
)
write_csv_audit(check, file.path(DIRS$auditoria, "checagens_auditoria.csv"))

log_msg("INFO", "Auditoria concluída. Tabelas em: ", DIRS$auditoria)
log_msg("INFO", "Bases intermediárias em: ", DIRS$dados_interim)