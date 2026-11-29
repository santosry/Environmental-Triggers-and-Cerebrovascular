# Dicionário de dados — Frente 02 (DLNM cardiovascular)

## 1. Bases analíticas

### `dataset_dlnm_cardio_macro.rds`

Uma linha por **data × macrorregião** (52.596 linhas = 5.844 dias × 9
macrorregiões), período 2010-01-01 a 2025-12-31.

| Variável | Tipo | Descrição |
|---|---|---|
| `data` | Date | Data do evento (internação: `DT_INTER`; óbito: `DTOBITO`) |
| `ano`, `mes`, `dia_ano` | inteiro | Componentes de calendário |
| `macro_regiao` | caractere | Macrorregião de saúde de residência (9) |
| `temp_med` | numérico | Temperatura média diária (°C), INMET |
| `temp_min`, `temp_max` | numérico | Temperaturas mínima/máxima diárias (°C) |
| `ur_med` | numérico | Umidade relativa média diária (%) |
| `n_estacoes` | inteiro | Número de estações INMET agregadas na macrorregião |
| `populacao_macrorregiao_ano` | numérico | População residente agregada (SIDRA/IBGE) |
| `n_municipios` | inteiro | Municípios com população no ano |
| `offset_log_populacao` | numérico | `log(populacao_macrorregiao_ano)` |
| `dow` | fator | Dia da semana (seg–dom) |
| `feriado` | lógico | Feriado nacional/estadual do RJ |
| `pandemia` | lógico | 2020-03-01 a 2022-12-31 |
| `tempo` | numérico | Anos desde 2010-01-01 (`(data - início)/365,25`) |
| `heat_index` | numérico | Índice de calor de Rothfusz (°C), exposição secundária |
| `fonte_obitos` | caractere | `SIM` (2010–2024) ou `SIH (fallback 2025)` |

### Desfechos cardiovasculares

Para cada grupo `g` (ver lista abaixo), a base contém:

- `internacoes_<g>`: contagem diária de AIHs com CID principal no grupo;
- `obitos_<g>`: contagem diária de óbitos (SIM; SIH hospitalar em 2025).

Grupos:

| Sufixo | CID-10 | Rótulo |
|---|---|---|
| `cardio_total` | I00–I59 + I70–I99 | Total cardiovascular não cerebrovascular |
| `cardio_I00_I09` | I00–I09 | Febre reumática e valvopatias reumáticas |
| `cardio_I10_I15` | I10–I15 | Doenças hipertensivas |
| `cardio_I20_I25` | I20–I25 | Doenças isquêmicas do coração |
| `cardio_I26_I28` | I26–I28 | Cor pulmonale e circulação pulmonar |
| `cardio_I30_I33` | I30–I33 | Pericardite/endocardite aguda |
| `cardio_I34_I37` | I34–I37 | Valvopatias não reumáticas |
| `cardio_I38_I41` | I38–I41 | Endocardite/miocardite em outras doenças |
| `cardio_I44_I49` | I44–I49 | Arritmias e distúrbios de condução |
| `cardio_I50` | I50 | Insuficiência cardíaca |
| `cardio_I51_I52` | I51–I52 | Complicações e outras doenças cardíacas |
| `cardio_I70_I79` | I70–I79 | Doenças das artérias/arteríolas/capilares |
| `cardio_I80_I89` | I80–I89 | Doenças das veias e vasos linfáticos |
| `cardio_I95_I99` | I95–I99 | Outras doenças do aparelho circulatório |

### `dataset_dlnm_cerebro_macro.rds`

Mesma estrutura de exposições/população/calendário. Desfechos:

| Variável | CID-10 |
|---|---|
| `internacoes_cerebro_total`, `obitos_cerebro_total` | I60–I69 |
| `internacoes_cerebro_isquemico`, `obitos_cerebro_isquemico` | I63 |
| `internacoes_cerebro_hemorragico`, `obitos_cerebro_hemorragico` | I60–I62 |

### `dataset_dlnm_comparacao_macro.rds`

Une as duas bases para o modelo empilhado (comparação). Contém os desfechos
cardio e cerebro, além das exposições e covariáveis comuns.

---

## 2. Tabelas de resultados

| Arquivo | Conteúdo |
|---|---|
| `tabela_resumo_dlnm_cardio.csv` | Uma linha por modelo: família, dispersão, p, FDR, RR em P01/P50/P99, IC, MMT, lag do RR máximo |
| `tabela_auc_dlnm_cardio.csv` | AUC de excesso/proteção de RR, p, FDR, categoria |
| `diagnosticos_dlnm_cardio.csv` | Durbin-Watson, Ljung-Box, ACF, dispersão, convergência |
| `especificacao_dlnm_cardio.csv` | Especificação de cada modelo |
| `priorizacao_modelos_cardio.csv` | Flags, escore, categoria final |
| `sensibilidade_*.csv` | Lag, pandemia, dow, heat index, df |
| `comparacao_aproximada_rr.csv` | Contrastes P01/P50 e P99/P50 cardio vs. cerebro |
| `comparacao_sintese.csv` | Síntese com teste formal de interação |
| `comparacao_interacao_empilhada.csv` | Wald, p, FDR por par/região/exposição |
| `validacao_refit_cerebro_vs_original_recentrado.csv` | Reprodução da tabela original após recentramento |

---

## 3. Convenções

- **RR P01/P99**: RR cumulativo (0–14 dias) no percentil 1/99 da exposição,
  centrado no **P50** do modelo. O MMT é reportado como diagnóstico.
- **RR relativo ao P50**: `RR(Pxx)/RR(P50)`, usado na comparação.
- **AUC de excesso**: integral trapezoidal de `max(RR(x) - 1, 0)` na faixa de
  exposição predita.
- **FDR**: Benjamini-Hochberg dentro de cada domínio (cardio ou cerebro).
- **p interação**: Wald conjunto dos coeficientes do cross-basis cardio vs.
  cerebro no modelo empilhado, com vcov clusterizada por data.
- **Categoria robusta**: FDR < 0,05, IC95% exclui 1, magnitude relevante, sem
  flags críticas e sensibilidade estável.

---

## 4. Unidades e escalas

- Temperatura: °C.
- Umidade: %.
- Contagens: eventos/dia.
- Offset: log(população).
- RR: adimensional.
- Defasagem: dias (0–14).
