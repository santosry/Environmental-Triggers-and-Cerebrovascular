# Coorte externa — Espírito Santo, 2022–2024

**Fonte:** SIH-RD/SUS, obtido com `microdatasus` 3.0.0 em R 4.6.1, competências
2022-01 a 2024-12, UF = ES.

**Filtros:** `DIAG_PRINC` em I60–I69 ou G45/G46; residentes no ES
(`MUNIC_RES` iniciando em 32); `DT_INTER` entre 01/01/2022 e 31/12/2024.

**Resultado:** 18.631 internações, 1.952 óbitos intra-hospitalares
(prevalência de 10,48%).

**Variáveis:** as mesmas do modelo principal, com recodificação idêntica para
sexo, raça/cor, caráter da internação, CID-10 em quatro caracteres, natureza
jurídica e complexidade. O volume hospitalar foi calculado com as internações
de 2022 e aplicado a todos os anos. Não foram usados região de saúde do RJ nem
indicadores municipais do RJ.

**Uso:** validação externa retrospectiva do modelo transportável, sem
vinculação individual ao SIM e sem validação prospectiva.

**Gerado por:** `02_scripts/07_baixar_externo_es.R` em 03/12/2026.
