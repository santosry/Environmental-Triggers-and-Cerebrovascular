#!/usr/bin/env Rscript
# 08_comparacao_interacao.R — Teste formal de interação grupo × DLNM
# Estratégia:
# Empilham-se os dois desfechos (cardiovascular e cerebrovascular) na mesma
# macrorregião/data. O modelo empilhado inclui:
# - intercepto específico de grupo;
# - cross-basis específico para cada grupo (cb_cardio e cb_cerebro);
# - tendência temporal, dia da semana, feriado, pandemia e exposição
# complementar comuns;
# - offset populacional comum;
# - erro Quasi-Poisson com vcov clusterizada por data (HC0), acomodando
# a correlação entre os dois desfechos na mesma data.
#
# H0 testada: os coeficientes do cross-basis cardiovascular são iguais aos
# do cross-basis cerebrovascular (Wald conjunto, q  número de coeficientes).
# Rejeitar H0 indica que o padrão exposição-defasagem difere entre grupos.
#
# Saídas:
# 03_resultados/tabelas/comparacao_interacao_empilhada.csv
# 03_resultados/tabelas/comparacao_interacao_resumo.csv

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))
source(file.path(script_dir, "R", "dlnm_core.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "purrr",
                 "stringr", "dlnm", "sandwich", "MASS"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(purrr); library(stringr)
})

log_msg("INFO", "ETAPA 7: TESTE FORMAL DE INTERAÇÃO (MODELO EMPILHADO) ")

dat <- readRDS(file.path(DIRS$dados_proc, "dataset_dlnm_comparacao_macro.rds"))

pares <- tibble::tribble(
  ~par_id, ~desfecho_cardio, ~desfecho_cerebro, ~rotulo_par,
  "total_morbidade", "internacoes_cardio_total", "internacoes_cerebro_total",
    "Total: internações",
  "total_mortalidade", "obitos_cardio_total", "obitos_cerebro_total",
    "Total: óbitos",
  "isquemia_morbidade", "internacoes_cardio_I20_I25",
    "internacoes_cerebro_isquemico", "Isquemia: internações",
  "hipertensao_hemorragia_morbidade", "internacoes_cardio_I10_I15",
    "internacoes_cerebro_hemorragico",
    "Hipertensão vs. hemorragia: internações",
  "insuficiencia_vs_cerebro_morbidade", "internacoes_cardio_I50",
    "internacoes_cerebro_total",
    "Insuficiência cardíaca vs. cerebrovascular: internações"
)

grade <- tidyr::expand_grid(
  par_id = pares$par_id,
  exposicao = c("temp_med", "ur_med"),
  macro_regiao = MACRORREGIOES
) |>
  dplyr::left_join(pares, by = "par_id")

log_msg("INFO", "Modelos empilhados a ajustar: ", nrow(grade))

res <- purrr::map_dfr(seq_len(nrow(grade)), function(i) {
  r <- grade[i, ]
  log_msg("INFO", "Empilhado: ", r$par_id, " / ", r$exposicao, " / ",
          r$macro_regiao)
  out <- tryCatch(
    fit_comparacao_empilhada(
      dat = dat,
      outcome_cardio = r$desfecho_cardio,
      outcome_cerebro = r$desfecho_cerebro,
      exposure = r$exposicao,
      region = r$macro_regiao
    ),
    error = function(e) {
      log_msg("ERROR", "Falha no modelo empilhado: ", conditionMessage(e))
      NULL
    }
  )
  if (is.null(out)) return(NULL)
  out |>
    dplyr::mutate(
      par_id = r$par_id,
      rotulo_par = r$rotulo_par,
      .before = 1
    )
})

if (nrow(res) == 0) stop("Nenhum modelo empilhado foi ajustado.")

res <- res |>
  dplyr::mutate(
    p_interacao_fdr = stats::p.adjust(p_interacao, method = "fdr"),
    significativo_fdr = p_interacao_fdr < 0.05
  ) |>
  dplyr::arrange(p_interacao_fdr)

write_csv_audit(res, file.path(DIRS$tabelas,
                               "comparacao_interacao_empilhada.csv"))

resumo <- res |>
  dplyr::group_by(par_id, rotulo_par, exposicao) |>
  dplyr::summarise(
    n_modelos = dplyr::n(),
    n_p_interacao_005 = sum(p_interacao < 0.05, na.rm = TRUE),
    n_p_interacao_fdr_005 = sum(p_interacao_fdr < 0.05, na.rm = TRUE),
    p_interacao_min = min(p_interacao, na.rm = TRUE),
    p_interacao_mediana = median(p_interacao, na.rm = TRUE),
    wald_mediana = median(wald, na.rm = TRUE),
    df = dplyr::first(df),
    .groups = "drop"
  ) |>
  dplyr::arrange(par_id, exposicao)

write_csv_audit(resumo, file.path(DIRS$tabelas,
                                  "comparacao_interacao_resumo.csv"))

cat("\nRESUMO DO TESTE DE INTERAÇÃO \n")
print(as.data.frame(resumo), row.names = FALSE)

cat("\nTESTES COM FDR < 0,05 \n")
print(
  res |>
    dplyr::filter(significativo_fdr) |>
    dplyr::select(par_id, exposicao, macro_regiao, wald, df,
                  p_interacao, p_interacao_fdr) |>
    as.data.frame(),
  row.names = FALSE
)

log_msg("INFO", "Teste de interação concluído.")