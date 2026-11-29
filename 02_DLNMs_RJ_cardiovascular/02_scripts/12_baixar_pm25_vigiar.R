#!/usr/bin/env Rscript
# 12_baixar_pm25_vigiar.R
# Aquisição de PM2.5 do VIGIAR para o Rio de Janeiro.
#
# O pacote vigiar (https://github.com/santosry/vigiar) é usado para conexão,
# validação e download. A API do Power BI limita cada consulta a ~30 mil linhas;
# como df_mensal contém todos os municípios do Brasil, o filtro client-side por
# UF pode não alcançar o RJ. Quando isso ocorre, o script registra a limitação
# e usa a série mensal já extraída e auditada na Frente 01, que veio do mesmo
# dashboard VIGIAR.
#
# Saídas:
# 01_dados/brutos_pm25/ (se o download do vigiar funcionar)
# 01_dados/processados/pm25_macro_mensal.csv
# 04_auditoria/pm25_fonte.csv

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "stringr"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(stringr)
})

log_msg("INFO", "Etapa 11: aquisição de PM2.5 do VIGIAR")

dir_brutos <- file.path(PROJECT_ROOT, "01_dados", "brutos_pm25")
dir.create(dir_brutos, recursive = TRUE, showWarnings = FALSE)

normalizar_macro <- function(x) {
  x <- stringr::str_to_upper(stringr::str_trim(x))
  dplyr::case_when(
    x %in% c("BAIA DA ILHA GRANDE", "BAÍA DA ILHA GRANDE") ~ "Baia da Ilha Grande",
    x %in% c("BAIXADA LITORANEA", "BAIXADA LITORÂNEA") ~ "Baixada Litoranea",
    x == "CENTRO-SUL" ~ "Centro-Sul",
    x %in% c("MEDIO PARAIBA", "MÉDIO PARAÍBA") ~ "Medio Paraiba",
    x == "METROPOLITANA I" ~ "Metropolitana I",
    x == "METROPOLITANA II" ~ "Metropolitana II",
    x == "NOROESTE" ~ "Noroeste",
    x == "NORTE" ~ "Norte",
    x == "SERRANA" ~ "Serrana",
    TRUE ~ x
  )
}

resultado <- NULL
fonte <- NA_character_
detalhe <- NA_character_
versao_vigiar <- NA_character_

if (requireNamespace("vigiar", quietly = TRUE)) {
  versao_vigiar <- as.character(utils::packageVersion("vigiar"))
  log_msg("INFO", "Pacote vigiar disponível: ", versao_vigiar)

  baixado <- tryCatch({
    suppressPackageStartupMessages(library(vigiar))
    vigiar::vigiar_conectar()
    st <- vigiar::vigiar_status()
    if (!isTRUE(st$tables_ok)) stop("Esquema VIGIAR não validado.")
    d <- vigiar::vigiar_baixar_rj("df_mensal", strategy = "year")
    vigiar::vigiar_desconectar()
    d
  }, error = function(e) {
    log_msg("WARN", "Download via vigiar falhou: ", conditionMessage(e))
    try(vigiar::vigiar_desconectar(), silent = TRUE)
    NULL
  })

  if (!is.null(baixado) && nrow(baixado) > 0) {
    log_msg("INFO", "VIGIAR retornou ", nrow(baixado), " linhas para o RJ.")
    saveRDS(baixado, file.path(dir_brutos, "vigiar_df_mensal_rj.rds"))
    write_csv_audit(baixado, file.path(dir_brutos, "vigiar_df_mensal_rj.csv"))

    d <- if (requireNamespace("vigiar", quietly = TRUE)) {
      tryCatch(vigiar::process_pm25(baixado, tipo = "mensal"),
               error = function(e) baixado)
    } else baixado

    # Colunas esperadas: cod_municipio (ou muni), ano, mes, pm25/media
    if (!"cod_municipio" %in% names(d) && "muni" %in% names(d)) {
      d$cod_municipio <- d$muni
    }
    if (!"pm25" %in% names(d) && "Média_pm25" %in% names(d)) {
      d$pm25 <- d$`Média_pm25`
    }
    if (!"pm25" %in% names(d) && "pm25_media" %in% names(d)) {
      d$pm25 <- d$pm25_media
    }

    lookup <- readr::read_csv(PATHS_IN$lookup_macro, show_col_types = FALSE) |>
      dplyr::mutate(ibge6 = normalize_ibge6(ibge6))

    d <- d |>
      dplyr::mutate(cod_municipio = normalize_ibge6(cod_municipio)) |>
      dplyr::left_join(lookup |> dplyr::select(ibge6, macro_regiao),
                       by = c("cod_municipio" = "ibge6")) |>
      dplyr::filter(!is.na(macro_regiao), !is.na(ano), !is.na(mes)) |>
      dplyr::group_by(macro_regiao, ano, mes) |>
      dplyr::summarise(pm25 = mean(pm25, na.rm = TRUE),
                       n_municipios = dplyr::n_distinct(cod_municipio),
                       .groups = "drop")

    if (nrow(d) > 0) {
      resultado <- d
      fonte <- "vigiar (df_mensal)"
      detalhe <- paste0("Download direto via vigiar ", versao_vigiar)
    }
  }
}

if (is.null(resultado)) {
  # Fallback: série mensal já extraída do dashboard VIGIAR na Frente 01.
  fallback <- file.path(
    CEREBRO_ROOT, "02_MP25_RJ_exposicao", "data_processed",
    "mp25_macroregiao_mensal_2010_2025.csv"
  )
  if (!file.exists(fallback)) {
    stop("PM2.5 indisponível: vigiar não retornou RJ e o fallback não existe.")
  }
  log_msg("WARN", "Usando fallback mensal da Frente 01: ", fallback)
  d <- readr::read_delim(fallback, delim = ";", show_col_types = FALSE) |>
    dplyr::rename_with(~stringr::str_to_lower(.x)) |>
    dplyr::transmute(
      macro_regiao = normalizar_macro(.data[["macroregiao"]]),
      ano = as.integer(.data[["ano"]]),
      mes = as.integer(.data[["mes"]]),
      pm25 = as.numeric(.data[["pm25"]]),
      n_municipios = as.integer(.data[["n_municipios"]])
    )
  resultado <- d
  fonte <- "fallback Frente 01 (dashboard VIGIAR)"
  detalhe <- "API Power BI limitou df_mensal a 30 mil linhas; filtro client-side não alcançou o RJ."
}

resultado <- resultado |>
  dplyr::filter(ano %in% YEARS) |>
  dplyr::mutate(pm25 = as.numeric(pm25)) |>
  dplyr::arrange(macro_regiao, ano, mes)

stopifnot(
  all(resultado$macro_regiao %in% MACRORREGIOES),
  all(resultado$pm25 > 0 | is.na(resultado$pm25)),
  nrow(resultado) > 0
)

write_csv_audit(resultado,
                file.path(DIRS$dados_proc, "pm25_macro_mensal.csv"))

auditoria <- resultado |>
  dplyr::group_by(macro_regiao) |>
  dplyr::summarise(
    meses = dplyr::n(),
    ano_min = min(ano), ano_max = max(ano),
    pm25_medio = mean(pm25, na.rm = TRUE),
    pm25_min = min(pm25, na.rm = TRUE),
    pm25_max = max(pm25, na.rm = TRUE),
    n_ausentes = sum(is.na(pm25)),
    .groups = "drop"
  ) |>
  dplyr::mutate(fonte = fonte, detalhe = detalhe,
                versao_vigiar = versao_vigiar, .before = 1)

write_csv_audit(auditoria, file.path(DIRS$auditoria, "pm25_fonte.csv"))

log_msg("INFO", "PM2.5 mensal salvo em 01_dados/processados/pm25_macro_mensal.csv")
log_msg("INFO", "Fonte: ", fonte)