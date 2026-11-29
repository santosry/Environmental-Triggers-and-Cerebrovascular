# Auditoria da estrutura existente e plano de execução

## 1. Inventário realizado antes da implementação

### 1.1 Estrutura do monorepo

- `01_DLNMs_RJ_cerebrovascular/`: dados brutos/processados, auditorias, saídas
  e resultados da análise DLNM cerebrovascular. Os scripts de modelagem não
  estavam nessa pasta; estavam no repositório irmão
  `exposome-cerebrovascular-rj` (módulos `R/dlnm_models.R`,
  `R/preprocessing.R`, `R/exposure_processing.R`, `config/config.R`).
- `03_estudo_RAS_RJ/` (à época `02_estudo_RAS_RJ`): estudo ecológico + GLMM.
- `04_machine_learning/` (à época `04_machine_learning_exploratorio`): anexo.
- `README.md`: visão do monorepo.

### 1.2 Dados disponíveis

| Item | Achado |
|---|---|
| SIH-RD | 192 arquivos mensais, 2010-01 a 2025-12, todos os CIDs (não filtrados) |
| SIM-DO | 15 arquivos anuais, 2010–2024; 2025 ausente |
| Clima | `inmet_diario_macrorregiao.csv`, 52.596 linhas (9 × 5.844), sem NA em `temp_med`/`ur_med` |
| População | `populacao_sidra_municipio_rj_2010-2025.csv`, 1.472 linhas (92 × 16) |
| Lookup municipal | 92 municípios → 9 macrorregiões |
| Base cerebro existente | `dataset_dlnm_municipio.rds` (537.648 linhas) e `dataset_dlnm_macrorregiao.rds` (52.596 linhas; leitura direta causava segfault no R 4.6.1, resolvido por descompressão) |

### 1.3 Especificação DLNM identificada

- Cross-basis: `ns(df = 4)` na exposição × `ns(logknots(14, df = 3))` na
  defasagem.
- Quasi-Poisson; binomial negativa se dispersão > 3.
- `ns(tempo, df = 7 × n_anos)`, `dow` fator, `feriado`, `pandemia`, exposição
  complementar `ns(df = 3)`, offset log(população).
- Centragem em MMT; HAC Newey-West 21 lags. (Na Frente 02, a referência primária passou a ser P50; MMT é diagnóstico.)
- 128 modelos no conjunto original; tabelas de priorização e sensibilidade.

### 1.4 Disponibilidade de dados cardiovasculares

A auditoria dos microdados (1.207.516 eventos I00–I99 no SIH; 545.047 no SIM)
mostrou que os grupos cardiovasculares não cerebrovasculares têm volume
suficiente para modelagem por macrorregião:

| Grupo | Internações | Óbitos | Elegível em 9 macrorregiões? |
|---|---:|---:|---|
| I20–I25 | 291.881 | 178.509 | Sim |
| I50 | 204.821 | 43.375 | Sim |
| I10–I15 | 78.516 | 97.634 | Sim |
| I44–I49 | 57.908 | 21.247 | Sim |
| I70–I79 | 109.549 | 17.573 | Sim |
| I80–I89 | 137.838 | 6.339 | Sim (óbitos com 1 falha) |

> O total cardiovascular (919.121 internações; 403.242 óbitos) foi construído
> excluindo I60–I69.

---

## 2. Plano de execução (executado)

1. **Auditoria dos microdados** (`02_auditar_dados.R`):
   - leitura dos 192 SIH e 15 SIM;
   - filtro de residência no RJ e período 2010–2025;
   - classificação CID em grupos cardio/cerebro;
   - mapeamento municipal → macrorregião;
   - contagens, elegibilidade, qualidade e cobertura;
   - bases intermediárias de eventos.
2. **Construção das bases analíticas** (`03_construir_base_analitica.R`):
   - grade data × macrorregião;
   - agregação diária de internações e óbitos;
   - total cardio = soma dos subgrupos;
   - base cerebro reconstruída com o mesmo pipeline;
   - clima, população, offset, calendário, heat index;
   - validação de NA e contagens.
3. **Modelos DLNM** (`04_ajustar_dlnm.R`):
   - 250 modelos cardio e 90 cerebro;
   - mesmas especificações;
   - predição P0,1–P99,9, referência P50 (MMT diagnóstico), HAC;
   - tabelas de resumo, AUC, diagnósticos e especificação.
4. **Sensibilidade** (`05_sensibilidade.R` e `05b_sensibilidade_fdr.R`):
   - lag 7/14/21; pandemia; dow numérico; heat index; df do spline;
   - sensibilidade direcionada aos 47 modelos com FDR.
5. **Priorização** (`06_priorizacao.R`):
   - flags de FDR, IC, magnitude, AUC, convergência, eventos, IC amplo,
     estimativa extrema e sensibilidade;
   - categorias robusto/cautela/exploratório.
6. **Comparação** (`07`, `08`, `08b`):
   - contrastes P50;
   - modelo empilhado com interação;
   - síntese e figuras.
7. **Figuras** (`09_gerar_figuras.R`):
   - curvas exposição-resposta, lag-resposta, heatmaps, 3D, forest, AUC,
     séries mensais e diagnósticos.
8. **Relatório e validação** (`10`, `11`):
   - relatório técnico e sumário;
   - 35 checagens, manifesto SHA-256, sessão R.

---

## 3. Decisões de auditoria

- **Não** se usou a base macro cerebro diretamente para o refit, porque a
  leitura direta do `.rds` causava segfault no R 4.6.1. A base foi
  descomprimida e validada; o refit foi construído a partir dos microdados, com
  contagens idênticas às da base existente.
- **Não** se alterou nenhum arquivo da Frente 01.
- **Não** se imputaram dados ausentes.
- **Não** se inventaram variáveis.
- **Não** se incluíram PM2,5/influenza no modelo principal por limitações de
  granularidade/disponibilidade.
- **Não** se desenvolveram GAM nesta etapa.

---

## 4. Critérios de parada/qualidade

- Falha de convergência: modelo excluído e registrado.
- Menos de 50 eventos ou 30 dias com evento: modelo não elegível.
- IC invertido ou RR não positivo: falha de validação.
- Contagens negativas: falha.
- NA em exposições/população/offset: falha.
- Validação final: 35/35 checagens aprovadas.
