# Checklist RECORD/STROBE e IA — IV KIC Saúde Brasil 2027

**Estudo:** Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024  
**Versão de referência:** manuscrito do IV KIC Saúde Brasil 2027  
**Base:** `03_estudo_IA_RAS_RJ` e `03_estudo_IA_RAS_RJ/09_machine_learning/`  
**Data:** 03/12/2026

Este checklist registra onde cada item do STROBE, da extensão RECORD e do reporte de modelos de IA está atendido. Itens não aplicáveis são declarados como tais.

## Itens gerais

| Item | Onde está atendido | Status |
|---|---|---|
| Título e resumo identificam desenho, população, período, local e fonte de dados | Folha de rosto; Resumo; Abstract | Atendido |
| Introdução com justificativa e objetivo | Introdução | Atendido |
| Desenho do estudo declarado | Métodos, Desenho e fontes | Atendido |
| Contexto, local e período | Métodos; Resultados | Atendido |
| Critérios de elegibilidade e seleção | Métodos, Desenho e fontes; Desfechos | Atendido |
| Fontes de dados e datas de acesso | Métodos, Desenho e fontes; Proveniência | Atendido |
| Definição de desfechos e variáveis | Métodos, Desfechos; Variáveis | Atendido |
| Fontes de viés e limitações | Discussão, Limitações | Atendido |
| Tamanho do estudo | Resultados | Atendido |
| Métodos estatísticos e de IA | Métodos, Modelo de óbito; Modelo de demanda; Validação | Atendido |
| Participantes e fluxo | Métodos, Desenho e fontes; Resultados | Atendido |
| Resultados principais | Resultados; Tabelas 1 e 2; Figuras 1 e 2 | Atendido |
| Discussão dos achados | Discussão | Atendido |
| Limitações | Discussão, Limitações | Atendido |
| Interpretação sem causalidade | Resumo; Discussão; Conclusão | Atendido |
| Financiamento, conflitos, ética e uso de IA | Página de autores | Atendido |
| Disponibilidade de dados e código | Métodos, Governança; página de autores | Atendido |

## Itens específicos do RECORD

| Item RECORD | Onde está atendido | Status |
|---|---|---|
| Nome, versão e acesso à fonte de dados | Métodos; Proveniência | Atendido |
| Descrição do fluxo de seleção e dos códigos | Métodos, Desenho e fontes | Atendido |
| Descrição da limpeza, codificação e deduplicação | `03_estudo_IA_RAS_RJ/08_manuscrito/manuscrito.md`; dicionário | Atendido |
| Descrição de vinculação entre bases | Métodos; não houve vinculação individual | Não aplicável, com justificativa |
| Validação dos algoritmos e dos códigos | Auditoria de 84 verificações; re-derivação do recorte CID | Atendido |
| Comparação entre fontes | Triangulação agregada SIH × SIM | Atendido |
| Acesso a dados e código | Métodos, Governança; repositório público | Atendido, com link omitido na versão cega |
| Software e versões | Métodos, Software e reprodutibilidade | Atendido |
| Checklist RECORD preenchido | Este documento | Atendido |
| Protocolo ou registro do estudo | Não houve registro formal; estudo com dados secundários | Lacuna declarada |
| Envolvimento de pacientes | Não aplicável a dados secundários agregados | Não aplicável |

## Itens específicos de IA

| Item | Onde está atendido | Status |
|---|---|---|
| Reporte de modelo de predição | TRIPOD+AI nos Métodos e na Governança <sup>11</sup> | Atendido |
| Avaliação de risco de viés e aplicabilidade | PROBAST+AI nos Métodos <sup>12</sup> | Atendido |
| IA confiável e implantável | FUTURE-AI nos Métodos e na Discussão <sup>13</sup> | Atendido |
| Prevenção de vazamento de dados | Exclusão de tempo de permanência, custo e UTI; CNES não usado como variável; defasagens apenas anteriores <sup>14</sup> | Atendido |
| Separação temporal | Ajuste 2014–2020; calibração 2021; teste 2022–2024 | Atendido |
| Validação agrupada por hospital | GroupKFold por CNES no ajuste | Atendido |
| Calibração | Platt/isotônica; inclinação reportada; deriva temporal declarada | Atendido, com lacuna declarada |
| Explicabilidade | SHAP summary, importância e dependência <sup>18</sup> | Atendido |
| Equidade | AUC, PR-AUC e Brier por sexo, raça/cor e região <sup>15</sup> | Atendido |
| Model card | `09_machine_learning/06_relatorios/MODEL_CARD_MORTALIDADE.md` e `MODEL_CARD_INTERNACOES.md` | Atendido |
| Auditoria de ML | `09_machine_learning/03_resultados/AUDITORIA_ML.md` | Atendido |
| Manifesto SHA-256 | `09_machine_learning/03_resultados/manifest_ml_sha256.csv` | Atendido |
| Uso clínico individual | Não permitido; modelo de apoio à gestão | Não aplicável, com restrição declarada |
| Ranking punitivo de hospitais | Não permitido; análise sistêmica e não punitiva | Não aplicável, com restrição declarada |

## Itens de transparência e auditabilidade

| Item | Evidência | Status |
|---|---|---|
| Dicionário de variáveis | `03_estudo_IA_RAS_RJ/09_machine_learning/01_dados/DICIONARIO_ML.md` | Atendido |
| Manifesto SHA-256 do ML | `03_estudo_IA_RAS_RJ/09_machine_learning/03_resultados/manifest_ml_sha256.csv` | Atendido |
| Manifesto SHA-256 da análise epidemiológica | `03_estudo_IA_RAS_RJ/11_reprodutibilidade/manifest_sha256.csv` | Atendido |
| Proveniência versionada | `03_estudo_IA_RAS_RJ/11_reprodutibilidade/PROVENANCE.json` | Atendido |
| Auditoria de consistência | `03_estudo_IA_RAS_RJ/10_auditoria/AUDITORIA_GERAL.md` (84 verificações) | Atendido |
| Auditoria de ML | `03_estudo_IA_RAS_RJ/09_machine_learning/03_resultados/AUDITORIA_ML.md` | Atendido |
| Ambiente reproduzível | `Dockerfile`, `requirements.txt`, `sessionInfo.txt` | Atendido |
| Licença e citação | `LICENSE` (MIT), `CITATION.cff` | Atendido |
| DOI persistente | Não há DOI nesta versão | Lacuna declarada |

## Observações

- O repositório do projeto é um compêndio de dados, metadados e código, **não um preprint**.
- O estudo não faz vinculação individual entre SIH e SIM; a triangulação é agregada.
- O modelo de óbito teve calibração temporal instável e exige recalibração local.
- O modelo de demanda superou o naive sazonal, mas usa série curta e agregada.
- O estudo não estima qualidade assistencial individual, barreiras individuais de acesso ou efetividade de intervenções.
- O checklist deve ser reavaliado se o manuscrito for alterado.
