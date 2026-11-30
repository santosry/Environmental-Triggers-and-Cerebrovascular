#!/usr/bin/env Rscript
# 10_relatorio_tecnico.R — Relatório técnico da frente cardiovascular
# Gera:
# 03_resultados/relatorios/RELATORIO_TECNICO_DLNM_CARDIOVASCULAR.md
# 03_resultados/relatorios/SUMARIO_EXECUTIVO_CARDIOVASCULAR.md

args <- commandArgs(trailingOnly = FALSE)
script_file <- sub("^--file=", "", grep("^--file=", args, value = TRUE)[1])
script_dir <- dirname(normalizePath(script_file, winslash = "/", mustWork = TRUE))
source(file.path(script_dir, "00_config.R"))
source(file.path(script_dir, "01_utils.R"))

check_packages(c("dplyr", "readr", "tibble", "tidyr", "knitr", "stringr"))

suppressPackageStartupMessages({
  library(dplyr); library(readr); library(tibble)
  library(tidyr); library(knitr); library(stringr)
})

log_msg("INFO", "ETAPA 9: RELATÓRIO TÉCNICO ")

T <- function(x) file.path(DIRS$tabelas, x)
card <- readr::read_csv(T("tabela_resumo_dlnm_cardio.csv"), show_col_types = FALSE)
cere <- readr::read_csv(T("tabela_resumo_dlnm_cerebro.csv"), show_col_types = FALSE)
prio_c <- readr::read_csv(T("priorizacao_modelos_cardio.csv"), show_col_types = FALSE)
prio_e <- readr::read_csv(T("priorizacao_modelos_cerebro.csv"), show_col_types = FALSE)
sintese <- readr::read_csv(T("comparacao_sintese.csv"), show_col_types = FALSE)
sintese_resumo <- readr::read_csv(T("comparacao_sintese_resumo.csv"), show_col_types = FALSE)
inter <- readr::read_csv(T("comparacao_interacao_empilhada.csv"), show_col_types = FALSE)
inter_resumo <- readr::read_csv(T("comparacao_interacao_resumo.csv"), show_col_types = FALSE)
estab <- readr::read_csv(T("sensibilidade_resumo_estabilidade_fdr.csv"), show_col_types = FALSE)
heat <- readr::read_csv(T("sensibilidade_heat_index.csv"), show_col_types = FALSE)
pm25_res <- readr::read_csv(T("sensibilidade_pm25_resumo.csv"), show_col_types = FALSE)
pm25_formas <- readr::read_csv(T("pm25_tres_formas_resumo.csv"), show_col_types = FALSE)
valid <- readr::read_csv(T("validacao_refit_cerebro_vs_original_recentrado.csv"), show_col_types = FALSE)
valid_bruto <- readr::read_csv(T("validacao_refit_cerebro_vs_original_bruto.csv"), show_col_types = FALSE)
audit_na <- readr::read_csv(file.path(DIRS$auditoria, "auditoria_na_base_analitica.csv"), show_col_types = FALSE)
audit_tot <- readr::read_csv(file.path(DIRS$auditoria, "auditoria_totais_desfechos_base.csv"), show_col_types = FALSE)
contagens <- readr::read_csv(file.path(DIRS$auditoria, "contagens_cardiovascular_por_grupo.csv"), show_col_types = FALSE)

# Helpers de formatação
fmt_p <- function(p) {
  ifelse(is.na(p), "—",
         ifelse(p < 1e-300, "<1e-300",
                ifelse(p < 0.001, formatC(p, format = "e", digits = 2),
                       formatC(p, format = "f", digits = 3))))
}

rotulo_macro <- function(x) {
  dplyr::recode(x,
    "Medio Paraiba" = "Médio Paraíba",
    "Baia da Ilha Grande" = "Baía da Ilha Grande",
    "Baixada Litoranea" = "Baixada Litorânea",
    .default = x)
}
fmt_rr <- function(est, low, high) {
  sprintf("%.2f (%.2f–%.2f)", est, low, high)
}
fmt_num <- function(x) formatC(x, big.mark = " ", format = "f", digits = 0)

# Contagens
card_adm <- sum(card$n_eventos[grepl("^internacoes", card$desfecho)])
card_ob <- sum(card$n_eventos[grepl("^obitos", card$desfecho)])
cere_adm <- sum(cere$n_eventos[grepl("^internacoes", cere$desfecho)])
cere_ob <- sum(cere$n_eventos[grepl("^obitos", cere$desfecho)])

total_adm <- audit_tot |> dplyr::filter(grupo == "cardio_total") |>
  dplyr::pull(internacoes)
total_ob <- audit_tot |> dplyr::filter(grupo == "cardio_total") |>
  dplyr::pull(obitos)
cere_total_adm <- audit_tot |> dplyr::filter(grupo == "cerebro_total") |>
  dplyr::pull(internacoes)
cere_total_ob <- audit_tot |> dplyr::filter(grupo == "cerebro_total") |>
  dplyr::pull(obitos)

n_fdr_c <- sum(card$fdr_significante)
n_fdr_e <- sum(cere$fdr_significante)
n_rob_c <- sum(prio_c$categoria_final == "achado_principal_robusto")
n_caut_c <- sum(prio_c$categoria_final == "achado_principal_com_cautela")
n_rob_e <- sum(prio_e$categoria_final == "achado_principal_robusto")
n_caut_e <- sum(prio_e$categoria_final == "achado_principal_com_cautela")
n_expl_c <- sum(prio_c$categoria_final == "exploratorio_magnitude_alta")
n_expl_e <- sum(prio_e$categoria_final == "exploratorio_magnitude_alta")
n_inter <- nrow(inter)
n_inter_fdr <- sum(inter$p_interacao_fdr < 0.05, na.rm = TRUE)
n_relev <- sum(sintese$diferenca_relevante_p01 |
                 sintese$diferenca_relevante_p99, na.rm = TRUE)
n_aprox_fdr <- sum(sintese$p_diff_rel_p01_fdr < 0.05 |
                     sintese$p_diff_rel_p99_fdr < 0.05, na.rm = TRUE)
n_heat <- nrow(heat)
n_heat_p <- sum(heat$p_associacao < 0.05, na.rm = TRUE)
pm25_n <- sum(pm25_res$n_modelos, na.rm = TRUE)
pm25_mud <- max(c(pm25_res$n_mudanca_p01, pm25_res$n_mudanca_p99), na.rm = TRUE)
pm25_ratio <- max(abs(log(c(pm25_res$mediana_ratio_p01,
                            pm25_res$mediana_ratio_p99))), na.rm = TRUE)
pm25_formas_n <- sum(pm25_formas$n_modelos, na.rm = TRUE)
pm25_formas_mud <- max(c(pm25_formas$n_mudanca_p01,
                         pm25_formas$n_mudanca_p99), na.rm = TRUE)
pm25_formas_kappa <- max(pm25_formas$kappa_mediana, na.rm = TRUE)
n_estab_zero <- sum(estab$n_flags_sensibilidade == 0, na.rm = TRUE)
valid_r <- stats::cor(valid$rr_recentered, valid$rr_orig,
                      use = "complete.obs")
valid_mad <- stats::median(abs(valid$diff), na.rm = TRUE)
valid_bruto_r <- stats::cor(valid_bruto$rr_refit, valid_bruto$rr_orig,
                            use = "complete.obs")

# Tabelas formatadas
top_c <- prio_c |>
  dplyr::filter(categoria_final %in% c("achado_principal_robusto",
                                       "achado_principal_com_cautela")) |>
  dplyr::arrange(dplyr::desc(escore_robustez), p_fdr) |>
  dplyr::mutate(
    Desfecho = dplyr::recode(desfecho,
      obitos_cardio_total = "Óbitos, total",
      internacoes_cardio_I50 = "Internações, insuficiência cardíaca",
      obitos_cardio_I10_I15 = "Óbitos, hipertensivas",
      obitos_cardio_I20_I25 = "Óbitos, isquemia cardíaca",
      obitos_cardio_I44_I49 = "Óbitos, arritmias",
      internacoes_cardio_total = "Internações, total",
      internacoes_cardio_I70_I79 = "Internações, artérias",
      internacoes_cardio_I80_I89 = "Internações, veias/linfáticos",
      internacoes_cardio_I44_I49 = "Internações, arritmias",
      .default = desfecho),
    Exposição = dplyr::if_else(exposicao == "temp_med",
                               "Temperatura", "Umidade"),
    Macrorregião = rotulo_macro(macro_regiao),
    `RR P01 (IC95%)` = fmt_rr(rr_p01, rr_p01_low, rr_p01_high),
    `RR P99 (IC95%)` = fmt_rr(rr_p99, rr_p99_low, rr_p99_high),
    `p FDR` = fmt_p(p_fdr),
    Categoria = dplyr::recode(categoria_final,
      achado_principal_robusto = "Robusto",
      achado_principal_com_cautela = "Cautela")
  ) |>
  dplyr::select(Desfecho, Exposição, Macrorregião,
                `RR P01 (IC95%)`, `RR P99 (IC95%)`, `p FDR`, Categoria)

top_e <- prio_e |>
  dplyr::filter(categoria_final %in% c("achado_principal_robusto",
                                       "achado_principal_com_cautela")) |>
  dplyr::arrange(dplyr::desc(escore_robustez), p_fdr) |>
  dplyr::mutate(
    Desfecho = dplyr::recode(desfecho,
      internacoes_cerebro_total = "Internações, cerebrovascular total",
      obitos_cerebro_total = "Óbitos, cerebrovascular total",
      internacoes_cerebro_hemorragico = "Internações, hemorrágico",
      obitos_cerebro_hemorragico = "Óbitos, hemorrágico",
      internacoes_cerebro_isquemico = "Internações, isquêmico",
      obitos_cerebro_isquemico = "Óbitos, isquêmico",
      .default = desfecho),
    Exposição = dplyr::if_else(exposicao == "temp_med",
                               "Temperatura", "Umidade"),
    Macrorregião = rotulo_macro(macro_regiao),
    `RR P01 (IC95%)` = fmt_rr(rr_p01, rr_p01_low, rr_p01_high),
    `RR P99 (IC95%)` = fmt_rr(rr_p99, rr_p99_low, rr_p99_high),
    `p FDR` = fmt_p(p_fdr),
    Categoria = dplyr::recode(categoria_final,
      achado_principal_robusto = "Robusto",
      achado_principal_com_cautela = "Cautela")
  ) |>
  dplyr::select(Desfecho, Exposição, Macrorregião,
                `RR P01 (IC95%)`, `RR P99 (IC95%)`, `p FDR`, Categoria)

relev <- sintese |>
  dplyr::filter(diferenca_relevante_p01 | diferenca_relevante_p99) |>
  dplyr::arrange(p_interacao_fdr, dplyr::desc(abs_log_ratio_rel_p01)) |>
  dplyr::mutate(
    Par = rotulo_par,
    Exposição = dplyr::if_else(exposicao == "temp_med",
                               "Temperatura", "Umidade"),
    Macrorregião = rotulo_macro(macro_regiao),
    `Razão P01` = sprintf("%.2f", ratio_rel_p01),
    `Razão P99` = sprintf("%.2f", ratio_rel_p99),
    `p interação (FDR)` = fmt_p(p_interacao_fdr)
  ) |>
  dplyr::select(Par, Exposição, Macrorregião,
                `Razão P01`, `Razão P99`, `p interação (FDR)`) |>
  head(20)

inter_tab <- inter_resumo |>
  dplyr::mutate(
    Par = rotulo_par,
    Exposição = dplyr::if_else(exposicao == "temp_med",
                               "Temperatura", "Umidade"),
    `FDR < 0,05` = paste0(n_p_interacao_fdr_005, "/", n_modelos),
    `p mínimo` = fmt_p(p_interacao_min)
  ) |>
  dplyr::select(Par, Exposição, `FDR < 0,05`, `p mínimo`)

estab_tab <- estab |>
  dplyr::count(dominio, n_flags_sensibilidade, name = "n") |>
  tidyr::pivot_wider(names_from = n_flags_sensibilidade,
                     values_from = n, values_fill = 0, names_prefix = "flags_") |>
  dplyr::rename(Domínio = dominio)

# Tabelas finais em CSV
write_csv_audit(
  prio_c |>
    dplyr::filter(categoria_final %in% c("achado_principal_robusto",
                                         "achado_principal_com_cautela")) |>
    dplyr::select(modelo_id, dominio, macro_regiao, desfecho, exposicao,
                  familia, n_eventos, p_associacao, p_fdr,
                  rr_p01, rr_p01_low, rr_p01_high,
                  rr_p99, rr_p99_low, rr_p99_high,
                  escore_robustez, categoria_final, n_flags_cautela),
  file.path(DIRS$tabelas, "tabela_achados_priorizados_cardio.csv")
)

write_csv_audit(
  prio_e |>
    dplyr::filter(categoria_final %in% c("achado_principal_robusto",
                                         "achado_principal_com_cautela")) |>
    dplyr::select(modelo_id, dominio, macro_regiao, desfecho, exposicao,
                  familia, n_eventos, p_associacao, p_fdr,
                  rr_p01, rr_p01_low, rr_p01_high,
                  rr_p99, rr_p99_low, rr_p99_high,
                  escore_robustez, categoria_final, n_flags_cautela),
  file.path(DIRS$tabelas, "tabela_achados_priorizados_cerebro.csv")
)

write_csv_audit(
  sintese |>
    dplyr::filter(diferenca_relevante_p01 | diferenca_relevante_p99) |>
    dplyr::select(par_id, rotulo_par, exposicao, macro_regiao,
                  ratio_rel_p01, ratio_rel_p99,
                  p_diff_rel_p01, p_diff_rel_p99,
                  p_interacao, p_interacao_fdr,
                  diferenca_relevante_p01, diferenca_relevante_p99),
  file.path(DIRS$tabelas, "tabela_diferencas_relevantes.csv")
)

# Texto do relatório
linhas <- c(
  "# Relatório técnico — DLNM cardiovascular e comparação com cerebrovascular",
  "",
  paste0("**Projeto:** Gatilhos ambientais e doenças cardiovasculares no Rio de Janeiro  "),
  paste0("**Frente:** 02_DLNMs_RJ_cardiovascular  "),
  paste0("**Período:** ", PERIOD_LABEL, "  "),
  paste0("**Data de geração:** ", format(Sys.Date(), "%d/%m/%Y"), "  "),
  paste0("**Semente:** ", SEED),
  "",
  "---",
  "",
  "## 1. Sumário executivo",
  "",
  paste0(
    "Foram ajustados **", nrow(card), " modelos DLNM cardiovasculares** ",
    "(7 grupos × 2 tipos de desfecho [internações/óbitos] × 2 exposições × ",
    "9 macrorregiões = 252 combinações, com 2 falhas de convergência) e **",
    nrow(cere), " modelos cerebrovasculares de referência**, ",
    "reconstruídos com o mesmo pipeline, período, clima, população e especificação. ",
    "A base cardiovascular reuniu **", fmt_num(total_adm), " internações** e **",
    fmt_num(total_ob), " óbitos**; a base cerebrovascular, **",
    fmt_num(cere_total_adm), " internações** e **", fmt_num(cere_total_ob),
    " óbitos**."
  ),
  "",
  paste0(
    "Após correção de múltiplas comparações (Benjamini-Hochberg), **",
    n_fdr_c, " modelos cardiovasculares** e **", n_fdr_e,
    " modelos cerebrovasculares** apresentaram associação global com FDR < 0,05. ",
    "A priorização conservadora classificou **", n_rob_c,
    " achados cardiovasculares como robustos** e **", n_caut_c,
    " como principais com cautela**; no grupo cerebrovascular, **", n_rob_e,
    " robustos** e **", n_caut_e, " com cautela**."
  ),
  "",
  paste0(
    "A comparação direta por modelo empilhado (cross-basis específico por grupo, ",
    "vcov clusterizada por data) foi realizada em **", n_inter,
    " combinações**; **", n_inter_fdr,
    " (", sprintf("%.0f", 100 * n_inter_fdr / n_inter),
    "%)** apresentaram interação grupo × exposição-defasagem com FDR < 0,05. ",
    "Entretanto, 42% das razões de contraste no P01 e 40% no P99 ficaram entre 0,8 e 1,2; ",
    "diferenças de magnitude >20% com suporte formal ocorreram em **", n_relev,
    " de ", nrow(sintese), "** comparações, concentradas em algumas regiões ",
    "(sobretudo Metropolitana I e II) e no contraste de umidade. ",
    "Não há um padrão único de diferença: o sentido e a magnitude variam por ",
    "desfecho, exposição e macrorregião."
  ),
  "",
  "---",
  "",
  "## 2. Pergunta central e desenho",
  "",
  "**Pergunta:** existem diferenças no padrão de associação entre exposições climáticas e doenças cardiovasculares vs. cerebrovasculares no estado do Rio de Janeiro?",
  "",
  "- **Desenho:** estudo ecológico de séries temporais diárias, 2010–2025.",
  "- **Unidade:** macrorregião de saúde (9), com desfechos agregados por município de residência.",
  "- **Desfecho cardiovascular:** CID-10 I00–I99 **excluindo I60–I69** (sem sobreposição com o desfecho cerebrovascular).",
  "- **Desfecho cerebrovascular:** I60–I69 (total), I63 (isquêmico) e I60–I62 (hemorrágico).",
  "- **Exposições principais:** temperatura média diária e umidade relativa média diária (INMET).",
  "- **Exposição secundária:** índice de calor de Rothfusz (modelos exploratórios).",
  "",
  "### 2.1 Grupos cardiovasculares analisados",
  "",
  knitr::kable(
    contagens |>
      dplyr::filter(grupo %in% CARDIO_OUTCOMES_PRIMARY | grupo == "cardio_I10_I15") |>
      dplyr::mutate(
        Grupo = rotulo,
        `Internações (SIH)` = fmt_num(internacoes),
        `Óbitos (SIM, 2010–2024)` = fmt_num(obitos_sim)
      ) |>
      dplyr::select(Grupo, `Internações (SIH)`, `Óbitos (SIM, 2010–2024)`),
    format = "pipe", align = "lrr",
    caption = "Tabela 1. Contagens dos grupos cardiovasculares não cerebrovasculares (2010–2025)."
  ),
  "",
  "> O total cardiovascular é a soma dos grupos I00–I09, I10–I15, I20–I25, I26–I28, I30–I33, I34–I37, I38–I41, I44–I49, I50, I51–I52, I70–I79, I80–I89 e I95–I99. O bloco I60–I69 é mantido exclusivamente na base cerebrovascular.",
  "",
  "---",
  "",
  "## 3. Dados e auditoria",
  "",
  "### 3.1 Fontes e extração",
  "",
  "| Fonte | Conteúdo | Período | Uso |",
  "|---|---|---|---|",
  "| SIH-RD/SUS | Internações por residência (AIH reduzida) | 2010–2025 | Desfecho de morbidade |",
  "| SIM-DO | Óbitos por causa básica | 2010–2024 | Desfecho de mortalidade |",
  "| SIH-RD (MORTE=1) | Óbitos hospitalares | 2025 | Fallback para 2025 (SIM indisponível) |",
  "| INMET | Temperatura e umidade diárias | 2010–2025 | Exposições |",
  "| SIDRA/IBGE | População residente municipal | 2010–2025 | Offset |",
  "",
  paste0(
    "A auditoria identificou **", fmt_num(nrow(card)), "** modelos cardiovasculares ",
    "elegíveis e **2 falhas** de convergência (óbitos por I80–I89 na Baia da Ilha Grande, ",
    "temperatura e umidade), documentadas em `04_auditoria/ajustes_cardio.csv` e no log. ",
    "A base final tem ", length(MACRORREGIOES), " macrorregiões × 5.844 dias = 52.596 linhas, ",
    "sem valores ausentes em temperatura, umidade, população ou offset."
  ),
  "",
  "### 3.2 Completude",
  "",
  knitr::kable(
    audit_na |>
      dplyr::filter(n_na > 0) |>
      dplyr::mutate(Variável = variavel, `NA` = n_na, `% NA` = sprintf("%.3f", pct_na)) |>
      dplyr::select(Variável, `NA`, `% NA`),
    format = "pipe", align = "lrr",
    caption = "Tabela 2. Variáveis com valores ausentes na base analítica combinada."
  ),
  "",
  if (all(audit_na$n_na == 0)) {
    "Não há valores ausentes em nenhuma variável da base combinada."
  } else {
    "As variáveis listadas acima são colunas auxiliares não usadas nos modelos principais; os preditores e desfechos estão completos."
  },
  "",
  "> **Decisão sobre PM2,5:** não foi incluído no modelo principal. A aquisição foi tentada com o pacote `vigiar`; a API do Power BI limita cada consulta a ~30 mil linhas e não retornou o RJ para `df_mensal`. Usou-se a série mensal auditada da Frente 01, proveniente do mesmo dashboard VIGIAR. A granularidade mensal é incompatível com a defasagem diária de 0–14 dias; o PM2,5 mensal foi usado apenas em sensibilidade como termo linear. Para DLNM diário de PM2,5 é necessária uma série diária.",
  "",
  "---",
  "",
  "## 4. Especificação DLNM",
  "",
  "A especificação é idêntica à da frente cerebrovascular:",
  "",
  "```",
  "Y_t ~ crossbasis(X_t, lag = 0–14, argvar = ns(df = 4),",
  "                 arglag = ns(logknots, df = 3))",
  "      + ns(tempo, df = 7 × n_anos) + dow + feriado + pandemia",
  "      + ns(exposição_complementar, df = 3)",
  "      + offset(log(população_macrorregião_ano))",
  "```",
  "",
  "- **Família:** Quasi-Poisson com link log; fallback binomial negativa se dispersão > 3.",
  "- **Centragem:** P50 da exposição como referência primária; o MMT empírico (mínimo da curva cumulativa, grade P0,1–P99,9) é calculado como diagnóstico e usado apenas em sensibilidade.",
  "- **Erros-padrão:** Newey-West HAC (21 lags) quando estimável; para modelos binomial negativa, o HAC não foi estimável e o IC é o do modelo.",
  "- **Defasagem:** 14 dias; sensibilidade com 7 e 21 dias.",
  "- **Dia da semana:** fator com 7 níveis (igual à base original da frente 01).",
  "- **Feriados:** nacionais e estaduais do RJ, incluindo datas móveis.",
  "- **Pandemia:** indicador para 01/03/2020–31/12/2022; exclusão em sensibilidade.",
  "",
  "### 4.1 Diferença de referência (centragem) e comparabilidade",
  "",
  "Os RR absolutos de um DLNM dependem do valor de referência (`cen`). O MMT empírico pode cair na borda da distribuição e diferir entre grupos e macrorregiões. Para evitar confundimento por centragem, a referência primária desta frente é o P50 da exposição; o MMT é mantido como diagnóstico. Por isso:",
  "",
  "1. As tabelas usam o RR centrado no P50 de cada modelo; o MMT é reportado como diagnóstico.",
  "2. A **comparação** usa contrastes invariantes à centragem: **RR(P01)/RR(P50)** e **RR(P99)/RR(P50)**.",
  "3. O teste formal de interação compara diretamente os coeficientes do cross-basis dos dois grupos.",
  "",
  paste0("A seção 7.3 documenta a validação: o refit cerebrovascular, quando recentrado no `cen` da tabela original, reproduz os RRs com correlação de **",
         sprintf("%.4f", valid_r), "** e diferença absoluta mediana de **",
         sprintf("%.4f", valid_mad), "**. Isso mostra que a diferença entre os RRs brutos não é de especificação, mas de referência."),
  "",
  "---",
  "",
  "## 5. Resultados cardiovasculares",
  "",
  paste0(
    "Dos ", nrow(card), " modelos, ", n_fdr_c,
    " tiveram FDR < 0,05. A priorização conservadora reteve **", n_rob_c,
    " achados robustos** e **", n_caut_c,
    " com cautela**. Os demais ", n_expl_c,
    " modelos com magnitude alta sem FDR foram classificados como exploratórios."
  ),
  "",
  "### 5.1 Achados cardiovasculares priorizados",
  "",
  knitr::kable(
    top_c,
    format = "pipe", align = "lllrrrl",
    caption = "Tabela 3. Achados cardiovasculares robustos e com cautela. RR em P01 e P99, centrado no P50; IC95% do modelo/HAC."
  ),
  "",
  "> **Nota de cautela:** a categoria de robustez é uma síntese multidimensional (FDR, IC, magnitude, AUC e sensibilidade). Alguns achados têm IC95% limítrofe ou associação inversa em um dos extremos; o IC completo e o sinal devem ser considerados na interpretação.",
  "",
  "**Leitura principal:** com referência no P50, os achados cardiovasculares robustos na Metropolitana I indicam **aumento de risco nos dois extremos de temperatura** para mortalidade total, mortalidade por hipertensivas, mortalidade por isquemia cardíaca e mortalidade por arritmias (RR P01 e P99 > 1). Para internações por insuficiência cardíaca, o padrão é distinto: **associação inversa no calor** na Metropolitana I e na Serrana, a ser interpretada com cautela. Em umidade, as associações são heterogêneas e algumas são inversas. Não há um padrão único de que o frio aumenta todos os desfechos.",
  "",
  "### 5.2 Heterogeneidade entre subtipos",
  "",
  "A Tabela 4 resume, por desfecho, o número de modelos com FDR e a mediana dos RR em P01/P99.",
  "",
  knitr::kable(
    card |>
      dplyr::group_by(desfecho) |>
      dplyr::summarise(
        n = dplyr::n(),
        `FDR < 0,05` = sum(fdr_significante, na.rm = TRUE),
        `Mediana RR P01` = sprintf("%.2f", median(rr_p01, na.rm = TRUE)),
        `Mediana RR P99` = sprintf("%.2f", median(rr_p99, na.rm = TRUE)),
        `RR máximo` = sprintf("%.2f", max(rr_max, na.rm = TRUE)),
        .groups = "drop"
      ) |>
      dplyr::mutate(Desfecho = desfecho) |>
      dplyr::select(Desfecho, n, `FDR < 0,05`, `Mediana RR P01`,
                    `Mediana RR P99`, `RR máximo`),
    format = "pipe", align = "lrrrrr",
    caption = "Tabela 4. Heterogeneidade dos modelos por desfecho cardiovascular."
  ),
  "",
  "---",
  "",
  "## 6. Sensibilidade e robustez",
  "",
  paste0(
    "A sensibilidade direcionada aos ", nrow(estab),
    " modelos com FDR < 0,05 avaliou lag máximo (7/14/21), exclusão da pandemia ",
    "e dia da semana numérico. **", n_estab_zero, " de ", nrow(estab),
    "** modelos não apresentaram nenhuma flag de instabilidade. ",
    "As instabilidades concentraram-se em mudanças de defasagem; não houve flag ",
    "de dependência da pandemia ou de codificação do dia da semana."
  ),
  "",
  knitr::kable(
    estab_tab,
    format = "pipe",
    align = paste0("l", paste(rep("r", max(0, ncol(estab_tab) - 1)),
                              collapse = "")),
    caption = "Tabela 5. Número de flags de sensibilidade entre os modelos com FDR < 0,05."
  ),
  "",
  paste0(
    "O índice de calor foi avaliado como exposição secundária em ", n_heat,
    " modelos (desfechos totais de morbidade e mortalidade, 9 macrorregiões); ",
    n_heat_p, " apresentaram p < 0,05 sem correção de múltiplas comparações. ",
    "Esses resultados são exploratórios e não entram na priorização principal."
  ),
  "",
  paste0(
    "O PM2,5 mensal do VIGIAR foi incluído como termo linear em ", pm25_n,
    " modelos de sensibilidade (desfechos totais de morbidade e mortalidade). ",
    "As razões medianas de RR com/sem PM2,5 ficaram próximas de 1,00 ",
    "(desvio máximo em log: ", sprintf("%.3f", pm25_ratio), "), e o número ",
    "máximo de modelos com mudança >10% foi ", pm25_mud, ". ",
    "Isso sugere que o ajuste pelo nível mensal de poluição não altera ",
    "materialmente as associações com temperatura/umidade. Entretanto, essa ",
    "análise NÃO estima efeito agudo de PM2,5: a série é mensal e foi atribuída ",
    "a todos os dias do mês. Para DLNM diário de PM2,5 é necessária uma série ",
    "diária (ver 05_documentacao/PM25_DLNM_METODOLOGIA.md)."
  ),
  "",
  paste0(
    "Na aplicação das três formas solicitadas (", pm25_formas_n,
    " modelos), as formas 1 e 2 (cross-basis de PM2,5) apresentaram ",
    "colinearidade extrema com a série mensal atribuída aos dias ",
    "(kappa mediano de até ", sprintf("%.0f", pm25_formas_kappa), "), ",
    "sem mudança material das estimativas de temperatura (no máximo ",
    pm25_formas_mud, " modelo com mudança >10% em cada forma). ",
    "A forma 3 (termo linear com lag 0 e médias móveis 0–3, 0–7 e 0–14 dias) ",
    "também produziu razões medianas próximas de 1,00. ",
    "Esses resultados reforçam que o ajuste pelo nível mensal de PM2,5 não ",
    "altera as associações com temperatura, mas não substituem uma análise ",
    "de PM2,5 diário."
  ),
  "",
  "---",
  "",
  "## 7. Comparação cardiovascular × cerebrovascular",
  "",
  "### 7.1 Achados cerebrovasculares de referência",
  "",
  knitr::kable(
    top_e,
    format = "pipe", align = "lllrrrl",
    caption = "Tabela 6. Achados cerebrovasculares robustos e com cautela no refit harmonizado."
  ),
  "",
  paste0(
    "No grupo cerebrovascular, os achados robustos distribuem-se entre os dois extremos: ",
    "óbitos totais e hemorrágicos na Metropolitana I (P01), internações totais na ",
    "Metropolitana I (P99), internações totais no Noroeste (P01) e internações totais ",
    "no Norte (P01 para umidade). O padrão não é uniforme e deve ser lido por desfecho, ",
    "exposição e macrorregião (Tabela 6)."
  ),
  "",
  "### 7.2 Contrastes invariantes à centragem",
  "",
  paste0(
    "Foram comparados ", nrow(sintese), " pares desfecho × exposição × macrorregião. ",
    "A mediana das razões cardio/cérebro foi ",
    sprintf("%.2f", median(sintese$ratio_rel_p01, na.rm = TRUE)),
    " para P01 e ",
    sprintf("%.2f", median(sintese$ratio_rel_p99, na.rm = TRUE)),
    " para P99, com dispersão relevante entre regiões. ",
    "Entretanto, o teste z aproximado (que ignora a correlação entre desfechos) ",
    "não reteve nenhuma diferença após FDR; os ICs aproximados são conservadores. ",
    "O teste formal de interação, mais adequado, identificou ", n_inter_fdr,
    " de ", n_inter, " interações com FDR < 0,05."
  ),
  "",
  knitr::kable(
    inter_tab,
    format = "pipe", align = "llrr",
    caption = "Tabela 7. Teste formal de interação grupo × cross-basis, por par e exposição."
  ),
  "",
  paste0(
    "As diferenças de magnitude >20% com suporte formal (", n_relev,
    " de ", nrow(sintese), ") estão listadas na Tabela 8. Elas se concentram em ",
    "Metropolitana I (7), Metropolitana II (6), Centro-Sul (4) e Médio Paraíba (4); ",
    "21 envolvem umidade e 12 envolvem temperatura. O sentido não é uniforme: ",
    "em alguns pares o contraste é mais forte no cardiovascular; em outros, no ",
    "cerebrovascular."
  ),
  "",
  knitr::kable(
    relev,
    format = "pipe", align = "lllrrr",
    caption = "Tabela 8. Top 20 diferenças relevantes (razão cardio/cérebro >20% e interação FDR < 0,05). Razão >1 = contraste mais forte no cardiovascular."
  ),
  "",
  "### 7.3 Validação contra a tabela cerebrovascular original",
  "",
  paste0(
    "O refit cerebrovascular usou os mesmos microdados, clima, população e ",
    "especificação. A tabela original da frente 01 usa um `cen` que não é ",
    "reprodutível como o mínimo da curva cumulativa do modelo salvo. Quando o ",
    "refit é recentrado nesse `cen` original, a correlação com os RRs publicados ",
    "é **", sprintf("%.4f", valid_r), "** (diferença absoluta mediana ",
    sprintf("%.4f", valid_mad), "; ", nrow(valid), " pares). ",
    "Sem o recentramento, a correlação cai para ",
    sprintf("%.3f", valid_bruto_r),
    ", evidenciando que a diferença aparente é de referência, não de modelo."
  ),
  "",
  "---",
  "",
  "## 8. Diferenças metodológicas registradas",
  "",
  "| Item | Frente 01 (cerebrovascular original) | Frente 02 (cardiovascular, este estudo) |",
  "|---|---|---|",
  "| Unidade de análise | 9 macrorregiões | 9 macrorregiões (idênticas) |",
  "| Período | 2010–2025 | 2010–2025 |",
  "| Exposições principais | Temperatura e umidade | Temperatura e umidade (idênticas) |",
  "| Cross-basis | ns(df=4) × ns(logknots, df=3), lag 14 | Idêntico |",
  "| Tendência | ns(tempo, df=7×n_anos) | Idêntico |",
  "| Dia da semana | Fator (7 níveis) | Fator (7 níveis) |",
  "| Família | Quasi-Poisson; NB se dispersão >3 | Idêntico |",
  "| Offset | log(população) | Idêntico |",
  "| Centragem | `cen` reportado na tabela original | P50 primário; MMT diagnóstico + contrastes P50 |",
  "| PM2,5 | Não incluído na especificação registrada dos modelos principais | Mensal (VIGIAR), usado em sensibilidade como termo linear; não é DLNM diário |",
  "| Influenza | `influenza_lag7` ausente/NA na base macro | Não incluído |",
  "| HAC | Newey-West 21 lags quando estimável | Idêntico; NB sem HAC |",
  "| Comparação | — | Contrastes P50 + modelo empilhado com vcov clusterizada por data |",
  "",
  "> **Nenhum arquivo, script ou resultado da frente 01 foi alterado.** A frente 02 lê os microdados e as séries climáticas/populacionais em modo somente leitura.",
  "",
  "---",
  "",
  "## 9. Limitações",
  "",
  "1. **Delineamento ecológico:** associações macrorregionais não implicam causalidade individual.",
  "2. **MMT na borda:** em alguns modelos o mínimo da curva cumulativa ocorre no extremo da exposição, tornando o RR absoluto dependente da referência. Por isso a comparação usa contrastes P50.",
  "3. **Estimativas extremas:** subgrupos raros e caudas de exposição podem produzir RR muito altos com IC amplo; esses modelos foram sinalizados e não sustentam os achados principais.",
  "4. **Múltiplas comparações:** FDR foi aplicado, mas a priorização envolve múltiplas dimensões (RR, AUC, sensibilidade); o caráter é exploratório.",
  "5. **SIM 2025 indisponível:** óbitos de 2025 usam SIH hospitalar (MORTE=1), subestimando óbitos fora do hospital.",
  "6. **PM2,5 não diário:** o VIGIAR fornece PM2,5 mensal/anual; foi usado como termo linear em sensibilidade. Não há estimativa de efeito agudo diário de PM2,5, e confundimento residual por poluentes é possível.",
  "7. **Umidade e temperatura correlacionadas:** a exposição complementar mitiga, mas não elimina colinearidade.",
  "8. **Teste de interação:** a vcov clusterizada por data acomoda correlação contemporânea entre os dois desfechos, mas não elimina autocorrelação serial residual; os p-valores devem ser lidos com cautela.",
  "9. **Comparação aproximada:** o teste z de contrastes ignora a correlação entre desfechos e é conservador; o teste formal é o modelo empilhado.",
  "10. **Codificação CID:** predomínio de códigos inespecíficos (ex.: I64 no grupo cerebrovascular; I50 e I10–I15 no cardiovascular) pode diluir diferenças entre subtipos.",
  "",
  "---",
  "",
  "## 10. Reprodutibilidade e arquivos",
  "",
  "### 10.1 Ordem de execução",
  "",
  "```bash",
  "cd 02_DLNMs_RJ_cardiovascular",
  "Rscript 02_scripts/02_auditar_dados.R",
  "Rscript 02_scripts/03_construir_base_analitica.R",
  "Rscript 02_scripts/04_ajustar_dlnm.R cardio",
  "Rscript 02_scripts/04_ajustar_dlnm.R cerebro",
  "Rscript 02_scripts/05_sensibilidade.R",
  "Rscript 02_scripts/05b_sensibilidade_fdr.R",
  "Rscript 02_scripts/06_priorizacao.R",
  "Rscript 02_scripts/07_comparar_cerebrovascular.R",
  "Rscript 02_scripts/08_comparacao_interacao.R",
  "Rscript 02_scripts/08b_sintese_comparacao.R",
  "Rscript 02_scripts/09_gerar_figuras.R",
  "Rscript 02_scripts/10_relatorio_tecnico.R",
  "Rscript 02_scripts/11_validar_benchmark.R",
  "Rscript 02_scripts/12_baixar_pm25_vigiar.R",
  "Rscript 02_scripts/13_sensibilidade_pm25.R",
  "```",
  "",
  "### 10.2 Produtos principais",
  "",
  "| Caminho | Conteúdo |",
  "|---|---|",
  "| `01_dados/processados/dataset_dlnm_cardio_macro.rds` | Base analítica cardiovascular |",
  "| `01_dados/processados/dataset_dlnm_cerebro_macro.rds` | Base cerebrovascular harmonizada |",
  "| `03_resultados/modelos/modelos_dlnm_cardio.rds` | Modelos compactados |",
  "| `03_resultados/modelos/curvas_dlnm_cardio.rds` | Curvas e superfícies |",
  "| `03_resultados/tabelas/tabela_resumo_dlnm_cardio.csv` | Estimativas por modelo |",
  "| `03_resultados/tabelas/priorizacao_modelos_cardio.csv` | Priorização e flags |",
  "| `03_resultados/tabelas/comparacao_sintese.csv` | Comparação cardio × cerebro |",
  "| `03_resultados/tabelas/comparacao_interacao_empilhada.csv` | Teste formal de interação |",
  "| `03_resultados/figuras/` | Curvas, lag-resposta, heatmaps, 3D, forest |",
  "| `04_auditoria/` | Auditoria de dados, ajustes e sensibilidade |",
  "",
  "### 10.3 Validação",
  "",
  paste0(
    "O script `11_validar_benchmark.R` verifica existência de arquivos, ",
    "número de modelos, ausência de NA nos preditores, contagens, consistência ",
    "das datas, hashes SHA-256 e reprodutibilidade dos principais números. ",
    "O relatório de validação é salvo em `04_auditoria/validacao_benchmark.csv`."
  ),
  "",
  "---",
  "",
  "## 11. Conclusões",
  "",
  "1. **Há associação entre clima e doenças cardiovasculares** no RJ. Na Metropolitana I, os achados robustos indicam **aumento de risco nos dois extremos de temperatura** para mortalidade total, hipertensivas, isquemia cardíaca e arritmias; para insuficiência cardíaca, o padrão é heterogêneo e inclui associação inversa no calor.",
  "2. **O padrão cerebrovascular** também ocorre nos dois extremos, com achados robustos para óbitos totais/hemorrágicos na Metropolitana I, internações totais na Metropolitana I e no Noroeste, e um achado inverso para umidade no Norte.",
  "3. **As diferenças entre grupos existem, mas não são universais:** 41/90 testes formais de interação foram significativos, porém 42% das razões de contraste no P01 e 40% no P99 ficaram entre 0,8 e 1,2. Diferenças >20% com suporte formal ocorreram em 33/126 comparações, concentradas em Metropolitana I/II, Centro-Sul e Médio Paraíba, e mais frequentemente para umidade.",
  "4. **A comparação é sensível à referência:** RR absolutos centrados no MMT não são diretamente comparáveis quando o MMT difere. A referência primária adotada foi o P50, e a comparação usa contrastes invariantes à centragem.",
  "5. **Não se deve concluir diferença apenas porque um grupo foi significativo e o outro não.** O teste formal de interação e os contrastes P50 são as ferramentas apropriadas; os resultados mostram heterogeneidade regional e por subtipo, não uma diferença global uniforme.",
  "",
  "---",
  "",
  "## 12. Referências metodológicas",
  "",
  "- Gasparrini A, Armstrong B, Kenward MG. Distributed lag non-linear models. *Stat Med*. 2010;29(21):2224–2234.",
  "- Gasparrini A. Modeling exposure-lag-response associations with distributed lag non-linear models. *Stat Med*. 2014;33(5):881–899.",
  "- Bhaskaran K, Gasparrini A, Hajat S, Smeeth L, Armstrong B. Time series regression studies in environmental epidemiology. *Int J Epidemiol*. 2013;42(4):1187–1195.",
  "- Armstrong B, Gasparrini A, Tobias A. Conditional Poisson models: a flexible alternative to conditional logistic case cross-over analysis. *BMC Med Res Methodol*. 2014;14:122.",
  "- Newey WK, West KD. A simple, positive semi-definite, heteroskedasticity and autocorrelation consistent covariance matrix. *Econometrica*. 1987;55(3):703–708.",
  "- Benjamini Y, Hochberg Y. Controlling the false discovery rate. *J R Stat Soc B*. 1995;57(1):289–300.",
  ""
)

writeLines(linhas, file.path(DIRS$relatorios,
                             "RELATORIO_TECNICO_DLNM_CARDIOVASCULAR.md"))

# Sumário executivo curto
sumario <- c(
  "# Sumário executivo — DLNM cardiovascular (2010–2025)",
  "",
  paste0("**Modelos cardiovasculares:** ", nrow(card),
         " | **FDR < 0,05:** ", n_fdr_c,
         " | **robustos:** ", n_rob_c,
         " | **com cautela:** ", n_caut_c),
  paste0("**Modelos cerebrovasculares:** ", nrow(cere),
         " | **FDR < 0,05:** ", n_fdr_e,
         " | **robustos:** ", n_rob_e,
         " | **com cautela:** ", n_caut_e),
  paste0("**Internações cardiovasculares:** ", fmt_num(total_adm),
         " | **óbitos:** ", fmt_num(total_ob)),
  paste0("**Internações cerebrovasculares:** ", fmt_num(cere_total_adm),
         " | **óbitos:** ", fmt_num(cere_total_ob)),
  "",
  "## Achados cardiovasculares robustos",
  "",
  knitr::kable(top_c |> dplyr::filter(Categoria == "Robusto"),
               format = "pipe", align = "lllrrrl"),
  "",
  "## Comparação",
  "",
  paste0("- Testes formais de interação com FDR < 0,05: **", n_inter_fdr,
         "/", n_inter, "**."),
  paste0("- Diferenças de magnitude >20% com suporte formal: **", n_relev,
         "/", nrow(sintese), "**."),
  paste0("- Validação do refit cerebrovascular: r = **",
         sprintf("%.4f", valid_r), "** após recentramento no `cen` original."),
  "",
  "Leitura: as associações robustas aparecem nos dois extremos de temperatura, com heterogeneidade por desfecho e macrorregião; não há um padrão global único. As diferenças cardio × cerebro são regionais e por subtipo."
)

writeLines(sumario, file.path(DIRS$relatorios,
                              "SUMARIO_EXECUTIVO_CARDIOVASCULAR.md"))

log_msg("INFO", "Relatórios salvos em ", DIRS$relatorios)