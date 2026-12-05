# Auditoria RBEPID 2026 — Frente 01 (DLNM cerebrovascular)

Branch de trabalho: `auditoria-rbepid-2026` (a versão original permanece em `main`).

## Status: análise **reexecutada e validada** com dados reais

A análise principal, as sensibilidades e a classificação foram reexecutadas
integralmente com a implementação corrigida. Resultado completo em
**`resultado_reexecucao.md`**.

## Conclusão em uma frase

Os **três achados de temperatura da Metropolitana I** (óbitos totais, óbitos
I60–I64 e internações I60–I64) são **robustos** sob MMT restrito a P10–P90, HAC
de Newey–West validado, sensibilidade de defasagem/pandemia, especificações
alternativas, leave-one-year-out e leave-one-station-out. Os demais achados
significativos são instáveis (defasagem) ou inconclusivos.

## Conteúdo

| Arquivo | Descrição |
|---|---|
| `resultado_reexecucao.md` | **Resultado consolidado da reexecução** (Tabela 1 reproduzida, HAC, sensibilidades) |
| `relatorio_auditoria_forense.md` | Auditoria forense original (matriz de divergência) |
| `rerun_principal_corrigido.R` | Reajusta 128 modelos (3 centragens + HAC correto) — ~12 min |
| `02_posprocessar_resultados.R` | Priorização refinada |
| `03_sensibilidade_corrigida.R` | Sensibilidade lag 7/14/21 + pandemia (10 priorizados) |
| `04_sensibilidade_avancada.R` | df, tendência, complementar, família, leave-one-year-out |
| `05_leave_one_station_out.R` | Leave-one-station-out (Metropolitana I) |
| `06_tabela_figuras_finais.R` | Tabela 1 e figuras |
| `07_classificacao_final.R` | Classificação definitiva (integra lag/pandemia) |
| `correcoes/dlnm_core_corrigido.R` | Núcleo DLNM corrigido |
| `testes/test_dlnm_core.R` | Testes unitários (dados sintéticos) |
| `resultados/` | Todos os CSVs gerados |
| `figuras/` | Curvas e forest plot |

## Como reexecutar

```bash
cd AUDITORIA_RBEPID_2026
Rscript rerun_principal_corrigido.R      # ~12 min
Rscript 02_posprocessar_resultados.R
Rscript 03_sensibilidade_corrigida.R     # ~2 min
Rscript 04_sensibilidade_avancada.R      # ~3 min
Rscript 05_leave_one_station_out.R       # ~1 min
Rscript 06_tabela_figuras_finais.R
Rscript 07_classificacao_final.R
```
