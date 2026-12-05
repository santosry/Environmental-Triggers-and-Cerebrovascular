# Análises adicionais: CNES, SIDRA, SIGTAP e estrutura espacial

## Objetivo

Testar se capacidade hospitalar (CNES), estrutura etária e indicadores municipais (SIDRA) e dependência espacial (geobr, spdep, spatialreg) melhoram a predição de demanda e de óbito por doenças cerebrovasculares no Rio de Janeiro, 2014–2024.


## Pacotes escolhidos

Para não ampliar o escopo, foram usados:

- `pROC` e `boot`: intervalo de confiança por bootstrap agrupado por hospital.
- Curva de decisão e calibração implementadas no pipeline, com bootstrap agrupado.
- Métricas de equidade por subgrupo implementadas diretamente.
- `geobr`, `spdep` e `spatialreg`: malha, vizinhança, Moran e modelos espaciais.

Não foram usados `fable`, `tidymodels`, `mlr3`, `DALEX` ou `iml`. O naive sazonal e o backtesting já estavam implementados; o pipeline de modelagem já era estável; e o SHAP já cobre a explicabilidade. Acrescentar esses pacotes não traria ganho proporcional ao risco de ampliar o estudo.

## Dados e métodos

### CNES

- Snapshots anuais de dezembro de 2014 a 2024.
- CNES-ST: estabelecimentos, urgência, atendimento hospitalar e nível hospitalar.
- CNES-LT: leitos existentes e leitos SUS por tipo.
- Leitos de UTI: códigos de leito 61, 62, 63, 74–83, 85 e 86.
- UTI adulto: 61, 74, 75, 76, 85 e 86.
- UTI pediátrica/neonatal: 62, 63, 77–82.
- Indicadores por hospital-ano, município-ano e região-ano.

### SIDRA

- Censo 2022, tabela 9606: população por idade e sexo.
- Indicadores municipais: alfabetização, renda média e mediana, densidade.
- Estrutura etária agregada para as nove macrorregiões: proporção de 0–14 anos, 15–59 anos, 60 anos ou mais, proporção de mulheres e índice de envelhecimento.

### SIGTAP/SIH

- Busca dos códigos de trombólise (0303040300) e trombectomia mecânica (0403070171) no procedimento principal (`PROC_REA`) da coorte.
- Código geral de tratamento de AVC (0303040149) usado como referência.

### Análise espacial

- Malha municipal de 2022 (`geobr`).
- Vizinhança contígua do tipo queen (`spdep`).
- I de Moran global para internação, mortalidade, letalidade e leitos.
- LISA para mortalidade municipal.
- Modelos de defasagem espacial e erro espacial (`spatialreg`), com covariáveis municipais.

### Avaliação

- Bootstrap agrupado por hospital para AUC e Brier.
- Curva de decisão com bootstrap agrupado por hospital.
- Calibração por intercepto e inclinação.
- Métricas por sexo, raça/cor e região.

## Resultados

### Capacidade hospitalar

Em 2024:

- 666 estabelecimentos com leitos;
- 300 com UTI;
- 46.117 leitos totais;
- 8.479 leitos de UTI;
- 6.052 leitos de UTI adulto;
- mediana de 22,5 leitos de UTI por 100 leitos entre hospitais com UTI.

Leitos de UTI por 100 mil habitantes, 2024:

| Região | Leitos totais/100 mil | UTI/100 mil |
|---|---:|---:|
| Norte | 334,5 | 63,9 |
| Noroeste | 379,2 | 63,7 |
| Médio Paraíba | 338,8 | 62,7 |
| Metropolitana I | 256,1 | 50,7 |
| Metropolitana II | 236,5 | 45,8 |
| Serrana | 392,5 | 45,1 |
| Centro-Sul | 333,9 | 38,1 |
| Baía da Ilha Grande | 168,7 | 25,9 |
| Baixada Litorânea | 158,8 | 20,4 |

### Demanda

Erro absoluto médio (MAE) no teste de 2022–2024:

| Modelo | MAE | RMSE | R² | MAPE |
|---|---:|---:|---:|---:|
| Base | 2,36 | 3,24 | 0,673 | 13,0% |
| Base + CNES | 2,43 | 3,38 | 0,645 | 13,2% |
| Base + SIDRA | 2,51 | 3,39 | 0,642 | 13,8% |
| Base + CNES + SIDRA | 2,55 | 3,49 | 0,620 | 13,7% |
| Naive sazonal | 2,95 | 3,94 | 0,516 | 17,6% |

Não houve ganho. O modelo base continuou o melhor. A capacidade hospitalar e a estrutura etária regional são absorvidas pelos efeitos fixos de região e pelas defasagens temporais.

### Óbito

Teste 2022–2024, 71.623 internações e 12.902 óbitos:

| Modelo | AUC (IC95%) | Brier (IC95%) | Intercepto | Inclinação |
|---|---:|---:|---:|---:|
| Atual | 0,678 (0,651–0,708) | 0,1397 (0,1240–0,1533) | 0,236 | 0,034 |
| Atual + CNES | 0,675 (0,645–0,707) | 0,1405 (0,1245–0,1542) | 0,240 | 0,038 |

Não houve ganho discriminação. A calibração permaneceu instável. As variáveis de capacidade hospitalar não substituem gravidade clínica.

### Reperfusão

| Procedimento | Código SIGTAP | N | % |
|---|---|---:|---:|
| Trombólise | 0303040300 | 0 | 0,00 |
| Trombectomia mecânica | 0403070171 | 0 | 0,00 |
| Tratamento geral de AVC | 0303040149 | 166.816 | 74,86 |

O SIH não permitiu medir reperfusão pelo procedimento principal. Isso é uma limitação de mensuração, não evidência de ausência de procedimentos.

### Estrutura espacial

I de Moran global, 87 municípios com dados completos:

| Variável | I de Moran | p |
|---|---:|---:|
| Taxa de internação | 0,387 | <0,001 |
| Taxa de mortalidade | 0,338 | <0,001 |
| Letalidade hospitalar | 0,506 | <0,001 |
| Leitos totais/100 mil | 0,163 | 0,005 |
| Leitos de UTI/100 mil | -0,087 | 0,858 |

Modelos espaciais:

| Desfecho | Modelo | AIC | Rho/Lambda |
|---|---|---:|---:|
| Mortalidade | OLS | 78,0 | — |
| Mortalidade | Defasagem espacial | 69,0 | 0,416 |
| Mortalidade | Erro espacial | 67,9 | 0,460 |
| Internação | OLS | 116,5 | — |
| Internação | Defasagem espacial | 110,3 | 0,347 |
| Internação | Erro espacial | 114,3 | 0,310 |

Após incorporar a dependência espacial, as covariáveis de capacidade e SIDRA não permaneceram associadas aos desfechos.

LISA da mortalidade: 10 municípios alto-alto e 4 baixo-baixo. O cluster alto-alto concentrou-se no Vale do Paraíba e arredores, incluindo Barra do Piraí, Vassouras, Mendes, Piraí, Valença, Barra Mansa, Rio das Flores e Engenheiro Paulo de Frontin. Taxas municipais pequenas são instáveis; o resultado é exploratório.

### Avaliação de decisão e equidade

Curva de decisão do modelo atual:

- benefício líquido positivo até o limiar de 0,30;
- no limiar de 0,30, benefício líquido 0,0109 (IC95% 0,0002–0,0278);
- no limiar de 0,35, IC95% cruza zero.

AUC por subgrupo:

- sexo feminino 0,688; masculino 0,668;
- raça/cor preta 0,669; amarela 0,681; sem informação 0,680;
- regiões entre 0,634 e 0,704.

Não há evidência de grande disparidade de discriminação, mas a calibração é insuficiente em todos os grupos.

## Interpretação

1. Capacidade hospitalar e estrutura etária não melhoram a predição. O limite está na ausência de gravidade clínica e na qualidade dos registros.
2. O SIH não captura reperfusão de forma utilizável no procedimento principal.
3. Há dependência espacial forte. Modelos espaciais são mais adequados para planejamento territorial do que modelos que tratam regiões como independentes.
4. A capacidade de UTI não se associou aos desfechos após ajuste espacial. Isso não significa que UTI não importa; significa que a oferta municipal agregada não explica a variação observada.
5. O modelo de óbito continua sendo prova de conceito, não instrumento de decisão clínica individual.

## Limitações

- Snapshots de dezembro, não média anual.
- Autorreferência e qualidade de preenchimento do CNES.
- Análise ecológica municipal; não há ajuste por gravidade individual.
- Municípios pequenos geram taxas instáveis.
- LISA é exploratório.
- Não foi usado INLA; modelos frequentistas de `spatialreg`.

## Arquivos gerados

- `01_dados/cnes/cnes_features_ano.csv`
- `01_dados/cnes/cnes_municipio_ano.csv`
- `01_dados/cnes/cnes_regiao_ano.csv`
- `01_dados/sidra_populacao_idade_sexo_2022.csv`
- `01_dados/ml_internacoes_cnes_sidra.csv`
- `01_dados/ml_mortalidade_cnes.csv.gz`
- `04_tabelas/ml_cnes_demanda_metricas.csv`
- `04_tabelas/ml_cnes_demanda_anuais.csv`
- `04_tabelas/ml_cnes_ablacao_demanda.csv`
- `04_tabelas/ml_cnes_mortalidade_metricas.csv`
- `04_tabelas/ml_cnes_demanda_shap.csv`
- `04_tabelas/ml_cnes_mortalidade_shap.csv`
- `04_tabelas/ml_cnes_dca.csv`
- `04_tabelas/ml_cnes_equidade.csv`
- `04_tabelas/ml_sigtap_reperfusao.csv`
- `04_tabelas/ml_espacial_moran.csv`
- `04_tabelas/ml_espacial_lisa.csv`
- `04_tabelas/ml_espacial_modelos.csv`
- `04_tabelas/ml_espacial_coef_log_mortalidade.csv`
- `04_tabelas/ml_espacial_coef_log_internacao.csv`
- `05_figuras/suplementares/fig_ml_lisa_mortalidade.png`

---

# Análises robustas adicionais

## 1. Vinculação SIH–SIM e desfecho em 30 dias

A vinculação foi feita em duas etapas:

1. óbitos hospitalares: mesmo CNES/CODESTAB, sexo, idade ±1 ano e data entre admissão e saída;
2. óbitos pós-alta: mesmo município, sexo, idade exata, até 7 dias após a alta, causa circulatória e mesmo hospital ou hospital ausente.

Resultados:

| Indicador | N |
|---|---:|
| Internações | 222.832 |
| Óbitos hospitalares | 42.426 |
| Óbitos hospitalares em até 30 dias | 39.837 |
| Óbitos hospitalares vinculados ao SIM | 35.372 (83,4%) |
| Óbitos pós-alta conservadores | 6.736 |
| Óbitos em 30 dias na sensibilidade SIH–SIM | 48.391 (21,7%) |
| Pares ambíguos | 16.537 |

Sem identificador único, o pareamento pós-alta por município, sexo, idade e data produziu muitos pares ambíguos. Por isso, o desfecho primário passou a ser **óbito hospitalar em até 30 dias**, definido no SIH por `MORTE=1` e `DIAS_PERM<=30`. A vinculação SIH–SIM foi usada para validação e sensibilidade, não como desfecho principal.

### Modelo de 30 dias

Teste 2022–2024:

| Métrica | Valor |
|---|---:|
| N | 71.623 |
| Eventos | 12.144 |
| Prevalência | 17,0% |
| AUC | 0,672 |
| AUC bootstrap por hospital (IC95%) | 0,646–0,701 |
| AUC DeLong (IC95%) | 0,667–0,678 |
| PR-AUC | 0,292 |
| Brier | 0,134 |
| Brier bootstrap (IC95%) | 0,120–0,146 |
| Intercepto de calibração (OLS) | 0,229 |
| Inclinação de calibração (OLS) | 0,034 |
| Intercepto `rms` (calibração logística) | -0,430 |
| Inclinação `rms` (calibração logística) | 0,816 |

A discriminação foi semelhante à do óbito hospitalar; a calibração continuou insuficiente.

## 2. Curva de decisão com `dcurves`

Benefício líquido do modelo de 30 dias:

| Limiar | Modelo | Treat all |
|---:|---:|---:|
| 0,05 | 0,1272 | 0,1258 |
| 0,10 | 0,0848 | 0,0773 |
| 0,15 | 0,0518 | 0,0230 |
| 0,20 | 0,0261 | -0,0381 |
| 0,25 | 0,0160 | -0,1073 |
| 0,30 | 0,0070 | -0,1864 |
| 0,35 | 0,0055 | -0,2776 |
| 0,40 | 0,0010 | -0,3841 |
| 0,45 | -0,0015 | -0,5099 |

O benefício líquido permaneceu positivo até cerca de 0,40.

## 3. Calibração e equidade com pacotes

`CalibrationCurves` (amostra de 5.000):

- intercepto -0,226;
- inclinação 0,727;
- Brier 0,1349;
- Emax 0,192;
- Eavg 0,033.

`fairmodels` (modelo logístico substituto, amostra de 5.000):

- sexo: passou em 2 de 5 métricas;
- raça/cor: passou em 0 de 5 métricas;
- houve valores ausentes em alguns grupos, e o resultado deve ser lido como exploratório.

As métricas manuais por subgrupo continuam sendo a referência principal.

## 4. Acesso territorial

Foi calculada a distância do centroide municipal ao município com UTI mais próximo, com fator de sinuosidade 1,3. Não é tempo de viagem; é um proxy de acesso.

Modelos:

| Desfecho | Base | Base + acesso |
|---|---:|---:|
| Demanda, MAE | 2,362 | 2,398 |
| Demanda, R² | 0,673 | 0,664 |
| Óbito 30d, AUC | 0,6724 | 0,6733 |
| Óbito 30d, Brier | 0,1340 | 0,1337 |

Ganho praticamente nulo. A distância ao município com UTI não captura acesso intraurbano, transporte ou porta de entrada.

## 5. Previsão de demanda com `forecast`

Teste 2022–2024, 324 regiões-mês:

| Modelo | MAE | RMSE | MAPE | R² |
|---|---:|---:|---:|---:|
| LightGBM | 2,36 | 3,24 | 13,0% | 0,673 |
| Ensemble | 3,27 | 4,29 | 18,2% | 0,427 |
| ARIMA | 3,70 | 4,86 | 21,1% | 0,264 |
| ETS | 4,58 | 6,22 | 25,9% | -0,203 |

O LightGBM continuou superior. O ensemble simples piorou o desempenho.

## 6. GAM e painel com efeitos fixos

### GAM da demanda

Modelo com suavização temporal, efeitos de região, defasagens, UTI, acesso e estrutura etária:

- MAE 3,71;
- RMSE 4,58;
- R² 0,346.

Pior que o LightGBM. A não linearidade temporal não compensou a perda de flexibilidade.

### GAM municipal da mortalidade

Modelo binomial agregado com `s(x,y)` e `s(ano)`:

- AIC 6.896;
- `s(x,y)`: edf 17,97; p < 0,001;
- `s(ano)`: edf 4,86; p < 0,001.

Há padrão espacial e temporal forte na mortalidade municipal.

### Painel com `fixest`

Efeitos fixos de região e ano, erros agrupados por região:

| Desfecho | Variável | Coeficiente | p |
|---|---|---:|---:|
| Letalidade 30d | UTI por 100 leitos | -0,00448 | 0,016 |
| Letalidade 30d | Distância média à UTI | -0,00407 | 0,970 |
| Letalidade 30d | % população >50 km | 0,00668 | 0,928 |
| Log internações | UTI por 100 leitos | -0,0194 | 0,479 |
| Log internações | Distância média à UTI | 0,0450 | 0,965 |
| Log internações | % população >50 km | 0,0937 | 0,889 |

Associação exploratória: maior proporção de leitos de UTI entre leitos totais esteve associada a menor letalidade em 30 dias, após efeitos fixos de região e ano. O desenho ecológico não permite leitura causal.

## 7. Conformal prediction

Intervalos de 90%:

| Desfecho | Cobertura empírica | Largura média |
|---|---:|---:|
| Demanda | 86,4% | 9,59 por 100 mil |
| Óbito 30d | 91,0% | 0,936 |

A demanda ficou abaixo da cobertura nominal. O óbito teve cobertura adequada, mas intervalo muito largo. Conformal prediction é viável para monitoramento, não para decisão individual.

## 8. Validação automatizada

`pointblank` verificou:

- idade entre 0 e 120;
- desfecho 0/1;
- CNES não nulo;
- ano entre 2014 e 2024;
- sexo em M/F/I.

Todas as cinco regras passaram em 222.832 registros.

## 9. O que não foi possível

- SIA: a tentativa de download de um mês do SIA-PA excedeu o tempo disponível; não foi usada.
- CNES mensal: mantido o snapshot de dezembro; a média mensal fica como próxima etapa.
- INLA: não instalado; usados `mgcv`, `spdep`, `spatialreg` e `fixest`.
- Registro clínico prospectivo com NIHSS, imagem e tratamento: indisponível.

## Referências metodológicas

1. Fellegi IP, Sunter AB. A theory for record linkage. J Am Stat Assoc. 1969;64(328):1183-210.
2. Vickers AJ, van Calster B, Steyerberg EW. Net benefit approaches to the evaluation of prediction models, molecular markers, and diagnostic tests. BMJ. 2016;352:i6.
3. Robin X, Turck N, Hainard A, et al. pROC: an open-source package for R and S+ to analyze and compare ROC curves. BMC Bioinformatics. 2011;12:77.
4. Harrell FE Jr. Regression Modeling Strategies. 2nd ed. Cham: Springer; 2015.
5. Wiśniewski M, Biecek P. fairmodels: a flexible tool for bias detection, visualization, and mitigation in classification models. Bioinformatics. 2022;38(10):2773-5.
6. Wood SN. Generalized Additive Models: An Introduction with R. 2nd ed. Boca Raton: CRC Press; 2017.
7. Berge L. Efficient estimation of maximum likelihood models with multiple fixed-effects. CREA Discussion Paper 13-13; 2018.
8. Hyndman RJ, Athanasopoulos G. Forecasting: principles and practice. 3rd ed. Melbourne: OTexts; 2021.
9. Angelopoulos AN, Bates S. A gentle introduction to conformal prediction and distribution-free uncertainty quantification. arXiv:2107.07511. 2021.
10. Bivand RS, Pebesma E, Gómez-Rubio V. Applied Spatial Data Analysis with R. 2nd ed. New York: Springer; 2013.

## Arquivos adicionais

- `01_dados/processados/coorte_30d.csv`
- `01_dados/ml_mortalidade_30d.csv.gz`
- `01_dados/acesso/acesso_uti_municipio_ano.csv`
- `01_dados/acesso/acesso_uti_regiao_ano.csv`
- `04_tabelas/ml_linkage_sih_sim_validacao.csv`
- `04_tabelas/ml_30d_metricas.csv`
- `04_tabelas/ml_30d_dca_dcurves.csv`
- `04_tabelas/ml_30d_auc_proc.csv`
- `04_tabelas/ml_30d_calibration_pkg.csv`
- `04_tabelas/ml_forecast_demanda_metricas.csv`
- `04_tabelas/ml_gam_demanda_metricas.csv`
- `04_tabelas/ml_gam_mortalidade_metricas.csv`
- `04_tabelas/ml_fixest_painel_coef.csv`
- `04_tabelas/ml_conformal_demanda.csv`
- `04_tabelas/ml_conformal_mortalidade.csv`
- `04_tabelas/ml_acesso_demanda_metricas.csv`
- `04_tabelas/ml_acesso_mortalidade_metricas.csv`

---

# Estatística bayesiana

## Justificativa

A abordagem bayesiana foi usada em dois pontos em que o desenho frequentista é frágil:

1. **Calibração por hospital**: estimativas por hospital são instáveis quando há poucos eventos. O modelo hierárquico faz encolhimento parcial e estima intercepto e inclinação de calibração com incerteza.
2. **Mortalidade municipal**: taxas de municípios pequenos são instáveis e o LISA é exploratório. O modelo espacial bayesiano suaviza o risco e produz intervalos de credibilidade.

Estudos em cenários semelhantes usaram modelos bayesianos hierárquicos para perfilamento de hospitais e qualidade do AVC, e modelos espaciais bayesianos para mortalidade e risco de AVC em pequenas áreas.

## 1. Calibração hierárquica com INLA

Dados: 71.322 internações agregadas em 661 faixas de risco em 171 hospitais.

Modelo:

- likelihood binomial;
- intercepto e inclinação de calibração por hospital;
- efeito aleatório de região;
- priors fracamente informativos;
- INLA.

Resultados:

| Parâmetro | Média posterior | IC95% creível |
|---|---:|---:|
| Intercepto de calibração | -0,560 | -0,683 a -0,437 |
| Inclinação de calibração | 0,807 | 0,743 a 0,870 |

Heterogeneidade entre hospitais:

- inclinação hospitalar: 0,256 a 1,221;
- intercepto hospitalar: -1,584 a 1,029.

Diagnósticos:

- DIC 3.143;
- WAIC 3.184;
- CPO médio 0,136;
- tempo de ajuste 1,4 s.

Leitura: a calibração média é insuficiente e há heterogeneidade relevante entre hospitais. O modelo hierárquico é mais adequado para auditoria do que uma inclinação única.

## 2. Modelo espacial BYM2

Dados: 1.012 municípios-ano, 92 municípios.

Modelo:

- likelihood binomial agregada;
- efeito espacial BYM2;
- tendência temporal RW1;
- covariáveis: proporção de 60+, renda, densidade e distância à UTI.

Resultados:

| Parâmetro | Média posterior | IC95% creível |
|---|---:|---:|
| Proporção de 60+ | -0,010 | -0,035 a 0,016 |
| Log da renda | -0,123 | -0,484 a 0,236 |
| Log da densidade | 0,100 | 0,029 a 0,170 |
| Distância à UTI (km) | 0,0035 | -0,002 a 0,009 |

Diagnósticos:

- DIC 6.028;
- WAIC 6.153;
- CPO médio 0,109.

Risco posterior em 2024, maiores municípios:

| Município | Risco médio | P(risco > 0,20) |
|---|---:|---:|
| Iguaba Grande | 0,301 | 0,993 |
| Araruama | 0,292 | 1,000 |
| Nova Iguaçu | 0,244 | 1,000 |
| Queimados | 0,226 | 0,988 |
| Seropédica | 0,232 | 0,958 |
| Itaguaí | 0,218 | 0,955 |
| Rio de Janeiro | 0,205 | 0,930 |

A distância à UTI não permaneceu associada. A densidade permaneceu positivamente associada ao risco, compatível com concentração urbana, acesso e composição de risco, mas o desenho ecológico não permite separar esses mecanismos.

## 3. O que a análise bayesiana acrescenta

- intervalos de credibilidade;
- encolhimento de hospitais e municípios pequenos;
- heterogeneidade de calibração por hospital;
- risco suavizado e probabilidade de excedência;
- compatibilidade com decisão sob incerteza.

Não resolve:

- ausência de NIHSS, imagem e reperfusão;
- confundimento ecológico;
- pareamento SIH–SIM sem identificador único;
- validade externa.

## 4. Pacotes e ambiente

- `INLA` 26.8.7;
- `brms`/`rstan` não foram usados no resultado final porque a compilação falhou no ambiente;
- `spdep` e `geobr` para vizinhança e malha;
- `dcurves`, `pROC`, `rms`, `CalibrationCurves` e `fairmodels` para avaliação frequentista.

## 5. Referências bayesianas

11. Normand SL, Glickman ME, Gatsonis CA. Statistical methods for profiling providers of medical care: issues and applications. J Am Stat Assoc. 1997;92(439):803-14.
12. Austin PC, Fang J, Yu B, Kapral MK. Examining hospital variation on multiple indicators of stroke quality of care. Circ Cardiovasc Qual Outcomes. 2020;13(12):e006968.
13. Austin PC, Lee DS, Leckie G. Comparing a multivariate response Bayesian random effects logistic regression model with a latent variable item response theory model for provider profiling on multiple binary indicators simultaneously. Stat Med. 2020;39(9):1390-406.
14. Kim MJ. Geospatial approaches to analysing spatial patterns of stroke incidence and mortality: a systematic review. Geospat Health. 2026;21(2). doi:10.4081/gh.2026.1486.
15. Fang H, Yuan Y, Hu Z, Cai J. Geographical disparities and spatial non-stationarity in stroke prevalence across China: a Bayesian analysis. BMC Neurol. 2026;26(1). doi:10.1186/s12883-026-05173-0.
16. Iddrisu AK, Takyi SA, Afriyie JO, Siddick A. Spatial and spatiotemporal pattern of stroke relative risk in Ghana using Bayesian modelling approach. J Stroke Cerebrovasc Dis. 2026;35(3):108567.
17. DeLara D, Zomorrodi R, Quick H, Tootoo J. Bayesian models to generate small area estimates of population health: tutorial for using rate stabilizing tools and their output. JMIR Public Health Surveill. 2026;12:e83498.
18. Vaughan AS, Quick H, Beck KB, Woodruff RC. Applying a Bayesian spatiotemporal model to examine excess county-level cardiovascular disease death rates during the COVID-19 pandemic. Am J Epidemiol. 2025;194(6):1556-65.
19. Gelman A, Hill J. Data Analysis Using Regression and Multilevel/Hierarchical Models. Cambridge: Cambridge University Press; 2007.
20. Rue H, Martino S, Chopin N. Approximate Bayesian inference for latent Gaussian models using integrated nested Laplace approximations. J R Stat Soc Series B. 2009;71(2):319-92.

## 6. Arquivos bayesianos

- `01_dados/municipios_rj.graph`
- `03_resultados/modelo_bayes_espacial.rds`
- `03_resultados/modelo_bayes_calibracao*`
- `04_tabelas/ml_bayes_calibracao_fixef.csv`
- `04_tabelas/ml_bayes_calibracao_hospital.csv`
- `04_tabelas/ml_bayes_calibracao_diagnostico.csv`
- `04_tabelas/ml_bayes_espacial_fixef.csv`
- `04_tabelas/ml_bayes_espacial_area.csv`
- `04_tabelas/ml_bayes_espacial_diagnostico.csv`
- `05_figuras/suplementares/fig_bayes_risco_30d_2024.png`
- `05_figuras/suplementares/fig_bayes_painel_calibracao_espacial.png`
