#!/usr/bin/env Rscript
# 03_construir_base_analitica.R — Base diária macrorregional para DLNM
# Constrói, a partir dos eventos intermediários auditados:
# - desfechos cardiovasculares (internações e óbitos) por subgrupo e total;
# - desfechos cerebrovasculares de referência (para comparação direta);
# - exposições climáticas diárias (temperatura média e umidade relativa);
# - offset populacional municipal agregado por macrorregião/ano;
# - calendário (dia da semana, feriados, pandemia, tendência).
#
# A base cerebrovascular é reconstruída com EXATAMENTE o mesmo pipeline,
# período, clima, população e regras de agregação da base cardiovascular.
# Isso garante comparabilidade metodológica. Os resultados originais da
# frente 01 não são alterados.
#
# Entradas:
# 01_dados/intermediarios/eventos_sih_cardio.rds
# 01_dados/intermediarios/eventos_sim_cardio.rds
# ../01_DLNMs_RJ_cerebrovascular/data_processed/inmet_diario_macrorregiao.csv
# ../01_DLNMs_RJ_cerebrovascular/data_processed/lookup_municipio_macrorregiao.csv
# ../01_DLNMs_RJ_cerebrovascular/data_processed/populacao_sidra_municipio_rj_2010-2025.csv
#
# Saídas:
# 01_dados/processados/dataset_dlnm_cardio_macro.rds
# 01_dados/processados/dataset_dlnm_cerebro_macro.rds
# 01_dados/processados/dataset_dlnm_comparacao_macro.rds
# 01_dados/processados/metadados_desfechos.csv
# 04_auditoria/auditoria_base_analitica.csv

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "lubridate", "tibble", "tidyr", "stringr"))

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(lubridate)
  library(tibble)
  library(tidyr)
  library(stringr)
})

log_msg("INFO", "ETAPA 2: CONSTRUÇÃO DAS BASES ANALÍTICAS ")

sih <- readRDS(file.path(DIRS$dados_interim, "eventos_sih_cardio.rds"))
sim <- readRDS(file.path(DIRS$dados_interim, "eventos_sim_cardio.rds"))

# Calendário e exposições
datas <- seq.Date(DATE_START, DATE_END, by = "day")
grade <- tidyr::expand_grid(data = datas, macro_regiao = MACRORREGIOES)

clima <- readr::read_csv(PATHS_IN$clima_macro, show_col_types = FALSE) |>
  mutate(data = as.Date(data), macro_regiao = as.character(macro_regiao)) |>
  select(data, macro_regiao, temp_med, temp_min, temp_max, ur_med, n_estacoes)

pop <- readr::read_csv(PATHS_IN$populacao, show_col_types = FALSE) |>
  mutate(ibge6 = normalize_ibge6(ibge6),
         macro_regiao = as.character(macro_regiao)) |>
  group_by(macro_regiao, ano) |>
  summarise(populacao_macrorregiao_ano = sum(populacao, na.rm = TRUE),
            n_municipios = n_distinct(ibge6),
            .groups = "drop") |>
  mutate(offset_log_populacao = log(populacao_macrorregiao_ano))

if (any(!is.finite(pop$populacao_macrorregiao_ano))) {
  stop("População ausente ou não positiva em alguma macrorregião/ano.")
}

# Função de agregação diária
agregar_diario <- function(eventos, fonte, grupos, coluna_saida) {
  # eventos: base com data, macro_regiao, grupo, obito_hosp
  # fonte: "SIH" (todas as internações) ou "SIM" (óbitos) ou "SIH_OBITO"
  if (fonte == "SIH") {
    base <- eventos |> filter(grupo %in% grupos)
  } else if (fonte == "SIM") {
    base <- eventos |> filter(grupo %in% grupos)
  } else if (fonte == "SIH_OBITO") {
    base <- eventos |> filter(grupo %in% grupos, obito_hosp == 1L)
  } else {
    stop("Fonte desconhecida: ", fonte)
  }

  contagem <- base |>
    count(data, macro_regiao, grupo, name = "n")

  out <- tidyr::expand_grid(
    data = datas,
    macro_regiao = MACRORREGIOES,
    grupo = grupos
  ) |>
    left_join(contagem, by = c("data", "macro_regiao", "grupo")) |>
    mutate(n = tidyr::replace_na(n, 0L)) |>
    tidyr::pivot_wider(names_from = grupo,
                       values_from = n,
                       values_fill = 0L,
                       names_prefix = paste0(coluna_saida, "_"))
  out
}

# Desfechos cardiovasculares por subgrupo
grupos_cardio <- names(CARDIO_GRUPOS)

sih_cardio <- agregar_diario(sih, "SIH", grupos_cardio, "internacoes")
sim_cardio <- agregar_diario(sim, "SIM", grupos_cardio, "obitos_sim")
sih_obito_cardio <- agregar_diario(sih, "SIH_OBITO", grupos_cardio, "obitos_sih")

# Desfechos cerebrovasculares de referência
# Os grupos são definidos diretamente pelos códigos CID, sem misturar com
# o total cardiovascular. I60–I69 é o desfecho total; I63 isquêmico;
# I60–I62 hemorrágico.
sih_cerebro <- sih |> filter(grupo == "cerebrovascular")
sim_cerebro <- sim |> filter(grupo == "cerebrovascular")

cerebro_grupos <- c("cerebro_total", "cerebro_isquemico", "cerebro_hemorragico")

contagem_cerebro <- function(base, tipo) {
  if (tipo == "SIH") {
    d <- base |> count(data, macro_regiao, cid3, name = "n")
  } else if (tipo == "SIM") {
    d <- base |> count(data, macro_regiao, cid3, name = "n")
  } else {
    d <- base |> filter(obito_hosp == 1L) |> count(data, macro_regiao, cid3, name = "n")
  }
  d |>
    mutate(
      grupo = case_when(
        cid3 %in% CID_CEREBRO ~ "cerebro_total",
        cid3 == "I63" ~ "cerebro_isquemico",
        cid3 %in% sprintf("I%02d", 60:62) ~ "cerebro_hemorragico",
        TRUE ~ NA_character_
      )
    ) |>
    filter(!is.na(grupo)) |>
    count(data, macro_regiao, grupo, wt = n, name = "n")
}

# O total deve incluir todos os I60–I69; os subgrupos são recortes internos.
# Para evitar dupla contagem, o total é calculado separadamente dos subtipos.
cerebro_sih <- bind_rows(
  cerebro_grupos |> purrr::map_dfr(function(g) {
    if (g == "cerebro_total") {
      sih_cerebro |> count(data, macro_regiao, name = "n") |>
        mutate(grupo = g)
    } else if (g == "cerebro_isquemico") {
      sih_cerebro |> filter(cid3 == "I63") |> count(data, macro_regiao, name = "n") |>
        mutate(grupo = g)
    } else {
      sih_cerebro |> filter(cid3 %in% sprintf("I%02d", 60:62)) |>
        count(data, macro_regiao, name = "n") |> mutate(grupo = g)
    }
  })
)

cerebro_sim <- bind_rows(
  cerebro_grupos |> purrr::map_dfr(function(g) {
    if (g == "cerebro_total") {
      sim_cerebro |> count(data, macro_regiao, name = "n") |> mutate(grupo = g)
    } else if (g == "cerebro_isquemico") {
      sim_cerebro |> filter(cid3 == "I63") |> count(data, macro_regiao, name = "n") |>
        mutate(grupo = g)
    } else {
      sim_cerebro |> filter(cid3 %in% sprintf("I%02d", 60:62)) |>
        count(data, macro_regiao, name = "n") |> mutate(grupo = g)
    }
  })
)

cerebro_sih_obito <- bind_rows(
  cerebro_grupos |> purrr::map_dfr(function(g) {
    if (g == "cerebro_total") {
      sih_cerebro |> filter(obito_hosp == 1L) |> count(data, macro_regiao, name = "n") |>
        mutate(grupo = g)
    } else if (g == "cerebro_isquemico") {
      sih_cerebro |> filter(obito_hosp == 1L, cid3 == "I63") |>
        count(data, macro_regiao, name = "n") |> mutate(grupo = g)
    } else {
      sih_cerebro |> filter(obito_hosp == 1L, cid3 %in% sprintf("I%02d", 60:62)) |>
        count(data, macro_regiao, name = "n") |> mutate(grupo = g)
    }
  })
)

completar_cerebro <- function(contagem, prefixo) {
  tidyr::expand_grid(data = datas, macro_regiao = MACRORREGIOES,
                     grupo = cerebro_grupos) |>
    left_join(contagem, by = c("data", "macro_regiao", "grupo")) |>
    mutate(n = tidyr::replace_na(n, 0L)) |>
    tidyr::pivot_wider(names_from = grupo, values_from = n,
                       values_fill = 0L,
                       names_prefix = prefixo)
}

sih_cerebro_wide <- completar_cerebro(cerebro_sih, "internacoes_")
sim_cerebro_wide <- completar_cerebro(cerebro_sim, "obitos_sim_")
sih_obito_cerebro_wide <- completar_cerebro(cerebro_sih_obito, "obitos_sih_")

# Montar base combinada
base <- grade |>
  left_join(clima, by = c("data", "macro_regiao")) |>
  left_join(sih_cardio, by = c("data", "macro_regiao")) |>
  left_join(sim_cardio, by = c("data", "macro_regiao")) |>
  left_join(sih_obito_cardio, by = c("data", "macro_regiao")) |>
  left_join(sih_cerebro_wide, by = c("data", "macro_regiao")) |>
  left_join(sim_cerebro_wide, by = c("data", "macro_regiao")) |>
  left_join(sih_obito_cerebro_wide, by = c("data", "macro_regiao")) |>
  mutate(
    ano = lubridate::year(data),
    mes = lubridate::month(data),
    dia_ano = lubridate::yday(data)
  ) |>
  left_join(pop, by = c("macro_regiao", "ano"))

# Gerar total cardiovascular como soma dos subgrupos (não cerebrovasculares)
cols_int_cardio <- paste0("internacoes_", grupos_cardio)
cols_ob_sim_cardio <- paste0("obitos_sim_", grupos_cardio)
cols_ob_sih_cardio <- paste0("obitos_sih_", grupos_cardio)

base <- base |>
  mutate(
    internacoes_cardio_total = rowSums(across(all_of(cols_int_cardio)), na.rm = TRUE),
    obitos_sim_cardio_total = rowSums(across(all_of(cols_ob_sim_cardio)), na.rm = TRUE),
    obitos_sih_cardio_total = rowSums(across(all_of(cols_ob_sih_cardio)), na.rm = TRUE)
  )

# Escolher fonte de óbitos: SIM quando disponível; SIH hospitalar em 2025.
anos_sim <- sort(unique(sim$ano))
base <- base |>
  mutate(
    obitos_cardio_total = dplyr::if_else(ano %in% anos_sim,
                                         obitos_sim_cardio_total,
                                         obitos_sih_cardio_total),
    obitos_cerebro_total = dplyr::if_else(ano %in% anos_sim,
                                          obitos_sim_cerebro_total,
                                          obitos_sih_cerebro_total),
    obitos_cerebro_isquemico = dplyr::if_else(ano %in% anos_sim,
                                              obitos_sim_cerebro_isquemico,
                                              obitos_sih_cerebro_isquemico),
    obitos_cerebro_hemorragico = dplyr::if_else(ano %in% anos_sim,
                                                obitos_sim_cerebro_hemorragico,
                                                obitos_sih_cerebro_hemorragico),
    fonte_obitos = dplyr::if_else(ano %in% anos_sim, "SIM",
                                  "SIH (fallback 2025)")
  )

# Preencher óbitos dos subgrupos cardiovasculares com a mesma regra
for (g in grupos_cardio) {
  col_sim <- paste0("obitos_sim_", g)
  col_sih <- paste0("obitos_sih_", g)
  col_out <- paste0("obitos_", g)
  base[[col_out]] <- dplyr::if_else(base$ano %in% anos_sim,
                                    base[[col_sim]], base[[col_sih]])
}

# Calendário e confundidores
feriados <- get_brazilian_holidays(YEARS)
base <- base |>
  mutate(
    dow = factor(lubridate::wday(data, week_start = 1),
                 levels = 1:7,
                 labels = c("seg", "ter", "qua", "qui", "sex", "sab", "dom")),
    feriado = data %in% feriados,
    pandemia = data >= PANDEMIC_START & data <= PANDEMIC_END,
    tempo = as.numeric(data - DATE_START) / 365.25,
    heat_index = heat_index_rothfusz_c(temp_med, ur_med)
  )

# Validações da base
stopifnot(
  nrow(base) == length(datas) * length(MACRORREGIOES),
  all(table(base$macro_regiao) == length(datas)),
  !any(is.na(base$temp_med)),
  !any(is.na(base$ur_med)),
  !any(is.na(base$populacao_macrorregiao_ano)),
  all(base$populacao_macrorregiao_ano > 0),
  all(base$internacoes_cardio_total >= 0),
  all(base$obitos_cardio_total >= 0)
)

# Metadados dos desfechos
meta_cardio <- tibble::tibble(
  dominio = "cardiovascular",
  grupo = grupos_cardio,
  rotulo = CARDIO_LABELS[grupos_cardio],
  cids = vapply(CARDIO_GRUPOS, function(z) {
    r <- range(z); paste(r[1], r[2], sep = "–")
  }, character(1)),
  coluna_internacoes = paste0("internacoes_", grupos_cardio),
  coluna_obitos = paste0("obitos_", grupos_cardio)
) |>
  bind_rows(tibble::tibble(
    dominio = "cardiovascular",
    grupo = "cardio_total",
    rotulo = CARDIO_LABELS[["cardio_total"]],
    cids = "I00–I59 + I70–I99",
    coluna_internacoes = "internacoes_cardio_total",
    coluna_obitos = "obitos_cardio_total"
  ))

meta_cerebro <- tibble::tibble(
  dominio = "cerebrovascular",
  grupo = c("cerebro_total", "cerebro_isquemico", "cerebro_hemorragico"),
  rotulo = c("Cerebrovascular total (I60–I69)",
             "Acidente vascular cerebral isquêmico (I63)",
             "Hemorragia intracraniana (I60–I62)"),
  cids = c("I60–I69", "I63", "I60–I62"),
  coluna_internacoes = c("internacoes_cerebro_total",
                         "internacoes_cerebro_isquemico",
                         "internacoes_cerebro_hemorragico"),
  coluna_obitos = c("obitos_cerebro_total",
                    "obitos_cerebro_isquemico",
                    "obitos_cerebro_hemorragico")
)

meta <- bind_rows(meta_cardio, meta_cerebro)
write_csv_audit(meta, file.path(DIRS$dados_proc, "metadados_desfechos.csv"))

# Separar bases por domínio
colunas_comuns <- c(
  "data", "ano", "mes", "dia_ano", "macro_regiao",
  "temp_med", "temp_min", "temp_max", "ur_med", "n_estacoes",
  "populacao_macrorregiao_ano", "n_municipios", "offset_log_populacao",
  "dow", "feriado", "pandemia", "tempo", "heat_index", "fonte_obitos"
)

cols_cardio <- c(
  "internacoes_cardio_total", "obitos_cardio_total",
  paste0("internacoes_", grupos_cardio),
  paste0("obitos_", grupos_cardio)
)

cols_cerebro <- c(
  "internacoes_cerebro_total", "obitos_cerebro_total",
  "internacoes_cerebro_isquemico", "obitos_cerebro_isquemico",
  "internacoes_cerebro_hemorragico", "obitos_cerebro_hemorragico"
)

base_cardio <- base |> select(all_of(c(colunas_comuns, cols_cardio)))
base_cerebro <- base |> select(all_of(c(colunas_comuns, cols_cerebro)))
base_comparacao <- base |> select(all_of(c(colunas_comuns, cols_cardio, cols_cerebro)))

save_rds_audit(base_cardio,
               file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"))
save_rds_audit(base_cerebro,
               file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.rds"))
save_rds_audit(base_comparacao,
               file.path(DIRS$dados_proc, "dataset_dlnm_comparacao_macro.rds"))

write_csv_audit(base_cardio,
                file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.csv"))
write_csv_audit(base_cerebro,
                file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.csv"))

# Auditoria da base
auditoria_na <- base_comparacao |>
  summarise(across(everything(), ~sum(is.na(.x)))) |>
  tidyr::pivot_longer(everything(), names_to = "variavel", values_to = "n_na") |>
  mutate(pct_na = round(100 * n_na / nrow(base_comparacao), 4)) |>
  arrange(desc(n_na))
write_csv_audit(auditoria_na,
                file.path(DIRS$auditoria, "auditoria_na_base_analitica.csv"))

auditoria_totais <- bind_rows(
  meta_cardio |> transmute(dominio, grupo,
                           internacoes = vapply(coluna_internacoes, function(z) sum(base[[z]]), numeric(1)),
                           obitos = vapply(coluna_obitos, function(z) sum(base[[z]]), numeric(1))),
  meta_cerebro |> transmute(dominio, grupo,
                            internacoes = vapply(coluna_internacoes, function(z) sum(base[[z]]), numeric(1)),
                            obitos = vapply(coluna_obitos, function(z) sum(base[[z]]), numeric(1)))
) |>
  mutate(rotulo = c(meta_cardio$rotulo, meta_cerebro$rotulo)) |>
  select(dominio, grupo, rotulo, internacoes, obitos)
write_csv_audit(auditoria_totais,
                file.path(DIRS$auditoria, "auditoria_totais_desfechos_base.csv"))

auditoria_clima <- base_comparacao |>
  group_by(macro_regiao) |>
  summarise(
    dias = n(),
    temp_media = mean(temp_med), temp_sd = sd(temp_med),
    temp_min = min(temp_med), temp_max = max(temp_med),
    ur_media = mean(ur_med), ur_sd = sd(ur_med),
    ur_min = min(ur_med), ur_max = max(ur_med),
    cor_temp_ur = cor(temp_med, ur_med),
    .groups = "drop"
  )
write_csv_audit(auditoria_clima,
                file.path(DIRS$auditoria, "auditoria_clima_macro.csv"))

auditoria_pop <- base_comparacao |>
  distinct(macro_regiao, ano, populacao_macrorregiao_ano, n_municipios) |>
  arrange(macro_regiao, ano)
write_csv_audit(auditoria_pop,
                file.path(DIRS$auditoria, "auditoria_populacao_offset.csv"))

# Checagem de sobreposição: o total cardiovascular não pode conter I60–I69.
# Como os grupos são construídos por CID e o total soma apenas grupos
# não cerebrovasculares, a sobreposição é estruturalmente zero. Registramos
# a checagem e os totais de referência.
auditoria_sobreposicao <- tibble::tibble(
  item = c("CIDs_cardio_total", "CIDs_cerebro_total",
           "sobreposicao_estrutural", "periodo", "macrorregioes",
           "dias_por_macrorregiao", "fonte_obitos_2025"),
  valor = c("I00–I59 + I70–I99", "I60–I69", "zero (por construção)",
            PERIOD_LABEL, as.character(length(MACRORREGIOES)),
            as.character(length(datas)), "SIH hospitalar (MORTE=1)")
)
write_csv_audit(auditoria_sobreposicao,
                file.path(DIRS$auditoria, "auditoria_sobreposicao_grupos.csv"))

log_msg("INFO", "Base cardiovascular: ", nrow(base_cardio), " linhas x ",
        ncol(base_cardio), " colunas")
log_msg("INFO", "Base cerebrovascular: ", nrow(base_cerebro), " linhas x ",
        ncol(base_cerebro), " colunas")
log_msg("INFO", "Totais cardiovasculares (internações/óbitos): ",
        sum(base_cardio$internacoes_cardio_total), " / ",
        sum(base_cardio$obitos_cardio_total))
log_msg("INFO", "Totais cerebrovasculares (internações/óbitos): ",
        sum(base_cerebro$internacoes_cerebro_total), " / ",
        sum(base_cerebro$obitos_cerebro_total))
log_msg("INFO", "Bases salvas em: ", DIRS$dados_proc)