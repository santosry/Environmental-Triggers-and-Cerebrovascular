# Frente 02 — DLNM cardiovascular e comparação com cerebrovascular

📁 **Parte do monorepo** [Gatilhos Ambientais e Doenças Cardiovasculares e Cerebrovasculares](../README.md)

Esta frente aplica **Distributed Lag Non-linear Models (DLNM)** às doenças
**cardiovasculares não cerebrovasculares** no estado do Rio de Janeiro
(2010–2025) e compara formalmente o padrão de associação com o grupo
**cerebrovascular** já estudado na Frente 01.

> **Pergunta central:** existem diferenças no padrão de associação entre
> exposições climáticas e doenças cardiovasculares vs. cerebrovasculares no
> estado do Rio de Janeiro?

> **Escopo desta etapa:** exclusivamente DLNM. Os modelos GAM serão
> desenvolvidos em uma segunda etapa e **não** foram alterados aqui.

---

## Sumário

- [Definição dos desfechos](#definição-dos-desfechos)
- [Estrutura](#estrutura)
- [Dados](#dados)
- [Métodos](#métodos)
- [Decisão metodológica central: centragem](#decisão-metodológica-central-centragem)
- [Resultados principais](#resultados-principais)
- [Comparação cardiovascular × cerebrovascular](#comparação-cardiovascular--cerebrovascular)
- [Diferenças em relação à Frente 01](#diferenças-em-relação-à-frente-01)
- [Sensibilidade e robustez](#sensibilidade-e-robustez)
- [Reprodutibilidade](#reprodutibilidade)
- [Produtos](#produtos)
- [Limitações](#limitações)

---

## Definição dos desfechos

**Cardiovascular (não cerebrovascular):** CID-10 **I00–I99 excluindo I60–I69**.
Essa definição evita sobreposição com o desfecho cerebrovascular da Frente 01.
Os subgrupos analisados são mutuamente exclusivos:

| Grupo | CID-10 | Internações (SIH, 2010–2025) | Óbitos (SIM 2010–2024 + SIH 2025) |
|---|---|---:|---:|
| Total cardiovascular | I00–I59 + I70–I99 | **919.121** | **403.242** |
| Isquemia cardíaca | I20–I25 | 291.881 | 180.027 |
| Insuficiência cardíaca | I50 | 204.821 | 45.377 |
| Doenças hipertensivas | I10–I15 | 78.516 | 97.755 |
| Arritmias e condução | I44–I49 | 57.908 | 22.057 |
| Doenças arteriais | I70–I79 | 109.549 | 18.049 |
| Doenças venosas/linfáticas | I80–I89 | 137.838 | 6.512 |

**Cerebrovascular (referência):** I60–I69 (total), I63 (isquêmico) e I60–I62
(hemorrágico). A base cerebrovascular foi **reconstruída** com o mesmo pipeline,
período, clima, população e especificação, para garantir comparabilidade.

> Óbitos de 2025: o SIM não está disponível; usa-se o SIH hospitalar
> (`MORTE = 1`) como *fallback*, conforme a Frente 01. Em 2025 foram 5.454
> óbitos cardiovasculares e 3.758 cerebrovasculares. As contagens de subgrupos
> somam o total de cada domínio.

---

## Estrutura

```
02_DLNMs_RJ_cardiovascular/
├── README.md
├── 01_dados/
│   ├── intermediarios/
│   │   ├── eventos_sih_cardio.rds
│   │   ├── eventos_sim_cardio.rds
│   │   └── qualidade_arquivos_brutos.rds
│   ├── brutos_pm25/                # download VIGIAR (quando disponível)
│   └── processados/
│       ├── dataset_dlnm_cardio_macro.rds/.csv
│       ├── dataset_dlnm_cerebro_macro.rds/.csv
│       ├── dataset_dlnm_comparacao_macro.rds
│       ├── pm25_macro_mensal.csv
│       └── metadados_desfechos.csv
├── 02_scripts/
│   ├── 00_config.R
│   ├── 01_utils.R
│   ├── R/dlnm_core.R               # funções DLNM reutilizáveis
│   ├── 02_auditar_dados.R
│   ├── 03_construir_base_analitica.R
│   ├── 04_ajustar_dlnm.R
│   ├── 05_sensibilidade.R
│   ├── 05b_sensibilidade_fdr.R
│   ├── 06_priorizacao.R
│   ├── 07_comparar_cerebrovascular.R
│   ├── 08_comparacao_interacao.R
│   ├── 08b_sintese_comparacao.R
│   ├── 09_gerar_figuras.R
│   ├── 10_relatorio_tecnico.R
│   ├── 11_validar_benchmark.R
│   ├── 12_baixar_pm25_vigiar.R
│   ├── 13_sensibilidade_pm25.R
│   ├── 14_pm25_tres_formas.R
│   └── run_all.R
├── 03_resultados/
│   ├── modelos/                    # modelos compactados + curvas
│   ├── tabelas/                    # estimativas, AUC, priorização, comparação
│   ├── figuras/                    # curvas, lag-resposta, heatmaps, 3D, forest
│   ├── relatorios/                 # relatório técnico e sumário executivo
│   └── logs/
├── 04_auditoria/                   # auditoria, benchmark, manifesto SHA-256
└── 05_documentacao/                # notas metodológicas
```

---

## Dados

| Fonte | Conteúdo | Escala | Uso |
|---|---|---|---|
| SIH-RD/SUS | Internações por residência | diária, município → macrorregião | Morbidade |
| SIM-DO | Óbitos por causa básica | diária, município → macrorregião | Mortalidade |
| INMET | Temperatura média, umidade relativa | diária, macrorregião | Exposições |
| SIDRA/IBGE | População residente | anual, município | Offset |
| geobr/IBGE | Centróides e malha | — | Mapeamento territorial |

- **Período:** 01/01/2010 a 31/12/2025.
- **Unidade:** 9 macrorregiões de saúde; 5.844 dias por macrorregião.
- **Sem imputação artificial:** a base final não tem NA em temperatura, umidade,
  população ou offset. O `temp_min`/`temp_max` tem 5 NA (0,009%) e não é usado
  nos modelos.

---

## Métodos

### Especificação DLNM

```
Y_t ~ crossbasis(X_t, lag = 0–14,
                 argvar = ns(df = 4),
                 arglag = ns(logknots, df = 3))
      + ns(tempo, df = 7 × n_anos)
      + dow + feriado + pandemia
      + ns(exposição_complementar, df = 3)
      + offset(log(população_macrorregião_ano))
```

- **Família:** Quasi-Poisson com link log; fallback binomial negativa se
  dispersão > 3.
- **Exposições principais:** temperatura média (`temp_med`) e umidade relativa
  (`ur_med`); a exposição complementar entra como spline natural (df = 3).
- **Centragem:** P50 da exposição como referência primária; o MMT empírico
  (mínimo da curva cumulativa) é calculado como diagnóstico e usado apenas em
  sensibilidade.
- **Erros-padrão:** Newey-West HAC (21 lags) quando estimável; modelos binomial
  negativa usam o IC do modelo (HAC não estimável).
- **Dia da semana:** fator com 7 níveis.
- **Feriados:** nacionais e estaduais do RJ, incluindo datas móveis.
- **Pandemia:** indicador 01/03/2020–31/12/2022; exclusão em sensibilidade.
- **Defasagem:** 14 dias; sensibilidade com 7 e 21 dias.

### Modelos ajustados

- **Cardiovascular:** 7 grupos × 2 tipos de desfecho (internações/óbitos) ×
  2 exposições × 9 macrorregiões = 252 combinações; **250 ajustadas** (2 falhas
  de convergência em óbitos por I80–I89 na Baia da Ilha Grande).
- **Cerebrovascular (refit):** 3 grupos × 2 tipos × 2 exposições × 9 = 108
  combinações; **90 ajustadas**. Dezoito modelos não convergiram, todos em
  desfechos isquêmicos; as falhas estão nos logs.

### Priorização

Cada modelo recebe flags de:
- FDR (Benjamini-Hochberg);
- IC95% exclui 1;
- magnitude do RR;
- AUC de excesso de RR;
- convergência/família;
- número de eventos;
- amplitude do IC;
- estabilidade em lag (7/14/21), exclusão da pandemia e dia da semana numérico.

Categorias finais: `achado_principal_robusto`, `achado_principal_com_cautela`,
`exploratorio_magnitude_alta`, `nao_prioritario`, `falha_modelo`.

---

## Decisão metodológica central: centragem

Os RR absolutos de um DLNM dependem do valor de referência (`cen`). O MMT
empírico pode cair na borda da distribuição e diferir entre grupos e
macrorregiões. Para evitar confundimento por centragem, a referência primária
desta frente é o **P50 da exposição**; o MMT é mantido como diagnóstico.

Por isso:

1. As **tabelas** usam o RR centrado no P50 de cada modelo.
2. A **comparação** usa contrastes invariantes à centragem:
   **RR(P01)/RR(P50)** e **RR(P99)/RR(P50)**.
3. O **teste formal** compara diretamente os coeficientes do *cross-basis* dos
   dois grupos, o que também é invariante à referência.

### Validação do refit cerebrovascular

O refit cerebrovascular, quando **recentrado no `cen` da tabela original**,
reproduz os RRs publicados com correlação de **0,9915** e diferença absoluta
mediana de **0,0061** (420 pares). Sem o recentramento, a correlação cai para
**0,657** — evidência de que a diferença aparente é de referência, não de modelo.
Arquivos:

- `03_resultados/tabelas/validacao_refit_cerebro_vs_original_recentrado.csv`
- `03_resultados/tabelas/validacao_refit_cerebro_vs_original_bruto.csv`

---

## Resultados principais

### Cardiovasculares

- **35 modelos** com FDR < 0,05; **8 achados robustos** e **7 com cautela**.
- Na **Metropolitana I**, os achados robustos indicam **risco aumentado nos
  dois extremos de temperatura** para:
  - óbitos totais: RR P01 1,24 (IC95% 1,16–1,32); RR P99 1,38 (1,29–1,47);
  - óbitos por hipertensivas: RR P01 1,22 (1,08–1,38); RR P99 1,63 (1,43–1,85);
  - óbitos por isquemia cardíaca: RR P01 1,25 (1,14–1,37); RR P99 1,29 (1,17–1,41);
  - óbitos por arritmias: RR P01 1,46 (1,13–1,88); RR P99 1,47 (1,14–1,91).
- Para **internações por insuficiência cardíaca**, o padrão é distinto:
  - Metropolitana I: RR P99 0,72 (0,63–0,82) — associação inversa no calor;
  - Serrana: RR P99 0,77 (0,60–0,99).
- **Médio Paraíba**: óbitos totais com RR P01 1,43 (1,18–1,74).
- **Umidade**: achados heterogêneos; na Metropolitana I, internações por
  insuficiência cardíaca com RR P01 0,72 (0,60–0,86).
- **Não há padrão único de que o frio aumenta todos os desfechos.**

### Cerebrovasculares (refit)

- **12 modelos** com FDR < 0,05; **6 robustos** e **3 com cautela**.
- Achados distribuídos entre os dois extremos:
  - óbitos totais na Metropolitana I: RR P01 1,24 (1,13–1,37); RR P99 1,27 (1,15–1,40);
  - óbitos hemorrágicos na Metropolitana I: RR P01 1,33 (1,10–1,61);
  - internações totais na Metropolitana I: RR P99 1,51 (1,04–2,19);
  - internações totais no Noroeste: RR P01 1,60 (1,04–2,48);
  - internações totais no Norte (umidade): RR P01 0,67 (0,47–0,96).

> As tabelas completas estão em
> `03_resultados/tabelas/priorizacao_modelos_cardio.csv` e
> `..._cerebro.csv`; os relatórios em `03_resultados/relatorios/`.

---

## Comparação cardiovascular × cerebrovascular

Foram comparados 8 pares de desfechos (total, isquemia, hipertensão vs.
hemorragia, insuficiência cardíaca vs. cerebrovascular), em 2 exposições e 9
macrorregiões.

- **Contrastes invariantes à centragem:** 126 comparações; nenhuma diferença
  reteve FDR no teste z aproximado (ICs conservadores).
- **Teste formal de interação (modelo empilhado):** 90 combinações;
  **41 (46%)** com FDR < 0,05.
- **Diferenças de magnitude >20% com suporte formal:** **33 de 126**,
  concentradas em Metropolitana I (7), Metropolitana II (6), Centro-Sul (4) e
  Médio Paraíba (4); **21 envolvem umidade** e **12 temperatura**.
- **Direção não uniforme:** em alguns pares o contraste é mais forte no
  cardiovascular (ex.: hipertensão vs. hemorragia na Metropolitana II,
  temperatura); em outros, no cerebrovascular (ex.: insuficiência cardíaca vs.
  cerebrovascular, umidade).

**Conclusão comparativa:** as superfícies exposição–defasagem diferem em muitas
combinações, mas as diferenças de magnitude são em geral moderadas e
heterogêneas. Não há evidência de um padrão global único de maior ou menor
sensibilidade de um grupo; a conclusão depende do desfecho, da exposição e da
macrorregião.

Arquivos:

- `03_resultados/tabelas/comparacao_aproximada_rr.csv`
- `03_resultados/tabelas/comparacao_sintese.csv`
- `03_resultados/tabelas/comparacao_interacao_empilhada.csv`
- `03_resultados/figuras/comparacao_*`

---

## Diferenças em relação à Frente 01

| Item | Frente 01 (cerebrovascular) | Frente 02 (cardiovascular) |
|---|---|---|
| Desfecho | I60–I69; G45–G46 | I00–I59 + I70–I99 (sem I60–I69) |
| Período | 2010–2025 | 2010–2025 |
| Exposições | Temperatura, umidade, índice de calor | Temperatura, umidade (principal); índice de calor (secundário) |
| Cross-basis | ns(df=4) × ns(logknots, df=3), lag 14 | Idêntico |
| Tendência | ns(tempo, df=7×n_anos) | Idêntico |
| Dia da semana | Fator | Fator |
| Família | Quasi-Poisson; NB se dispersão >3 | Idêntico |
| Offset | log(população) | Idêntico |
| Centragem | `cen` reportado na tabela original | P50 primário; MMT diagnóstico + contrastes P50 |
| PM2,5 | Não incluído na especificação registrada dos modelos principais | Mensal (VIGIAR), sensibilidade como termo linear; não é DLNM diário |
| Influenza | `influenza_lag7` ausente/NA | Não incluído |
| HAC | Newey-West 21 lags quando estimável | Idêntico; NB sem HAC |
| Comparação | — | Modelo empilhado, vcov clusterizada por data |

> **Nenhum arquivo, script ou resultado da Frente 01 foi alterado.** A Frente 02
> lê os microdados e as séries climáticas/populacionais em modo somente leitura.

---

## Sensibilidade e robustez

- **Lag máximo:** 7, 14 e 21 dias.
- **Pandemia:** exclusão de 2020–2022.
- **Dia da semana:** fator (principal) vs. numérico (alternativa).
- **Spline:** df de exposição 3 e 5 para os modelos com FDR.
- **Índice de calor:** 36 modelos secundários (desfechos totais, 9 regiões).
- **PM2,5:** 72 modelos com PM2,5 mensal (VIGIAR) como termo linear e 216
  modelos nas três formas solicitadas (dois poluentes, lag linear distribuído e
  lags fixos/médias móveis). As razões medianas de RR ficaram próximas de 1,00,
  sem mudança material das associações; as formas 1 e 2 apresentaram
  colinearidade alta porque a série é mensal.

Entre os 47 modelos com FDR < 0,05, **36 não apresentaram nenhuma flag** de
instabilidade; as flags concentraram-se em mudanças de defasagem. Não houve
flag de dependência da pandemia ou da codificação do dia da semana.

---

## Proveniência e auditabilidade

A cadeia de proveniência, os controles de integridade e os limites de auditabilidade estão em [`05_documentacao/PROVENIENCIA_E_AUDITABILIDADE.md`](05_documentacao/PROVENIENCIA_E_AUDITABILIDADE.md). A validação computacional registra 35/35 verificações aprovadas em `04_auditoria/validacao_benchmark.csv`.

## Análise estratificada por sexo, idade e raça/cor

A estratificação é uma análise de sensibilidade nas nove macrorregiões:

- `02_scripts/15_extrair_estratificado.R` extrai contagens diárias do SIH e SIM por sexo, faixa etária e raça/cor diretamente dos microdados brutos.
- `02_scripts/16_dlnm_estratificado.R sexo_idade "Macrorregião"` ajusta 48 modelos DLNM de sexo e faixa etária por macrorregião.
- `02_scripts/16_dlnm_estratificado.R raca "Macrorregião"` ajusta 16 modelos DLNM de raça/cor para óbitos por macrorregião.
- Foram planejados 576 modelos; 540 foram estimados e 100 tiveram FDR < 0,05.
- Resultados completos: `03_resultados/tabelas/tabela_dlnm_estratificado_todas_macrorregioes.csv`.
- Resumos: `tabela_dlnm_estratificado_resumo_regiao.csv` e `tabela_dlnm_estratificado_resumo_outcome_estrato.csv`.
- Completude: `04_auditoria/auditoria_estratificacao.csv`; validação das contagens: `04_auditoria/validacao_estratificacao.csv`.
- Manifesto específico: `04_auditoria/manifest_estratificacao_sha256.csv`.

A escolaridade não foi analisada porque `INSTRU`/`ESC` apresentam muitos valores ausentes. As bases completas `estratificado_sih.csv` (~61 MB) e `estratificado_sim.csv` (~20 MB) são regeneráveis pelos scripts e não são versionadas. A análise usa IC do modelo, sem Newey-West HAC, por viabilidade computacional; os modelos principais usam HAC.

## Reprodutibilidade

Executar a partir da raiz desta frente:

```bash
cd 02_DLNMs_RJ_cardiovascular
Rscript 02_scripts/02_auditar_dados.R
Rscript 02_scripts/03_construir_base_analitica.R
Rscript 02_scripts/04_ajustar_dlnm.R cardio     # ~23 min
Rscript 02_scripts/04_ajustar_dlnm.R cerebro    # ~9 min
Rscript 02_scripts/05_sensibilidade.R           # ~20 min
Rscript 02_scripts/05b_sensibilidade_fdr.R      # ~17 min
Rscript 02_scripts/06_priorizacao.R
Rscript 02_scripts/07_comparar_cerebrovascular.R
Rscript 02_scripts/08_comparacao_interacao.R    # ~5 min
Rscript 02_scripts/08b_sintese_comparacao.R
Rscript 02_scripts/09_gerar_figuras.R
Rscript 02_scripts/10_relatorio_tecnico.R
Rscript 02_scripts/12_baixar_pm25_vigiar.R
Rscript 02_scripts/13_sensibilidade_pm25.R
Rscript 02_scripts/14_pm25_tres_formas.R
Rscript 02_scripts/11_validar_benchmark.R
```

Ou, para a cadeia completa:

```bash
Rscript 02_scripts/run_all.R
```

### Ambiente

- **R 4.6.1** (testado), mínimo R ≥ 4.4.
- Pacotes: `dlnm`, `MASS`, `sandwich`, `mgcv`, `tidyverse`, `plotly`,
  `htmlwidgets`, `knitr`, `digest`, `janitor`, `vigiar` (GitHub).
- Semente: `20260619`.
- A validação (`11_validar_benchmark.R`) executa 35 checagens, incluindo refit
  de um modelo benchmark, contagens, ICs, hashes SHA-256 e sessão R. Resultado:
  **35/35 aprovadas**.

---

## Produtos

| Caminho | Conteúdo |
|---|---|
| `01_dados/processados/dataset_dlnm_cardio_macro.rds` | Base analítica cardiovascular |
| `01_dados/processados/dataset_dlnm_cerebro_macro.rds` | Base cerebrovascular harmonizada |
| `01_dados/processados/pm25_macro_mensal.csv` | PM2,5 mensal por macrorregião (VIGIAR) |
| `03_resultados/modelos/modelos_dlnm_cardio.rds` | 250 modelos compactados |
| `03_resultados/modelos/curvas_dlnm_cardio.rds` | Curvas e superfícies |
| `03_resultados/tabelas/tabela_resumo_dlnm_cardio.csv` | Estimativas por modelo |
| `03_resultados/tabelas/priorizacao_modelos_cardio.csv` | Priorização e flags |
| `03_resultados/tabelas/tabela_achados_priorizados_cardio.csv` | Tabela final dos achados robustos/cautela |
| `03_resultados/tabelas/tabela_diferencas_relevantes.csv` | Diferenças >20% com suporte formal |
| `03_resultados/tabelas/comparacao_sintese.csv` | Comparação cardio × cerebro |
| `03_resultados/tabelas/comparacao_interacao_empilhada.csv` | Teste formal de interação |
| `03_resultados/tabelas/sensibilidade_pm25.csv` | Sensibilidade com PM2,5 mensal |
| `03_resultados/tabelas/pm25_tres_formas.csv` | PM2,5 nas três formas (dois poluentes, lag linear e lags fixos) |
| `03_resultados/figuras/` | Curvas, lag-resposta, heatmaps, 3D, forest |
| `03_resultados/relatorios/RELATORIO_TECNICO_DLNM_CARDIOVASCULAR.md` | Relatório técnico completo |
| `04_auditoria/validacao_benchmark.csv` | 35 checagens de validação |
| `04_auditoria/manifest_sha256.csv` | Manifesto de integridade |

---

## Limitações

- Estudo **ecológico**: sem inferência causal individual.
- O MMT pode estar na borda; a referência primária é o P50 e o MMT é apenas diagnóstico.
- Subgrupos raros e caudas de exposição podem gerar RR extremos com IC amplo;
  esses modelos são sinalizados e não sustentam os achados principais.
- **PM2,5 não diário:** o VIGIAR fornece PM2,5 mensal/anual; foi usado como
  termo linear em sensibilidade. Não há estimativa de efeito agudo diário de
  PM2,5, e confundimento residual por poluentes é possível.
- **SIM 2025 indisponível**: fallback SIH hospitalar subestima óbitos fora do
  hospital.
- Teste de interação com alta potência: significância estatística não equivale
  a relevância clínica.
- Múltiplas comparações e priorização multidimensional: caráter exploratório.
- Códigos CID inespecíficos podem diluir diferenças entre subtipos.

---

⬅️ [Voltar ao README do monorepo](../README.md)
