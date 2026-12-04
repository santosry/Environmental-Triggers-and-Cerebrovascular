# Auditoria de machine learning

## 1. Separação temporal
- Anos disponíveis: 2014 a 2024
- Ajuste: 2014-2020; calibração: 2021; teste: 2022-2024.
- Não há sobreposição de anos entre ajuste, calibração e teste.

## 2. Hospitais no teste
- Hospitais no ajuste: 201
- Hospitais no teste: 188
- Hospitais do teste não vistos no ajuste: 21
- O modelo não usa CNES como variável; usa volume e características do hospital, permitindo escore de hospitais novos.

## 3. Variáveis proibidas
- Variáveis proibidas usadas no modelo: nenhuma
- `uti` foi excluída do modelo principal e reservada para sensibilidade.
- `DIAS_PERM` e `VAL_TOT` são posteriores ao desfecho e foram excluídas.

## 4. Completude das features
- `idade_anos`: ausência no ajuste = 0.0000; no teste = 0.0000
- `sexo`: ausência no ajuste = 0.0000; no teste = 0.0000
- `raca_cor`: preenchida com “Sem informacao” após preservar o indicador `raca_ausente`; ausência original no ajuste = 28,1% (36.847/130.930).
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
- A calibração temporal é instável. O modelo deve ser recalibrado localmente antes de qualquer uso de gestão.
- Na comparação de algoritmos, XGBoost teve AUC = 0.6775, PR-AUC = 0.3142 e Brier = 0.1392; Random Forest, AUC = 0.6541; EBM, AUC = 0.6655.
- O modelo é de apoio à decisão e não deve ser usado para decisão clínica individual nem para ranking punitivo.

## 6. Equidade
- Métricas por sexo, raça/cor e região foram calculadas no teste.
- Menor AUC: regiao_saude=Metropolitana II (n=11026, AUC=0.6334).
- Menor AUC: regiao_saude=Noroeste (n=2206, AUC=0.6349).
- Menor AUC: regiao_saude=Norte (n=6131, AUC=0.6421).
- Grupos com n < 50 não foram reportados.

## 7. SHAP
- Variáveis mais importantes: cid4, idade_anos, log_hospital_volume, nat_jur_lab, regiao_saude, car_int, complex_lab, raca_cor
- As variáveis excluídas por leakage não aparecem no SHAP.

## 8. Demanda de internações
- Comparação no teste 2022-2024:
  - `naive_sazonal`: MAE=2.951; RMSE=3.943; R²=0.516; MAPE=17.59%.
  - `regressao_linear`: MAE=4.298; RMSE=5.365; R²=0.103; MAPE=25.16%.
  - `lgbm`: MAE=2.362; RMSE=3.238; R²=0.673; MAPE=12.96%.

## 9. Robustez e validação externa
- Curva de decisão: benefício líquido positivo até limiares de 0,40; no limiar de 0,20, 0,034 contra -0,025 de tratar todos.
- Custo-consequência: o decil de menor risco concentrou 23,0% do custo total e o de maior risco, 10,7%.
- UTI: AUC = 0.7352, mas a variável é pós-adesão e não está disponível à admissão.
- Raça/cor ausente: prevalência de óbito de 23,5% versus 17,5% nos informados.
- Imputação múltipla de raça/cor (M=5): AUC média = 0.6772; Brier médio = 0.1402.
- Calibração por subgrupo: inclinações entre 0.012 e 0.075; nenhum grupo com calibração adequada.
- Validação externa no ES: modelo só-paciente com AUC = 0.6280 e Brier = 0.1079; após recalibração local, Brier = 0.0878 e AUC = 0.6344. Modelo com hospital: AUC = 0.5824.
- Recalibração em janelas móveis: melhorou AUC/Brier em 2021–2024, mas a inclinação permaneceu baixa.
- Protocolo de recalibração local: Platt e beta-calibração tiveram Brier de 0,1446 no RJ; beta foi escolhida no ES (0,0876); inclinação entre 0,086 e 0,103 por ano.
- Economia: custos deflacionados para dez/2024 (R$ 177,9 milhões); cenário base com 477 óbitos evitados, R$ 7,35 milhões de programa, R$ 15.390 por óbito evitado e 4,1% do custo da coorte.
- Random Forest: AUC 0,654; Brier 0,142; figura comparativa com LightGBM, XGBoost, RF e EBM.
- Comparação com a literatura: 12 estudos; AUC 0,86–0,91 em modelos clínicos de UTI, 0,71–0,82 em bases administrativas/registro; nosso AUC 0,678 e externo 0,628.
- Material suplementar: 4 tabelas e 5 figuras, incluindo benchmark, recalibração, validação externa e economia.

## 10. Integridade
- Arquivos com hash SHA-256 em `03_resultados/manifest_ml_sha256.csv`.
