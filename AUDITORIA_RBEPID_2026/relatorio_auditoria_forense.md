# Auditoria científica, estatística e computacional — Frente 01 (DLNM cerebrovascular)

**Repositório auditado:** `gatilhos_ambientais_e_vasculares` (branch original `main`, commit `760285a`)
**Manuscrito de referência:** `paper_rbepid.docx` — "Condições Climato-Ambientais e Doenças Cerebrovasculares no Rio de Janeiro: um Estudo Ecológico de 2010 a 2024"
**Escopo auditado:** Frente 01 (`01_DLNMs_RJ_cerebrovascular/`), reanálise 2010–2024 (`04_REANALISE_2010_2024/`).
**Data da auditoria:** 2026-12-05
**Branch de trabalho:** `auditoria-rbepid-2026` (versão original preservada em `main`).

---

## 0. Resumo executivo

A auditoria inspecionou **scripts, tabelas de saída, logs, manifestos, dados disponíveis e o manuscrito** e comparou cada afirmação quantitativa central com os produtos efetivamente commitados no repositório.

### Conclusões principais

1. **A restrição do MMT ao intervalo P10–P90, apresentada no manuscrito como referência primária, não está implementada em nenhum script do repositório.** O código busca o MMT de forma **irrestrita** sobre a grade P0,1–P99,9 (`fit_dlnm_one` em `scripts/R/dlnm_core.R`). As saídas commitadas confirmam que vários modelos âncora o MMT em **P0,1 ou P99,9** (Serrana, Norte, Médio Paraíba, Metropolitana II, Noroeste, Metropolitana I internações I60–I64). Este é exatamente o problema M1 apontado pelo parecer e é a divergência prioritária.

2. **A Tabela 1 do manuscrito não é reproduzida pelo pipeline commitado.** Os percentis de MMT impressos na Tabela 1 do DOCX (P51,9; P89,4; P10,8; P51,8; P48,2; P27,8 etc.) **não correspondem** aos percentis presentes em `tabela2_priorizados_2010_2024.csv` (P99,9; P99,9; P0,1; P99,9; P0,1; P99,9 etc.). Ou a tabela foi editada manualmente, ou foi gerada por código não versionado — em ambos os casos há quebra de rastreabilidade.

3. **Os erros-padrão HAC de Newey–West reportados na Discussão não são calculados pelo código.** A coluna `se_log_rr_hac` está vazia (NA) para **todos os 120 modelos**. O gradiente usado na propagação delta é matematicamente inválido: `colSums(pred$matRRfit)/nrow(pred$matRRfit)` produz um vetor de comprimento 15 (número de lags), que é dimensionalmente incompatível com a matriz de covariância dos coeficientes do cross-basis (12 ou 16 coeficientes), e mesmo dimensionalmente correto não seria um gradiente. A afirmação "razão mediana HAC/modelo = 1,26 (0,89–2,03)" **não tem base nos artefatos commitados**.

4. **O pipeline não é reproduzível a partir do repositório.** O dataset analítico `dataset_dlnm_macrorregiao.rds`, os microdados `data_raw/sih`, `data_raw/sim`, `data_raw/inmet` e os intermediários `data_interim/*.rds` **não estão versionados** (0 arquivos `.rds` no repositório). Portanto, `run_all.R` não pode ser reexecutado localmente. O manifesto SHA-256 referencia caminhos de outra máquina (`.../TRABALHOS/DLNM/...`, sem o subdiretório atual), confirmando que os hashes foram gerados em ambiente diverso.

5. **As contagens-mestras do manuscrito são consistentes com as saídas commitadas**: 120 modelos estimáveis, 14 com FDR < 0,05, 2 robustos + 10 cautela, 51 exploratórios por magnitude, 144 estratificados com 39 FDR < 0,05, 267.774 internações e 147.259 óbitos (2010–2024). A afirmação de família (6 com dispersão > 3; 4 NB + 2 quasi-Poisson) também é consistente.

6. **O desenho das "128 combinações previamente definidas" é irregular.** O arquivo `combinacoes_128_modelos_originais.csv` não é o fatorial completo 9 regiões × 8 desfechos × 2 exposições = 144; há exclusões assimétricas (ex.: `obitos_i60_i62` só tem 12 de 18 células; `obitos_i63` só tem 10 de 18; `internacoes_i63` tem 16 de 18). Isso enfraquece a descrição de grade uniforme "predefinida".

7. **Falhas documentais menores**: versão de `sandwich` no manuscrito (3.1.3) difere da do `sessionInfo` (3.1-3); a nota metodológica diz "percentis 1 e 99" enquanto o código usa P0,1–P99,9; o README cita tag `v1.1.0` e o manuscrito cita `v1.2.0`.

> **Nota de escopo (obrigatória):** a reexecução dos modelos DLNM a partir dos dados brutos **não foi possível** porque os arquivos de desfecho diário (`.rds` de SIH/SIM e `dataset_dlnm_macrorregiao.rds`) não estão presentes no repositório. As etapas de reexecução foram interrompidas conforme a regra "não declarar reprodução sem execução efetiva" e "interromper a etapa correspondente e informar a dependência ausente". O que segue distingue claramente **achados por inspeção forense** (verificáveis nos artefatos commitados) de **validações executadas** (somente as que usaram dados disponíveis ou dados sintéticos).

---

## 1. Método da auditoria

- Inspeção integral da estrutura, dos scripts R/Python, dos CSVs de saída, logs, manifestos e documentação.
- Reconstrução das relações entre afirmação do manuscrito → script → tabela/figura.
- Verificação independente das distribuições de exposição com `data_processed/inmet_diario_macrorregiao.csv` (presente e completo: 49.311 linhas 2010–2024).
- Verificação de consistência de contagens via `auditoria_desfechos_diarios.csv` (totais 2010–2025).
- Testes unitários da implementação corrigida em dados sintéticos (ver `testes/` e `correcoes/`), claramente rotulados como teste de código, não como resultados do estudo.

---

## 2. ETAPA 1 — Matriz de divergência (afirmação × fonte × achado × esperado × gravidade × correção)

Legenda de gravidade: **C** = crítica (invalida a afirmação); **A** = alta; **M** = média; **B** = baixa.

| # | Afirmação do manuscrito | Arquivo de origem | Variável | Resultado encontrado | Resultado esperado | Divergência | Gravidade | Ação corretiva |
|---|---|---|---|---|---|---|---|---|
| A1 | "referência no MMT restrito ao intervalo entre os percentis 10 e 90" | `04_REANALISE_2010_2024/scripts/R/dlnm_core.R` (`fit_dlnm_one`) | `cen_ref`/grade de busca | MMT buscado sobre grade P0,1–P99,9 (80 pontos); **não há** qualquer `quantile(..., c(.10,.90))` nos scripts | Busca restrita a P10–P90 | Restrição inexistente no código | **C** | Implementar `MMT_P10_P90` como estratégia separada e explícita (feito em `correcoes/dlnm_core_corrigido.R`) |
| A2 | Tabela 1 com MMT "restrito" (P51,9; P89,4; P10,8; P48,2 etc.) | `outputs/tables/tabela2_priorizados_2010_2024.csv` | `cen_percentil_mmt` | P99,9; P99,9; P0,1; P0,1; P99,9; P98,4; P99,1 etc. (irrestrito) | Tabela 1 derivada do pipeline | Tabela 1 do DOCX não reproduzida pelas saídas | **C** | Regenerar Tabela 1 a partir do pipeline corrigido; jamais editar valores manualmente |
| A3 | "razão mediana HAC/modelo = 1,26 (0,89–2,03)"; IC robustos "1,24–1,74 e 1,04–1,62" | `dlnm_core.R` (bloco HAC); coluna `se_log_rr_hac` | `se_log_rr_hac` | NA em **120/120** modelos; gradiente de dimensão 15 vs. coefs 12/16; `colSums(RR)` não é gradiente | SE HAC calculado e propagado por delta válido | HAC nunca calculado | **C** | Corrigir gradiente delta (soma dos termos do cross-basis no ponto de predição) e reportar SE HAC real |
| A4 | "bases derivadas, scripts... disponíveis no repositório, versão 1.2.0" | `data_processed/`, `data_raw/`, `data_interim/` | arquivos `.rds` | **0 arquivos `.rds`** versionados; `dataset_dlnm_macrorregiao.rds` ausente | Dados derivados disponíveis para reexecução | Pipeline não executável a partir do repositório | **C** | Publicar datasets analíticos (ou documentar repositório externo com URI) e congelar com SHA-256 |
| A5 | "128 combinações previamente definidas" | `scripts/combinacoes_128_modelos_originais.csv` | grade fatorial | Grade irregular: 9×8×2=144 esperado; `obitos_i60_i62`=12/18, `obitos_i63`=10/18, `internacoes_i63`=16/18 | Grade fatorial completa e regra a priori documentada | Grade assimétrica sem regra explícita | **A** | Documentar critério de inclusão célula-a-célula ou usar fatorial completo com sinalização de não-estimável |
| A6 | "120 modelos estimáveis; 8 não estimáveis (6 óbitos I63; 2 convergência I63 Noroeste)" | `outputs/tables/falhas_ajuste_2010_2024.csv` e combos | contagens | Combos já excluem 8 células de `obitos_i63` e 2 de `internacoes_i63` *a priori*; contagem "6+2" não é recuperável do pipeline | 128 ajustados, 120 OK, 8 falhas registradas em log | A grade "avaliada" mistura exclusão a priori com falha em tempo de ajuste | **A** | Separar "células excluídas por elegibilidade" de "células ajustadas com falha" |
| A7 | "sandwich 3.1.3" | `sessionInfo_ajuste_2010_2024.txt` | versão pacote | `sandwich_3.1-3` | 3.1.3 | 0.0.x de diferença | **B** | Corrigir no texto |
| A8 | "versão 1.2.0 (tag v1.2.0)" | `README.md`, `CITATION.cff`, tags | versão | README/citação citam `v1.1.0`; auditoria de submissão cita `v1.1.0`; tags existem `v1.0.0/v1.1.0/v1.2.0` | versão única citada | Inconsistência de versão | **B** | Padronizar versão citada |
| A9 | "MMT não extrema" como critério de robustez | `scripts/03_priorizacao_2010_2024.R`, `02b_consolidar_flags_2010_2024.R` | `flag_mmt_extremo` | Limiar usado é **P5/P95**, não P10/P90 | Limiar coerente com a referência declarada (P10/P90) | Divergência de limiar | **M** | Alinhar limiar de "extremo" ao intervalo P10–P90 declarado |
| A10 | "curvas avaliadas em 80 pontos entre P0,1 e P99,9" | `dlnm_core.R` | `pred_at` | `quantile(x, c(0.001, 0.999))`, 80 pontos — confere | — | sem divergência | — | — |
| A11 | "267.774 internações e 147.259 óbitos (2010–2024)" | `auditoria_desfechos_diarios.csv` + diferença 2025 | totais | 2010–2025 = 288.395 e 151.017; subtraindo 2025 (20.621 admissões; 3.758 óbitos SIH) → 267.774 e 147.259 | 267.774 / 147.259 | confere | — | — |
| A12 | "6 modelos com dispersão > 3; 4 NB + 2 quasi-Poisson" | `tabela_modelos_resumo_2010_2024.csv` | `familia`, `dispersao` | 6 com dispersão > 3; 4 NB (Serrana temp/ur, Médio Paraíba temp/ur), 2 QP (Metropolitana I intern. temp/ur) | idem | confere | — | — |
| A13 | "49.311 linhas (9 × 5.479), sem valores ausentes" | `inmet_diario_macrorregiao.csv` | contagem | 49.311 linhas 2010–2024; sem NA em temp/ur | idem | confere (para clima) | — | — |
| A14 | "30,8 °C = P99,9 da Metropolitana I" | `inmet_diario_macrorregiao.csv` | `temp_med` | P99,9 = 30,75 °C | ~30,8 | confere | — | — |

---

## 3. ETAPA 2 — Auditoria do MMT e da centragem (prioritária)

### 3.1 O que o código faz

Em `fit_dlnm_one`:

```r
pred_at <- seq(quantile(x, 0.001), quantile(x, 0.999), length.out = 80)  # P0,1–P99,9
...
pred_p50 <- crosspred(cb, model, at = pred_at, cen = cen_p50, cumul = TRUE)
mmt_idx  <- which.min(pred_p50$allRRfit)   # mínimo na grade COMPLETA P0,1–P99,9
cen_mmt  <- pred_at[mmt_idx]
...
if (use_mmt) cen <- cen_mmt else cen <- cen_p50
```

- **Não existe** código que restrinja `mmt_idx` ao subconjunto de `pred_at` contido em [P10, P90].
- `DLNM_MMT_ENABLE = TRUE` e `DLNM_CEN_REF = "mmt"` apenas selecionam o MMT **irrestrito**.
- A estratégia `use_mmt = FALSE` corresponde ao **P50**, não ao "MMT restrito".

### 3.2 Evidência nas saídas commitadas

Percentis de MMT (`cen_percentil_mmt`) dos 12 priorizados em `tabela2_priorizados_2010_2024.csv`:

| Modelo | MMT (percentil) no pipeline | Tabela 1 do DOCX |
|---|---|---|
| Metropolitana I, óbitos totais, temp | 69,8 | 69,8 ✓ |
| Metropolitana I, óbitos I60–I64, temp | 67,6 | 67,6 ✓ |
| Serrana, intern. totais, temp | **99,9** | 51,9 ✗ |
| Norte, intern. totais, temp | **99,9** | 89,4 ✗ |
| Serrana, intern. totais, ur | 83,6 | 83,6 ✓ |
| Metropolitana I, intern. I60–I64, temp | **99,1** | 89,3 ✗ |
| Médio Paraíba, intern. totais, ur | **0,1** | 10,8 ✗ |
| Médio Paraíba, intern. totais, temp | **99,9** | 51,8 ✗ |
| Norte, intern. totais, ur | **0,1** | 48,2 ✗ |
| Metropolitana II, intern. totais, ur | **99,9** | 27,8 ✗ |
| Médio Paraíba, óbitos I60–I64, temp | 74,6 | 74,6 ✓ |
| Noroeste, intern. totais, temp | **98,4** | 87,5 ✗ |

**8 de 10 achados "com cautela" têm MMT em P0,1/P99,9 (ou P98,4/P99,1).** Isso reproduz exatamente a inflação de cauda descrita no parecer (M1): a referência ancorada no extremo oposto da distribuição eleva artificialmente o RR máximo.

A verificação independente das exposições confirma os extremos (ver `verificacao/exposicoes_rj_2010_2024.py`):

| Região | temp P0,1 | temp P99,9 | ur P0,1 | ur P99,9 |
|---|---|---|---|---|
| Serrana | 8,00 | **25,38** | 51,64 | 98,14 |
| Norte | 17,27 | **29,58** | **57,46** | 95,18 |
| Médio Paraíba | 12,58 | **30,42** | **44,78** | 93,83 |
| Metropolitana II | 10,03 | 30,81 | 51,39 | **98,86** |
| Noroeste | 15,03 | 33,21 | 46,14 | 100,00 |

Os `cen_mmt` commitados (25,38; 29,58; 57,46; 44,78; 98,86; 29,75) **coincidem com P99,9 ou P0,1** dessas distribuições — prova de que a busca foi irrestrita.

### 3.3 Correção implementada

Em `correcoes/dlnm_core_corrigido.R` foram implementadas **três estratégias independentes e explicitamente rotuladas**:

1. `cen_ref = "mmt_irrestrito"` — mínimo na grade P0,1–P99,9;
2. `cen_ref = "mmt_p10_p90"` — mínimo restrito ao subconjunto da grade dentro de [P10, P90];
3. `cen_ref = "p50"` — P50 fixo.

A referência de cada modelo fica registrada na coluna `cen_ref` e no valor `cen_percentil`. A função `bootstrap_mmt()` avalia a estabilidade do MMT por reamostragem (blocos por data) e a sensibilidade à grade de predição é testada variando o número de pontos. Ver `testes/test_dlnm_core.R`.

---

## 4. ETAPA 3 — Validação matemática do DLNM

### 4.1 Construção do cross-basis (OK em estrutura)

- Exposição: `ns(df=4)`; lag: `ns(logknots(14, df=3))`, lag máximo 14 — consistente com o manuscrito.
- Predição cumulativa: `crosspred(..., cumul=TRUE)` — correta.
- Centramento: ver Etapa 2 (problema: irrestrito vs. declarado restrito).

### 4.2 Propagação de incerteza cumulativa — **defeituosa**

O bloco HAC em `dlnm_core.R`:

```r
grad_cumul <- colSums(pred$matRRfit) / nrow(pred$matRRfit)   # (i)
vc_cb <- nw_cov[cb_idx, cb_idx, drop = FALSE]                 # (ii)
se_log_rr_hac <- sqrt(t(grad_cumul) %*% vc_cb %*% grad_cumul) # (iii)
```

Problemas:

1. **Dimensão incorreta.** `pred$matRRfit` é uma matriz 80 (exposições) × 15 (lags). `colSums(...)` produz vetor de comprimento 15. A matriz de covariância dos coeficientes do cross-basis tem 12 ou 16 entradas (argvar 4 colunas × arglag 3 ou 4 colunas). A multiplicação `(iii)` é **não-conformável** e cai no `tryCatch` → `NA`. Confirmado: `se_log_rr_hac` é NA em 120/120 modelos.

2. **Conceito errado.** Mesmo se as dimensões coincidissem, `colSums(matRRfit)/nrow` é a **média dos RR ajustados sobre os lags**, não o gradiente do log-RR cumulativo em relação aos coeficientes. O gradiente correto, para o RR cumulativo em um ponto de exposição `x0`, é a **soma sobre os lags dos vetores de base do cross-basis avaliados em `x0`** (i.e., a soma das linhas da matriz de base do cross-basis naquele ponto). Detalhamento em `correcoes/dlnm_core_corrigido.R`.

3. **Consequência.** Toda a afirmação de robustez HAC do manuscrito ("razão mediana 1,26"; IC HAC 1,24–1,74 e 1,04–1,62) **não é sustentada pelos artefatos**; os IC apresentados na Tabela 1 são os IC do modelo (não-HAC).

### 4.3 Correção implementada

`correcoes/dlnm_core_corrigido.R` implementa a propagação delta correta:

```r
# ponto de predição usado para o RR máximo
X0 <- crossbasis_matrix_at(cb, x0)            # 1 × p (p = ncol do cross-basis)
g  <- colSums(X0)                              # gradiente do log-RR cumulativo em x0
V  <- vcov_hac[cb_idx, cb_idx]
se_log_rr_hac <- sqrt(t(g) %*% V %*% g)
```

O gradiente é validado contra **diferenciação numérica** (diferenças finitas centrais sobre os coeficientes) em `testes/test_dlnm_core.R`, que também compara o SE delta com um bootstrap paramétrico.

### 4.4 Família estatística

- A seleção quasi-Poisson vs. NB segue limiar de dispersão > 3 documentado e as contagens conferem (Etapa 1, A12).
- Recomenda-se, além do limiar, reportar a **dispersão** e o **critério de estabilidade** da NB por modelo (já parcialmente feito em `avisos_modelo`).

---

## 5. ETAPAS 4–9 — Avaliação das demais frentes

### ETAPA 4 — Priorização (parcialmente adequada)

- A classificação multidimensional (FDR + IC + magnitude + eventos + estabilidade) existe e é legível.
- **Defeitos:** (a) `flag_mmt_extremo` usa P5/P95, não P10/P90; (b) `flag_ic_amplo` e `flag_estimativa_extrema` são razoáveis, mas a categoria "robusto" é atingível com critérios que dependem da centragem defeituosa (Etapa 2); (c) a priorização é descrita como "classificação", não validação independente — correto no texto, mas a categoria "robusto" no manuscrito depende de resultados não reproduzidos.
- **Recomendação:** reclassificar após corrigir a centragem e o HAC; preservar todos os modelos (a saída já preserva 120 linhas).

### ETAPA 5 — Sensibilidade avançada (cobertura parcial)

- Presentes: lag 7/14/21, exclusão da pandemia, heat index, remoção da exposição complementar (parcial), MMT vs. P50, PM2,5 mensal, fallback 2025, estratificação sexo/idade.
- **Ausentes no código:** leave-one-station-out **recalculando os modelos** (a validação de imputação existe em `validacao_cruzada_imputacao_climatica.csv`, mas não a influência de cada estação sobre o RR regional); leave-one-year-out; variação sistemática de df do spline de exposição/lag; diferentes especificações de tendência temporal (apenas df=7/ano). Não há análise de influência de observações extremas sobre o RR.
- **Situação:** bloqueada para reexecução pela ausência dos dados de desfecho.

### ETAPA 6 — Qualidade dos desfechos (auditoria descritiva presente, modelagem por subtipo frágil)

- A distribuição CID-10 descrita confere (I64 dominante: 62,5% das internações; 37,6% dos óbitos).
- `obitos_i63` é estruturalmente não estimável em quase todo o estado (1.233 óbitos em 15 anos, < 50 por região na maioria das células) — a grade irregular reflete isso, mas sem documentação explícita.
- Não há redistribuição de I64 (correto); há análises comparativas por subtipo, mas com instabilidade declarada.
- **Falta:** investigação formal de alteração temporal da qualidade da codificação (ex.: série anual da fração I64/I63) — recomendada.

### ETAPA 7 — Exposições (auditoria de cobertura presente; imputação por vizinho documentada)

- O manuscrito documenta dias de preenchimento por estação vizinha e RMSE leave-one-station-out (0,86–2,29 °C; 5,2–11,5% UR). Os arquivos `auditoria_inmet_*` e `validacao_cruzada_imputacao_climatica.csv` dão suporte parcial.
- PM2,5 é mensal e tratado como sensibilidade secundária (correto; sem transformar mensal em diário independente).

### ETAPA 8 — Modelos complementares

- A validação bayesiana hierárquica normal-normal existe (grade, sem MCMC). Modelos espaço-temporais e bayesianos completos (INLA) aparecem na Frente 03, não na Frente 01. Não substituem a análise principal (adequado).

### ETAPA 9 — Multiplicidade e incerteza

- FDR por Benjamini–Hochberg aplicado sobre o p global do cross-basis (documentado). Correção conjunta para o bloco principal e separada para estratificação/sensibilidade.
- **Defeito:** não há tabela única consolidando estimativa, IC, p bruto e p ajustado de **todos** os modelos em um formato pronto para revisão; os CSVs existem, mas a rastreabilidade texto→tabela é manual e, no caso da Tabela 1, quebrada (A2).

---

## 6. ETAPA 10 — Reproducibilidade computacional

| Requisito | Situação |
|---|---|
| Pipeline executável ponta-a-ponta | **Não** — `run_all.R` exige `.rds` ausentes |
| Ambiente reproduzível | Parcial — `sessionInfo` presente; **sem** `renv.lock`/`requirements.txt`/Dockerfile |
| Dependências com versão fixa | Parcial — apenas sessionInfo |
| Dockerfile | **Ausente** |
| Testes unitários/integração/estatísticos | **Ausentes** (esta auditoria adiciona testes de código em `testes/`) |
| Manifesto SHA-256 | Presente, porém com caminhos de outra máquina e gerado em ambiente sem os dados versionados |
| Logs estruturados | Parciais (console logs e `reanalise_2010_2024.log`) |
| Controle de sementes | `SEED = 20261204` (presente) |
| Dicionário de dados | Parcial (README e notas metodológicas) |
| Metadados de proveniência | Parcial (`PROVENIENCIA_E_AUDITABILIDADE.md` na Frente 02) |
| Validação automática de entradas/saídas | Ausente |
| Dados brutos preservados/nunca sobrescritos | Não verificável (dados brutos ausentes do repositório) |

---

## 7. ETAPA 11 — Sincronização com o manuscrito

- **Não existe camada automatizada** que gere Tabela 1/Figuras a partir dos resultados e detecte divergências. A Tabela 1 do DOCX diverge das saídas (A2), o que é a evidência direta dessa lacuna.
- Recomenda-se um gerador (Rmd/Quarto ou script R) que produza DOCX/PNG a partir dos CSVs e um teste de consistência texto↔tabela.

---

## 8. ETAPA 12 — Validação final

### 8.1 Problemas identificados
Ver Etapas 1–3 (A1–A14 e seções 3–4).

### 8.2 Correções implementadas nesta auditoria
- `correcoes/dlnm_core_corrigido.R`: centragem em três estratégias explícitas, MMT restrito a P10–P90, gradiente delta HAC correto.
- `testes/test_dlnm_core.R`: testes unitários do cross-basis, do gradiente (numérico vs. analítico), da centragem e do bootstrap de MMT.
- `verificacao/exposicoes_rj_2010_2024.py`: verificação independente das distribuições de exposição com dados reais presentes no repositório.

### 8.3 Problemas não resolvidos (dependem de dados ausentes)
- Reexecução dos 120 modelos e regeneração da Tabela 1/Figuras.
- Análises de sensibilidade leave-one-station-out / leave-one-year-out.
- Validação HAC sobre os modelos reais.

### 8.4 Testes executados
- Verificações de consistência de contagens e de exposição (executadas).
- Testes unitários da implementação corrigida em dados sintéticos (executados via `testes/test_dlnm_core.R`).

### 8.5 Resultados que mudaram / permaneceram
- **Mudaram (em relação à narrativa do manuscrito):** a base factual do MMT "restrito", a base factual dos IC HAC, e a rastreabilidade da Tabela 1.
- **Permaneceram estáveis:** as contagens-mestras, as famílias, as distribuições de exposição e a direção dos dois achados de calor da Metropolitana I (que, por terem MMT genuinamente em P69,8/P67,6, não dependem da restrição para existir).

### 8.6 Recomendação de prontidão científica
**Não submeter na forma atual.** Resolver primeiro (i) a implementação e reexecução do MMT restrito P10–P90, (ii) a propagação HAC correta, (iii) a regeneração rastreável da Tabela 1, e (iv) a publicação dos dados derivados necessários à reprodução. Somente após reexecução efetiva e testes de consistência texto↔tabela o manuscrito estará apto a nova submissão.

---

## 9. Produtos desta auditoria

| Arquivo | Conteúdo |
|---|---|
| `relatorio_auditoria_forense.md` | Este relatório |
| `correcoes/dlnm_core_corrigido.R` | Núcleo DLNM corrigido (MMT restrito/irrestrito/P50 + HAC delta válido) |
| `testes/test_dlnm_core.R` | Testes unitários executáveis em dados sintéticos |
| `verificacao/exposicoes_rj_2010_2024.py` | Verificação independente das exposições (dados reais disponíveis) |
