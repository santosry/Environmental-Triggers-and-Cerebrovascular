# Como incluir PM2,5 em modelos DLNM: método e limitações do VIGIAR

## 1. Resposta curta

A forma metodologicamente aceita é usar **PM2,5 em escala diária** e incluí-lo
como uma **segunda exposição com estrutura de defasagem**, mantendo a
temperatura no mesmo modelo. As opções, da mais flexível à mais parcimoniosa,
são:

1. **DLNM de dois poluentes (two-pollutant DLNM)**
   - cross-basis para temperatura (exposição principal);
   - cross-basis para PM2,5 (segunda exposição), com `df` e lag pré-especificados;
   - ajuste mútuo entre as duas exposições;
   - inspeção de colinearidade e de sensibilidade a `df`/lag.

2. **PM2,5 com defasagem linear distribuída**
   - efeito linear na concentração, mas não linear na defasagem
     (`crossbasis` com `argvar = list(fun = "lin")` e `arglag` com spline);
   - menos parâmetros e menor risco de overfitting quando PM2,5 é apenas
     confundidor.

3. **PM2,5 como termo linear com lags fixos** (ex.: médias móveis 0–1, 0–3, 0–7
   dias)
   - mais simples, usado quando o objetivo é ajuste de confundimento, não
     estimativa do efeito do PM2,5.

4. **PM2,5 mensal/anual como covariate de longo prazo**
   - aceitável apenas para controlar tendência/nível de poluição;
   - **não** é um DLNM de exposição diária;
   - não estima efeitos agudos e não deve ser interpretado como associação
     exposição–resposta.

## 2. Cuidados obrigatórios

- **Escala temporal:** o lag do DLNM é diário; a exposição precisa ser diária.
  Repetir a média mensal em todos os dias do mês introduz erro de medida e
  infla artificialmente a precisão.
- **Colinearidade:** temperatura e PM2,5 compartilham sazonalidade. Verificar
  correlação, VIF e sensibilidade com/sem a outra exposição.
- **Sobreajuste:** dois cross-bases não lineares com muitos `df` podem competir
  pela mesma variação. Preferir PM2,5 linear na exposição ou penalizado.
- **Defasagem:** pré-especificar a janela (ex.: 0–7 ou 0–14 dias) e testar
  sensibilidade; não escolher lag pelo melhor p-valor.
- **Missing:** não imputar PM2,5 diário de forma ingênua; documentar cobertura
  e usar modelos com `na.action` explícito ou múltipla imputação.
- **Interpretação:** em two-pollutant, o efeito de temperatura é condicional ao
  PM2,5 e vice-versa; não é efeito “independente” em sentido causal.

## 3. O que o VIGIAR oferece

O pacote [`vigiar`](https://github.com/santosry/vigiar) baixa, processa e audita
dados do dashboard VIGIAR. As tabelas disponíveis incluem:

- `df_anual`: PM2,5 médio anual por município;
- `df_mensal`: PM2,5 médio mensal por município;
- `df_dias`: número de dias acima de limites (não é PM2,5 diário);
- `df_dias_conama`: idem para CONAMA.

**Não há série diária de PM2,5 por município no VIGIAR.** O próprio pacote
declara que os dados são agregados por município/ano (e, na tabela mensal, por
município/mês).

Além disso, a API do Power BI limita cada consulta a ~30 mil linhas. Como
`df_mensal` contém todos os municípios do Brasil, o filtro client-side do pacote
pode não alcançar o Rio de Janeiro. Na execução desta frente, o download direto
retornou 0 linhas para o RJ; a limitação está registrada em
`04_auditoria/pm25_fonte.csv`.

## 4. O que foi feito nesta frente

- `12_baixar_pm25_vigiar.R` tenta o download via `vigiar` e, quando a API não
  entrega o RJ, usa a série **mensal** já extraída do mesmo dashboard VIGIAR na
  Frente 01 (`mp25_macroregiao_mensal_2010_2025.csv`), com auditoria.
- `13_sensibilidade_pm25.R` ajusta modelos **de sensibilidade** com
  `pm25_mensal` como termo linear, atribuído a todos os dias do mês.
- Esses modelos **não** substituem os modelos principais e **não** estimam
  efeito agudo de PM2,5. Eles verificam se o ajuste pelo nível mensal de
  poluição altera as associações com temperatura/umidade.
- A série mensal está em `01_dados/processados/pm25_macro_mensal.csv`.

## 5. Template para PM2,5 diário (quando disponível)

Quando houver uma série diária de PM2,5 por macrorregião, a inclusão
metodologicamente correta é:

```r
# Exposição principal: temperatura
cb_temp <- dlnm::crossbasis(
  temp_med, lag = 14,
  argvar = list(fun = "ns", df = 4),
  arglag = list(fun = "ns", knots = dlnm::logknots(14, df = 3))
)

# Segunda exposição: PM2,5 (linear na concentração, spline na defasagem)
cb_pm25 <- dlnm::crossbasis(
  pm25_diario, lag = 14,
  argvar = list(fun = "lin"),
  arglag = list(fun = "ns", knots = dlnm::logknots(14, df = 3))
)

modelo <- glm(
  y ~ cb_temp + cb_pm25 +
    ns(tempo, df = 7 * n_anos) + dow + feriado + pandemia +
    offset(log(populacao)),
  family = quasipoisson(link = "log")
)
```

Sensibilidade recomendada:

- PM2,5 com `argvar = ns(df = 3)` em vez de linear;
- lag 0–7, 0–14 e 0–21;
- modelo de um poluente vs. dois poluentes;
- VIF/correlação entre exposições;
- exclusão de dias com PM2,5 extremo;
- comparação das curvas temperatura–lag com e sem PM2,5.

## 6. Referências

- Gasparrini A, Armstrong B, Kenward MG. Distributed lag non-linear models.
  *Stat Med*. 2010;29(21):2224–2234.
- Gasparrini A. Modeling exposure-lag-response associations with distributed lag
  non-linear models. *Stat Med*. 2014;33(5):881–899.
- Bhaskaran K et al. Time series regression studies in environmental
  epidemiology. *Int J Epidemiol*. 2013;42(4):1187–1195.
- Pacote `vigiar`: <https://github.com/santosry/vigiar>.
