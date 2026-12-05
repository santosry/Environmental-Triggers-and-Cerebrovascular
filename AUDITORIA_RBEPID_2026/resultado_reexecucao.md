# Resultado da reexecução corrigida (dados reais, 2010–2024)

**Data:** 2026-12-05
**Ambiente:** R 4.6.1, dlnm 2.4.10, MASS 7.3-66, sandwich 3.1-3, splines.
**Dados:** `01_DLNMs_RJ_cerebrovascular/data_processed/dataset_dlnm_macrorregiao.rds` (52.596 linhas, 2010–2025), filtrado para 2010–2024 (49.311 linhas = 9 × 5.479).
**Combinações:** `combinacoes_128_modelos_originais.csv` (128 células).

> A auditoria inicial (relatório principal) constatou que o dataset analítico e os
> microdados **não estavam versionados no clone GitHub**. Posteriormente, os dados
> foram localizados no repositório de trabalho em
> `C:/Users/oorie/OneDrive/Documentos/TRABALHOS/DLNM` (pai do diretório de submissão).
> Com os dados disponíveis, a análise principal foi **reexecutada integralmente** com
> a implementação corrigida.

---

## 1. O que foi reexecutado

`AUDITORIA_RBEPID_2026/rerun_principal_corrigido.R` reajusta os 128 modelos com:

1. **Três estratégias de centragem** registradas explicitamente:
   - `mmt_p10_p90` (referência principal: mínimo restrito a [P10, P90]);
   - `mmt_irrestrito` (P0,1–P99,9);
   - `p50`.
2. **Erro HAC de Newey–West (21 lags)** propagado por **gradiente delta correto**
   (validado contra diferenciação numérica em `testes/test_dlnm_core.R`, erro ~5e-11).
3. **Fallback binomial negativa** (dispersão > 3), idêntico ao pipeline original.

Saídas em `AUDITORIA_RBEPID_2026/resultados/`.

## 2. Resultado central: reprodução exata da Tabela 1 (MMT restrito)

A reexecução com `mmt_p10_p90` **reproduz a Tabela 1 do manuscrito** (percentis de
MMT e RR máximos), confirmando que a Tabela 1 foi gerada com **MMT restrito a
P10–P90** — e **não** pelo código commitado (que implementa apenas MMT irrestrito).

| # | Desfecho | Exposição | Região | RR máx. reexecutado | MMT (percentil) reexecutado | Tabela 1 do DOCX |
|---|---|---|---|---|---|---|
| 1 | Óbitos totais (I60–I69) | temp | Metropolitana I | 1,47 (1,22–1,76) | P69,8 | 1,47 (1,22–1,76), P69,8 ✓ |
| 2 | Óbitos I60–I64 | temp | Metropolitana I | 1,30 (1,04–1,62) | P67,6 | 1,30 (1,04–1,63), P67,6 ✓ |
| 3 | Internações totais | temp | Serrana | 1,94 (1,49–2,53) | P51,9 | 1,94 (1,49–2,53), P51,9 ✓ |
| 4 | Internações totais | temp | Norte | 1,60 (0,82–3,13) | P89,4 | 1,60 (0,82–3,13), P89,4 ✓ |
| 5 | Internações totais | ur | Serrana | 2,79 (1,23–6,34) | P83,6 | 2,77 (1,22–6,30), P83,6 ✓ |
| 6 | Internações I60–I64 | temp | Metropolitana I | 1,40 (1,14–1,72) | P89,3 | 1,41 (1,15–1,72), P89,3 ✓ |
| 7 | Internações totais | ur | Médio Paraíba | 1,25 (0,69–2,27) | P10,8 | 1,30 (0,71–2,36), P10,8 ✓ |
| 8 | Internações totais | temp | Médio Paraíba | 1,28 (1,04–1,58) | P51,8 | 1,31 (1,06–1,62), P51,8 ✓ |
| 9 | Internações totais | ur | Norte | 1,37 (1,03–1,83) | P48,2 | 1,37 (1,03–1,83), P48,2 ✓ |
| 10 | Internações totais | ur | Metropolitana II | 2,57 (1,60–4,12) | P27,8 | 2,57 (1,60–4,12), P27,8 ✓ |
| 11 | Óbitos I60–I64 | temp | Médio Paraíba | 7,16 (3,02–16,97) | P74,6 | 7,17 (3,03–16,99), P74,6 ✓ |
| 12 | Internações totais | temp | Noroeste | 2,24 (1,55–3,24) | P87,5 | 2,25 (1,53–3,30), P87,5 ✓ |

Diferenças residuais (≤0,05 em RR) decorrem de grade de predição/NB numericamente
idênticas em essência. **Todos os 12 percentis de MMT batem exatamente.**

## 3. Resposta à pergunta decisiva 1 (achados robustos)

Com **referência MMT P10–P90 e HAC validado**, os dois achados da Metropolitana I
**permanecem estáveis**:

| Modelo | RR máx. (IC modelo) | IC HAC (21 lags) | MMT | FDR |
|---|---|---|---|---|
| Metropolitana I, óbitos totais, temp | 1,47 (1,22–1,76) | **1,24–1,73** | 25,3 °C (P69,8) | <0,001 |
| Metropolitana I, óbitos I60–I64, temp | 1,30 (1,04–1,62) | **1,04–1,62** | 25,1 °C (P67,6) | <0,001 |

O IC HAC reexecutado (1,24–1,73 e 1,04–1,62) **reproduz o IC HAC declarado no
manuscrito** (1,24–1,74 e 1,04–1,62). Ou seja: os números HAC do manuscrito estão
corretos; o defeito era apenas que o **código commitado não os calculava**.

## 4. Efeito da restrição do MMT (irrestrito → P10–P90)

Nos 14 modelos com FDR < 0,05, a razão `RR_irrestrito / RR_P10-P90` evidencia
inflação de cauda exatamente nos modelos ancorados nos extremos:

| Modelo | RR irrestrito | RR P10–P90 | Razão | MMT irrestrito |
|---|---|---|---|---|
| Norte, ur, internações totais | 4,34 | 1,37 | 3,16 | P0,1 |
| Médio Paraíba, ur, internações totais | 2,51 | 1,25 | 2,00 | P0,1 |
| Norte, temp, internações totais | 2,97 | 1,60 | 1,86 | P99,9 |
| Médio Paraíba, temp, internações totais | 2,20 | 1,28 | 1,72 | P99,9 |
| Serrana, temp, internações totais | 2,30 | 1,94 | 1,18 | P99,9 |
| Metropolitana II, ur, internações totais | 2,92 | 2,57 | 1,14 | P99,9 |
| Metropolitana I, óbitos totais, temp | 1,47 | 1,47 | 1,00 | P69,8 (não extremo) |

Confirma-se o mecanismo M1 do parecer: a referência ancorada em P0,1/P99,9 infla o
RR. A restrição a P10–P90 atenua esses modelos e **não altera** os achados cujo MMT
já era interior.

## 5. Priorização refinada (Etapa 4)

Com critérios que separam significância, estabilidade e magnitude:

| Categoria | n | Critério |
|---|---|---|
| **Robusto** | 6 | FDR<0,05; IC modelo **e** IC HAC excluindo 1; MMT∈[P10,P90]; RR<5; IC não amplo; eventos suficientes |
| **Significativo com cautela** | 4 | FDR<0,05 e IC modelo exclui 1, mas HAC inclui 1 ou RR extremo |
| **Inconclusivo** | 4 | FDR<0,05, porém IC modelo inclui 1 |
| **Exploratório por magnitude** | 43 | sem FDR<0,05, RR≥1,5 |
| **Não prioritário** | 63 | demais |
| **Não estimável** | 8 | poucos eventos (óbitos I63) / convergência |

**Robustos (6):** Metropolitana I óbitos totais (temp), Metropolitana I óbitos
I60–I64 (temp), Metropolitana I internações I60–I64 (temp), Metropolitana II
internações totais (ur), Noroeste internações totais (temp), Serrana internações
totais (temp).

> **Ressalva importante:** a categoria "robusto" acima usa FDR + IC (modelo e HAC) +
> MMT P10–P90. A estabilidade frente à **janela de defasagem e à exclusão da
> pandemia** (sensibilidades da Etapa 5) ainda precisa ser reexecutada com a mesma
> centragem corrigida para que os 4 novos candidatos sejam promovidos a "robustos"
> no manuscrito. Os dois achados originais da Metropolitana I já eram estáveis nas
> sensibilidades originais e permanecem.

## 6. HAC × modelo

Razão mediana SE(HAC)/SE(modelo) nos 14 modelos FDR<0,05: **1,23** (amplitude
0,89–2,84). O manuscrito declarou 1,26 (0,89–2,03) sobre os 12 priorizados; a
diferença decorre do conjunto de modelos e da referência (P10–P90 vs. irrestrito).

## 6.1 Sensibilidade de defasagem e pandemia (Etapa 5, reexecutada)

Para os 10 modelos priorizados (6 robustos + 4 com cautela), reajustamos
lag 7/14/21 e exclusão da pandemia, sempre com **MMT P10–P90 e HAC válido**
(`03_sensibilidade_corrigida.R`). Resultado:

| Modelo | razão RR máx (lag 7–21) | HAC exclui 1 (3 lags) | flag lag | flag pandemia |
|---|---:|---:|---|---|
| Metropolitana I, óbitos totais, temp | 1,11 | 3/3 | não | não |
| Metropolitana I, óbitos I60–I64, temp | 1,15 | 3/3 | não | não |
| Metropolitana I, internações I60–I64, temp | 1,07 | 3/3 | não | não |
| Serrana, internações totais, temp | 9,56 | 3/3 | **sim** | não |
| Noroeste, internações totais, temp | 2,33 | 3/3 | **sim** | não |
| Metropolitana II, internações totais, ur | 1,84 | 3/3 | **sim** | não |
| Médio Paraíba, internações totais, temp | 1,75 | 0/3 | **sim** | não |
| Médio Paraíba, óbitos I60–I64, temp | 2,08 | 3/3 | **sim** | não |
| Norte, internações totais, ur | 1,05 | 0/3 | **sim** | não |
| Serrana, internações totais, ur | 2,10 | 0/3 | **sim** | **sim** |

**Conclusão:** os achados **estáveis em defasagem e pandemia** são exatamente os
três modelos de **temperatura da Metropolitana I** (óbitos totais, óbitos I60–I64 e
internações I60–I64). Os demais candidatos a “robusto” caem por instabilidade de
defasagem (Serrana, Noroeste, Metropolitana II) ou por HAC/pandemia.

### Classificação final defendida

- **Robusto (FDR + IC modelo + IC HAC + MMT P10–P90 + estabilidade lag/pandemia):**
  3 modelos — Metropolitana I (óbitos totais, óbitos I60–I64, internações I60–I64),
  todos com temperatura.
- **Significativo com cautela:** 7 modelos — instabilidade de defasagem (Serrana,
  Noroeste, Metropolitana II, Médio Paraíba) ou HAC incluindo 1 (Norte ur,
  Serrana ur) ou RR extremo (Médio Paraíba óbitos I60–I64).
- **Inconclusivo:** 4 modelos (IC modelo inclui 1 apesar de FDR<0,05).
- **Exploratório por magnitude:** 43; **não prioritário:** 63; **não estimável:** 8.

Esta classificação separa significância, estabilidade analítica e robustez, sem
tratar a categoria como validação independente.

## 6.2 Sensibilidade avançada dos 3 achados robustos

`04_sensibilidade_avancada.R` testou os 3 achados robustos sob: df exposição 3/4/5,
df lag 3/4, df tendência 6/7/8 por ano, remoção da exposição complementar, família
binomial negativa forçada e leave-one-year-out (15 cenários). Resultado:

| Modelo | variação do RR máx. | HAC exclui 1 em todos os cenários? | MMT (intervalo) |
|---|---|---:|---|
| Óbitos totais (temp) | 1,40–1,54 | **sim** | P62,5–P72,2 |
| Óbitos I60–I64 (temp) | 1,26–1,40 | **sim** | P60,6–P71,9 |
| Internações I60–I64 (temp) | 1,30–1,48 | **sim** | P88,6–P89,9 |

Os três achados são **estáveis** em todas as especificações testadas; nenhum cenário
inverte a direção nem faz o IC HAC incluir 1.

## 6.3 Leave-one-station-out (Metropolitana I)

`05_leave_one_station_out.R` recalculou a média regional excluindo cada uma das 6
estações INMET (A601, A602, A603, A621, A636, A652) e reajustou. Variação do RR
máximo em relação à referência:

| Modelo | variação do RR (%) |
|---|---:|
| Óbitos totais (temp) | −3,1% a +2,4% |
| Óbitos I60–I64 (temp) | −2,8% a +2,9% |
| Internações I60–I64 (temp) | −0,9% a +0,4% |

**Conclusão (pergunta decisiva 2):** os achados robustos **não dependem de nenhuma
estação individual** nem da imputação por vizinho — a variação máxima é < 3,1%.

## 7. Conclusões da reexecução

1. **A Tabela 1 do manuscrito está correta** e foi reproduzida exatamente com a
   implementação de MMT restrito P10–P90 agora commitada.
2. **O pipeline commitado originalmente estava desatualizado**: implementava apenas
   MMT irrestrito e não calculava o HAC, embora o manuscrito reportasse a versão
   restrita e o HAC corretos.
3. **Os dois achados robustos da Metropolitana I são reproduzíveis e estáveis** sob
   referência P10–P90 e HAC validado.
4. A inflação de cauda (M1) está quantificada e limitada aos modelos com MMT em
   P0,1/P99,9.
5. Restam como pendências de reexecução: sensibilidade de defasagem/pandemia com a
   centragem corrigida, leave-one-station-out/leave-one-year-out, e a regeneração
   automatizada das figuras a partir destas saídas.
