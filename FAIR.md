# Princípios FAIR no repositório e nos dados

Este repositório adota os princípios FAIR para os dados derivados, os metadados, os códigos e os resultados. A tabela abaixo resume o que foi implementado, onde está a evidência e quais lacunas permanecem.

**Versão de referência:** 1.1.0 (tag `v1.1.0`)

**Pipeline de modelagem:** tag `v1.1.0`

**Data de referência:** 04/12/2026

| Princípio | Implementação | Evidência | Lacuna declarada |
|---|---|---|---|
| **Findable** | Título, descrição, palavras-chave, autoria, ORCID, versão, fontes originais e citação do conjunto de dados. Arquivos com nomes descritivos e identificação por data e macrorregião. | `README.md`, `CITATION.cff`, `datapackage.json`, `02_DLNMs_RJ_cardiovascular/05_documentacao/DICIONARIO_DADOS.md` | Não há DOI persistente nesta versão; o identificador versionado é a tag `v1.1.0` (tag `v1.1.0`). O depósito com DOI será feito na submissão. |
| **Accessible** | Repositório público no GitHub. Dados brutos provenientes de fontes públicas. Condições de acesso, ética e limitações documentadas. | `README.md`, `02_DLNMs_RJ_cardiovascular/README.md`, `02_DLNMs_RJ_cardiovascular/05_documentacao/PM25_DLNM_METODOLOGIA.md` | A disponibilidade depende da plataforma GitHub. Dados brutos volumosos não são redistribuídos. |
| **Interoperable** | CSV (aberto) e RDS, codificação UTF-8, datas ISO 8601, códigos CID-10, códigos IBGE e unidades explícitas. Dicionário de variáveis disponível. | `02_DLNMs_RJ_cardiovascular/01_dados/processados/`, `02_DLNMs_RJ_cardiovascular/05_documentacao/DICIONARIO_DADOS.md`, `datapackage.json` | RDS exige R; as versões CSV cobrem leitura por outras linguagens. |
| **Reusable** | Licença MIT, scripts reproduzíveis, semente, manifestos SHA-256, validação computacional, relatórios técnicos, controle de versão e proveniência. | `LICENSE`, `02_DLNMs_RJ_cardiovascular/02_scripts/`, `02_DLNMs_RJ_cardiovascular/04_auditoria/manifest_sha256.csv`; `01_DLNMs_RJ_cerebrovascular/04_REANALISE_2010_2024/outputs/tables/manifest_sha256.csv`, `02_DLNMs_RJ_cardiovascular/04_auditoria/validacao_benchmark.csv` | Não há contêiner reprodutível nem revisão independente de código. |

## Dados derivados

As bases analíticas estão em `02_DLNMs_RJ_cardiovascular/01_dados/processados/`. Os arquivos em formato RDS são preservados localmente e regeneráveis pelos scripts. As versões em CSV são adequadas à leitura por planilhas e linguagens de programação. O dicionário descreve variáveis, unidades, códigos e escalas.

## Metadados

O arquivo `datapackage.json` descreve o pacote de dados, as fontes, os recursos, os formatos, os esquemas e a proveniência. O arquivo `codemeta.json` descreve o software, os autores, a licença, o financiamento, o ambiente de execução e os requisitos. O arquivo `CITATION.cff` permite a citação do repositório. O arquivo `02_DLNMs_RJ_cardiovascular/05_documentacao/DICIONARIO_DADOS.md` detalha as variáveis.

## Proveniência e integridade

O documento `02_DLNMs_RJ_cardiovascular/05_documentacao/PROVENIENCIA_E_AUDITABILIDADE.md` descreve a cadeia completa, os controles e os limites. O manifesto `02_DLNMs_RJ_cardiovascular/04_auditoria/manifest_sha256.csv`; `01_DLNMs_RJ_cerebrovascular/04_REANALISE_2010_2024/outputs/tables/manifest_sha256.csv` registra 95 arquivos e seus hashes SHA-256; a versão `manifest_sha256_relativo.csv` usa caminhos relativos e foi conferida integralmente. A validação `02_DLNMs_RJ_cardiovascular/04_auditoria/validacao_benchmark.csv` registra 40 verificações, incluindo refit de modelo, contagens, intervalos de confiança e consistência das bases. O script `02_DLNMs_RJ_cardiovascular/02_scripts/11_validar_benchmark.R` reproduz a validação.

O manifesto do manuscrito, com caminhos relativos, está em `Revista Brasileira de Epidemiologia/manifest_artefatos_sha256.csv`, acompanhado do script `verificar_manifest_sha256.py`.

## Acesso e ética

Os dados são secundários, públicos e anonimizados. Não há dados individuais identificáveis. O acesso aos dados brutos segue as políticas do DATASUS, do IBGE, do INMET e do sistema de vigilância ambiental em saúde. O estudo não requer aprovação em comitê de ética para uso de dados secundários públicos, conforme a Resolução 510 de 2016 do Conselho Nacional de Saúde.

## Citação

Consulte `CITATION.cff` para a citação sugerida. Ao reutilizar dados ou códigos, cite o repositório, a versão e as fontes originais.

## Limites

Este repositório não reivindica conformidade FAIR absoluta. As lacunas conhecidas são: ausência de DOI persistente nesta versão, ausência de contêiner reprodutível, ausência de revisão independente de código e dependência de fontes públicas que podem ser atualizadas. Essas lacunas são registradas para que a avaliação por terceiros seja honesta e auditável.
