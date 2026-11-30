# Relatório técnico — DLNM cardiovascular e comparação com cerebrovascular

**Projeto:** Gatilhos ambientais e doenças cardiovasculares no Rio de Janeiro  
**Frente:** 02_DLNMs_RJ_cardiovascular  
**Período:** 2010-2025  
**Data de geração:** 29/11/2026  
**Semente:** 20260619

---

## 1. Sumário executivo

Foram ajustados **250 modelos DLNM cardiovasculares** (7 grupos × 2 tipos de desfecho [internações/óbitos] × 2 exposições × 9 macrorregiões = 252 combinações, com 2 falhas de convergência) e **90 modelos cerebrovasculares de referência** (3 grupos × 2 tipos × 2 exposições × 9 = 108 combinações, com 18 falhas em desfechos isquêmicos), reconstruídos com o mesmo pipeline, período, clima, população e especificação. A base cardiovascular reuniu **919 121 internações** e **403 242 óbitos**; a base cerebrovascular, **288 395 internações** e **151 017 óbitos**.

Após correção de múltiplas comparações (Benjamini-Hochberg), **35 modelos cardiovasculares** e **12 modelos cerebrovasculares** apresentaram associação global com FDR < 0,05. A priorização conservadora classificou **8 achados cardiovasculares como robustos** e **7 como principais com cautela**; no grupo cerebrovascular, **6 robustos** e **3 com cautela**.

A comparação direta por modelo empilhado (cross-basis específico por grupo, vcov clusterizada por data) foi realizada em **90 combinações**; **41 (46%)** apresentaram interação grupo × exposição-defasagem com FDR < 0,05. Entretanto, 42% das razões de contraste no P01 e 40% no P99 ficaram entre 0,8 e 1,2; diferenças de magnitude >20% com suporte formal ocorreram em **33 de 126** comparações, concentradas em algumas regiões (sobretudo Metropolitana I e II) e no contraste de umidade. Não há um padrão único de diferença: o sentido e a magnitude variam por desfecho, exposição e macrorregião.

---

## 2. Pergunta central e desenho

**Pergunta:** existem diferenças no padrão de associação entre exposições climáticas e doenças cardiovasculares vs. cerebrovasculares no estado do Rio de Janeiro?

- **Desenho:** estudo ecológico de séries temporais diárias, 2010–2025.
- **Unidade:** macrorregião de saúde (9), com desfechos agregados por município de residência.
- **Desfecho cardiovascular:** CID-10 I00–I99 **excluindo I60–I69** (sem sobreposição com o desfecho cerebrovascular).
- **Desfecho cerebrovascular:** I60–I69 (total), I63 (isquêmico) e I60–I62 (hemorrágico).
- **Exposições principais:** temperatura média diária e umidade relativa média diária (INMET).
- **Exposição secundária:** índice de calor de Rothfusz (modelos exploratórios).

### 2.1 Grupos cardiovasculares analisados

Table: Tabela 1. Contagens dos grupos cardiovasculares não cerebrovasculares (2010–2025).

|Grupo                                               | Internações (SIH, 2010–2025)| Óbitos (SIM 2010–2024 + SIH 2025)|
|:---------------------------------------------------|----------------------------:|---------------------------------:|
|Doenças isquêmicas do coração (I20–I25)             |                      291 881|                           180 027|
|Insuficiência cardíaca (I50)                        |                      204 821|                            45 377|
|Doenças hipertensivas (I10–I15)                     |                       78 516|                            97 755|
|Arritmias e distúrbios de condução (I44–I49)        |                       57 908|                            22 057|
|Doenças das artérias/arteríolas/capilares (I70–I79) |                      109 549|                            18 049|
|Doenças das veias e linfáticos (I80–I89)            |                      137 838|                             6 512|

> O total cardiovascular é a soma dos grupos I00–I09, I10–I15, I20–I25, I26–I28, I30–I33, I34–I37, I38–I41, I44–I49, I50, I51–I52, I70–I79, I80–I89 e I95–I99. O bloco I60–I69 é mantido exclusivamente na base cerebrovascular. Os óbitos de 2025 usam o SIH hospitalar (MORTE=1) porque o SIM 2025 não estava disponível; em 2025 foram 5.454 óbitos cardiovasculares e 3.758 cerebrovasculares.

---

## 3. Dados e auditoria

### 3.1 Fontes e extração

| Fonte | Conteúdo | Período | Uso |
|---|---|---|---|
| SIH-RD/SUS | Internações por residência (AIH reduzida) | 2010–2025 | Desfecho de morbidade |
| SIM-DO | Óbitos por causa básica | 2010–2024 | Desfecho de mortalidade |
| SIH-RD (MORTE=1) | Óbitos hospitalares | 2025 | Fallback para 2025 (SIM indisponível) |
| INMET | Temperatura e umidade diárias | 2010–2025 | Exposições |
| SIDRA/IBGE | População residente municipal | 2010–2025 | Offset |

A auditoria identificou **250** modelos cardiovasculares elegíveis e **2 falhas** de convergência (óbitos por I80–I89 na Baia da Ilha Grande, temperatura e umidade), documentadas em `04_auditoria/ajustes_cardio.csv` e no log. No grupo cerebrovascular, 18 dos 108 modelos planejados não convergiram, todos em desfechos isquêmicos, resultando em 90 modelos retidos; as falhas estão em `04_auditoria/ajustes_cerebro.csv` e nos logs. A base final tem 9 macrorregiões × 5.844 dias = 52.596 linhas, sem valores ausentes em temperatura, umidade, população ou offset.

### 3.2 Completude

Table: Tabela 2. Variáveis com valores ausentes na base analítica combinada.

|Variável | NA|  % NA|
|:--------|--:|-----:|
|temp_min |  5| 0.009|
|temp_max |  5| 0.009|

As variáveis listadas acima são colunas auxiliares não usadas nos modelos principais; os preditores e desfechos estão completos.

> **Decisão sobre PM2,5:** não foi incluído no modelo principal. A aquisição foi tentada com o pacote `vigiar`; a API do Power BI limita cada consulta a ~30 mil linhas e não retornou o RJ para `df_mensal`. Usou-se a série mensal auditada da Frente 01, proveniente do mesmo dashboard VIGIAR. A granularidade mensal é incompatível com a defasagem diária de 0–14 dias; o PM2,5 mensal foi usado apenas em sensibilidade como termo linear. Para DLNM diário de PM2,5 é necessária uma série diária.

---

## 4. Especificação DLNM

A especificação é idêntica à da frente cerebrovascular:

```
Y_t ~ crossbasis(X_t, lag = 0–14, argvar = ns(df = 4),
                 arglag = ns(logknots, df = 3))
      + ns(tempo, df = 7 × n_anos) + dow + feriado + pandemia
      + ns(exposição_complementar, df = 3)
      + offset(log(população_macrorregião_ano))
```

- **Família:** Quasi-Poisson com link log; fallback binomial negativa se dispersão > 3.
- **Centragem:** P50 da exposição como referência primária; o MMT empírico (mínimo da curva cumulativa, grade P0,1–P99,9) é calculado como diagnóstico e usado apenas em sensibilidade.
- **Erros-padrão:** Newey-West HAC (21 lags) quando estimável; para modelos binomial negativa, o HAC não foi estimável e o IC é o do modelo.
- **Defasagem:** 14 dias; sensibilidade com 7 e 21 dias.
- **Dia da semana:** fator com 7 níveis (igual à base original da frente 01).
- **Feriados:** nacionais e estaduais do RJ, incluindo datas móveis.
- **Pandemia:** indicador para 01/03/2020–31/12/2022; exclusão em sensibilidade.

### 4.1 Diferença de referência (centragem) e comparabilidade

Os RR absolutos de um DLNM dependem do valor de referência (`cen`). O MMT empírico pode cair na borda da distribuição e diferir entre grupos e macrorregiões. Para evitar confundimento por centragem, a referência primária desta frente é o P50 da exposição; o MMT é mantido como diagnóstico. Por isso:

1. As tabelas usam o RR centrado no P50 de cada modelo; o MMT é reportado como diagnóstico.
2. A **comparação** usa contrastes invariantes à centragem: **RR(P01)/RR(P50)** e **RR(P99)/RR(P50)**.
3. O teste formal de interação compara diretamente os coeficientes do cross-basis dos dois grupos.

A seção 7.3 documenta a validação: o refit cerebrovascular, quando recentrado no `cen` da tabela original, reproduz os RRs com correlação de **0.9915** e diferença absoluta mediana de **0.0061**. Isso mostra que a diferença entre os RRs brutos não é de especificação, mas de referência.

---

## 5. Resultados cardiovasculares

Dos 250 modelos, 35 tiveram FDR < 0,05. A priorização conservadora reteve **8 achados robustos** e **7 com cautela**. Os demais 105 modelos com magnitude alta sem FDR foram classificados como exploratórios.

### 5.1 Achados cardiovasculares priorizados

Table: Tabela 3. Achados cardiovasculares robustos e com cautela. RR em P01 e P99, centrado no P50; IC95% do modelo/HAC.

|Desfecho                            |Exposição   |Macrorregião     |   RR P01 (IC95%)|   RR P99 (IC95%)|    p FDR|Categoria |
|:-----------------------------------|:-----------|:----------------|----------------:|----------------:|--------:|:---------|
|Óbitos, total                       |Temperatura |Metropolitana I  | 1.24 (1.16–1.32)| 1.38 (1.29–1.47)| 1.22e-36|Robusto   |
|Óbitos, hipertensivas               |Temperatura |Metropolitana I  | 1.22 (1.08–1.38)| 1.63 (1.43–1.85)| 3.62e-21|Robusto   |
|Internações, insuficiência cardíaca |Temperatura |Metropolitana I  | 1.09 (0.97–1.22)| 0.72 (0.63–0.82)| 4.64e-16|Robusto   |
|Óbitos, isquemia cardíaca           |Temperatura |Metropolitana I  | 1.25 (1.14–1.37)| 1.29 (1.17–1.41)| 2.32e-12|Robusto   |
|Internações, insuficiência cardíaca |Temperatura |Serrana          | 1.14 (0.93–1.39)| 0.77 (0.60–0.99)| 7.37e-05|Robusto   |
|Internações, insuficiência cardíaca |Umidade     |Metropolitana I  | 0.72 (0.60–0.86)| 0.91 (0.78–1.05)| 6.11e-04|Robusto   |
|Óbitos, total                       |Temperatura |Médio Paraíba    | 1.43 (1.18–1.74)| 0.97 (0.83–1.14)|    0.028|Robusto   |
|Óbitos, arritmias                   |Temperatura |Metropolitana I  | 1.46 (1.13–1.88)| 1.47 (1.14–1.91)|    0.048|Robusto   |
|Internações, veias/linfáticos       |Umidade     |Serrana          | 1.20 (0.86–1.69)| 0.68 (0.47–0.99)| 3.86e-10|Cautela   |
|Internações, artérias               |Temperatura |Serrana          | 0.52 (0.33–0.80)| 1.31 (0.82–2.09)| 1.97e-07|Cautela   |
|Internações, total                  |Umidade     |Metropolitana I  | 0.97 (0.85–1.11)| 0.85 (0.75–0.95)|  <1e-300|Cautela   |
|Internações, artérias               |Umidade     |Metropolitana I  | 0.90 (0.66–1.24)| 0.62 (0.46–0.82)|  <1e-300|Cautela   |
|Internações, artérias               |Umidade     |Noroeste         | 1.02 (0.59–1.74)| 0.24 (0.13–0.45)| 5.86e-11|Cautela   |
|Óbitos, total                       |Temperatura |Centro-Sul       | 1.54 (1.11–2.13)| 0.97 (0.74–1.27)|    0.009|Cautela   |
|Óbitos, hipertensivas               |Umidade     |Metropolitana II | 0.68 (0.49–0.95)| 0.72 (0.51–1.01)|    0.036|Cautela   |

> **Nota de cautela:** a categoria de robustez é uma síntese multidimensional (FDR, IC, magnitude, AUC e sensibilidade). Alguns achados têm IC95% limítrofe ou associação inversa em um dos extremos; o IC completo e o sinal devem ser considerados na interpretação.

**Leitura principal:** com referência no P50, os achados cardiovasculares robustos na Metropolitana I indicam **aumento de risco nos dois extremos de temperatura** para mortalidade total, mortalidade por hipertensivas, mortalidade por isquemia cardíaca e mortalidade por arritmias (RR P01 e P99 > 1). Para internações por insuficiência cardíaca, o padrão é distinto: **associação inversa no calor** na Metropolitana I e na Serrana, a ser interpretada com cautela. Em umidade, as associações são heterogêneas e algumas são inversas. Não há um padrão único de que o frio aumenta todos os desfechos.

### 5.2 Heterogeneidade entre subtipos

A Tabela 4 resume, por desfecho, o número de modelos com FDR e a mediana dos RR em P01/P99.

Table: Tabela 4. Heterogeneidade dos modelos por desfecho cardiovascular.

|Desfecho                   |  n| FDR < 0,05| Mediana RR P01| Mediana RR P99| RR máximo|
|:--------------------------|--:|----------:|--------------:|--------------:|---------:|
|internacoes_cardio_I10_I15 | 18|          4|           1.10|           1.06|      3.92|
|internacoes_cardio_I20_I25 | 18|          0|           1.07|           0.95|      1.71|
|internacoes_cardio_I44_I49 | 18|          1|           1.06|           0.90|      4.28|
|internacoes_cardio_I50     | 18|          6|           1.03|           0.90|      3.56|
|internacoes_cardio_I70_I79 | 18|          6|           0.90|           0.92|      2.18|
|internacoes_cardio_I80_I89 | 18|          3|           0.99|           1.02|      4.78|
|internacoes_cardio_total   | 18|          6|           1.00|           0.96|      1.67|
|obitos_cardio_I10_I15      | 18|          2|           1.14|           1.01|      3.18|
|obitos_cardio_I20_I25      | 18|          2|           1.08|           1.02|      2.93|
|obitos_cardio_I44_I49      | 18|          1|           1.31|           1.14|     43.49|
|obitos_cardio_I50          | 18|          0|           1.03|           1.09|     12.02|
|obitos_cardio_I70_I79      | 18|          0|           1.31|           0.86|   1662.47|
|obitos_cardio_I80_I89      | 16|          0|           0.83|           0.91|     10.89|
|obitos_cardio_total        | 18|          4|           1.10|           0.99|      2.22|

---

## 6. Sensibilidade e robustez

A sensibilidade direcionada aos 47 modelos com FDR < 0,05 avaliou lag máximo (7/14/21), exclusão da pandemia e dia da semana numérico. **36 de 47** modelos não apresentaram nenhuma flag de instabilidade. As instabilidades concentraram-se em mudanças de defasagem; não houve flag de dependência da pandemia ou de codificação do dia da semana.

Table: Tabela 5. Número de flags de sensibilidade entre os modelos com FDR < 0,05.

|Domínio | flags_0| flags_1| flags_3|
|:-------|-------:|-------:|-------:|
|cardio  |      27|       8|       0|
|cerebro |       9|       2|       1|

O índice de calor foi avaliado como exposição secundária em 36 modelos (desfechos totais de morbidade e mortalidade, 9 macrorregiões); 17 apresentaram p < 0,05 sem correção de múltiplas comparações. Esses resultados são exploratórios e não entram na priorização principal.

O PM2,5 mensal do VIGIAR foi incluído como termo linear em 72 modelos de sensibilidade (desfechos totais de morbidade e mortalidade). As razões medianas de RR com/sem PM2,5 ficaram próximas de 1,00 (desvio máximo em log: 0.005), e o número máximo de modelos com mudança >10% foi 0. Isso sugere que o ajuste pelo nível mensal de poluição não altera materialmente as associações com temperatura/umidade. Entretanto, essa análise NÃO estima efeito agudo de PM2,5: a série é mensal e foi atribuída a todos os dias do mês. Para DLNM diário de PM2,5 é necessária uma série diária (ver 05_documentacao/PM25_DLNM_METODOLOGIA.md).

Na aplicação das três formas solicitadas (216 modelos), as formas 1 e 2 (cross-basis de PM2,5) apresentaram colinearidade extrema com a série mensal atribuída aos dias (kappa mediano de até 147094), sem mudança material das estimativas de temperatura (no máximo 1 modelo com mudança >10% em cada forma). A forma 3 (termo linear com lag 0 e médias móveis 0–3, 0–7 e 0–14 dias) também produziu razões medianas próximas de 1,00. Esses resultados reforçam que o ajuste pelo nível mensal de PM2,5 não altera as associações com temperatura, mas não substituem uma análise de PM2,5 diário.

---

## 7. Comparação cardiovascular × cerebrovascular

### 7.1 Achados cerebrovasculares de referência

Table: Tabela 6. Achados cerebrovasculares robustos e com cautela no refit harmonizado.

|Desfecho                           |Exposição   |Macrorregião    |   RR P01 (IC95%)|   RR P99 (IC95%)|    p FDR|Categoria |
|:----------------------------------|:-----------|:---------------|----------------:|----------------:|--------:|:---------|
|Óbitos, cerebrovascular total      |Temperatura |Metropolitana I | 1.24 (1.13–1.37)| 1.27 (1.15–1.40)| 1.97e-10|Robusto   |
|Óbitos, hemorrágico                |Temperatura |Metropolitana I | 1.33 (1.10–1.61)| 0.91 (0.74–1.12)| 8.99e-05|Robusto   |
|Internações, cerebrovascular total |Temperatura |Metropolitana I | 1.11 (0.76–1.62)| 1.51 (1.04–2.19)|    0.005|Robusto   |
|Internações, cerebrovascular total |Umidade     |Norte           | 0.67 (0.47–0.96)| 0.95 (0.63–1.44)|    0.005|Robusto   |
|Internações, hemorrágico           |Temperatura |Metropolitana I | 1.09 (0.87–1.36)| 0.73 (0.58–0.93)|    0.026|Robusto   |
|Internações, cerebrovascular total |Temperatura |Noroeste        | 1.60 (1.04–2.48)| 0.86 (0.55–1.33)|    0.029|Robusto   |
|Internações, cerebrovascular total |Temperatura |Serrana         | 1.48 (1.03–2.11)| 1.04 (0.70–1.53)| 1.33e-14|Cautela   |
|Internações, cerebrovascular total |Temperatura |Norte           | 1.02 (0.75–1.39)| 0.54 (0.39–0.76)| 9.08e-19|Cautela   |
|Internações, cerebrovascular total |Umidade     |Médio Paraíba   | 0.60 (0.44–0.82)| 1.01 (0.70–1.47)| 3.71e-07|Cautela   |

No grupo cerebrovascular, os achados robustos distribuem-se entre os dois extremos: óbitos totais e hemorrágicos na Metropolitana I (P01), internações totais na Metropolitana I (P99), internações totais no Noroeste (P01) e internações totais no Norte (P01 para umidade). O padrão não é uniforme e deve ser lido por desfecho, exposição e macrorregião (Tabela 6).

### 7.2 Contrastes invariantes à centragem

Foram comparados 126 pares desfecho × exposição × macrorregião. A mediana das razões cardio/cérebro foi 0.96 para P01 e 1.05 para P99, com dispersão relevante entre regiões. Entretanto, o teste z aproximado (que ignora a correlação entre desfechos) não reteve nenhuma diferença após FDR; os ICs aproximados são conservadores. O teste formal de interação, mais adequado, identificou 41 de 90 interações com FDR < 0,05.

Table: Tabela 7. Teste formal de interação grupo × cross-basis, por par e exposição.

|Par                                                     |Exposição   | FDR < 0,05|  p mínimo|
|:-------------------------------------------------------|:-----------|----------:|---------:|
|Hipertensão vs. hemorragia: internações                 |Temperatura |        6/9| 2.70e-116|
|Hipertensão vs. hemorragia: internações                 |Umidade     |        6/9|  4.03e-93|
|Insuficiência cardíaca vs. cerebrovascular: internações |Temperatura |        5/9|   <1e-300|
|Insuficiência cardíaca vs. cerebrovascular: internações |Umidade     |        8/9|   <1e-300|
|Isquemia: internações                                   |Temperatura |        2/9|  7.48e-04|
|Isquemia: internações                                   |Umidade     |        3/9|  7.06e-18|
|Total: internações                                      |Temperatura |        3/9| 2.48e-245|
|Total: internações                                      |Umidade     |        6/9| 7.82e-232|
|Total: óbitos                                           |Temperatura |        0/9|     0.051|
|Total: óbitos                                           |Umidade     |        2/9|  9.30e-08|

As diferenças de magnitude >20% com suporte formal (33 de 126) estão listadas na Tabela 8. Elas se concentram em Metropolitana I (7), Metropolitana II (6), Centro-Sul (4) e Médio Paraíba (4); 21 envolvem umidade e 12 envolvem temperatura. O sentido não é uniforme: em alguns pares o contraste é mais forte no cardiovascular; em outros, no cerebrovascular.

Table: Tabela 8. Top 20 diferenças relevantes (razão cardio/cérebro >20% e interação FDR < 0,05). Razão >1 = contraste mais forte no cardiovascular.

|Par                                                     |Exposição   |Macrorregião        | Razão P01| Razão P99| p interação (FDR)|
|:-------------------------------------------------------|:-----------|:-------------------|---------:|---------:|-----------------:|
|Insuficiência cardíaca vs. cerebrovascular: internações |Umidade     |Metropolitana II    |      0.71|      1.21|           <1e-300|
|Total: internações                                      |Umidade     |Metropolitana II    |      0.67|      1.05|         1.76e-230|
|Hipertensão vs. hemorragia: internações                 |Temperatura |Metropolitana II    |      1.83|      1.56|         4.87e-115|
|Hipertensão vs. hemorragia: internações                 |Umidade     |Metropolitana II    |      0.54|      0.67|          6.05e-92|
|Hipertensão vs. hemorragia: internações                 |Temperatura |Centro-Sul          |      1.59|      1.20|          9.24e-26|
|Hipertensão vs. hemorragia: internações                 |Umidade     |Centro-Sul          |      1.90|      1.38|          3.94e-23|
|Insuficiência cardíaca vs. cerebrovascular: internações |Umidade     |Centro-Sul          |      0.96|      1.44|          5.02e-19|
|Insuficiência cardíaca vs. cerebrovascular: internações |Temperatura |Metropolitana I     |      0.98|      0.48|          2.10e-16|
|Total: internações                                      |Umidade     |Centro-Sul          |      0.87|      1.20|          3.13e-08|
|Hipertensão vs. hemorragia: internações                 |Umidade     |Baixada Litorânea   |      0.74|      1.05|          1.15e-07|
|Insuficiência cardíaca vs. cerebrovascular: internações |Temperatura |Norte               |      1.00|      1.64|          2.38e-07|
|Insuficiência cardíaca vs. cerebrovascular: internações |Umidade     |Metropolitana I     |      0.92|      1.49|          2.95e-06|
|Insuficiência cardíaca vs. cerebrovascular: internações |Umidade     |Baixada Litorânea   |      0.80|      1.12|          3.59e-06|
|Insuficiência cardíaca vs. cerebrovascular: internações |Temperatura |Baía da Ilha Grande |      1.69|      0.78|          2.22e-05|
|Total: internações                                      |Umidade     |Médio Paraíba       |      1.59|      1.03|          6.54e-05|
|Hipertensão vs. hemorragia: internações                 |Temperatura |Metropolitana I     |      0.93|      1.29|          8.31e-05|
|Insuficiência cardíaca vs. cerebrovascular: internações |Umidade     |Norte               |      1.69|      1.03|          1.31e-04|
|Total: internações                                      |Temperatura |Metropolitana I     |      0.96|      0.69|          2.22e-04|
|Total: internações                                      |Umidade     |Baixada Litorânea   |      0.76|      0.96|          3.25e-04|
|Hipertensão vs. hemorragia: internações                 |Temperatura |Serrana             |      0.88|      0.67|          4.61e-04|

### 7.3 Validação contra a tabela cerebrovascular original

O refit cerebrovascular usou os mesmos microdados, clima, população e especificação. A tabela original da frente 01 usa um `cen` que não é reprodutível como o mínimo da curva cumulativa do modelo salvo. Quando o refit é recentrado nesse `cen` original, a correlação com os RRs publicados é **0.9915** (diferença absoluta mediana 0.0061; 420 pares). Sem o recentramento, a correlação cai para 0.657, evidenciando que a diferença aparente é de referência, não de modelo.

---

## 8. Diferenças metodológicas registradas

| Item | Frente 01 (cerebrovascular original) | Frente 02 (cardiovascular, este estudo) |
|---|---|---|
| Unidade de análise | 9 macrorregiões | 9 macrorregiões (idênticas) |
| Período | 2010–2025 | 2010–2025 |
| Exposições principais | Temperatura e umidade | Temperatura e umidade (idênticas) |
| Cross-basis | ns(df=4) × ns(logknots, df=3), lag 14 | Idêntico |
| Tendência | ns(tempo, df=7×n_anos) | Idêntico |
| Dia da semana | Fator (7 níveis) | Fator (7 níveis) |
| Família | Quasi-Poisson; NB se dispersão >3 | Idêntico |
| Offset | log(população) | Idêntico |
| Centragem | `cen` reportado na tabela original | P50 primário; MMT diagnóstico + contrastes P50 |
| PM2,5 | Não incluído na especificação registrada dos modelos principais | Mensal (VIGIAR), usado em sensibilidade como termo linear; não é DLNM diário |
| Influenza | `influenza_lag7` ausente/NA na base macro | Não incluído |
| HAC | Newey-West 21 lags quando estimável | Idêntico; NB sem HAC |
| Comparação | — | Contrastes P50 + modelo empilhado com vcov clusterizada por data |

> **Nenhum arquivo, script ou resultado da frente 01 foi alterado.** A frente 02 lê os microdados e as séries climáticas/populacionais em modo somente leitura.

---

## 9. Limitações

1. **Delineamento ecológico:** associações macrorregionais não implicam causalidade individual.
2. **MMT na borda:** em alguns modelos o mínimo da curva cumulativa ocorre no extremo da exposição, tornando o RR absoluto dependente da referência. Por isso a comparação usa contrastes P50.
3. **Estimativas extremas:** subgrupos raros e caudas de exposição podem produzir RR muito altos com IC amplo; esses modelos foram sinalizados e não sustentam os achados principais.
4. **Múltiplas comparações:** FDR foi aplicado, mas a priorização envolve múltiplas dimensões (RR, AUC, sensibilidade); o caráter é exploratório.
5. **SIM 2025 indisponível:** óbitos de 2025 usam SIH hospitalar (MORTE=1), subestimando óbitos fora do hospital.
6. **PM2,5 não diário:** o VIGIAR fornece PM2,5 mensal/anual; foi usado como termo linear em sensibilidade. Não há estimativa de efeito agudo diário de PM2,5, e confundimento residual por poluentes é possível.
7. **Umidade e temperatura correlacionadas:** a exposição complementar mitiga, mas não elimina colinearidade.
8. **Teste de interação:** a vcov clusterizada por data acomoda correlação contemporânea entre os dois desfechos, mas não elimina autocorrelação serial residual; os p-valores devem ser lidos com cautela.
9. **Comparação aproximada:** o teste z de contrastes ignora a correlação entre desfechos e é conservador; o teste formal é o modelo empilhado.
10. **Codificação CID:** predomínio de códigos inespecíficos (ex.: I64 no grupo cerebrovascular; I50 e I10–I15 no cardiovascular) pode diluir diferenças entre subtipos.

---

## 10. Reprodutibilidade e arquivos

### 10.1 Ordem de execução

```bash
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
Rscript 02_scripts/11_validar_benchmark.R
Rscript 02_scripts/12_baixar_pm25_vigiar.R
Rscript 02_scripts/13_sensibilidade_pm25.R
```

### 10.2 Produtos principais

| Caminho | Conteúdo |
|---|---|
| `01_dados/processados/dataset_dlnm_cardio_macro.rds` | Base analítica cardiovascular |
| `01_dados/processados/dataset_dlnm_cerebro_macro.rds` | Base cerebrovascular harmonizada |
| `03_resultados/modelos/modelos_dlnm_cardio.rds` | Modelos compactados |
| `03_resultados/modelos/curvas_dlnm_cardio.rds` | Curvas e superfícies |
| `03_resultados/tabelas/tabela_resumo_dlnm_cardio.csv` | Estimativas por modelo |
| `03_resultados/tabelas/priorizacao_modelos_cardio.csv` | Priorização e flags |
| `03_resultados/tabelas/comparacao_sintese.csv` | Comparação cardio × cerebro |
| `03_resultados/tabelas/comparacao_interacao_empilhada.csv` | Teste formal de interação |
| `03_resultados/figuras/` | Curvas, lag-resposta, heatmaps, 3D, forest |
| `04_auditoria/` | Auditoria de dados, ajustes e sensibilidade |

### 10.3 Validação

O script `11_validar_benchmark.R` verifica existência de arquivos, número de modelos, ausência de NA nos preditores, contagens, consistência das datas, hashes SHA-256 e reprodutibilidade dos principais números. O relatório de validação é salvo em `04_auditoria/validacao_benchmark.csv`.

---

## 11. Conclusões

1. **Há associação entre clima e doenças cardiovasculares** no RJ. Na Metropolitana I, os achados robustos indicam **aumento de risco nos dois extremos de temperatura** para mortalidade total, hipertensivas, isquemia cardíaca e arritmias; para insuficiência cardíaca, o padrão é heterogêneo e inclui associação inversa no calor.
2. **O padrão cerebrovascular** também ocorre nos dois extremos, com achados robustos para óbitos totais/hemorrágicos na Metropolitana I, internações totais na Metropolitana I e no Noroeste, e um achado inverso para umidade no Norte.
3. **As diferenças entre grupos existem, mas não são universais:** 41/90 testes formais de interação foram significativos, porém 42% das razões de contraste no P01 e 40% no P99 ficaram entre 0,8 e 1,2. Diferenças >20% com suporte formal ocorreram em 33/126 comparações, concentradas em Metropolitana I/II, Centro-Sul e Médio Paraíba, e mais frequentemente para umidade.
4. **A comparação é sensível à referência:** RR absolutos centrados no MMT não são diretamente comparáveis quando o MMT difere. A referência primária adotada foi o P50, e a comparação usa contrastes invariantes à centragem.
5. **Não se deve concluir diferença apenas porque um grupo foi significativo e o outro não.** O teste formal de interação e os contrastes P50 são as ferramentas apropriadas; os resultados mostram heterogeneidade regional e por subtipo, não uma diferença global uniforme.

---

## 12. Referências metodológicas

- Gasparrini A, Armstrong B, Kenward MG. Distributed lag non-linear models. *Stat Med*. 2010;29(21):2224–2234.
- Gasparrini A. Modeling exposure-lag-response associations with distributed lag non-linear models. *Stat Med*. 2014;33(5):881–899.
- Bhaskaran K, Gasparrini A, Hajat S, Smeeth L, Armstrong B. Time series regression studies in environmental epidemiology. *Int J Epidemiol*. 2013;42(4):1187–1195.
- Armstrong B, Gasparrini A, Tobias A. Conditional Poisson models: a flexible alternative to conditional logistic case cross-over analysis. *BMC Med Res Methodol*. 2014;14:122.
- Newey WK, West KD. A simple, positive semi-definite, heteroskedasticity and autocorrelation consistent covariance matrix. *Econometrica*. 1987;55(3):703–708.
- Benjamini Y, Hochberg Y. Controlling the false discovery rate. *J R Stat Soc B*. 1995;57(1):289–300.

