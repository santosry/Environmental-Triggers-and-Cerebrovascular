# IV KIC Saúde Brasil 2027 — submissão

**Evento:** IV Seminário sobre Knowledge/Conhecimento, Inovação e Comunicação em Serviços de Saúde — IV KIC Saúde Brasil 2027  
**Realização:** Fiocruz / ENSP — 18 e 19 de março de 2027  
**Eixo escolhido:** Eixo 1 — Inteligência artificial e realidade mista em saúde  
**Prazo de submissão:** 15 de dezembro de 2026  
**Envio:** ivcicsaude@gmail.com  
**Inscrição:** pelo menos um autor até 19 de fevereiro de 2027; inscrições de ouvintes até 5 de março de 2027  
**Apresentação:** comunicação oral de 20 minutos  
**Publicação:** anais eletrônicos, com depósito no Arca/Fiocruz, até 30 de junho de 2027

## Título

**Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024**

Sem dois-pontos. O título explicita o enquadramento em aprendizado de máquina explicável, a gestão pública, o desfecho, o local e o período.

## Aderência ao evento

O trabalho foi enquadrado no **Eixo 1 — Inteligência artificial e realidade mista em saúde**. A contribuição central é o desenvolvimento e a avaliação de modelos de aprendizado de máquina explicável (LightGBM + SHAP) para predição de óbito hospitalar e demanda de internações cerebrovasculares, com validação temporal, auditoria de equidade, model cards e governança. O estudo dialoga com a gestão pública da RAS e com a Reforma Sanitária Digital.

## Arquivos

| Arquivo | Uso |
|---|---|
| `paper_iv_kic_2027.docx` | **Arquivo para submissão** (corpo anonimizado) |
| `paper_iv_kic_2027.docx.md` | Fonte editável do texto |
| `PAGINA_AUTORES_KIC_2027.docx` | Página separada com autores, afiliações e correspondência |
| `MATERIAL_SUPLEMENTAR_KIC_2027.docx` | Material suplementar: comparação com 12 estudos, recalibração, validação externa, economia e figuras/tabelas adicionais |
| `CHECKLIST_SUBMISSAO_KIC_2027.md` | Conferência das exigências da chamada |
| `VERIFICACAO_REQUISITOS_KIC_2027.md` | Verificação detalhada de cada requisito da chamada |
| `ANALISE_CRITICA_KIC_2027.md` | Análise crítica, fragilidades e próximos passos |
| `RECORD_CHECKLIST_KIC_2027.md` | Checklist STROBE/RECORD preenchido |
| `FAIR_PROVENIENCIA_AUDITORIA_KIC_2027.md` | Matriz FAIR, proveniência, auditabilidade e honesty check |
| `LEIA-ME_REFERENCIAS.md` | Lista das referências e dos PDFs disponíveis |
| `referencias/` | 13 PDFs disponíveis |
| `manifest_referencias_sha256.csv` | Hashes SHA-256 dos PDFs das referências |
| `verificar_referencias_sha256.py` | Verificador dos hashes das referências |
| `figuras/` | Figura 1 (IA) e figuras suplementares em JPG |
| `gerar_docx_kic.py` | Script que gera o DOCX a partir do Markdown |

## Conteúdo

O trabalho usa **exclusivamente** o manuscrito, as tabelas, as figuras e a coorte da Frente 03 (`03_estudo_IA_RAS_RJ`), com as análises de IA em `03_estudo_IA_RAS_RJ/09_machine_learning/`. Não foram usados dados, resultados ou textos das Frentes 01, 02 ou 04.

Principais números do manuscrito da Frente 03:

- 222.832 internações e 42.426 óbitos intra-hospitalares (2014–2024).
- 222 estabelecimentos na coorte.
- Letalidade intra-hospitalar de 19,04%.
- ICC/VPC hospitalar de 14,50% (IC95% 11,67–17,86); MOR 2,039.
- 14 de 19 coeficientes significativos após FDR.
- 18,4% de fluxo intermunicipal; 34,2% das internações em dez estabelecimentos.

## Referências

O manuscrito tem 39 referências. As 10 primeiras são de contexto epidemiológico e de gestão; as 11 a 21 são metodológicas de IA, explicabilidade, equidade, governança e determinantes sociais; as 22 a 33 são os estudos comparados; as 34 a 37 fundamentam análise de decisão, beta-calibração, avaliação econômica e imputação múltipla:

1. Estatística Cardiovascular – Brasil 2023. Arq Bras Cardiol. 2024.
2. Configuration of Health Care Networks in the SUS. Cien Saude Colet. 2024.
3. Redes de Atenção à Saúde e a saúde digital. Physis. 2026.
4. Rede de atenção às urgências e emergências: atendimento ao AVC. Acta Paul Enferm. 2023.
5. Improving stroke outcomes through stroke unit care in Brazil. Front Stroke. 2026.
6. Garbage codes as the underlying cause of death. Epidemiol Serv Saude. 2026.
7. Costs related to atherosclerotic cardiovascular disease in Brazil. BMC Health Serv Res. 2026.
8. Potencialidades e limitações do SIH/SUS. DESAFIOS. 2024.
9. Secondary use of routinely collected administrative health data. Int J Popul Data Sci. 2024.
10. Um panorama dos princípios de dados FAIR. Inf Inf. 2024.

11. TRIPOD+AI statement. BMJ. 2024.
12. PROBAST+AI. BMJ. 2025.
13. FUTURE-AI. BMJ. 2025.
14. Leakage and the reproducibility crisis in machine-learning-based science. Patterns. 2023.
15. Algorithmic bias in AI-based diagnostic models. Healthcare. 2026.
16. Machine learning for health systems planning and public policy. Interact J Med Res. 2026.
17. National AI governance for health. Health Care Sci. 2026.
18. A unified approach to interpreting model predictions (SHAP). NeurIPS 2017.
19. Artificial intelligence in Brazilian Primary Health Care. Rev Bras Enferm. 2025.
20. Desvelando iniquidades: o papel da epidemiologia no enfrentamento do racismo. Rev Bras Epidemiol. 2025.
21. Disparidades raciais e de sexo na prevalência de multimorbidade. Epidemiol Serv Saude. 2026.

Os PDFs estão em `referencias/` e a lista completa, com DOI, está em `LEIA-ME_REFERENCIAS.md`. A integridade dos arquivos pode ser conferida com `python verificar_referencias_sha256.py`.

## Formatação conferida

- A4, margens de 2,5 cm.
- Times New Roman 12; espaçamento 1,5; recuo de 1,25 cm.
- 15 páginas, incluindo a folha de rosto (limite do evento: 10 a 15).
- Resumo com 296 palavras e abstract com 290 palavras (limite: 150 a 300).
- Palavras-chave alinhadas ao DeCS: Aprendizado de Máquina; Inteligência Artificial; Transtornos Cerebrovasculares; Gestão em Saúde; Atenção à Saúde.
- Estrutura: resumo, abstract, introdução, métodos, resultados, discussão, conclusão e referências.
- Referências em Vancouver (39 no corpo, incluindo SHAP, calibração, análise de decisão e estudos comparados; 12 no material suplementar).
- Tabelas e figuras com título e fonte, no padrão IBGE; tabelas com bordas ABNT (sem linhas verticais).
- Corpo sem nomes, afiliações, ORCID, agradecimentos ou link identificável.
- Metadados do DOCX com autor e “última modificação por” em branco.
- Figuras em JPG.
- Validação externa em Espírito Santo, Minas Gerais e São Paulo (2022–2024) e análises de robustez (XGBoost, Random Forest, EBM, curva de decisão, custo-consequência, UTI, imputação múltipla de raça/cor e calibração por subgrupo).
- Protocolo de recalibração local (Platt, isotônica e beta-calibração) e avaliação econômica de cenários com custos deflacionados pelo IPCA.
- 3 tabelas e 1 figura no corpo; a Figura 1 compara LightGBM, XGBoost, Random Forest e EBM.
- Material suplementar com 5 tabelas e 5 figuras; comparação com 12 estudos, recalibração, validação externa e economia, incluindo a Tabela S4 de sensibilidade econômica.

## RECORD, FAIR e auditabilidade

- `RECORD_CHECKLIST_KIC_2027.md` registra os itens STROBE/RECORD, indicando o que está atendido, o que é não aplicável e as lacunas declaradas.
- `FAIR_PROVENIENCIA_AUDITORIA_KIC_2027.md` registra os princípios FAIR, a cadeia de proveniência, os controles de auditoria e o que o estudo mostra e não mostra.
- O estudo não faz vinculação individual entre SIH e SIM; a triangulação é agregada.
- A análise de IA, os model cards, a auditoria e o manifesto SHA-256 estão em `../03_estudo_IA_RAS_RJ/09_machine_learning/`.
- O estudo não estima qualidade assistencial individual, barreiras individuais de acesso ou efetividade de intervenções.
- O repositório do projeto é um compêndio de dados, metadados e código. **Não é um preprint.**

## Como regenerar

```bash
cd "IV_KIC_Saude_Brasil_2027"
python gerar_docx_kic.py
```

Se quiser gerar uma prévia local (não enviar):

```bash
"/c/Program Files/LibreOffice/program/soffice.exe" --headless --convert-to pdf --outdir . paper_iv_kic_2027.docx
```

## Antes de enviar

1. Confirmar a página de autores: contribuições CRediT, financiamento e declaração de IA.
2. Confirmar se a publicação nos anais é compatível com eventual submissão futura a periódico.
3. Enviar **DOCX**, não PDF. As figuras já estão em JPG.
4. Enviar a página de autores em arquivo separado, como exige a avaliação duplo-cega.
5. Guardar o comprovante de envio e conferir se o e-mail foi recebido.

## Sugestão de e-mail de submissão

**Assunto:** Submissão de trabalho — IV KIC Saúde Brasil 2027 — Eixo 1

Prezada Comissão Organizadora,

Encaminho, em anexo, o trabalho intitulado “Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024”, para avaliação no Eixo 1 — Inteligência artificial e realidade mista em saúde.

O manuscrito segue as normas da chamada, com resumo e abstract, 15 páginas, referências em Vancouver e figuras em JPG. A página de autores e o material suplementar (comparação com 12 estudos, recalibração, validação externa e economia) seguem em arquivos separados; a página de autores preserva a avaliação duplo-cega.

Agradeço a atenção e fico à disposição para esclarecimentos.

Atenciosamente,
[seu nome]
[instituição]
[e-mail]
