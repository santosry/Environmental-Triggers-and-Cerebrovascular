# Auditoria RBEPID 2026 — Frente 01 (DLNM cerebrovascular)

Branch de trabalho: `auditoria-rbepid-2026` (a versão original permanece em `main`).

## Status: análise principal **reexecutada** com dados reais

Os dados (`dataset_dlnm_macrorregiao.rds` e microdados) estão presentes no
repositório de trabalho (`01_DLNMs_RJ_cerebrovascular/`). A análise principal foi
reexecutada integralmente com a implementação corrigida. Ver
**`resultado_reexecucao.md`** para o resultado completo.

## Conteúdo

| Arquivo | Descrição |
|---|---|
| `relatorio_auditoria_forense.md` | Auditoria forense original (matriz de divergência) — ver nota de atualização abaixo |
| `resultado_reexecucao.md` | **Resultado da reexecução corrigida** (reprodução da Tabela 1, HAC, sensibilidade) |
| `rerun_principal_corrigido.R` | Reajusta os 128 modelos com 3 centragens + HAC correto |
| `02_posprocessar_resultados.R` | Priorização refinada e Tabela 1 corrigida |
| `03_sensibilidade_corrigida.R` | Sensibilidade de lag 7/14/21 e pandemia (MMT P10–P90) |
| `correcoes/dlnm_core_corrigido.R` | Núcleo DLNM corrigido |
| `testes/test_dlnm_core.R` | Testes unitários em dados sintéticos |
| `resultados/` | CSVs gerados pela reexecução |

## Nota de atualização sobre o relatório forense

O relatório forense original concluía que a Tabela 1 do manuscrito **não era
reproduzida pelo código commitado**. A reexecução corrigida **confirma e explica**:
o código commitado implementava apenas MMT **irrestrito**, mas a Tabela 1 do
manuscrito foi gerada com MMT **restrito a P10–P90** — uma implementação que existia
fora do repositório. A implementação corrigida agora **reproduz exatamente** os
percentis de MMT e os RR da Tabela 1. A conclusão de quebra de rastreabilidade
permanece válida (código ≠ manuscrito no repositório), mas a acusação de edição
manual é substituída por: **a Tabela 1 é correta, porém não rastreável ao código
commitado**.

## Como reexecutar

```bash
cd AUDITORIA_RBEPID_2026
Rscript rerun_principal_corrigido.R      # ~12 min (128 modelos × 3 centragens)
Rscript 02_posprocessar_resultados.R
Rscript 03_sensibilidade_corrigida.R     # ~2 min (10 modelos × 4 cenários)
```
