# Protocolo de comparação cardiovascular × cerebrovascular

## 1. Objetivo

Testar se o padrão de associação entre exposições climáticas e desfechos de
saúde difere entre doenças cardiovasculares não cerebrovasculares e doenças
cerebrovasculares no Rio de Janeiro, mantendo período, exposições, clima,
população e especificação DLNM idênticos.

---

## 2. Pares de desfechos

| `par_id` | Cardiovascular | Cerebrovascular | Justificativa |
|---|---|---|---|
| `total_morbidade` | Internações cardio totais | Internações cerebro totais | Carga total |
| `total_mortalidade` | Óbitos cardio totais | Óbitos cerebro totais | Mortalidade total |
| `isquemia_morbidade` | Internações I20–I25 | Internações I63 | Isquemia cardíaca vs. AVC isquêmico |
| `isquemia_mortalidade` | Óbitos I20–I25 | Óbitos I63 | Morte por isquemia |
| `hipertensao_hemorragia_morbidade` | Internações I10–I15 | Internações I60–I62 | Hipertensão vs. hemorragia |
| `hipertensao_hemorragia_mortalidade` | Óbitos I10–I15 | Óbitos I60–I62 | Morte por hipertensão vs. hemorragia |
| `insuficiencia_vs_cerebro_morbidade` | Internações I50 | Internações I60–I69 | Insuficiência cardíaca vs. todo o cerebrovascular |
| `insuficiencia_vs_cerebro_mortalidade` | Óbitos I50 | Óbitos I60–I69 | Morte por insuficiência cardíaca vs. cerebrovascular |

---

## 3. Por que não comparar RR absolutos diretamente

Um DLNM estima `log RR(x) = f(x) - f(cen)`. Na Frente 02, `cen` é o P50
da exposição; o MMT é mantido como diagnóstico. O valor de `cen` pode diferir
entre grupos e macrorregiões. Comparar `RR(x)` de dois modelos com `cen`
diferentes pode criar diferenças que não existem na forma da curva.

**Solução:** usar contrastes invariantes à centragem:

\[
\text{contraste frio} = \frac{RR(P01)}{RR(P50)}, \qquad
\text{contraste calor} = \frac{RR(P99)}{RR(P50)}
\]

Esses contrastes são iguais a `exp(f(P01) - f(P50))` e `exp(f(P99) - f(P50))`,
independentes de `cen`.

---

## 4. Comparação aproximada

Para cada par × exposição × macrorregião:

\[
\Delta = \log(\text{contraste}_{cardio}) - \log(\text{contraste}_{cerebro})
\]

O IC95% aproximado usa a soma das variâncias dos log-RRs de P01/P99 e P50 de
cada grupo (modelos independentes). É **conservador** e não considera a
correlação entre os dois desfechos.

- Teste z: `z = Δ / SE(Δ)`.
- FDR de Benjamini-Hochberg sobre todos os testes.
- Razão cardio/cérebro: `exp(Δ)`.

> Este teste é descritivo. O teste formal é o modelo empilhado.

---

## 5. Teste formal de interação (modelo empilhado)

Para cada par × exposição × macrorregião, os dois desfechos são empilhados:

\[
Y_{g,t} \sim \text{Quasi-Poisson}(\mu_{g,t}), \quad
\log \mu_{g,t} = \alpha_g + cb_{g}(X_t) + h(t) + \mathbf{Z}_t\gamma + \log(P_t)
\]

- `g` = cardio/cerebro;
- `cb_g` = cross-basis específico do grupo (matriz);
- `h(t)` = `ns(tempo, df = 7 × n_anos)`;
- `Z` = dia da semana, feriado, pandemia, exposição complementar;
- `P_t` = população da macrorregião no ano.

**Hipótese nula:** `β_cardio = β_cerebro` para todos os coeficientes do
cross-basis.

**Teste:** Wald conjunto
\[
W = (\hat\beta_c - \hat\beta_e)' [L \hat V L']^{-1} (\hat\beta_c - \hat\beta_e)
\sim \chi^2_q
\]
com `V` = `vcovCL` clusterizada por data (HC0), acomodando a correlação
contemporânea entre os dois desfechos.

- `q` = número de coeficientes do cross-basis (12 no modelo principal).
- FDR de BH sobre todos os testes de interação.

---

## 6. Regras de interpretação

1. **Não** concluir diferença apenas porque um grupo foi significativo e o outro
   não.
2. O teste formal de interação é a evidência primária de diferença de padrão.
3. A magnitude da diferença é avaliada pela razão dos contrastes
   (`cardio/cérebro`). Diferenças <20% são consideradas pequenas para fins
   narrativos, mesmo que estatisticamente significativas.
4. O teste de interação tem alta potência (séries longas, contagens grandes);
   significância não equivale a relevância clínica.
5. A heterogeneidade regional é esperada; conclusões devem ser específicas por
   região/desfecho, não apenas globais.
6. O teste aproximado é conservador e pode não detectar diferenças que o teste
   formal detecta; ambos são reportados.

---

## 7. Limitações

- A vcov clusterizada por data não elimina autocorrelação serial residual.
- O modelo empilhado assume que a variância condicional é proporcional à média
  (Quasi-Poisson); a clusterização mitiga, mas não corrige má especificação.
- Os dois desfechos compartilham a mesma população e exposição; a clusterização
  por data é essencial.
- A comparação é ecológica e não permite inferência individual.
- O `cen` do MMT pode estar na borda; por isso a comparação usa P50.

---

## 8. Arquivos gerados

| Arquivo | Conteúdo |
|---|---|
| `comparacao_aproximada_rr.csv` | Contrastes, IC aproximado, p, FDR |
| `comparacao_resumo_por_par.csv` | Resumo por par/exposição |
| `comparacao_interacao_empilhada.csv` | Wald, p, FDR por teste |
| `comparacao_interacao_resumo.csv` | Resumo por par/exposição |
| `comparacao_sintese.csv` | Síntese das duas abordagens |
| `comparacao_sintese_resumo.csv` | Contagens de diferenças relevantes |
| `comparacao_heatmap_ratio_contrastes.png` | Heatmap das razões |
| `comparacao_forest_ratio_rr.png` | Forest das razões |
| `comparacao_scatter_rr_cardio_cerebro.png` | Scatter dos contrastes |
