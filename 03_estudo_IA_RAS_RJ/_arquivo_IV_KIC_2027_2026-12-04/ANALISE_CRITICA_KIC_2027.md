# Análise crítica do trabalho — IV KIC Saúde Brasil 2027

**Data:** 03/12/2026  
**Arquivo:** `paper_iv_kic_2027.docx`  
**Eixo:** 1 — Inteligência artificial e realidade mista em saúde

## 1. Avaliação geral

O trabalho está formalmente adequado ao evento e tem aderência real ao Eixo 1. A contribuição não é apenas “aplicar IA”: é construir um pipeline de aprendizado de máquina explicável, temporalmente validado, auditável e governado, aplicado a dados de faturamento hospitalar e mortalidade do SUS. A ênfase em gestão pública, determinantes sociais e governança de IA diferencia o trabalho de uma aplicação genérica de machine learning.

O principal risco é o desempenho do modelo de óbito. A AUC de 0,678 é moderada e a calibração temporal é instável. O modelo de demanda é mais robusto e supera o naive sazonal. O trabalho deve ser lido como prova de conceito metodológica e de gestão, não como modelo pronto para implantação.

## 2. Pontos fortes

- Uso de dados reais, públicos e de grande escala: 222.832 internações, 42.426 óbitos, 222 estabelecimentos e nove regiões.
- Dois desfechos complementares: óbito hospitalar e demanda mensal de internações.
- Validação temporal com ano de calibração separado e teste em anos posteriores.
- Validação cruzada agrupada por hospital, reduzindo vazamento.
- Exclusão explícita de variáveis posteriores ao desfecho.
- Uso de SHAP para explicabilidade global e local.
- Auditoria de equidade por sexo, raça/cor e região.
- Calibração reportada de forma honesta, inclusive quando desfavorável.
- Model cards, auditoria de ML e manifesto SHA-256.
- Referências metodológicas recentes: TRIPOD+AI, PROBAST+AI, FUTURE-AI, vazamento de dados, viés algorítmico, ML em políticas públicas e governança de IA.
- Ênfase em gestão pública: planejamento, regulação, alocação de recursos, pactuação e controle social.
- Raça/cor tratada como determinante social de saúde, não como variável biológica.

## 3. Fragilidades e riscos

### 3.1 Modelo de óbito

- AUC de 0,678: discriminação moderada.
- Inclinação de calibração de 0,037: as probabilidades não se transferem diretamente para 2022–2024.
- A validação externa preliminar no Espírito Santo manteve AUC de 0,628 apenas no modelo transportável (sem variáveis do hospital); o modelo com variáveis organizacionais caiu para AUC de 0,582. A calibração externa exigiu recalibração local.
- Ausência de variáveis clínicas de gravidade, comorbidade e processo assistencial.
- Dados administrativos sujeitos a erro de codificação e sub-registro.
- Raça/cor com 28,1% de ausência na coorte de ajuste; a categoria “Sem informação” pode ocultar desigualdades.
- O uso de UTI foi excluído do modelo principal; a sensibilidade com UTI foi reportada, mas UTI é variável pós-adesão.
- O modelo não usa CNES; isso é bom para generalização, mas impede capturar efeitos específicos de hospital.
- O volume hospitalar é calculado no período de ajuste; em uso futuro, precisa ser atualizado com dados anteriores disponíveis.
- A validação externa ainda é de um único estado e não é prospectiva.

### 3.1.1 O que as análises de robustez mostraram

- **Algoritmos:** XGBoost teve desempenho praticamente igual ao LightGBM (AUC 0,677; PR-AUC 0,314; Brier 0,139); Random Forest (AUC 0,654) e EBM (AUC 0,666) foram inferiores. O resultado não depende de um algoritmo específico.
- **Curva de decisão:** benefício líquido positivo até limiares de 0,40; no limiar de 0,20, 0,034 contra -0,025 de tratar todos. Há utilidade potencial para priorização, mas o limiar de ação precisa ser pactuado com gestores.
- **Custo-consequência:** o decil de menor risco concentrou 23,0% do custo total, por permanência mais longa, e o de maior risco concentrou 10,7%. Custo não é proxy de gravidade aguda; a análise não é uma avaliação de custo-efetividade.
- **UTI:** a inclusão elevou a AUC para 0,735, mas UTI é variável pós-adesão e não está disponível à admissão; serve para auditoria, não para triagem inicial.
- **Raça/cor:** ausente em 28,1% da coorte de ajuste; esses casos tiveram maior mortalidade (23,5% versus 17,5%). A imputação múltipla (5 imputações) manteve AUC de 0,677 e Brier de 0,140. A ausência é informativa e não deve ser tratada como missing completely at random.
- **Calibração por subgrupo:** inclinações entre 0,012 e 0,075, sem grupo com calibração adequada. O problema é sistêmico, não restrito a um subgrupo.
- **Validação externa:** no ES, o modelo só-paciente manteve AUC de 0,628 e Brier de 0,108 em 2022–2024; no subconjunto 2023–2024, o Brier bruto foi 0,104 e caiu para 0,088 após recalibração local, com AUC de 0,634. O modelo com variáveis do hospital não transportou (AUC 0,582), sugerindo que características organizacionais e de codificação são específicas do contexto. A prevalência no ES foi menor (10,5% versus 18,0%) e a completude de raça/cor foi maior (93,5% versus 71,9%), o que também limita a comparabilidade.
- **Recalibração local:** Platt e beta-calibração tiveram Brier praticamente igual no RJ (0,1446); no ES, a beta foi escolhida (0,0876). Nenhum método levou a inclinação a 1,0 (0,086–0,103 por ano). A recalibração melhora o Brier, mas não elimina a deriva.
- **Comparação com a literatura:** 12 estudos no material suplementar. Modelos clínicos de UTI com NIHSS/exames reportam AUC de 0,86–0,91; modelos administrativos ou de registro, 0,71–0,82. Nosso AUC de 0,678 e o externo de 0,628 ficam na faixa inferior, como esperado para dados de faturamento sem gravidade clínica. Poucos estudos reportam inclinação/intercepto de calibração; esse é um diferencial do nosso trabalho.
- **Economia:** custos deflacionados para dez/2024 totalizaram R$ 177,9 milhões. No cenário base (top 20%, RRR de 10%, auditoria de R$ 500/paciente, manutenção de R$ 100 mil/ano e implantação de R$ 250 mil), o programa custou R$ 7,35 milhões (4,1% do custo da coorte), com R$ 15.390 por óbito evitado e R$ 1.539 por ano de vida. É análise de cenários, não custo-efetividade formal.
- **Random Forest e figura:** o Random Forest foi mantido como benchmark não linear (AUC 0,654; Brier 0,142); a Figura 1 compara LightGBM, XGBoost, Random Forest e EBM.

### 3.2 Modelo de demanda

- Série curta: 2015–2024, 108 unidades região-mês no teste.
- Ausência de variáveis de oferta de leitos, clima, greves e regulação.
- O modelo aprende principalmente nível e sazonalidade recentes; pode falhar em choques.
- O backtesting com janelas móveis foi feito para o modelo de óbito, mas ainda não para o modelo de demanda.
- Não há avaliação de custo ou utilidade para planejamento.

### 3.3 Desenho e inferência

- Estudo ecológico/administrativo; não há causalidade.
- Não há vinculação individual entre SIH e SIM.
- Não há avaliação de qualidade assistencial individual.
- A seleção de pacientes internados não representa a população geral.
- A classificação CID-10 em quatro caracteres melhora a predição, mas não substitui validação clínica.
- A escolha I60–I69 + G45/G46 é defensável, mas deve ser explicitada como recorte de vigilância, não como entidade clínica única.

### 3.4 Equidade e determinantes sociais

- As diferenças de AUC por raça/cor e região são descritivas; não provam discriminação.
- A ausência de informação de raça/cor é heterogênea e pode introduzir viés.
- Escolaridade e renda não estão disponíveis na base.
- A análise de equidade não inclui intervalos de confiança por subgrupo.
- A calibração por subgrupo foi avaliada e mostrou inclinações baixas em todos os grupos (0,012 a 0,075).
- Não há participação de gestores ou pacientes na definição de limiares e uso.

### 3.5 Governança e implantação

- Não há avaliação de impacto à proteção de dados (DPIA/LGPD).
- Não há plano formal de monitoramento pós-implantação.
- Não há revisão independente de código.
- Não há validação prospectiva.
- Não há protótipo de painel ou teste de usabilidade.
- Não há definição de limiares de ação e fluxo de decisão.
- Não há plano de comunicação de riscos e incertezas aos gestores.

## 4. Ameaças à validade

- **Vazamento de dados:** controlado no desenho, mas depende de disciplina futura.
- **Deriva temporal:** evidente na calibração; exige recalibração.
- **Erro de medida:** codificação, sub-registro e variação de prática.
- **Confundimento:** variáveis clínicas e socioeconômicas ausentes.
- **Seleção:** apenas internações; não representa a população.
- **Generalização:** dois estados (RJ e ES), um período e um sistema de informação; a validação externa é retrospectiva e restrita.
- **Viés algorítmico:** raça/cor incompleta e desigualdades estruturais.
- **Sobreajuste:** mitigado por validação temporal e GroupKFold, mas não eliminado.
- **Interpretação causal:** explicitamente rejeitada.

## 5. O que fazer antes da submissão

1. [x] Confirmar a página de autores, CRediT, financiamento e declaração de IA.
2. [x] Revisar se o resumo/abstract estão com 150–300 palavras e se o título está sem dois-pontos.
3. [x] Confirmar que o corpo está anonimizado e sem link identificável.
4. [x] Conferir se a figura de IA está em JPG e se as tabelas têm título e fonte.
5. [x] Conferir o material suplementar (4 tabelas, 5 figuras e 12 estudos comparados).
6. [ ] Enviar o DOCX para `ivcicsaude@gmail.com` até 15/12/2026.
7. [ ] Guardar o comprovante de envio.
8. [ ] Inscrever pelo menos um autor até 19/02/2027.
9. [ ] Enviar os slides até 15/03/2027.

## 6. O que fazer depois da submissão ou em versão futura

1. **Validação externa multicêntrica e prospectiva:** ampliar a validação para outros estados e para coortes prospectivas, com protocolo pré-registrado.
2. **Recalibração e monitoramento contínuos:** o protocolo com Platt, isotônica e beta-calibração foi implementado; falta operacionalizá-lo em produção, com monitoramento de AUC, Brier e calibração por período e subgrupo.
3. **Modelo de demanda:** incorporar oferta de leitos, clima, greves, regulação e backtesting com janelas móveis; avaliar utilidade para pactuação e contingência.
4. **Determinantes sociais:** incluir escolaridade, renda individual, segregação residencial e outros indicadores municipais; testar mediação e moderação.
5. **Equidade:** acrescentar intervalos de confiança e curvas de calibração por subgrupo, análise interseccional e avaliação de impactos distributivos.
6. **Avaliação com gestores:** entrevistas e oficinas para definir limiares, fluxo de decisão, comunicação de incerteza e mecanismos de contestação.
7. **Protótipo de painel:** construir e testar usabilidade com a RAS, incluindo explainability-in-the-loop e auditoria de uso.
8. **Governança:** DPIA/LGPD, plano formal de monitoramento pós-implantação, revisão independente de código, auditoria periódica e participação social.
9. **Avaliação econômica:** a análise de cenários com custos deflacionados foi implementada; falta uma avaliação formal de custo-efetividade com QALY, custos de implantação validados e efeito de intervenção demonstrado.
10. **Revisão sistemática:** a comparação com 12 estudos foi narrativa; uma revisão sistemática com PRISMA e avaliação de risco de viés (PROBAST) pode consolidar o benchmark.
11. **Publicação:** preparar versão para periódico, anais e apresentação, preservando a distinção entre modelo de apoio à gestão e decisão clínica individual.

## 7. Avaliação final

O trabalho é adequado ao Eixo 1 e tem mérito técnico-científico. A principal contribuição é a combinação de aprendizado de máquina explicável, validação temporal, auditoria de equidade e governança em dados administrativos do SUS, com aplicação direta à gestão pública. As análises de robustez, a validação externa preliminar, o protocolo de recalibração local e a análise econômica de cenários aumentaram a maturidade do estudo: o resultado não depende de um algoritmo específico, o modelo transportável mantém discriminação moderada em outro estado, a recalibração local melhora o Brier e nos cenários econômicos avaliados, o custo por óbito evitado variou de R$ 7.695 a R$ 30.781, mas o efeito da intervenção não foi estimado. A principal fragilidade permanece o desempenho moderado e a calibração instável do modelo de óbito, declarados com honestidade. O modelo de demanda é o resultado mais robusto e deve ser apresentado como tal.

A chance de aceitação depende de os pareceristas valorizarem a contribuição metodológica e de gestão, não apenas a AUC. O trabalho não é “estado da arte” em desempenho preditivo, mas é forte em transparência, auditabilidade, equidade e governança — exatamente os temas éticos do Eixo 1.
