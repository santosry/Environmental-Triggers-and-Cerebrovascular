# Checklist RECORD/STROBE — estudo da Frente 03

**Estudo:** Mortalidade hospitalar por doenças cerebrovasculares e heterogeneidade entre estabelecimentos no SUS do Rio de Janeiro, 2014–2024, um estudo ecológico com dados de rotina  
**Versão de referência:** manuscrito da Frente 03 e versão do IV KIC Saúde Brasil 2027  
**Base:** `03_estudo_IA_RAS_RJ/08_manuscrito/manuscrito.md`  
**Data:** 03/12/2026

Este checklist registra onde cada item do STROBE e da extensão RECORD para dados de rotina está atendido no manuscrito. Itens não aplicáveis são declarados como tais.

## Itens gerais

| Item | Onde está atendido | Status |
|---|---|---|
| Título e resumo identificam desenho, população, período, local e fonte de dados | Folha de rosto; Resumo; Abstract | Atendido |
| Introdução com justificativa e objetivo | Introdução | Atendido |
| Desenho do estudo declarado | Métodos, Desenho e fontes | Atendido |
| Contexto, local e período | Métodos; Resultados | Atendido |
| Critérios de elegibilidade e seleção | Métodos, Seleção e fluxo | Atendido |
| Fontes de dados e datas de acesso | Métodos, Desenho e fontes; Proveniência | Atendido |
| Definição de exposições, desfechos e covariáveis | Métodos, Variáveis | Atendido |
| Fontes de viés e limitações de mensuração | Discussão, limitações | Atendido |
| Tamanho do estudo | Métodos, Seleção e fluxo; Resultados | Atendido |
| Variáveis quantitativas e padronização | Métodos, Unidades territoriais; Análise estatística | Atendido |
| Métodos estatísticos e correção para múltiplas comparações | Métodos, Análise estatística | Atendido |
| Participantes e fluxo | Métodos, Seleção e fluxo; Resultados | Atendido |
| Dados descritivos | Resultados; Tabela 1; Figura 1 | Atendido |
| Dados de desfecho | Resultados; Tabela 2; Figura 2 | Atendido |
| Resultados principais | Resultados; Tabela 2 | Atendido |
| Outras análises e sensibilidade | Métodos; Resultados; 18 cenários | Atendido |
| Discussão dos achados principais | Discussão | Atendido |
| Limitações | Discussão, limitações | Atendido |
| Interpretação sem causalidade | Resumo; Discussão; Conclusão | Atendido |
| Generalização | Discussão, limitações | Atendido |
| Financiamento, conflitos, ética e uso de IA | Página de autores | Atendido |
| Disponibilidade de dados e código | Métodos, Proveniência; página de autores | Atendido |

## Itens específicos do RECORD

| Item RECORD | Onde está atendido | Status |
|---|---|---|
| Nome, versão e acesso à fonte de dados | Métodos; Proveniência | Atendido |
| Descrição do fluxo de seleção e dos códigos usados | Métodos, Seleção e fluxo | Atendido |
| Descrição da limpeza, codificação e deduplicação | Métodos, Seleção e fluxo | Atendido |
| Descrição de vinculação entre bases | Métodos; não houve vinculação individual | Não aplicável, com justificativa |
| Validação dos algoritmos e dos códigos | Métodos; auditoria de 84 verificações; re-derivação do recorte CID | Atendido |
| Comparação entre fontes | Métodos; triangulação agregada SIH × SIM | Atendido |
| Acesso a dados e código | Métodos, Proveniência; repositório público | Atendido, com link omitido na versão cega |
| Software e versões | Métodos, Software, dados e ética | Atendido |
| Checklist RECORD preenchido | Este documento | Atendido |
| Protocolo ou registro do estudo | Não houve registro formal; estudo ecológico com dados secundários | Lacuna declarada |
| Envolvimento de pacientes | Não aplicável a dados secundários agregados | Não aplicável |

## Itens de transparência e auditabilidade

| Item | Evidência | Status |
|---|---|---|
| Dicionário de variáveis | `03_estudo_IA_RAS_RJ/04_resultados/DICIONARIO_VARIAVEIS_SIH.md` | Atendido |
| Manifesto SHA-256 de entradas, código e saídas | `03_estudo_IA_RAS_RJ/11_reprodutibilidade/manifest_sha256.csv` | Atendido |
| Proveniência versionada | `03_estudo_IA_RAS_RJ/11_reprodutibilidade/PROVENANCE.json` | Atendido |
| Verificação dos hashes | `03_estudo_IA_RAS_RJ/11_reprodutibilidade/manifest_verificacao.csv` | Atendido |
| Teste de regressão com valores-síntese | `03_estudo_IA_RAS_RJ/11_reprodutibilidade/golden_values.csv` e `teste_regressao_resultado.csv` | Atendido |
| Auditoria de consistência | `03_estudo_IA_RAS_RJ/10_auditoria/AUDITORIA_GERAL.md` (84 verificações) | Atendido |
| Comparação entre motores | `glmmTMB` × `lme4`; `tab11_conferencia_motores.csv` | Atendido |
| Ambiente reproduzível | `Dockerfile`, `requirements.txt`, `sessionInfo.txt` | Atendido |
| Licença e citação | `LICENSE` (MIT), `CITATION.cff` | Atendido |
| DOI persistente | Não há DOI nesta versão | Lacuna declarada |

## Observações

- O repositório do projeto é um compêndio de dados, metadados e código, **não um preprint**.
- O estudo não faz vinculação individual entre SIH e SIM; a triangulação é agregada. Essa é uma decisão metodológica declarada, não uma omissão.
- O estudo não estima qualidade assistencial individual, barreiras individuais de acesso ou efetividade de intervenções. Os resultados são ecológicos e gerenciais.
- O checklist deve ser reavaliado se o manuscrito for alterado.
