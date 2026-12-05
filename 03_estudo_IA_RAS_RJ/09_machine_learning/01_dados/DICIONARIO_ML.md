# Dicionário das bases de ML

## Mortalidade

Arquivo: `ml_mortalidade.csv.gz`  
Linhas: 174,227  
Desfecho: `obito_hospitalar` (0/1).  
Features de admissão: `idade_anos`, `sexo`, `raca_cor`, `subtipo`, `car_int`, `fluxo_inter`, `pandemia`.  
Features de hospital/território: `regiao_saude`, `nat_jur_lab`, `complex_lab`, `hospital_volume_train`, `log_hospital_volume`.  
Excluídas por serem posteriores ao desfecho: `DIAS_PERM`, `VAL_TOT`, `uti` (UTI usada apenas em sensibilidade).  
`raca_cor` ausente foi codificada como `Sem informacao`.

Indicadores municipais (Censo 2022, SIDRA/geobr): `alfabetizacao_2022`, `log_renda_media`, `log_renda_mediana` e `log_densidade`.

## Internações mensais

Arquivo: `ml_internacoes_mensais.csv`  
Linhas: 1,080  
Unidade: região de saúde × mês (2015-01 a 2024-12).  
Desfecho: `taxa_internacao` por 100 mil habitantes; modelo treinado em `log_taxa`.  
Features: `regiao_saude`, `mes_sin`, `mes_cos`, `log_populacao`, `hospitais_lag1`, `taxa_lag1`, `taxa_ma3`, `pandemia`.  
Todas as defasagens usam apenas meses anteriores.

## Semente

`RANDOM_STATE = 20261203`

## Proveniência

Coorte: `01_dados/processados/coorte_glmm_2014_2024.csv`, restrita a I60–I64 para mortalidade  
População: `09_machine_learning/01_dados/populacao_sidra_municipio_rj_2010_2025.csv` (IBGE/SIDRA).
