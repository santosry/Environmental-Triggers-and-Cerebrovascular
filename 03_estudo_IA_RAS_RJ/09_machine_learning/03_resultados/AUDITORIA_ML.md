# Auditoria de machine learning

## 1. Separação temporal
- Anos disponíveis: 2014 a 2024
- Ajuste: 2014-2020; calibração: 2021; teste: 2022-2024.
- Não há sobreposição de anos entre ajuste, calibração e teste.

## 2. Hospitais no teste
- Hospitais no ajuste: 201
- Hospitais no teste: 188
- Hospitais do teste não vistos no ajuste: 21
- O modelo principal não usa CNES como variável; usa volume e características do hospital, permitindo escore de hospitais novos. CNES foi testado apenas em análise adicional de sensibilidade.

## 3. Variáveis proibidas
- Variáveis proibidas usadas no modelo: nenhuma
- `uti` foi excluída do modelo principal e reservada para sensibilidade.
- `DIAS_PERM` e `VAL_TOT` são posteriores ao desfecho e foram excluídas.

## 4. Completude das features
- `idade_anos`: ausência no ajuste = 0.0000; no teste = 0.0000
- `sexo`: ausência no ajuste = 0.0000; no teste = 0.0000
- `raca_cor`: ausência no ajuste = 0.0000; no teste = 0.0000
- `cid4`: ausência no ajuste = 0.0000; no teste = 0.0000
- `car_int`: ausência no ajuste = 0.0000; no teste = 0.0000
- `fluxo_inter`: ausência no ajuste = 0.0000; no teste = 0.0000
- `pandemia`: ausência no ajuste = 0.0000; no teste = 0.0000
- `regiao_saude`: ausência no ajuste = 0.0000; no teste = 0.0000
- `nat_jur_lab`: ausência no ajuste = 0.0000; no teste = 0.0000
- `complex_lab`: ausência no ajuste = 0.0000; no teste = 0.0000
- `log_hospital_volume`: ausência no ajuste = 0.0000; no teste = 0.0000

## 5. Desempenho e calibração
- `logistica`: AUC = 0.6326; PR-AUC = 0.2823; Brier = 0.1426; inclinação de calibração = 0.0955.
- `lgbm_paciente_calibrado`: AUC = 0.6279; PR-AUC = 0.2687; Brier = 0.1446; inclinação de calibração = 0.0914.
- `lgbm_completo_calibrado`: AUC = 0.6776; PR-AUC = 0.3084; Brier = 0.1401; inclinação de calibração = 0.0371.
- `lgbm_completo_sdh_calibrado`: AUC = 0.6777; PR-AUC = 0.3122; Brier = 0.1397; inclinação de calibração = 0.0340.
- A calibração temporal é instável. O modelo deve ser recalibrado localmente antes de qualquer uso de gestão.
- O modelo é de apoio à decisão e não deve ser usado para decisão clínica individual nem para ranking punitivo.

## 6. Equidade
- Métricas por sexo, raça/cor e região foram calculadas no teste.
- Menor AUC: regiao_saude=Metropolitana II (n=11026, AUC=0.6370).
- Menor AUC: regiao_saude=Metropolitana I (n=30512, AUC=0.6481).
- Menor AUC: regiao_saude=Noroeste (n=2206, AUC=0.6500).
- Grupos com n < 50 não foram reportados.

## 7. SHAP
- Variáveis mais importantes: cid4, idade_anos, log_hospital_volume, car_int, regiao_saude, nat_jur_lab, complex_lab, log_renda_media
- As variáveis excluídas por leakage não aparecem no SHAP.

## 8. Demanda de internações
- Comparação no teste 2022-2024:
  - `naive_sazonal`: MAE=2.951; RMSE=3.943; R²=0.516; MAPE=17.59%.
  - `regressao_linear`: MAE=4.298; RMSE=5.365; R²=0.103; MAPE=25.16%.
  - `lgbm`: MAE=2.362; RMSE=3.238; R²=0.673; MAPE=12.96%.

## 9. Desfecho em 30 dias
- AUC = 0.6724 (bootstrap por hospital: 0.6461-0.7012); Brier = 0.1340; prevalência = 17.0%.
- O desfecho primário é óbito hospitalar em até 30 dias (MORTE=1 e DIAS_PERM<=30).
- A vinculação SIH-SIM foi usada para validação e sensibilidade; o pareamento pós-alta sem identificador único foi ambíguo e não foi adotado como desfecho principal.

## 10. Análises adicionais
- CNES e SIDRA foram testados como sensibilidade; não melhoraram a demanda (MAE 2,55 vs 2,36) nem o óbito (AUC 0,675 vs 0,678).
- Trombólise e trombectomia não foram identificáveis no procedimento principal do SIH (zero registros).
- Análise espacial: I de Moran 0,34 para mortalidade e 0,39 para internação; modelos espaciais reduziram o AIC.
- Relatório: `06_relatorios/RELATORIO_CNES_SIDRA_ESPACIAL.md`.

## 11. Análise bayesiana
- Calibração hierárquica: intercepto -0.560 e inclinação 0.807 (IC95% creível).
- Modelo espacial BYM2 municipal com DIC/WAIC e risco posterior suavizado.
- INLA usado como motor bayesiano; brms/rstan não foram usados no resultado final por falha de compilação no ambiente.

## 12. Integridade
- 47 arquivos com hash SHA-256 em `03_resultados/manifest_ml_sha256.csv`.
