# Verificação de requisitos — IV KIC Saúde Brasil 2027

**Arquivo verificado:** `paper_iv_kic_2027.docx`  
**Data:** 03/12/2026

## Resultado

O trabalho atende formalmente aos requisitos da chamada. O documento está com **15 páginas**, dentro do limite de 10 a 15.

## Requisitos da chamada

| Requisito | Evidência | Status |
|---|---|---|
| Papel A4, 10 a 15 páginas incluindo folha de rosto | A4 21,0 × 29,7 cm; 15 páginas | Atendido |
| Times New Roman 12 | Estilo Normal e corpo em Times New Roman 12 | Atendido |
| Espaçamento 1,5 entre linhas | Parágrafos de corpo com 1,5 | Atendido |
| Sem espaço entre parágrafos | Corpo com espaço antes e depois igual a 0 | Atendido |
| Recuo de 1,25 cm | Corpo com primeira linha de 1,25 cm | Atendido |
| Estrutura de artigo científico | Resumo, abstract, introdução, métodos, resultados, discussão, conclusão e referências | Atendido |
| Resumo e abstract com 150 a 300 palavras | Resumo com 246 palavras; abstract com 244 palavras | Atendido |
| Resumo e abstract em Times New Roman 12 e espaçamento simples | Parágrafos em Times New Roman 12, linha 1,0 | Atendido |
| Resumo com objetivos, fundamentação teórico-metodológica, resultados e conclusões | Seções Objetivo, Métodos, Resultados e Conclusões | Atendido |
| Folha de rosto com “IV KIC SAÚDE BRASIL 2027” e título | Primeira página contém os dois elementos | Atendido |
| Notas explicativas em rodapé | Não há notas explicativas no documento | Não aplicável |
| Tabelas, quadros e figuras conforme normas do IBGE/ABNT | 3 tabelas (Tabela 2 com 7 modelos e Tabela 3 com validação externa) e 1 figura; bordas ABNT sem linhas verticais | Atendido |
| Citações e referências em Vancouver | 31 referências no corpo; sem material suplementar; citações numeradas sobrescritas | Atendido |
| Palavras-chave | Aprendizado de Máquina; Inteligência Artificial; Transtornos Cerebrovasculares; Gestão em Saúde; Atenção à Saúde (DeCS) | Atendido |
| Corpo anonimizado | Sem nomes, afiliações, ORCID ou link identificável | Atendido |
| Página de autores separada | `PAGINA_AUTORES_KIC_2027.docx` | Atendido |
| Sem cabeçalho, rodapé ou numeração no corpo | Cabeçalho e rodapé vazios; sem numeração | Atendido |
| Formato de envio aceito | DOCX | Atendido |

| Validação temporal e prevenção de vazamento | Ajuste 2014–2020; calibração 2021; teste 2022–2024; GroupKFold por CNES; exclusão de variáveis posteriores ao desfecho | Atendido |
| Calibração e equidade | AUC, PR-AUC, Brier, inclinação de calibração e subgrupos por sexo, raça/cor e região | Atendido, com deriva temporal declarada |
| Robustez e validação externa | Comparação com XGBoost, Random Forest e EBM; curva de decisão; custo-consequência; sensibilidade com UTI; sensibilidade sem G45/G46 e sem I64; imputação múltipla de raça/cor; bootstrap agrupado por hospital; calibração por ano; DCA por ano; validação externa preliminar no ES, MG e SP; backtesting com origem móvel da demanda | Atendido, com limitações declaradas |
| Recalibração local e economia | Platt, isotônica e beta-calibração; custos deflacionados pelo IPCA; cenários de custo por óbito evitado e impacto orçamentário | Atendido, como análise de cenários |
| Material suplementar | 5 tabelas e 5 figuras; comparação com 12 estudos, recalibração, validação externa e economia | Atendido |
| Model cards, auditoria e hashes | `03_estudo_IA_RAS_RJ/09_machine_learning/06_relatorios/`, `AUDITORIA_ML.md` e `manifest_ml_sha256.csv` | Atendido |
| Uso clínico individual e ranking punitivo | Restrição explícita no manuscrito e nos model cards | Restrição declarada |

## Observações

- O título atual é **“Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024”**.
- O enquadramento no Eixo 1 foi reforçado com as subseções **“Implicações para a gestão pública”** e **“Governança de IA, ética e equidade”**.
- O trabalho é um estudo de inteligência artificial aplicada à gestão pública da RAS e foi enquadrado no Eixo 1.
- O documento ficou com 15 páginas após a inclusão das justificativas, dos determinantes sociais, do protocolo de recalibração e da análise econômica; está no limite de 15 páginas.
- As figuras usam a paleta viridis.
- As tabelas usam bordas ABNT: topo, base e separador de cabeçalho, sem linhas verticais.
- O repositório contém as análises adicionais, sem material suplementar.
- As referências incluem 31 itens no corpo; sem material suplementar; 13 PDFs estão disponíveis em `referencias/`.
