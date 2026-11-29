# Princípios FAIR no repositório e nos dados

Este repositório adota os princípios FAIR para os dados derivados, os metadados, os códigos e os resultados. A tabela abaixo resume o que foi implementado e onde está a evidência.

| Princípio | Implementação | Evidência |
|---|---|---|
| Findable | Título, descrição, palavras-chave, autoria, versão e fontes originais documentados. Arquivos com nomes descritivos e identificação por data e macrorregião. | `README.md`, `CITATION.cff`, `datapackage.json`, `02_DLNMs_RJ_cardiovascular/05_documentacao/DICIONARIO_DADOS.md` |
| Accessible | Repositório público no GitHub. Dados brutos provenientes de fontes públicas. Condições de acesso e limitações documentadas. | `README.md`, `02_DLNMs_RJ_cardiovascular/README.md`, `02_DLNMs_RJ_cardiovascular/05_documentacao/PM25_DLNM_METODOLOGIA.md` |
| Interoperable | Formatos abertos CSV e RDS, codificação UTF-8, datas ISO 8601, códigos CID-10, códigos IBGE e unidades explícitas. Dicionário de variáveis disponível. | `02_DLNMs_RJ_cardiovascular/01_dados/processados/`, `02_DLNMs_RJ_cardiovascular/05_documentacao/DICIONARIO_DADOS.md`, `datapackage.json` |
| Reusable | Licença MIT, scripts reproduzíveis, sementes, manifestos SHA-256, validação computacional, relatórios técnicos, controle de versão e proveniência. | `LICENSE`, `02_DLNMs_RJ_cardiovascular/02_scripts/`, `02_DLNMs_RJ_cardiovascular/04_auditoria/manifest_sha256.csv`, `02_DLNMs_RJ_cardiovascular/04_auditoria/validacao_benchmark.csv` |

## Dados derivados

As bases analíticas estão em `02_DLNMs_RJ_cardiovascular/01_dados/processados/`. Os arquivos em formato RDS são preservados localmente e regeneráveis pelos scripts. As versões em CSV são adequadas à leitura por planilhas e linguagens de programação. O dicionário descreve variáveis, unidades, códigos e escalas.

## Metadados

O arquivo `datapackage.json` descreve o pacote de dados, as fontes, os recursos, os formatos e os esquemas. O arquivo `CITATION.cff` permite a citação do repositório. O arquivo `02_DLNMs_RJ_cardiovascular/05_documentacao/DICIONARIO_DADOS.md` detalha as variáveis.

## Proveniência e integridade

O manifesto `02_DLNMs_RJ_cardiovascular/04_auditoria/manifest_sha256.csv` registra os arquivos e seus hashes SHA-256. A validação `02_DLNMs_RJ_cardiovascular/04_auditoria/validacao_benchmark.csv` registra 35 verificações, incluindo refit de modelo, contagens, intervalos de confiança e consistência das bases. O script `02_DLNMs_RJ_cardiovascular/02_scripts/11_validar_benchmark.R` reproduz a validação.

## Acesso e ética

Os dados são secundários, públicos e anonimizados. Não há dados individuais identificáveis. O acesso aos dados brutos segue as políticas do DATASUS, do IBGE, do INMET e do sistema de vigilância ambiental em saúde. O estudo não requer aprovação em comitê de ética para uso de dados secundários públicos, conforme a Resolução 510 de 2016 do Conselho Nacional de Saúde.

## Citação

Consulte `CITATION.cff` para a citação sugerida. Ao reutilizar dados ou códigos, cite o repositório e as fontes originais.
