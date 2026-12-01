#!/usr/bin/env Rscript
# 11_validar_benchmark.R — Validação computacional, benchmarks e manifesto
# Verifica:
# - existência e tamanho dos produtos;
# - estrutura das bases (linhas, macrorregiões, datas, NA);
# - contagens de modelos e coerência das tabelas;
# - consistência de IC (low < est < high);
# - reprodutibilidade de um modelo benchmark (refit vs. resultado salvo);
# - validação do refit cerebrovascular (correlação > 0,99);
# - hashes SHA-256 dos principais arquivos.
#
# Saídas:
# 04_auditoria/validacao_benchmark.csv
# 04_auditoria/manifest_sha256.csv
# 04_auditoria/sessionInfo.txt
# 04_auditoria/versoes_pacotes.csv

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))
source(file.path(script_dir, "R", "dlnm_core.R"))

check_packages(c("dplyr", "readr", "tibble", "digest"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
})

log_msg("INFO", "ETAPA 10: VALIDAÇÃO E BENCHMARK ")

checks <- list()
add_check <- function(nome, ok, detalhe = "") {
  checks[[length(checks) + 1]] <<- tibble::tibble(
    verificacao = nome, passou = isTRUE(ok), detalhe = as.character(detalhe)
  )
}

# 1. Arquivos obrigatórios
arquivos <- c(
  file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"),
  file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.rds"),
  file.path(DIRS$dados_proc, "dataset_dlnm_comparacao_macro.rds"),
  file.path(DIRS$modelos, "modelos_dlnm_cardio.rds"),
  file.path(DIRS$modelos, "modelos_dlnm_cerebro.rds"),
  file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
  file.path(DIRS$tabelas, "tabela_resumo_dlnm_cerebro.csv"),
  file.path(DIRS$tabelas, "priorizacao_modelos_cardio.csv"),
  file.path(DIRS$tabelas, "comparacao_sintese.csv"),
  file.path(DIRS$tabelas, "comparacao_interacao_empilhada.csv"),
  file.path(DIRS$tabelas, "tabela_dlnm_estratificado_todas_macrorregioes.csv"),
  file.path(DIRS$tabelas, "tabela_dlnm_estratificado_resumo_regiao.csv"),
  file.path(DIRS$tabelas, "tabela_dlnm_estratificado_resumo_outcome_estrato.csv"),
  file.path(DIRS$auditoria, "auditoria_estratificacao.csv"),
  file.path(DIRS$auditoria, "validacao_estratificacao.csv"),
  file.path(DIRS$relatorios, "RELATORIO_TECNICO_DLNM_CARDIOVASCULAR.md")
)
for (f in arquivos) {
  add_check(paste0("arquivo:", basename(f)), file.exists(f) &&
              file.info(f)$size > 0,
            paste0("tamanho=", file.info(f)$size))
}

# 2. Estrutura das bases
base_card <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cardio_macro.rds"))
base_cere <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_cerebro_macro.rds"))

add_check("base_cardio_linhas", nrow(base_card) == 52596, nrow(base_card))
add_check("base_cerebro_linhas", nrow(base_cere) == 52596, nrow(base_cere))
add_check("base_macrorregioes", n_distinct(base_card$macro_regiao) == 9,
          n_distinct(base_card$macro_regiao))
add_check("base_dias_por_macro",
          all(table(base_card$macro_regiao) == 5844),
          paste(unique(table(base_card$macro_regiao)), collapse = ","))
add_check("base_datas",
          min(base_card$data) == DATE_START && max(base_card$data) == DATE_END,
          paste(min(base_card$data), max(base_card$data)))
add_check("sem_na_clima_populacao",
          !any(is.na(base_card$temp_med)) && !any(is.na(base_card$ur_med)) &&
            !any(is.na(base_card$populacao_macrorregiao_ano)) &&
            !any(is.na(base_card$offset_log_populacao)),
          "temp/ur/população/offset completos")
add_check("contagens_nao_negativas",
          all(base_card$internacoes_cardio_total >= 0) &&
            all(base_card$obitos_cardio_total >= 0),
          "sem contagens negativas")
add_check("sem_sobreposicao_estrutural",
          all(!unlist(CARDIO_GRUPOS) %in% CID_CEREBRO),
          "cardio_total = I00–I59 + I70–I99; cerebro = I60–I69")

# 3. Tabelas de modelos
card <- readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cardio.csv"),
                        show_col_types = FALSE)
cere <- readr::read_csv(file.path(DIRS$tabelas, "tabela_resumo_dlnm_cerebro.csv"),
                        show_col_types = FALSE)
add_check("modelos_cardio", nrow(card) == 250, nrow(card))
add_check("modelos_cerebro", nrow(cere) == 90, nrow(cere))
add_check("modelos_ids_unicos",
          !anyDuplicated(card$modelo_id) && !anyDuplicated(cere$modelo_id),
          "modelo_id único")
add_check("rr_positivos",
          all(card$rr_p01 > 0, na.rm = TRUE) &&
            all(card$rr_p99 > 0, na.rm = TRUE) &&
            all(cere$rr_p01 > 0, na.rm = TRUE) &&
            all(cere$rr_p99 > 0, na.rm = TRUE),
          "RR > 0")
add_check("ic_ordenado_cardio",
          all(card$rr_p01_low <= card$rr_p01, na.rm = TRUE) &&
            all(card$rr_p01 <= card$rr_p01_high, na.rm = TRUE) &&
            all(card$rr_p99_low <= card$rr_p99, na.rm = TRUE) &&
            all(card$rr_p99 <= card$rr_p99_high, na.rm = TRUE),
          "low <= estimativa <= high")
add_check("fdr_cardio", sum(card$fdr_significante, na.rm = TRUE) == 35,
          sum(card$fdr_significante, na.rm = TRUE))
add_check("fdr_cerebro", sum(cere$fdr_significante, na.rm = TRUE) == 12,
          sum(cere$fdr_significante, na.rm = TRUE))

prio_c <- readr::read_csv(file.path(DIRS$tabelas, "priorizacao_modelos_cardio.csv"),
                          show_col_types = FALSE)
add_check("priorizacao_robustos_cardio",
          sum(prio_c$categoria_final == "achado_principal_robusto") == 8,
          sum(prio_c$categoria_final == "achado_principal_robusto"))

# 4. Comparação
sintese <- readr::read_csv(file.path(DIRS$tabelas, "comparacao_sintese.csv"),
                           show_col_types = FALSE)
inter <- readr::read_csv(
  file.path(DIRS$tabelas, "comparacao_interacao_empilhada.csv"),
  show_col_types = FALSE
)
add_check("comparacao_sintese_linhas", nrow(sintese) == 126, nrow(sintese))
add_check("interacao_linhas", nrow(inter) == 90, nrow(inter))
add_check("interacao_fdr", sum(inter$p_interacao_fdr < 0.05, na.rm = TRUE) == 41,
          sum(inter$p_interacao_fdr < 0.05, na.rm = TRUE))
add_check("diferencas_relevantes",
          sum(sintese$diferenca_relevante_p01 |
                sintese$diferenca_relevante_p99, na.rm = TRUE) == 33,
          sum(sintese$diferenca_relevante_p01 |
                sintese$diferenca_relevante_p99, na.rm = TRUE))

# 5. Validação do refit cerebrovascular
valid_path <- file.path(DIRS$tabelas,
                        "validacao_refit_cerebro_vs_original_recentrado.csv")
if (file.exists(valid_path)) {
  valid <- readr::read_csv(valid_path, show_col_types = FALSE)
  r <- stats::cor(valid$rr_recentered, valid$rr_orig, use = "complete.obs")
  add_check("validacao_refit_cerebro_r", is.finite(r) && r > 0.99,
            sprintf("r=%.4f", r))
} else {
  add_check("validacao_refit_cerebro_r", FALSE, "arquivo ausente")
}

# 6. Benchmark de reprodutibilidade: refit de um modelo
log_msg("INFO", "Benchmark: refit do modelo Metropolitana I / internações totais / temperatura...")
bench_key <- "metropolitana_i_internacoes_cardio_total_temp_med"
bench_salvo <- card |> dplyr::filter(modelo_id == bench_key)
d_bench <- dplyr::filter(base_card, macro_regiao == "Metropolitana I")
fit_bench <- tryCatch(
  fit_dlnm_one(d_bench, "internacoes_cardio_total", "temp_med", nw_hac = FALSE),
  error = function(e) NULL
)
if (!is.null(fit_bench) && nrow(bench_salvo) == 1) {
  s <- summarise_dlnm(fit_bench, "Metropolitana I", "cardio")
  add_check("benchmark_refit_rr_p01",
            abs(s$rr_p01 - bench_salvo$rr_p01) < 1e-6,
            sprintf("refit=%.6f salvo=%.6f",
                    s$rr_p01, bench_salvo$rr_p01))
  add_check("benchmark_refit_rr_p99",
            abs(s$rr_p99 - bench_salvo$rr_p99) < 1e-6,
            sprintf("refit=%.6f salvo=%.6f",
                    s$rr_p99, bench_salvo$rr_p99))
  add_check("benchmark_refit_p",
            abs(s$p_associacao - bench_salvo$p_associacao) < 1e-8,
            sprintf("refit=%.3e salvo=%.3e",
                    s$p_associacao, bench_salvo$p_associacao))
} else {
  add_check("benchmark_refit", FALSE, "modelo benchmark não refeito")
}

# 7. Consolidação
resultado <- dplyr::bind_rows(checks)
write_csv_audit(resultado,
                file.path(DIRS$auditoria, "validacao_benchmark.csv"))

cat("\nVALIDAÇÃO \n")
print(as.data.frame(resultado), row.names = FALSE)
cat("\nPassaram: ", sum(resultado$passou), "/", nrow(resultado), "\n")

if (any(!resultado$passou)) {
  warning("Algumas verificações falharam. Ver 04_auditoria/validacao_benchmark.csv")
}

# 8. SHA-256 dos principais arquivos
log_msg("INFO", "Gerando manifesto SHA-256...")

arquivos_hash <- c(
  arquivos,
  list.files(file.path(PROJECT_ROOT, "02_scripts"), "\\.R$", full.names = TRUE),
  list.files(file.path(PROJECT_ROOT, "R"), "\\.R$", full.names = TRUE),
  list.files(file.path(PROJECT_ROOT, "01_dados", "processados"),
             "\\.(rds|csv)$", full.names = TRUE),
  list.files(file.path(PROJECT_ROOT, "03_resultados", "tabelas"),
             "\\.csv$", full.names = TRUE)
)
arquivos_hash <- unique(arquivos_hash[file.exists(arquivos_hash)])
# As bases estratificadas completas são regeneráveis e ficam fora do manifesto
# versionado para evitar arquivos de ~80 MB; seus hashes estão em
# 04_auditoria/manifest_estratificacao_sha256.csv.
arquivos_hash <- arquivos_hash[
  !grepl("estratificado_(sih|sim)\\.csv$", arquivos_hash)
]

manifest <- tibble::tibble(
  arquivo = arquivos_hash,
  tamanho_bytes = file.info(arquivos_hash)$size,
  modificado = as.character(file.info(arquivos_hash)$mtime),
  sha256 = vapply(arquivos_hash, function(f) {
    digest::digest(file = f, algo = "sha256")
  }, character(1))
)
write_csv_audit(manifest,
                file.path(DIRS$auditoria, "manifest_sha256.csv"))

# 9. Sessão e versões
writeLines(capture.output(sessionInfo()),
           file.path(DIRS$auditoria, "sessionInfo.txt"))

pkgs <- c("dlnm", "MASS", "sandwich", "mgcv", "dplyr", "tidyr",
          "ggplot2", "plotly", "readr", "lubridate", "knitr", "digest")
versoes <- tibble::tibble(
  pacote = pkgs,
  versao = vapply(pkgs, function(p) {
    if (requireNamespace(p, quietly = TRUE)) as.character(packageVersion(p))
    else NA_character_
  }, character(1))
)
write_csv_audit(versoes, file.path(DIRS$auditoria, "versoes_pacotes.csv"))

log_msg("INFO", "Validação e benchmark concluídos.")