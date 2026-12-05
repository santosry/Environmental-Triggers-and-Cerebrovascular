# Reanálise DLNM cerebrovascular 2010–2024

Esta pasta resolve os dois bloqueios da versão anterior do manuscrito.

1. **Fallback SIH de 2025 removido da análise principal.** A análise principal vai de 2010 a 2024, com óbitos do SIM. O fallback hospitalar de 2025 aparece apenas em uma sensibilidade separada e não foi usado nos resultados principais.
2. **Resultados reproduzíveis.** Os 128 modelos foram reajustados com a mesma especificação documentada, referência no MMT, e os produtos foram regenerados a partir da base local. A tag `v1.1.0` contém os scripts, as tabelas, as figuras e o manifesto SHA-256.

## Como executar

A partir desta pasta:

```bash
Rscript scripts/01_ajustar_2010_2024.R
Rscript scripts/02_sensibilidade_2010_2024.R
Rscript scripts/02b_consolidar_flags_2010_2024.R
Rscript scripts/03_priorizacao_2010_2024.R
Rscript scripts/04_estratificado_sexo_idade_2010_2024.R
Rscript scripts/07_figura_forest_2010_2024.R
Rscript scripts/08_sensibilidade_pm25_2010_2024.R
Rscript scripts/09_sensibilidade_mmt_2010_2024.R
Rscript scripts/10_painel_d_pm25.R
python scripts/11_compor_painel.py
Rscript scripts/05_tabelas_figuras_2010_2024.R
scripts/05b_figuras_rbepid_2024.R
Rscript scripts/06_auditoria_territorial_raca_vinculacao.R
```

Ou:

```bash
Rscript scripts/run_all.R
```

Requisitos: R ≥ 4.4, com `dlnm`, `mgcv`, `MASS`, `sandwich`, `dplyr`, `readr`, `tibble`, `tidyr`, `purrr`, `stringr`, `ggplot2`, `patchwork`, `scales`, `sf` e `geobr`.

## Entrada

- `../data_processed/dataset_dlnm_macrorregiao.rds`, filtrado para 2010–2024.
- `../data_processed/lookup_municipio_macrorregiao.csv`.
- Microdados individuais em `../data_interim/` para a estratificação por sexo e idade.
- Microdados brutos em `../data_raw/sih` e `../data_raw/sim` para a auditoria territorial e de raça/cor.

O SHA-256 dos arquivos usados e gerados está em `outputs/tables/manifest_sha256.csv`.

## Especificação

- DLNM com spline natural da exposição (4 gl) × spline natural dos lags (3 gl, lag 0–14).
- Tendência temporal com 7 gl por ano, dia da semana, feriado, pandemia e exposição complementar (3 gl).
- Offset log-população.
- Quasi-Poisson, com binomial negativa quando a dispersão excedeu 3.
- Referência no MMT.
- IC95% do modelo e Newey-West HAC (21 lags).
- FDR de Benjamini-Hochberg.

## Principais resultados

| Indicador | Valor |
|---|---:|
| Internações 2010–2024 | 267.774 |
| Óbitos SIM 2010–2024 | 147.259 |
| Combinações avaliadas | 128 |
| Modelos estimáveis | 120 |
| FDR < 0,05 | 14 |
| Achados priorizados | 12 |
| Robustos | 2 |
| Com cautela | 10 |
| Exploratórios por magnitude | 51 |
| Falhas de modelo | 2 |
| Modelos estratificados por sexo e idade | 144 |
| Estratificados com FDR < 0,05 | 39 |

Os dois achados robustos estão na Metropolitana I e envolvem temperatura e mortalidade.

- Óbitos totais, RR máximo 1,47 (IC95% 1,22–1,76), 30,8°C, MMT 25,3°C.
- Óbitos I60–I64, RR máximo 1,30 (IC95% 1,04–1,62), 30,8°C, MMT 25,1°C.

O achado de umidade na Serrana para internações tem RR máximo 2,79 (IC95% 1,23–6,34), mas foi classificado com cautela porque variou com a defasagem.

## Saídas

- `outputs/tables/tabela1_contagens_2010_2024.csv`
- `outputs/tables/tabela2_priorizados_2010_2024.csv`
- `outputs/tables/tabela2_formatada.md`
- `outputs/tables/tabela3_frentes_lacunas_2010_2024.csv`
- `outputs/tables/priorizacao_2010_2024.csv`
- `outputs/tables/tabela_modelos_resumo_2010_2024.csv`
- `outputs/tables/sensibilidade_*_2010_2024.csv`
- `outputs/tables/sensibilidade_pm25_2010_2024.csv`
- `outputs/tables/sensibilidade_mmt_p50_2010_2024.csv`
- `outputs/tables/sensibilidade_pm25_resumo_2010_2024.csv`
- `outputs/tables/pm25_descritivo_geral_2010_2024.csv`
- `outputs/tables/validacao_bayesiana_2010_2024.csv`
- `outputs/tables/auditoria_*_2010_2024.csv`
- `outputs/figures/figura1_exposicao_resposta.png`
- `outputs/figures/figura2_forest.png`
- `outputs/figures/figura3_subtipos.png`
- `outputs/figures/figura2_mapa_rr.png` (figura final do RBEPID)
- `outputs/figures/figura3_grupos_cid.png` (figura final do RBEPID)
- `outputs/figures/figura4_extremos.png`
- `outputs/figures/figuraS1_mapa_rr_macrorregioes.png`

## Notas

- 2025 não entra na análise principal. O fallback de 2025 preencheu 3.758 óbitos hospitalares, mas não preservou a distribuição completa por subtipo.
- A sensibilidade com 2025 reestimou 36 modelos de mortalidade. Apenas dois tiveram mudança > 20% no RR máximo, ambos em modelos não priorizados da Baixada Litorânea.
- A raça/cor não foi preservada na base analítica. Nos microdados brutos, estava ignorada em 25,5% dos registros do SIH e em 1,0% do SIM.
- A vinculação individual SIH–SIM não foi possível por falta de identificador comum.
- A análise territorial usou residência. Em 94,9% das internações, a macrorregião de residência coincidiu com a de internação.
