# Machine learning — Frente 03

Esta pasta concentra as análises de IA da Frente 03, separadas dos modelos
epidemiológicos principais. O objetivo é apoiar a gestão pública da Rede de
Atenção à Saúde (RAS), não substituir julgamento clínico ou gestor.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `01_dados/` | Bases derivadas de ML e dicionário |
| `02_scripts/` | Pipeline de preparação, treino e auditoria |
| `03_resultados/` | Métricas, previsões, modelos, SHAP e manifesto |
| `04_tabelas/` | Tabelas de desempenho, equidade, calibração e SHAP |
| `05_figuras/` | Figuras em paleta viridis |
| `06_relatorios/` | Model cards, relatório e configuração |
| `07_literatura_externa/` | Comparação com 12 estudos, estratégia de busca e figura de benchmark |

## Scripts

```bash
cd "03_estudo_IA_RAS_RJ/09_machine_learning"
python 02_scripts/01_preparar_dados_ml.py
python 02_scripts/02_treinar_mortalidade.py
python 02_scripts/03_treinar_internacoes.py
python 02_scripts/04_auditoria_ml.py
python 02_scripts/05_testes_robustez.py
python 02_scripts/06_rolling_calibration.py
Rscript 02_scripts/07_baixar_externo_es.R
python 02_scripts/08_validacao_externa.py
python 02_scripts/09_recalibracao_protocolo.py
python 02_scripts/10_avaliacao_economica.py
python 02_scripts/11_figura_comparacao_modelos.py
python 02_scripts/12_benchmark_literatura.py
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

## Desenhos

### Mortalidade intra-hospitalar

- Base: 222.832 internações, 42.426 óbitos.
- Ajuste: 2014–2020.
- Calibração: 2021.
- Teste: 2022–2024.
- Validação cruzada agrupada por CNES no ajuste.
- Baseline: regressão logística.
- IA: LightGBM, com versões paciente e paciente + hospital/território.
- Explicabilidade: SHAP.
- Métricas: AUC, PR-AUC, Brier, log loss, calibração, subgrupos.
- Robustez: XGBoost, Random Forest e EBM; curva de decisão; custo-consequência; UTI e diagnósticos secundários; imputação múltipla de raça/cor; calibração por subgrupo; recalibração em janelas móveis; protocolo de recalibração local com Platt, isotônica e beta-calibração.
- Economia: custos deflacionados pelo IPCA, cenários de custo por óbito evitado e impacto orçamentário.
- Figura comparativa: ROC de LightGBM, XGBoost, Random Forest e EBM; calibração; SHAP do LightGBM.
- Comparação com 12 estudos: AUC de 0,86–0,91 em modelos clínicos de UTI; 0,71–0,82 em bases administrativas/registro; nosso AUC 0,678 e externo 0,628; figura de benchmark e material suplementar.
- Validação externa: Espírito Santo, 2022–2024, com modelo transportável sem variáveis regionais.

### Demanda de internações

- Unidade: região de saúde × mês, 2015–2024.
- Alvo: taxa de internação por 100 mil habitantes.
- Treino: 2015–2021; teste: 2022–2024.
- Baseline: naive sazonal e regressão linear.
- IA: LightGBM regressor.
- Explicabilidade: SHAP.
- Métricas: MAE, RMSE, R² e MAPE.

## Análises adicionais

- CNES: leitos totais, UTI adulto/pediátrica/neonatal, leitos complementares e estabelecimentos com UTI, por hospital, município e região, 2014–2024.
- SIDRA: população por idade e sexo e indicadores municipais do Censo 2022.
- SIGTAP/SIH: busca de trombólise e trombectomia no procedimento principal; não foram identificáveis.
- Espacial: `geobr`, `spdep` e `spatialreg`; I de Moran, LISA e modelos de defasagem/erro espacial.
- Avaliação: bootstrap agrupado por hospital, curva de decisão, calibração e métricas por subgrupo.
- Desfecho em 30 dias: óbito hospitalar em até 30 dias no SIH; vinculação SIH-SIM usada para validação/sensibilidade, não como desfecho principal.
- Acesso territorial: distância do centroide municipal ao município com UTI mais próximo.
- Avaliação: `dcurves`, `pROC`, `rms`, `CalibrationCurves`, `fairmodels`, conformal prediction.
- Modelagem: `forecast` (ETS/ARIMA/ensemble), `mgcv` (GAM) e `fixest` (painel).
- Validação: `pointblank`.
- Bayesiano: `INLA` para calibração hierárquica por hospital e BYM2 espacial municipal.
- Relatório: `06_relatorios/RELATORIO_CNES_SIDRA_ESPACIAL.md`.

## Regras de integridade

- Não usar `DIAS_PERM`, `VAL_TOT` ou `uti` no modelo principal.
- Não usar CNES no modelo principal; a capacidade hospitalar foi testada apenas em análise adicional de sensibilidade.
- Não usar o ano como feature no modelo de mortalidade.
- Usar apenas defasagens anteriores no modelo de demanda.
- Não usar o teste para calibrar ou escolher hiperparâmetros.
- Tratar `raca_cor` ausente com indicador `raca_ausente` e análise de imputação; a categoria “Sem informacao” não é um grupo populacional.
- Reportar calibração, equidade e limitações.
- Não usar o modelo para decisão clínica individual ou ranking punitivo.

## Proveniência

- Semente: `20261203`.
- Versões registradas em `06_relatorios/*_config.json`.
- Hashes em `03_resultados/manifest_ml_sha256.csv`.
- Auditoria em `03_resultados/AUDITORIA_ML.md`.
- Model cards em `06_relatorios/`.
- Robustez, recalibração, economia e validação externa em `03_resultados/`, `04_tabelas/` e `05_figuras/`.
- Coorte externa processada em `01_dados/externo_es/ml_externo_es.csv`; metadados em `01_dados/externo_es/LEIA-ME.md`.

> **Nota de proveniência:** o log `03_resultados/log_mortalidade.txt` foi gerado antes da renomeação da Frente 03 e pode citar o caminho antigo `03_estudo_RAS_RJ`. O nome atual é `03_estudo_IA_RAS_RJ`.
