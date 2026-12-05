# Frente 03 — Morbimortalidade cerebrovascular, RAS e IA no Rio de Janeiro

📁 **Parte do monorepo** [Gatilhos Ambientais e Doenças Cardiovasculares e Cerebrovasculares](../README.md)

Estudo observacional retrospectivo (2014–2024) sobre internações e óbitos por doenças
cerebrovasculares (**CID-10 I60–I69**, além de **G45/G46**) no estado do Rio de Janeiro.
A frente combina três camadas:

1. **GLMM logístico multinível** da mortalidade intra-hospitalar, com hospital como
   efeito aleatório e as nove regiões de saúde como unidade territorial.
2. **Modelos de IA explicável** (LightGBM + SHAP) para óbito hospitalar e demanda
   mensal de internações, com validação temporal e auditoria de equidade.
3. **Análises de robustez e inferência** — validação de transportabilidade em três
   estados, desfecho em 30 dias, modelos espaciais e modelos bayesianos hierárquicos.

Última atualização: 4 de dezembro de 2026.

---

## 1. Estrutura da pasta

| Pasta | Conteúdo |
|---|---|
| `01_dados/` | Dados brutos, processados e derivados. Ver [detalhamento](#2-dados). |
| `02_scripts/` | Pipeline GLMM e análises territoriais em R/Python. |
| `03_analises/` | Logs de aquisição, consolidação, linkage, espacial e bayesiano. |
| `04_resultados/` | Resultados em texto por etapa. |
| `05_tabelas/` | Tabelas descritivas e do GLMM. |
| `06_figuras/` | Figuras do manuscrito, exploratórias e suplementares. |
| `07_literatura/` | `frente03/` (PDFs históricos) e `kic_2027/` (referências do IV KIC). |
| `08_manuscrito/` | Manuscrito da Frente 03, declaração ética, RECORD e FAIR. |
| `09_machine_learning/` | Pipeline completo de IA, avaliação, robustez, modelos bayesianos e model cards. |
| `10_auditoria/` | Auditorias do estudo, dos dados, da metodologia e plano exploratório. |
| `11_reprodutibilidade/` | Benchmarks, manifesto SHA-256, Dockerfile e testes de regressão. |
| `12_relatorios/` | Relatório final e comparação com a análise anterior. |
| `13_documentos_referencia/` | Plano Estadual de Saúde 2024–2027 (PDF local). |

> A pasta `09_machine_learning/` tem README próprio, com a ordem dos scripts e a
> descrição de cada análise.

---

## 2. Dados

### Fontes principais

- **SIH-RD/SUS** — internações hospitalares, procedimento principal, óbito hospitalar,
  permanência, custo e estabelecimento.
- **SIM-DO** — mortalidade, usada para validação e sensibilidade.
- **CNES** — estabelecimentos, leitos totais, leitos de UTI e habilitações.
- **IBGE/SIDRA** — população municipal, estrutura etária, renda, alfabetização e densidade.
- **INMET/BrazilMet** — variáveis meteorológicas usadas nas análises ambientais da Frente 01.
- **SIGTAP** — códigos de procedimentos para busca de trombólise e trombectomia.

### Organização de `01_dados/`

| Caminho | Conteúdo |
|---|---|
| `brutos_sih/` | Competências SIH-RD do RJ (`.rds`, não versionados). |
| `brutos_sim/` | Arquivos anuais do SIM-DO (`.rds`, não versionados). |
| `processados/` | Coorte, bases derivadas e arquivos de linkage. |
| `inventario_colunas/` | Inventário de colunas do SIH. |
| `cnes/` | Snapshots anuais do CNES, features por hospital/município/região e README próprio. |
| `acesso/` | Distância municipal ao município com UTI mais próximo. |
| `tmp_ipca/` | Cache da série do IPCA. |
| `tmp_parquet/` | Intermediários regeneráveis. |

Os arquivos volumosos (`.rds`, `.parquet`, coortes grandes e previsões individuais) não
são versionados. Os scripts de aquisição e derivação permitem reconstruí-los.

---

## 3. Pipeline

### 3.1 GLMM e análises territoriais

Executar na raiz desta frente:

```powershell
$R = "C:\Program Files\R\R-4.6.1\bin\Rscript.exe"

& $R "02_scripts\01_baixar_microdatasus.R"
& $R "02_scripts\02_montar_coorte.R"
& $R "02_scripts\03_tabelas_descritivas.R"
& $R "02_scripts\04_isu_regiao_saude.R"
& $R "02_scripts\05_glmm_principal.R"
& $R "02_scripts\06_glmm_uti.R"
& $R "02_scripts\07_auditoria_consistencia.R"
& $R "02_scripts\08_glmm_robustez.R"
& $R "02_scripts\09_conferencia_motores.R"
& $R "02_scripts\10_figuras.R"
& $R "02_scripts\13_figuras_exploratorias.R"
& $R "02_scripts\14_verificacao_sidra.R"
& $R "02_scripts\15_deflacao_ipca.R"
```

As análises territoriais de apoio usam `16_consolidar_dados.py`,
`18_mortalidade_sim.py` e `17_analises_territoriais.py`.

### 3.2 IA explicável e análises adicionais

Executar em `09_machine_learning/`:

```bash
python 02_scripts/01_preparar_dados_ml.py
python 02_scripts/02_treinar_mortalidade.py
python 02_scripts/03_treinar_internacoes.py
python 02_scripts/04_auditoria_ml.py

python 02_scripts/17_analise_cnes_sidra_espacial.py
python 02_scripts/18_ablacoes_avaliacao.py
python 02_scripts/19_modelo_30d.py
python 02_scripts/20_acesso_modelos.py
python 02_scripts/21_conformal.py

Rscript 02_scripts/34_linkage_sih_sim.R
Rscript 02_scripts/35_acesso_uti.R
Rscript 02_scripts/36_forecast_demanda.R
Rscript 02_scripts/37_gam_painel.R
Rscript 02_scripts/38_avaliacao_pacotes.R
Rscript 02_scripts/39_validacao_pointblank.R
Rscript 02_scripts/40_bayes_calibracao_inla.R
Rscript 02_scripts/41_bayes_espacial_inla.R
Rscript 02_scripts/42_figura_bayes_painel.R
```

A ordem completa, os produtos e as regras de integridade estão em
[`09_machine_learning/README.md`](09_machine_learning/README.md).

---

## 4. Resultados principais

### 4.1 Coorte e GLMM

| Indicador | Valor |
|---|---|
| Internações | **222.832** |
| Óbitos intra-hospitalares | **42.426 (19,04%)** |
| Estabelecimentos (CNES) | **222** |
| Regiões de saúde | **9** |
| VPC/ICC hospitalar | **14,50%** |
| MOR | **2,039** |
| AUC condicional | **0,736** |

Composição: I64 em **60,2%**, I63 em **6,3%**, I69 em **10,3%** e hemorrágicos
(I60–I62) em **11,7%**. A alta proporção de I64 é uma limitação de codificação e
motivou análise de sensibilidade específica.

### 4.2 Modelo de óbito

| Métrica | Valor |
|---|---|
| AUC | **0,678** (IC95% 0,672–0,683) |
| PR-AUC | **0,308** |
| Brier | **0,140** |
| Inclinação de calibração | **0,037** |
| AUC em 30 dias | **0,672** (IC95% 0,646–0,701) |
| Brier em 30 dias | **0,134** |

A calibração temporal foi instável. A validação de transportabilidade em Espírito
Santo, Minas Gerais e São Paulo manteve AUC entre **0,628 e 0,646** apenas no modelo
reduzido, com necessidade de recalibração local.

### 4.3 Modelo de demanda

| Métrica | LightGBM | Naive sazonal |
|---|---:|---:|
| MAE | **2,36** | 2,95 |
| RMSE | **3,24** | 3,94 |
| R² | **0,673** | 0,516 |
| MAPE | **12,96%** | 17,59% |

O LightGBM superou o naive e os modelos ETS/ARIMA/ensemble. A demanda é o componente
mais estável do estudo e o mais diretamente aplicável ao planejamento.

### 4.4 Análises bayesianas

- **Calibração hierárquica:** intercepto **-0,56** (IC95% -0,68 a -0,44); inclinação
  **0,807** (0,743–0,870); inclinações por hospital entre **0,256 e 1,221**.
- **Modelo espacial BYM2:** densidade associada ao risco municipal (**0,100**;
  IC95% 0,029–0,170); distância à UTI sem associação (**0,0035**; -0,002 a 0,009).
- **Figura 2 do manuscrito:** painel com calibração por hospital e risco municipal.

### 4.5 Resultados negativos e robustez

- CNES, SIDRA e acesso territorial **não melhoraram** a predição.
- Trombólise e trombectomia **não foram identificáveis** no procedimento principal do SIH.
- Há **dependência espacial** forte: I de Moran de 0,34 para mortalidade e 0,39 para
  internação.
- A capacidade hospitalar agregada não substitui gravidade clínica.

---

## 5. Decisões metodológicas e integridade

- Desfecho primário: **óbito intra-hospitalar**.
- Óbito em 30 dias: análise de sensibilidade; a vinculação SIH–SIM não tem identificador
  único e o pareamento pós-alta foi conservador.
- Validação: temporal (2022–2024), GroupKFold por CNES e transportabilidade em três estados.
- Calibração: Platt, isotônica, beta-calibração e modelo hierárquico bayesiano.
- Explicabilidade: SHAP, com leitura preditiva e não causal.
- Equidade: auditoria por sexo, raça/cor e região.
- Governança: TRIPOD+AI, PROBAST+AI, FUTURE-AI, model cards e manifesto SHA-256.
- Ética: dados secundários, públicos e anonimizados; Resolução CNS 510/2016 e LGPD.

---

## 6. Limitações

1. Ausência de NIHSS, neuroimagem, exames e reperfusão no SIH.
2. I64 em 60,2% da coorte, refletindo codificação.
3. Raça/cor ausente em 28,1% da coorte de ajuste.
4. Calibração temporal instável e necessidade de recalibração local.
5. Validação de transportabilidade retrospectiva, restrita a três estados.
6. Análise ecológica municipal para o componente espacial.
7. Sem validação prospectiva, DPIA formal ou análise de impacto orçamentário.
8. Sem análise formal de sensibilidade a priors bayesianos.

---

## 7. Reprodutibilidade e documentação

- `11_reprodutibilidade/` — ambiente, benchmarks, manifesto SHA-256, Dockerfile e testes.
- `10_auditoria/` — auditorias e [plano exploratório](10_auditoria/PLANO_EXPLORACAO_VARIAVEIS_GLMM.md).
- `08_manuscrito/` — manuscrito, RECORD e FAIR.
- `09_machine_learning/06_relatorios/RELATORIO_CNES_SIDRA_ESPACIAL.md` — relatório
  detalhado das análises CNES, SIDRA, espaciais, 30 dias, conformal e bayesianas.
- `07_literatura/kic_2027/` — referências e PDFs do IV KIC Saúde Brasil 2027.
- `07_literatura/frente03/` — PDFs históricos da Frente 03.

O manuscrito do IV KIC está em `../IV_KIC_Saude_Brasil_2027/`, fora desta pasta e
não versionado no monorepo.

⬅️ [Voltar ao README do monorepo](../README.md)
