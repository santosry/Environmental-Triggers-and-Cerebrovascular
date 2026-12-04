# Model card — demanda de internações

## Uso pretendido

Apoiar planejamento de demanda, alocação de leitos, pactuação regional e
monitoramento da RAS. Não é previsão individual de internação e não deve ser
usado para decisão clínica.

## Dados

- Unidade: região de saúde × mês.
- Período: 2015–2024.
- Alvo: taxa de internação por 100 mil habitantes.
- Fontes: SIH/SUS (faturamento hospitalar), IBGE/SIDRA e CNES.
- Treino: 2015–2021; teste: 2022–2024.

## Variáveis

- Região de saúde.
- Sazonalidade (seno e cosseno do mês).
- População.
- Número de hospitais no ano anterior.
- Taxa de internação no mês anterior.
- Média móvel de três meses.
- Taxa no mesmo mês do ano anterior.
- Média móvel de 12 meses.
- Indicador de pandemia.

Todas as defasagens usam apenas meses anteriores.

## Modelos

- Naive sazonal (mesmo mês do ano anterior).
- Regressão linear.
- LightGBM regressor.

## Desempenho no teste

- LightGBM: MAE 2,36; RMSE 3,24; R² 0,673; MAPE 12,96%.
- Naive sazonal: MAE 2,95; RMSE 3,94; R² 0,516; MAPE 17,59%.
- Regressão linear: MAE 4,30; RMSE 5,37; R² 0,103; MAPE 25,16%.

O modelo de IA superou os baselines no período de teste.

## Explicabilidade

SHAP mostra importância da média móvel de 12 meses, média móvel de três meses,
região, sazonalidade, defasagem de 12 meses e população. O modelo aprende
principalmente nível e sazonalidade recentes, o que é coerente com demanda.

## Limitações

- Série curta e agregada.
- Mudanças de cobertura, codificação e capacidade podem alterar a demanda.
- O modelo não incorpora clima, oferta de leitos ou greves.
- Não é causal.
- Não deve ser usado para prever internação individual.

## Governança

- Recalibração e monitoramento periódicos.
- Uso como apoio ao planejamento, com supervisão humana.
- Transparência e auditoria.
- Sem uso para ranking punitivo.

## Proveniência

Scripts, configuração, métricas, figuras, modelo e hashes estão em
`09_machine_learning/`. Semente 20261203.
