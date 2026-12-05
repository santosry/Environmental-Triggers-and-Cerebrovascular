# Gatilhos Ambientais e Doenças Cardiovasculares e Cerebrovasculares no Rio de Janeiro

[![Licença](https://img.shields.io/badge/licença-MIT-blue.svg)](LICENSE)
[![Linguagens](https://img.shields.io/badge/linguagens-R%20%7C%20Python-276DC3.svg)](#)
[![Dados](https://img.shields.io/badge/dados-fontes%20públicas%20(DATASUS%2FIBGE%2FINMET)-green.svg)](#fontes-de-dados)
[![Status](https://img.shields.io/badge/status-em%20andamento-yellow.svg)](#estado-atual)

> **Repositório de pesquisa** — programa de estudo sobre a associação entre
> exposições ambientais (temperatura, umidade, índice de calor e PM2,5) e a
> morbimortalidade por doenças **cardiovasculares** e **cerebrovasculares** no
> estado do Rio de Janeiro, Brasil. A pergunta central é se os dois grupos de
> doenças apresentam **padrões distintos** de resposta às condições climáticas.

---

## Sumário

- [O grande projeto](#o-grande-projeto)
- [As frentes](#as-frentes)
  - [01 — DLNM cerebrovascular](#01--dlnm-cerebrovascular)
  - [02 — DLNM cardiovascular e comparação](#02--dlnm-cardiovascular-e-comparação)
  - [03 — Vulnerabilidade climática e RAS](#03--vulnerabilidade-climática-e-ras)
  - [Anexo — exploração de variáveis com ML](#anexo--exploração-de-variáveis-com-ml)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Resultados principais](#resultados-principais)
- [Fontes de dados](#fontes-de-dados)
- [Métodos (panorama)](#métodos-panorama)
- [Reprodutibilidade](#reprodutibilidade)
- [Como citar](#como-citar)
- [Licença](#licença)
- [Limitações e ressalvas](#limitações-e-ressalvas)
- [Contato](#contato)

---

## O grande projeto

Este repositório reúne, em um único *monorepo*, frentes complementares de um
programa de pesquisa sobre determinantes ambientais das doenças
cardiovasculares e cerebrovasculares no Rio de Janeiro. A pergunta central é:

> **Como exposições ambientais modificáveis — clima (temperatura, umidade,
> índice de calor) e poluição do ar (PM2,5) — se associam à morbimortalidade
> por doenças cardiovasculares e cerebrovasculares, e o que isso implica para a
> organização da Rede de Atenção à Saúde (RAS) do SUS no estado?**

Cada frente ataca a pergunta com um desenho próprio:

- a Frente **01** quantifica a associação exposição–desfecho **cerebrovascular**
  com **modelos de defasagem distribuída não-linear (DLNM)**;
- a Frente **02** aplica a mesma estrutura DLNM às **doenças cardiovasculares
  não cerebrovasculares** e realiza a **comparação formal** entre os dois grupos;
- a Frente **03** descreve a **morbimortalidade cerebrovascular e a rede
  assistencial** (estudo ecológico + modelo logístico multinível);
- a Frente **03** também desenvolve modelos de **IA explicável** (LightGBM + SHAP)
  para predição de óbito hospitalar e demanda de internações.

## As frentes

### 01 — DLNM cerebrovascular

📁 **[`01_DLNMs_RJ_cerebrovascular/`](01_DLNMs_RJ_cerebrovascular/README.md)**

Quantifica a associação entre variáveis climáticas diárias (temperatura média,
umidade relativa e índice de calor) e internações/óbitos cerebrovasculares
(CID-10 **I60–I69**, além de **G45–G46**), com defasagens de exposição.

- **128 combinações avaliadas** na reanálise de 2010–2024, com **120 modelos
  estimáveis**, 14 com FDR < 0,05 e 12 priorizados.
- Priorização por **FDR**, magnitude de RR, AUC de excesso de RR, IC95%, MMT e
  robustez; validação bayesiana hierárquica exploratória. O *case-crossover* não
  foi reexecutado nesta versão.
- Inclui extração de **PM2,5** (MonitorAr/VIGIAR), auditoria de qualidade
  (INMET, SIH, SIM) e superfícies 3D interativas de RR.
- **Scripts da reanálise** em
  `01_DLNMs_RJ_cerebrovascular/04_REANALISE_2010_2024/`. A versão anterior do
  pipeline permanece em
  <https://github.com/santosry/dlnm-gam-cerebrovascular-rj>.

### 02 — DLNM cardiovascular e comparação

📁 **[`02_DLNMs_RJ_cardiovascular/`](02_DLNMs_RJ_cardiovascular/README.md)**

**Nova frente deste projeto.** Aplica a mesma estrutura DLNM às doenças
cardiovasculares **não cerebrovasculares** no estado do Rio de Janeiro e compara
formalmente os padrões de associação com os desfechos cerebrovasculares.

- **Definição cardiovascular:** CID-10 **I00–I99 excluindo I60–I69** — sem
  sobreposição com o desfecho cerebrovascular.
- **7 grupos analisados:** total cardiovascular, isquemia cardíaca (I20–I25),
  insuficiência cardíaca (I50), doenças hipertensivas (I10–I15), arritmias
  (I44–I49), doenças arteriais (I70–I79) e doenças venosas/linfáticas (I80–I89).
- **250 modelos DLNM** ajustados (7 grupos × 2 tipos de desfecho × 2 exposições
  × 9 macrorregiões, com 2 falhas de convergência).
- **Base:** 919.121 internações e 403.242 óbitos cardiovasculares (2010–2025;
  óbitos de 2025 com *fallback* SIH).
- **Comparação com o grupo cerebrovascular:** refit harmonizado dos dois grupos,
  contrastes invariantes à centragem (P01/P50 e P99/P50), teste formal de
  interação em modelo empilhado com *cross-basis* específico por grupo e vcov
  clusterizada por data.
- **Achados:** 35 modelos com FDR < 0,05; 8 achados robustos e 7 com cautela.
  Na Metropolitana I, os achados robustos indicam risco aumentado nos dois
  extremos de temperatura para mortalidade total, hipertensivas, isquemia
  cardíaca e arritmias; para insuficiência cardíaca, o padrão é heterogêneo.
  **41 de 90** testes formais de interação foram significativos; diferenças de
  magnitude >20% com suporte formal ocorreram em **33 de 126** comparações,
  com heterogeneidade regional e por subtipo — não há um padrão global único.

### 03 — Vulnerabilidade climática e RAS

📁 **[`03_estudo_IA_RAS_RJ/`](03_estudo_IA_RAS_RJ/README.md)**

Estudo observacional retrospectivo (2014–2024) com modelagem logística
multinível da mortalidade intra-hospitalar cerebrovascular, análise territorial e
modelos de IA explicável.

- **Coorte:** 222.832 internações por DCV (I60–I69 + G45/G46) e 42.426 óbitos
  intra-hospitalares (19,04%), em 222 hospitais e 9 regiões de saúde.
- **GLMM logístico de 3 níveis** (`glmmTMB`, conferido em `lme4`): VPC/ICC
  hospitalar = **14,50%**; MOR = **2,039**.
- **IA explicável:** LightGBM + SHAP para óbito hospitalar e demanda mensal;
  AUC 0,678, Brier 0,140, MAE 2,36 e R² 0,673.
- **Validação de transportabilidade** em ES, MG e SP: AUC 0,628–0,646 no modelo
  reduzido, com recalibração local.
- **Análises adicionais:** desfecho em 30 dias, CNES/SIDRA, acesso territorial,
  dependência espacial e modelos bayesianos hierárquicos (INLA/BYM2).

### Aprendizado de máquina — Frente 03

📁 **[`03_estudo_IA_RAS_RJ/09_machine_learning/`](03_estudo_IA_RAS_RJ/09_machine_learning/README.md)**

A Frente 03 passou a incluir modelos supervisionados de **IA explicável** para
predição de óbito hospitalar e de demanda mensal de internações. O desenho usa
validação temporal, validação cruzada agrupada por hospital, LightGBM, SHAP,
calibração, auditoria de equidade e model cards.

- **Óbito hospitalar:** ajuste 2014–2020, calibração 2021, teste 2022–2024.
- **Demanda de internações:** painel região × mês, treino 2015–2021, teste 2022–2024.
- **Validação de transportabilidade:** três estados, 2022–2024; modelo reduzido
  com AUC 0,628–0,646 e necessidade de recalibração local.
- **Análises adicionais:** óbito em 30 dias, CNES/SIDRA, acesso territorial,
  modelos espaciais (`geobr`, `spdep`, `spatialreg`) e bayesianos (`INLA`).
- **Governança:** TRIPOD+AI, PROBAST+AI, FUTURE-AI, prevenção de vazamento,
  model cards, auditoria e manifesto SHA-256.

> **Revisão sistemática:** a antiga frente de revisão sistemática e meta-análise
> não está presente neste checkout. O material histórico permanece no histórico
> do Git; consulte o autor para o compêndio atualizado.

---

## Estrutura do repositório

```
DLNM/                                    # raiz do monorepo
├── 01_DLNMs_RJ_cerebrovascular/         # Frente 1 — DLNM cerebrovascular
│   ├── README.md
│   ├── data_raw/                        # INMET, SIH, SIM, população, malha
│   ├── data_interim/                    # séries individuais (.rds)
│   ├── data_processed/                  # datasets analíticos DLNM
│   ├── 02_MP25_RJ_exposicao/            # extração/agregação de PM2,5
│   ├── 03_AUDITORIA/                    # auditorias INMET/SIH/SIM/DLNM
│   ├── 04_REANALISE_2010_2024/          # reanálise sem fallback de 2025
│   │   ├── scripts/                     # ajuste, sensibilidade, priorização
│   │   ├── outputs/tables/              # Tabelas 1–3 e auditorias
│   │   └── outputs/figures/             # Figuras 1–4 e mapa com geobr
│   └── outputs/                         # figuras, tabelas, relatórios, 3D
│
├── 02_DLNMs_RJ_cardiovascular/          # Frente 2 — DLNM cardiovascular + comparação
│   ├── README.md
│   ├── 01_dados/
│   │   ├── intermediarios/              # eventos SIH/SIM extraídos
│   │   └── processados/                 # bases DLNM cardio/cerebro/comparação
│   ├── 02_scripts/                      # pipeline R + R/dlnm_core.R
│   ├── 03_resultados/
│   │   ├── modelos/                     # modelos compactados e curvas
│   │   ├── tabelas/                     # estimativas, priorização, comparação
│   │   ├── figuras/                     # curvas, heatmaps, 3D, forest
│   │   ├── relatorios/                  # relatório técnico e sumário
│   │   └── logs/
│   ├── 04_auditoria/                    # auditoria, benchmark, manifesto SHA-256
│   └── 05_documentacao/                 # notas metodológicas
│
├── 03_estudo_IA_RAS_RJ/                 # Frente 3 — estudo ecológico + GLMM + IA
│   ├── README.md
│   ├── 01_dados/
│   ├── 02_scripts/
│   ├── 03_analises/
│   ├── 04_resultados/
│   ├── 05_tabelas/
│   ├── 06_figuras/
│   ├── 07_literatura/
│   │   ├── frente03/                     # PDFs históricos
│   │   └── kic_2027/                     # referências do IV KIC
│   ├── 08_manuscrito/
│   ├── 09_machine_learning/             # IA: óbito e demanda, SHAP, model cards
│   │   ├── 01_dados/
│   │   ├── 02_scripts/
│   │   ├── 03_resultados/
│   │   ├── 04_tabelas/
│   │   ├── 05_figuras/
│   │   ├── 06_relatorios/
│   │   └── 07_literatura_externa/
│   ├── 10_auditoria/
│   ├── 11_reprodutibilidade/
│   ├── 12_relatorios/
│   └── 13_documentos_referencia/
│
├── .gitignore
├── CITATION.cff
├── datapackage.json
├── codemeta.json
├── FAIR.md
├── LICENSE
└── README.md
```

> **Nota:** os dados brutos volumosos (`.rds`, `.zip`, `.parquet`) não são
> versionados por limitação de tamanho. Os dados são públicos e anonimizados
> (DATASUS/IBGE/INMET); chaves de API são ignoradas.

---

## Resultados principais

### Frente 02 — DLNM cardiovascular e comparação (2010–2025)

| Indicador | Valor |
|---|---|
| Internações cardiovasculares (I00–I59 + I70–I99) | **919.121** |
| Óbitos cardiovasculares | **403.242** |
| Modelos DLNM ajustados | **250** |
| Modelos com FDR < 0,05 | **35** |
| Achados robustos / com cautela | **8 / 7** |
| Internações cerebrovasculares (refit da Frente 02) | **288.395** |
| Óbitos cerebrovasculares (refit da Frente 02) | **151.017** |
| Testes formais de interação (FDR < 0,05) | **41 de 90** |
| Diferenças de magnitude >20% com suporte formal | **33 de 126** |
| Validação do refit cerebrovascular (recentrado) | **r = 0,9915** |

**Destaques:** na Metropolitana I, os achados robustos indicam risco aumentado
nos dois extremos de temperatura para mortalidade total, hipertensivas, isquemia
cardíaca e arritmias; para insuficiência cardíaca, o padrão é heterogêneo. Para
umidade, o padrão também é heterogêneo. No grupo
cerebrovascular, os achados robustos também são dominados pelo frio (Norte,
Metropolitana I). A comparação formal mostra que as superfícies
exposição–defasagem diferem em muitas combinações (41/90), mas as diferenças de
magnitude são, em geral, moderadas e heterogêneas por região e subtipo.

### Frente 01 — DLNM cerebrovascular (reanálise 2010–2024)

| Indicador | Valor |
|---|---|
| Internações 2010–2024 | **267.774** |
| Óbitos SIM 2010–2024 | **147.259** |
| Combinações avaliadas | **128** |
| Modelos estimáveis | **120** |
| FDR < 0,05 | **14** |
| Achados principais robustos | **2** |
| Achados principais com cautela | **10** |
| Exploratórios por magnitude | **51** |
| Modelos estratificados por sexo e idade | **144** |
| Estratificados com FDR < 0,05 | **39** |

A reanálise principal está em `01_DLNMs_RJ_cerebrovascular/04_REANALISE_2010_2024/`.
O fallback hospitalar de 2025 foi excluído da análise principal e mantido apenas
como sensibilidade separada. Saídas antigas de 2010–2025 permanecem em
`01_DLNMs_RJ_cerebrovascular/outputs/` para histórico.

### Frente 03 — Vulnerabilidade climática e RAS (2014–2024)

| Indicador | Valor |
|---|---|
| Internações por DCV (SIH-RD; I60–I69 + G45/G46) | **222.832** |
| Óbitos intra-hospitalares | **42.426 (19,04%)** |
| Estabelecimentos (CNES) | 222 |
| Regiões de saúde | 9 |
| VPC / ICC hospitalar | **14,50%** |
| MOR | **2,039** |
| AUC condicional | **0,736** |
| AUC do modelo de óbito (teste temporal) | **0,678** |
| Brier do modelo de óbito | **0,140** |
| MAE da demanda | **2,36** |
| R² da demanda | **0,673** |
| Calibração bayesiana por hospital (inclinação) | **0,807** |

**Destaques:** ~14,5% da variação da letalidade cerebrovascular está **entre
hospitais**; o modelo multinível é necessário (ΔAIC ≈ 7.851 vs. modelo agrupado).
O modelo de demanda superou o naive sazonal e os modelos ETS/ARIMA/ensemble. A
validação de transportabilidade exigiu recalibração local, e as análises
bayesianas mostraram calibração heterogênea entre hospitais e dependência
espacial municipal.

---

## Fontes de dados

| Dado | Fonte | Período | Frentes |
|---|---|---|---|
| Internações por doenças do aparelho circulatório | **SIH-RD/SUS** (via `microdatasus`) | 2010–2025 (01, 02); 2014–2024 (03) | 01, 02, 03 |
| Óbitos por doenças do aparelho circulatório | **SIM-DO** (via `microdatasus`) | 2010–2024 (01, 02); 2014–2024 (03) | 01, 02, 03 |
| População residente | **IBGE/SIDRA** (tab. 6579 + Censo 2022) | 2010–2025 | 01, 02, 03 |
| Clima (temperatura, umidade) | **INMET** (via `BrazilMet`) | 2010–2025 | 01, 02 |
| PM2,5 | **MonitorAr/VIGIAR** (via Power BI API) | 2010–2025 | 01 |
| Malha e centróides municipais | **geobr/IBGE** | — | 01, 02, 03 |
| Estabelecimentos de saúde | **CNES/DATASUS** | 2014–2024 | 03 |
| Custos hospitalares | SIH-RD + **IPCA/IBGE** (tab. 1737) | 2014–2024 | 03 |
| Literatura científica | **PubMed, Scopus, SciELO** | 2020–2026 | histórico |

> Os arquivos brutos volumosos (`.rds`, `.zip`, `.parquet`) **não** são
> versionados. Os dados são públicos e anonimizados; as chaves de API
> (`api_keys.txt`) são ignoradas e não devem ser comitadas.

---

## Métodos (panorama)

| Frente | Desenho | Métodos-chave |
|---|---|---|
| 01 | Modelagem de séries temporais | **DLNM** (clima × DCV cerebrovasculares), 2010–2024, referência no **MMT**, defasagens, FDR, AUC de excesso de RR, IC95%, validação bayesiana hierárquica exploratória |
| 02 | Modelagem de séries temporais + comparação | **DLNM** (clima × doenças cardiovasculares não cerebrovasculares), mesma especificação da Frente 01; **contrastes P50**, **teste formal de interação** em modelo empilhado com vcov clusterizada por data; FDR; sensibilidade de lag, pandemia, dow e df; **superfícies 3D** |
| 03 | Estudo observacional (2014–2024) | **GLMM logístico de 3 níveis** (`glmmTMB`, conferido em `lme4`), VPC/ICC, MOR, **FDR (BH)**, robustez, **Mann-Kendall**, **Swaroop-Uemura**, deflação por **IPCA**, concentração por CNES |
| 03 — IA | Predição e explainability | **LightGBM + SHAP**, validação temporal, GroupKFold por CNES, calibração, auditoria de equidade, model cards, TRIPOD+AI/PROBAST+AI/FUTURE-AI |

**Ética:** dados secundários, agregados/anonimizados e de domínio público
(Resolução CNS 510/2016 — dispensa de CEP), em conformidade com a LGPD.

---

## Padrão de figuras

Todas as figuras dos estudos deste repositório usam a paleta **viridis**, conforme o padrão descrito em [`PADRAO_FIGURAS_VIRIDIS.md`](PADRAO_FIGURAS_VIRIDIS.md).

## Reprodutibilidade

Cada frente traz o seu próprio README com a cadeia de execução.

- **R ≥ 4.4** (executado em **R 4.6.1**) — `dlnm`, `MASS`, `sandwich`, `mgcv`,
  `glmmTMB`, `lme4`, `tidyverse`, `microdatasus`, `vigiar` (GitHub), `here`.
- **Python ≥ 3.10** — `pandas`, `numpy`, `scipy`, `rdata`,
  `pymannkendall`, `matplotlib`, `requests`.

```bash
# Frente 01 — reanálise 2010–2024
cd 01_DLNMs_RJ_cerebrovascular/04_REANALISE_2010_2024
Rscript scripts/run_all.R

# Frente 02 — pipeline DLNM cardiovascular (executar na raiz da frente)
cd 02_DLNMs_RJ_cardiovascular
Rscript 02_scripts/02_auditar_dados.R
Rscript 02_scripts/03_construir_base_analitica.R
Rscript 02_scripts/04_ajustar_dlnm.R cardio
Rscript 02_scripts/04_ajustar_dlnm.R cerebro
Rscript 02_scripts/05_sensibilidade.R
Rscript 02_scripts/05b_sensibilidade_fdr.R
Rscript 02_scripts/06_priorizacao.R
Rscript 02_scripts/07_comparar_cerebrovascular.R
Rscript 02_scripts/08_comparacao_interacao.R
Rscript 02_scripts/08b_sintese_comparacao.R
Rscript 02_scripts/09_gerar_figuras.R
Rscript 02_scripts/10_relatorio_tecnico.R
Rscript 02_scripts/12_baixar_pm25_vigiar.R
Rscript 02_scripts/13_sensibilidade_pm25.R
Rscript 02_scripts/11_validar_benchmark.R

# Frente 03 — pipeline GLMM
cd ../03_estudo_IA_RAS_RJ
Rscript 02_scripts/01_baixar_microdatasus.R   # aquisição (~38 min)
Rscript 02_scripts/02_montar_coorte.R         # coorte
Rscript 02_scripts/05_glmm_principal.R        # GLMM + FDR (~3 min)
Rscript 02_scripts/08_glmm_robustez.R         # 18 cenários (~40 min)

# Frente 03 — IA explicável
cd 09_machine_learning
python 02_scripts/01_preparar_dados_ml.py
python 02_scripts/02_treinar_mortalidade.py
python 02_scripts/03_treinar_internacoes.py
python 02_scripts/17_analise_cnes_sidra_espacial.py
python 02_scripts/19_modelo_30d.py
Rscript 02_scripts/40_bayes_calibracao_inla.R
Rscript 02_scripts/41_bayes_espacial_inla.R
```

> **Nota de ambiente:** carregar `glmmTMB` e `lme4` na mesma sessão R encerra o
> processo; a conferência entre motores roda em processo isolado.

---

## Princípios FAIR, proveniência e auditabilidade

O repositório adota os princípios FAIR para dados, metadados, códigos e resultados, com lacunas declaradas. A documentação está em [`FAIR.md`](FAIR.md), o pacote de dados em [`datapackage.json`](datapackage.json), a citação sugerida em [`CITATION.cff`](CITATION.cff) e a cadeia de proveniência em [`PROVENIENCIA_E_AUDITABILIDADE.md`](02_DLNMs_RJ_cardiovascular/05_documentacao/PROVENIENCIA_E_AUDITABILIDADE.md). As bases derivadas usam formatos abertos, os metadados estão descritos no dicionário de variáveis, e a integridade é verificada por manifesto SHA-256 e validação computacional (40/40 verificações).

**Lacunas declaradas:** não há DOI persistente nesta versão; o identificador versionado é a tag `v1.1.0`. Não há contêiner reprodutível nem revisão independente de código. Os dados brutos não são redistribuídos e podem ser atualizados pelas fontes.

## Como citar

Sugere-se citar a versão do repositório e, quando disponível, o artigo:

> Santos RP, Nunes CH, Sales DS, Medina-Acosta E. **Gatilhos ambientais e
> doenças cardiovasculares e cerebrovasculares no Rio de Janeiro e suas
> implicações para a organização da Rede de Atenção à Saúde.** Repositório de
> pesquisa, versão 1.1.0, 2026.
> Versão 1.1.0, tag `v1.1.0`, commit `2a28abf`. Disponível em:
> <https://github.com/santosry/gatilhos_ambientais_e_vasculares>.

> **Nota:** o repositório ainda não possui DOI persistente. Ao reutilizar os
> dados derivados, cite também as fontes originais (DATASUS, IBGE, INMET e
> INEA/VIGIAR).

---

## Financiamento

Este trabalho recebeu apoio do Conselho Nacional de Desenvolvimento Científico e Tecnológico (CNPq), processo 170192/2026-1.

## Licença

O código, a documentação e os resultados deste repositório estão licenciados sob
a **Licença MIT** — ver [`LICENSE`](LICENSE).

> Os **dados** subjacentes são públicos (DATASUS/IBGE/INMET) e não estão
> cobertos pela licença; cite as fontes originais ao reutilizá-los.

---

## Limitações e ressalvas

- ⚠️ Material de pesquisa **em andamento e ainda não revisado por pares**.
- Delineamentos **ecológico/observacionais**: sem inferência causal individual.
- Predomínio de **I64** (AVC não especificado) e de códigos cardiovasculares
  inespecíficos, limitando a validade por subtipo.
- O **MMT empírico** pode ocorrer na borda da distribuição; a referência primária
  é o P50, e a comparação cardio × cerebro usa contrastes invariantes à centragem.
- **PM2,5** com granularidade mensal/anual (VIGIAR) foi usado em sensibilidade,
  incluindo as três formas de ajuste; não há estimativa de efeito agudo diário,
  e confundimento residual por poluentes é possível.
- **SIM 2025 indisponível**: óbitos de 2025 usam SIH hospitalar (MORTE=1),
  subestimando óbitos fora do hospital.
- Taxas **não padronizadas por idade** diretamente; escolaridade e raça/cor com
  preenchimento limitado no SIH.
- Na Frente 02, o teste de interação tem alta potência (séries longas e
  contagens grandes); significância estatística não equivale a relevância
  clínica. As magnitudes e os ICs devem ser interpretados em conjunto.

---

## Contato

**Ryan de Paulo Santos** — <ryan.paulo@gsuite.iff.edu.br>

Para dúvidas, sugestões ou colaboração, abra uma *issue* neste repositório ou
mande um e-mail.
