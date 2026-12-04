# Relatório de machine learning — Frente 03

**Data:** 03/12/2026  
**Semente:** 20261203  
**Base:** 222.832 internações, 42.426 óbitos, 222 estabelecimentos, nove regiões.

## 1. Objetivo

Desenvolver e avaliar modelos de IA explicável para predizer óbito hospitalar e
demanda mensal de internações cerebrovasculares, com ênfase em gestão pública
da Rede de Atenção à Saúde.

## 2. Modelo de óbito

- Ajuste: 2014–2020 (130.930 internações; 25.115 óbitos).
- Calibração: 2021 (20.279; 4.409 óbitos).
- Teste: 2022–2024 (71.623; 12.902 óbitos; prevalência 18,0%).
- Validação cruzada agrupada por CNES no ajuste.
- Baseline: regressão logística.
- IA: LightGBM, versões paciente e paciente + hospital/território.
- Calibração: Platt ou isotônica, escolhida por Brier em validação cruzada.
- Explicabilidade: SHAP.
- Equidade: sexo, raça/cor e região.

### Desempenho no teste

| Modelo | AUC | PR-AUC | Brier | Inclinação da calibração |
|---|---:|---:|---:|---:|
| Regressão logística | 0,633 | 0,282 | 0,143 | 0,096 |
| LightGBM paciente | 0,628 | 0,269 | 0,145 | 0,091 |
| LightGBM completo | 0,678 | 0,308 | 0,140 | 0,037 |
| LightGBM completo + SDH | 0,677 | 0,312 | 0,140 | 0,034 |
| XGBoost + SDH | 0,677 | 0,314 | 0,139 | 0,036 |
| Random Forest + SDH | 0,654 | 0,279 | 0,142 | 0,041 |
| EBM + SDH | 0,666 | 0,302 | 0,141 | 0,044 |

O modelo completo superou os demais, indicando que características do hospital
e do território adicionam capacidade preditiva. O XGBoost teve desempenho
praticamente igual ao LightGBM; Random Forest e EBM foram inferiores. A
calibração temporal foi instável, com inclinação baixa, o que exige
recalibração local.

### Random Forest e figura comparativa

O Random Forest foi mantido como benchmark não linear (AUC 0,654; PR-AUC 0,279;
Brier 0,142). A Figura 1 do manuscrito compara as curvas ROC de LightGBM,
XGBoost, Random Forest e EBM, além da calibração e da importância SHAP do
LightGBM. O XGBoost teve desempenho praticamente igual ao LightGBM; Random
Forest e EBM foram inferiores.

### Recalibração local

O protocolo comparou Platt, isotônica e beta-calibração:

- RJ: Platt teve o menor Brier em validação cruzada (0,1584) e Brier de
  0,1446 no teste; beta foi praticamente igual (0,1446); isotônica foi menos
  estável.
- ES: beta-calibração foi escolhida (Brier de 0,0876).
- Nenhum método levou a inclinação a 1,0: no RJ, 0,086–0,103 por ano; no ES,
  0,086–0,103. A recalibração local melhora o Brier, mas não elimina a deriva.

### Avaliação econômica preliminar

- Custos do SIH deflacionados para dezembro/2024 pelo IPCA: R$ 177,9 milhões
  na coorte de teste (média de R$ 2.483,54; mediana de R$ 806,41).
- Cenário base: auditoria dos 20% de maior risco, RRR de 10%, auditoria de
  R$ 500/paciente, manutenção de R$ 100 mil/ano e implantação de R$ 250 mil
  amortizada em três anos.
- Resultado: 14.325 auditados; 4.773 óbitos no alvo (37,0% do total); 477
  óbitos evitados; custo de R$ 7,35 milhões (4,1% do custo da coorte);
  R$ 15.390 por óbito evitado; R$ 1.539 por ano de vida; ICER contra
  auditoria aleatória de R$ 836 por óbito evitado.
- É análise de cenários, não custo-efetividade formal; o efeito de intervenção
  é assumido (5%, 10% ou 20%), não estimado.

### Comparação com a literatura

Foram selecionados 12 estudos (PubMed/Europe PMC, 2013–2026) com métodos e
desfechos semelhantes. Modelos clínicos de UTI com NIHSS/exames reportam AUC
de 0,86–0,91; modelos administrativos ou de registro, 0,71–0,82. Nosso AUC de
0,678 e o externo de 0,628 ficam na faixa inferior, como esperado para dados
de faturamento sem gravidade clínica. A comparação detalhada está em
`07_literatura_externa/` e no material suplementar do evento.

### Robustez e validação externa

- **Curva de decisão:** benefício líquido positivo até limiares de 0,40; no
  limiar de 0,20, 0,034 contra -0,025 de tratar todos.
- **Custo-consequência:** o decil de menor risco concentrou 23,0% do custo
  total, por permanência mais longa; o de maior risco concentrou 10,7%.
  Custo não é proxy de gravidade aguda.
- **UTI:** AUC de 0,735 com UTI, mas a variável é pós-adesão e não está
  disponível à admissão.
- **Raça/cor:** ausente em 28,1% da coorte de ajuste; prevalência de óbito de
  23,5% nos ausentes versus 17,5% nos informados. A imputação múltipla
  (5 imputações) manteve AUC de 0,677 e Brier de 0,140.
- **Calibração por subgrupo:** inclinações entre 0,012 e 0,075, sem grupo
  com calibração adequada.
- **Validação externa no ES:** 18.631 internações e 1.952 óbitos
  (prevalência de 10,5%). O modelo só-paciente manteve AUC de 0,628; a
  calibração bruta foi insuficiente (inclinação de 0,051), mas a
  no subconjunto 2023–2024, a recalibração local reduziu o Brier bruto de 0,104 para 0,088 e manteve AUC de 0,634. O modelo com variáveis do hospital caiu para AUC de 0,582.
- **Recalibração em janelas móveis:** melhorou AUC e Brier em 2021–2024,
  mas não eliminou a deriva; a inclinação de calibração permaneceu baixa.

### Limitações da validação externa

A coorte do ES foi construída a partir do SIH-RD, com os mesmos critérios de
CID e residência, mas sem os indicadores municipais do RJ e sem a região de
saúde do RJ. O modelo externo é, portanto, transportável apenas no bloco de
variáveis do paciente; as variáveis organizacionais não se transportaram. A
prevalência de óbito foi menor no ES (10,5% versus 18,0%) e a completude de
raça/cor foi maior (93,5% versus 71,9% no RJ), diferenças que também limitam a
comparabilidade. A validação é retrospectiva e restrita a um estado.

### SHAP

Maior importância: diagnóstico CID-10, idade, volume hospitalar, natureza
jurídica, região, caráter da internação, complexidade, raça/cor, sexo e fluxo
intermunicipal.

### Equidade

AUC por sexo: 0,688 em mulheres e 0,668 em homens. Por raça/cor: 0,707 em
brancas, 0,660 em pardas, 0,669 em pretas e 0,680 sem informação. Por região:
0,637 a 0,704. As diferenças são descritivas e exigem monitoramento.

## 3. Modelo de demanda

- Unidade: região de saúde × mês, 2015–2024.
- Treino: 2015–2021; teste: 2022–2024.
- Alvo: taxa de internação por 100 mil habitantes.
- Baselines: naive sazonal e regressão linear.
- IA: LightGBM com defasagens e sazonalidade.
- Explicabilidade: SHAP.

### Desempenho no teste

| Modelo | MAE | RMSE | R² | MAPE |
|---|---:|---:|---:|---:|
| Naive sazonal | 2,951 | 3,943 | 0,516 | 17,59% |
| Regressão linear | 4,298 | 5,365 | 0,103 | 25,16% |
| LightGBM | 2,362 | 3,238 | 0,673 | 12,96% |

O LightGBM superou os baselines. SHAP destacou média móvel de 12 meses, média
móvel de três meses, região, sazonalidade, defasagem de 12 meses, população e
número de hospitais.

## 4. Interpretação para gestão pública

- O modelo de óbito pode apoiar revisão, auditoria e qualificação de perfis e
  serviços, sem ranking punitivo.
- O modelo de demanda pode apoiar planejamento sazonal, alocação de leitos,
  pactuação regional e contingências.
- A decisão deve ser colegiada, transparente e sujeita a controle social.
- O modelo não substitui o gestor nem decide por pacientes.

## 5. Governança e limitações

- TRIPOD+AI, PROBAST+AI, FUTURE-AI e prevenção de vazamento.
- Model cards, auditoria de leakage/calibração/equidade e manifesto SHA-256.
- Calibração temporal instável; recalibração local necessária, inclusive
  após a validação externa no ES.
- A validação externa é retrospectiva e restrita a um estado.
- Série curta e agregada no modelo de demanda.
- Ausência de variáveis clínicas, de oferta, clima e greves.
- Sem causalidade e sem uso clínico individual.

## 6. Arquivos

- `03_resultados/AUDITORIA_ML.md`
- `03_resultados/manifest_ml_sha256.csv`
- `06_relatorios/MODEL_CARD_MORTALIDADE.md`
- `06_relatorios/MODEL_CARD_INTERNACOES.md`
- `04_tabelas/ml_comparacao_modelos.csv`
- `04_tabelas/ml_dca.csv`
- `04_tabelas/ml_custo_consequencia.csv`
- `04_tabelas/ml_calibracao_subgrupos.csv`
- `04_tabelas/ml_imputacao_raca_metricas.csv`
- `04_tabelas/ml_calibracao_rolante.csv`
- `04_tabelas/ml_validacao_externa.csv`
- `04_tabelas/ml_recalibracao_protocolo.csv`
- `04_tabelas/ml_economia_custos.csv`
- `04_tabelas/ml_economia_cenarios.csv`
- `04_tabelas/ml_economia_sensibilidade.csv`
- `05_figuras/fig_ml_comparacao_modelos.png`
- `05_figuras/fig_ml_recalibracao_protocolo.png`
- `05_figuras/fig_ml_economia_custo_efetividade.png`
- `05_figuras/fig_ml_validacao_externa_roc_calibracao.png`
- `07_literatura_externa/estudos_comparacao.csv`
- `07_literatura_externa/fig_benchmark_auc.png`
- `05_figuras/fig_ml_mortalidade_desempenho.png`
- `05_figuras/fig_ml_internacoes_demanda.png`
