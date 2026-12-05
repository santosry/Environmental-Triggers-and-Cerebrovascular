# FAIR, proveniência, auditabilidade e compliance — estudo da Frente 03

**Estudo:** Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024  
**Base:** `03_estudo_IA_RAS_RJ`  
**Data:** 03/12/2026

Este documento registra o que está implementado, onde está a evidência e quais lacunas permanecem. Não se reivindica conformidade FAIR absoluta.

## 1. FAIR

| Princípio | Implementação | Evidência | Lacuna declarada |
|---|---|---|---|
| **Findable** | Título, descrição, palavras-chave, autoria, ORCID, versão, fontes e citação do conjunto. Arquivos com nomes descritivos. | `CITATION.cff`, `datapackage.json`, `codemeta.json`, `README.md`, dicionário de variáveis | Não há DOI persistente nesta versão; o identificador é o repositório versionado. |
| **Accessible** | Repositório público; dados brutos de fontes públicas; condições de acesso e ética documentadas. | `README.md`, `LICENSE` (MIT), `03_estudo_IA_RAS_RJ/11_reprodutibilidade/` | A disponibilidade depende do GitHub. Dados brutos volumosos não são redistribuídos. |
| **Interoperable** | CSV, UTF-8, datas ISO 8601, CID-10, códigos IBGE, unidades explícitas e dicionário de variáveis. | `03_estudo_IA_RAS_RJ/01_dados/`, `04_resultados/DICIONARIO_VARIAVEIS_SIH.md`, `datapackage.json` | RDS exige R; as versões CSV cobrem leitura por outras linguagens. |
| **Reusable** | Licença MIT, scripts, sementes, manifesto SHA-256, valores-síntese, testes de regressão, Dockerfile, `run_all.R` e proveniência. | `LICENSE`, `02_scripts/`, `11_reprodutibilidade/` | Não há revisão independente de código nem DOI persistente. |

## 2. Proveniência

A cadeia registrada inclui:

- fontes: SIH-RD/SUS, SIM, IBGE/SIDRA e malha municipal;
- datas de acesso: 3 de outubro de 2026 para os microdados, conforme o manuscrito;
- filtros: CID-10 I60–I69 e G45/G46; residentes no Rio de Janeiro; período 2014–2024;
- chave de deduplicação: `N_AIH`, `IDENT`, `DT_INTER`, `DT_SAIDA`, `DIAG_PRINC`, `MUNIC_RES`, `SEXO` e `IDADE`;
- versões de ambiente: R 4.6.1, Python 3.14.5, `glmmTMB` 1.1.15.2, `lme4` 2.0.1, `microdatasus` 2.5.0;
- modelo: logístico multinível com intercepto aleatório por estabelecimento, FDR e 18 cenários;
- saídas: tabelas, figuras, logs e manifesto.

Evidências: `03_estudo_IA_RAS_RJ/11_reprodutibilidade/PROVENANCE.json`, `manifest_sha256.csv`, `manifest_verificacao.csv`, `sessionInfo.txt`, `versoes_pacotes_R.csv`, `versoes_python.csv` e `run_all.log`.

## 3. Auditabilidade

| Controle | O que verifica | Evidência |
|---|---|---|
| Auditoria geral | 84 verificações de aquisição, recorte CID, coorte, tabelas, fórmulas, código e higiene do repositório | `10_auditoria/AUDITORIA_GERAL.md` |
| Re-derivação do recorte | Confere o recorte versionado contra os microdados | `10_auditoria/AUDITORIA_GERAL.md`, bloco 2 |
| Triangulação SIH × SIM | Compara contagens e indicadores agregados | `10_auditoria/AUDITORIA_GERAL.md`, bloco 4 |
| Manifesto SHA-256 | Verifica entradas, código e saídas | `11_reprodutibilidade/manifest_sha256.csv` e `manifest_verificacao.csv` |
| Teste de regressão | Compara valores-síntese com tolerância | `11_reprodutibilidade/golden_values.csv` e `teste_regressao_resultado.csv` |
| Comparação entre motores | Confere `glmmTMB` contra `lme4` e quadratura de Gauss-Hermite | `05_tabelas/tab11_conferencia_motores.csv` e `tab16_conferencia_aghq.csv` |
| Ambiente | Fixa R, Python e dependências | `Dockerfile`, `requirements.txt`, `sessionInfo.txt` |

## 4. Compliance

| Requisito | Situação |
|---|---|
| STROBE/RECORD | Checklist preenchido em `RECORD_CHECKLIST_KIC_2027.md`; itens atendidos ou com lacuna declarada. |
| Ética | Dados secundários, públicos e anonimizados; Resolução CNS 510/2016; LGPD. |
| Conflito de interesses | Declarado na página de autores. |
| Financiamento | Declarado na página de autores; confirmar com os autores. |
| Uso de IA | Declarado na página de autores; confirmar com os autores. |
| Normas do evento | Formatação, anonimato, resumo/abstract, Vancouver, figuras em JPG e envio em DOCX. |
| Publicação em anais | O repositório não é preprint. A publicação nos anais é uma decisão editorial do evento; verificar compatibilidade com submissões futuras. |

## 5. Honestidade científica

### O estudo mostra

- a carga e a distribuição territorial das internações e óbitos por doenças cerebrovasculares no SUS do Rio de Janeiro;
- a concentração de casos e o fluxo intermunicipal;
- a existência de variação entre estabelecimentos na chance de óbito, com ICC/VPC de 14,50% e MOR de 2,039;
- a robustez dessa variação em 18 cenários e a persistência de heterogeneidade residual;
- o modelo de óbito com AUC de 0,678, PR-AUC de 0,308 e Brier de 0,140;
- o ganho preditivo de características do hospital e do território;
- o modelo de demanda com MAE de 2,36 e R² de 0,673, superior ao naive sazonal;
- a importância SHAP do diagnóstico, idade, volume hospitalar, natureza jurídica e região.

### O estudo não mostra

- causalidade entre hospital e óbito;
- qualidade assistencial individual;
- barreiras individuais de acesso;
- efetividade de intervenções;
- validade clínica individual dos OR apresentados;
- predição individual de óbito ou de internação;
- causalidade entre hospital e óbito;
- qualidade assistencial individual;
- ranking punitivo de serviços;
- estabilidade temporal da calibração.

### Lacunas declaradas

- ausência de DOI persistente nesta versão;
- ausência de vinculação individual entre SIH e SIM;
- alta proporção de I64 (60,2%), que limita a comparação por subtipo;
- registro heterogêneo de UTI;
- heterogeneidade intramunicipal não visível no mapa por região de saúde;
- série temporal com 11 pontos anuais;
- ausência de variáveis de estrutura e processo assistencial;
- calibração temporal instável do modelo de óbito;
- série curta e agregada do modelo de demanda;
- ausência de variáveis de oferta, clima e greves no modelo de demanda;
- validação externa apenas preliminar e retrospectiva no Espírito Santo; ausência de validação prospectiva e multicêntrica.

## 6. Observação sobre o repositório

O repositório do projeto é um compêndio de dados, metadados e código. **Não é um preprint.** O manuscrito não foi publicado nesta versão.

## 7. Machine learning

| Item | Evidência | Status |
|---|---|---|
| Dados derivados de ML | `03_estudo_IA_RAS_RJ/09_machine_learning/01_dados/` | Atendido |
| Scripts de preparação, treino e auditoria | `03_estudo_IA_RAS_RJ/09_machine_learning/02_scripts/` | Atendido |
| Modelos treinados | `03_estudo_IA_RAS_RJ/09_machine_learning/03_resultados/modelo_*.txt` | Atendido |
| Métricas, calibração, equidade e SHAP | `03_estudo_IA_RAS_RJ/09_machine_learning/04_tabelas/` | Atendido |
| Figuras em viridis | `03_estudo_IA_RAS_RJ/09_machine_learning/05_figuras/` | Atendido |
| Model cards | `03_estudo_IA_RAS_RJ/09_machine_learning/06_relatorios/MODEL_CARD_*.md` | Atendido |
| Auditoria de leakage, calibração e equidade | `03_estudo_IA_RAS_RJ/09_machine_learning/03_resultados/AUDITORIA_ML.md` | Atendido |
| Manifesto SHA-256 | `03_estudo_IA_RAS_RJ/09_machine_learning/03_resultados/manifest_ml_sha256.csv` | Atendido |
| TRIPOD+AI, PROBAST+AI e FUTURE-AI | Métodos e Discussão do manuscrito | Atendido |
| Uso clínico individual | Não permitido; apoio à gestão | Restrição declarada |
| Ranking punitivo | Não permitido; análise sistêmica | Restrição declarada |
| Recalibração e monitoramento | Protocolo com Platt, isotônica e beta-calibração implementado; monitoramento em produção pendente | Parcial |
| Comparação de algoritmos e robustez | XGBoost, Random Forest, EBM, curva de decisão, custo-consequência e imputação de raça/cor | Atendido |
| Validação externa | ES 2022–2024; modelo transportável com AUC 0,628 e recalibração local | Atendido, com limitações |
| Avaliação econômica | Custos deflacionados pelo IPCA; cenários de custo por óbito evitado e impacto orçamentário | Atendido, como cenários |
| Random Forest e figura comparativa | AUC 0,654; Figura 1 com LightGBM, XGBoost, Random Forest e EBM | Atendido |
| Comparação com a literatura | 12 estudos no material suplementar, com estratégia de busca e ressalvas de comparabilidade | Atendido |
| Material suplementar | 4 tabelas e 5 figuras adicionais, em ABNT | Atendido |

## 8. Observação sobre o repositório

O repositório do projeto é um compêndio de dados, metadados e código. **Não é um preprint.** O manuscrito não foi publicado nesta versão.
