#!/usr/bin/env Rscript
# 06_auditoria_territorial_raca_vinculacao.R
# Responde, com números, às pendências de:
#   - município de residência versus município de internação;
#   - incompletude de raça/cor;
#   - possibilidade de vinculação SIH–SIM.
# Lê os microdados brutos de 2010–2024, sem alterar a base analítica.

suppressPackageStartupMessages({
  library(dplyr)
  library(readr)
  library(stringr)
  library(tibble)
})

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
source(file.path(SCRIPT_DIR, "00_config.R"))

lookup <- readr::read_csv(
  file.path(PROJECT_ROOT, "data_processed", "lookup_municipio_macrorregiao.csv"),
  show_col_types = FALSE
) |>
  dplyr::mutate(ibge6 = stringr::str_pad(as.character(ibge6), 6, pad = "0"))

norm6 <- function(x) {
  x <- gsub("[^0-9]", "", as.character(x))
  substr(stringr::str_pad(x, 6, pad = "0"), 1, 6)
}

sih_files <- list.files(file.path(PROJECT_ROOT, "data_raw", "sih"),
                        "^sih_rd_rj_201[0-9]|^sih_rd_rj_202[0-4]",
                        full.names = TRUE)

sih_rows <- vector("list", length(sih_files))
for (i in seq_along(sih_files)) {
  x <- readRDS(sih_files[i])
  cid <- substr(toupper(trimws(as.character(x$DIAG_PRINC))), 1, 3)
  res <- norm6(x$MUNIC_RES)
  mov <- norm6(x$MUNIC_MOV)
  keep <- cid %in% sprintf("I%02d", 60:69) & startsWith(res, "33")
  raca <- sprintf("%02d", suppressWarnings(as.integer(as.character(x$RACA_COR[keep]))))
  sih_rows[[i]] <- tibble::tibble(
    macro_res = lookup$macro_regiao[match(res[keep], lookup$ibge6)],
    macro_mov = lookup$macro_regiao[match(mov[keep], lookup$ibge6)],
    fora_rj = !startsWith(mov[keep], "33"),
    raca_ignorada = is.na(raca) | raca == "99",
    obito_hosp = suppressWarnings(as.integer(as.character(x$MORTE[keep]) %in%
                                               c("1", "Sim", "sim")))
  )
  if (i %% 24 == 0) log_msg("INFO", "SIH auditado: ", i, "/", length(sih_files))
}
sih <- dplyr::bind_rows(sih_rows)

territorio <- sih |>
  dplyr::filter(!is.na(macro_res)) |>
  dplyr::mutate(
    destino = dplyr::case_when(
      fora_rj ~ "Fora do RJ",
      is.na(macro_mov) ~ "Ignorado",
      macro_mov == macro_res ~ "Mesma macrorregião",
      TRUE ~ "Outra macrorregião do RJ"
    )
  ) |>
  dplyr::count(destino, name = "n") |>
  dplyr::mutate(percentual = 100 * n / sum(n))
readr::write_csv(territorio,
                 file.path(OUT_TABLES, "auditoria_residencia_vs_internacao.csv"),
                 na = "")

raca_sih <- tibble::tibble(
  fonte = "SIH",
  eventos = nrow(sih),
  raca_ignorada = sum(sih$raca_ignorada, na.rm = TRUE),
  percentual_ignorado = 100 * mean(sih$raca_ignorada, na.rm = TRUE)
)

sim_files <- c(
  file.path(PROJECT_ROOT, "data_raw", "sim",
            sprintf("sim_do_rj_year_%d.rds", 2010:2016)),
  list.files(file.path(PROJECT_ROOT, "data_raw", "sim"),
             "sim_do_rj_201[7-9]_[0-9]{2}\\.rds|sim_do_rj_202[0-4]_[0-9]{2}\\.rds",
             full.names = TRUE)
)
sim_files <- sim_files[file.exists(sim_files)]

sim_raca <- vector("list", length(sim_files))
for (i in seq_along(sim_files)) {
  x <- readRDS(sim_files[i])
  cid <- substr(toupper(trimws(as.character(x$CAUSABAS))), 1, 3)
  res <- norm6(x$CODMUNRES)
  keep <- cid %in% sprintf("I%02d", 60:69) & startsWith(res, "33")
  raca <- as.character(x$RACACOR[keep])
  sim_raca[[i]] <- tibble::tibble(
    raca_ignorada = is.na(raca) | raca %in% c("", "0", "9")
  )
  if (i %% 24 == 0) log_msg("INFO", "SIM auditado: ", i, "/", length(sim_files))
}
sim <- dplyr::bind_rows(sim_raca)
raca_sim <- tibble::tibble(
  fonte = "SIM",
  eventos = nrow(sim),
  raca_ignorada = sum(sim$raca_ignorada, na.rm = TRUE),
  percentual_ignorado = 100 * mean(sim$raca_ignorada, na.rm = TRUE)
)

raca_tbl <- dplyr::bind_rows(raca_sih, raca_sim)
readr::write_csv(raca_tbl,
                 file.path(OUT_TABLES, "auditoria_raca_cor_incompletude.csv"),
                 na = "")

# Comparação agregada SIH (óbito hospitalar) versus SIM, sem vinculação.
dat <- readRDS(DATA_PATH) |>
  dplyr::filter(data >= DATE_START, data <= DATE_END)
comparacao <- tibble::tibble(
  fonte = c("SIM (causa básica I60–I69)", "SIH (MORTE=1 em AIH I60–I69)"),
  obitos = c(sum(dat$obitos_i60_i69), sum(dat$obitos_sih_i60_i69)),
  proporcao_do_sim = c(1, sum(dat$obitos_sih_i60_i69) /
                         sum(dat$obitos_i60_i69))
)
readr::write_csv(comparacao,
                 file.path(OUT_TABLES, "auditoria_vinculacao_sih_sim.csv"),
                 na = "")

cat("\nResidência versus internação (SIH, I60–I69, 2010–2024):\n")
print(as.data.frame(territorio), row.names = FALSE)
cat("\nIncompletude de raça/cor:\n")
print(as.data.frame(raca_tbl), row.names = FALSE)
cat("\nSIH versus SIM (agregado, sem vinculação individual):\n")
print(as.data.frame(comparacao), row.names = FALSE)
log_msg("INFO", "Auditoria territorial/raça/vinculação concluída")
