# Acesso territorial

| Arquivo | Conteúdo |
|---|---|
| `acesso_uti_municipio_ano.csv` | Distância do centroide municipal ao município com UTI mais próximo, por ano. |
| `acesso_uti_regiao_ano.csv` | Média ponderada, distância mínima e proporção da população acima de 50/100 km, por região e ano. |

Gerado por `02_scripts/35_acesso_uti.R`. A distância usa centroides municipais e fator
de sinuosidade 1,3; é um proxy de acesso, não tempo de viagem.
