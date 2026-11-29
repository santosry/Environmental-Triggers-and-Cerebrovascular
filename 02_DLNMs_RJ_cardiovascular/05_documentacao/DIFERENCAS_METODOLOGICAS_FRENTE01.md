# Diferenças metodológicas em relação à Frente 01 (cerebrovascular)

Este documento registra, de forma auditável, o que foi mantido, o que foi
alterado e o que foi deliberadamente **não** reproduzido da análise
cerebrovascular original.

> **Princípio:** nenhum arquivo, script ou resultado da Frente 01 foi alterado.
> A Frente 02 lê os microdados brutos e as séries climáticas/populacionais em
> modo somente leitura.

---

## 1. O que foi mantido

| Elemento | Especificação |
|---|---|
| Período | 2010-01-01 a 2025-12-31 |
| Unidade espacial | 9 macrorregiões de saúde |
| Exposições principais | `temp_med` e `ur_med` (INMET) |
| Cross-basis | `ns(df = 4)` na exposição × `ns(logknots(lag_max, df = 3))` |
| Defasagem máxima | 14 dias |
| Tendência temporal | `ns(tempo, df = 7 × n_anos)` |
| Dia da semana | Fator com 7 níveis |
| Feriados | Nacionais + RJ, incluindo datas móveis |
| Pandemia | Indicador 2020-03-01 a 2022-12-31 |
| Exposição complementar | `ns(ur_med, df = 3)` ou `ns(temp_med, df = 3)` |
| Offset | `log(população_macrorregião_ano)` |
| Família | Quasi-Poisson; binomial negativa se dispersão > 3 |
| HAC | Newey-West, 21 lags, quando estimável |
| Semente | 20260619 |

---

## 2. O que foi alterado

### 2.1 Definição do desfecho

- **Frente 01:** I60–I69 (cerebrovascular), com G45–G46 em análises
  complementares.
- **Frente 02:** I00–I99 **excluindo I60–I69**. Não há sobreposição.
- A base cerebrovascular foi **reconstruída** a partir dos mesmos microdados,
  com o mesmo pipeline da base cardiovascular, para permitir comparação
  interna consistente.

### 2.2 Centragem dos RR

A tabela original da Frente 01 reporta um valor de `cen` que **não é
reprodutível** como o mínimo da curva cumulativa do modelo salvo. O modelo em si
é reproduzível: ao refit com os mesmos dados e especificação, a dispersão e o
p-valor coincidem com a tabela original. Quando o refit é **recentrado no `cen`
original**, os RRs publicados são reproduzidos com **r = 0,9915** e diferença
absoluta mediana de **0,0061** (420 pares). Sem recentramento, a correlação cai
para 0,657.

**Decisão da Frente 02:**

1. As tabelas usam o **P50** como referência primária. O MMT explícito (mínimo
   da curva cumulativa predita) é calculado como diagnóstico e usado apenas em
   sensibilidade.
2. A comparação cardio × cerebro usa **contrastes invariantes à centragem**:
   `RR(P01)/RR(P50)` e `RR(P99)/RR(P50)`.
3. O teste formal de interação compara os coeficientes do cross-basis, também
   invariante à referência.

Arquivos de validação:

- `03_resultados/tabelas/validacao_refit_cerebro_vs_original_recentrado.csv`
- `03_resultados/tabelas/validacao_refit_cerebro_vs_original_bruto.csv`
- `03_resultados/figuras/comparacao_*`

### 2.3 PM2,5

- A Frente 01 menciona PM2,5 no README, mas a especificação registrada dos
  modelos principais (`especificacao_modelos_dlnm.csv`) **não** contém PM2,5.
- A série disponível no projeto tem granularidade **mensal/anual**, incompatível
  com a defasagem diária de 0–14 dias.
- **Decisão:** PM2,5 **não** foi incluído no modelo principal da Frente 02.
  A série mensal do VIGIAR foi usada em **sensibilidade** como termo linear
  (`12_baixar_pm25_vigiar.R` e `13_sensibilidade_pm25.R`). Isso ajusta o nível
  mensal de poluição, mas não estima efeito agudo diário. Para DLNM diário de
  PM2,5 é necessária uma série diária (ver `PM25_DLNM_METODOLOGIA.md`).

### 2.4 Influenza

- A base macro original tem `influenza_lag7` como `NA`.
- **Decisão:** não incluir influenza no modelo principal. A variável não estava
  disponível de forma válida na base herdada.

### 2.5 Índice de calor

- A Frente 01 modela o índice de calor como exposição terciária em um conjunto
  separado de modelos.
- **Decisão:** na Frente 02, o índice de calor de Rothfusz é avaliado como
  **exposição secundária** (36 modelos, desfechos totais), sem entrar na
  priorização principal.

### 2.6 Óbitos de 2025

- SIM 2025 não está disponível.
- **Decisão:** usar SIH hospitalar (`MORTE = 1`) como fallback, igual à Frente 01.
  A coluna `fonte_obitos` registra a fonte por linha.

### 2.7 Comparação formal

A Frente 01 não realizava teste formal de diferença entre grupos. A Frente 02
introduz:

- contrastes P50 (descritivos, com IC aproximado);
- modelo empilhado com cross-basis específico por grupo e vcov clusterizada por
  data;
- teste de Wald conjunto dos coeficientes do cross-basis;
- correção FDR dos testes de interação;
- síntese de diferenças >20% com suporte formal.

---

## 3. O que foi deliberadamente não reproduzido

- **Não** se reproduziu automaticamente o `cen` da tabela original, porque ele
  não é reproduzível a partir do modelo salvo e pode induzir comparações
  artificiais. Em vez disso, adotou-se uma definição explícita de MMT e
  contrastes P50.
- **Não** se incluiu PM2,5 ou influenza no modelo principal por limitações de
  granularidade/disponibilidade. PM2,5 mensal foi usado apenas em sensibilidade.
- **Não** se alterou a Frente 01.
- **Não** se desenvolveram modelos GAM nesta etapa (escopo futuro).

---

## 4. Reprodutibilidade da decisão

O script `11_validar_benchmark.R` verifica:

- refit de um modelo benchmark (RR e p idênticos aos salvos);
- correlação do refit cerebrovascular recentrado > 0,99;
- contagens, ICs, hashes SHA-256 e sessão R.

Resultado atual: **35/35 checagens aprovadas**.
