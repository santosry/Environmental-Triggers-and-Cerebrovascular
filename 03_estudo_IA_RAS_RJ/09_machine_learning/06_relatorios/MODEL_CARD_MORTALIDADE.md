# Model card — mortalidade intra-hospitalar

## Uso pretendido

Apoiar gestores, reguladores e pesquisadores na identificação de perfis de
maior risco de óbito hospitalar por doenças cerebrovasculares e na discussão
de organização da RAS. Não é dispositivo médico, não é decisão clínica
individual e não deve ser usado para ranking punitivo de hospitais.

## Dados

- 222.832 internações e 42.426 óbitos intra-hospitalares.
- 222 estabelecimentos.
- 2014–2024.
- Fontes: SIH/SUS (faturamento hospitalar), SIM (mortalidade), CNES e IBGE/SIDRA.
- Ajuste: 2014–2020; calibração: 2021; teste: 2022–2024.

## Variáveis

Paciente: idade, sexo, raça/cor, diagnóstico CID-10 em quatro caracteres,
caráter da internação, fluxo intermunicipal e indicador de pandemia.
Hospital/território: região de saúde, natureza jurídica, complexidade e volume
hospitalar no período de ajuste.

Excluídas: tempo de permanência, custo, uso de UTI, CNES e ano. UTI foi
reservada para sensibilidade porque combina gravidade, capacidade e registro.

## Modelos

- Regressão logística (baseline).
- LightGBM paciente.
- LightGBM paciente + hospital/território.

## Desempenho no teste

- LightGBM completo calibrado: AUC 0,678 (IC95% 0,672–0,683); PR-AUC 0,308
  (IC95% 0,302–0,315); Brier 0,140.
- Regressão logística: AUC 0,633; PR-AUC 0,282; Brier 0,143.
- LightGBM paciente: AUC 0,628; PR-AUC 0,269; Brier 0,145.
- LightGBM + determinantes sociais: AUC 0,677; PR-AUC 0,312; Brier 0,140.
- XGBoost + determinantes sociais: AUC 0,677; PR-AUC 0,314; Brier 0,139.
- Random Forest: AUC 0,654; EBM: AUC 0,666.

O ganho do modelo completo sobre o modelo apenas de paciente e sobre a
regressão logística indica que características do hospital e do território
adicionam capacidade preditiva. O XGBoost teve desempenho praticamente igual
ao LightGBM; o resultado não depende de um algoritmo específico.

## Robustez

- Curva de decisão: benefício líquido positivo até limiares de 0,40; no
  limiar de 0,20, 0,034 contra -0,025 de tratar todos.
- Custo-consequência: o decil de menor risco concentrou 23,0% do custo total,
  por permanência mais longa; o de maior risco, 10,7%. Custo não é proxy de
  gravidade aguda.
- UTI: AUC 0,735, mas a variável é pós-adesão e não está disponível à admissão.
- Raça/cor ausente em 28,1% da coorte de ajuste; mortalidade de 23,5% nos
  ausentes versus 17,5% nos informados. A imputação múltipla (M=5) manteve
  AUC de 0,677 e Brier de 0,140.
- Calibração por subgrupo: inclinações entre 0,012 e 0,075; nenhum grupo com
  calibração adequada.
- Recalibração em janelas móveis: melhora AUC/Brier em 2021–2024, mas não
  elimina a deriva.

## Validação externa

No Espírito Santo (2022–2024; 18.631 internações e 1.952 óbitos), o modelo
transportável apenas com variáveis do paciente manteve AUC de 0,628. A
calibração bruta foi insuficiente (inclinação de 0,051), mas a recalibração
no subconjunto 2023–2024, reduziu o Brier bruto de 0,104 para 0,088 e manteve AUC de 0,634. O modelo
com variáveis do hospital perdeu discriminação (AUC de 0,582), sugerindo que
características organizacionais e de codificação são específicas do contexto. A
validação é retrospectiva e restrita a um estado.

## Calibração

O protocolo de recalibração local comparou Platt, isotônica e beta-calibração.
No RJ, Platt e beta tiveram Brier de 0,1446; no ES, beta foi escolhida
(0,0876). Nenhum método levou a inclinação a 1,0 (0,086–0,103 por ano), o que
confirma a deriva temporal e a necessidade de monitoramento contínuo.

A calibração temporal foi instável. A inclinação de calibração ficou abaixo de
1, indicando que as probabilidades previstas não se transferem diretamente
para 2022–2024. O modelo deve ser recalibrado localmente antes de qualquer uso
de gestão. A calibração é um alerta de governança, não um defeito a ser
escondido.

## Equidade

Foram calculadas AUC, PR-AUC e Brier por sexo, raça/cor e região. As menores
AUCs ocorreram em Metropolitana II, Noroeste e Norte. A análise é descritiva e
não prova discriminação algorítmica; serve para monitoramento.

## Explicabilidade

SHAP mostra maior importância para diagnóstico CID-10, idade, volume
hospitalar, natureza jurídica, região, caráter da internação e complexidade.
Isso é compatível com a hipótese de que o hospital e o território contribuem
para o risco, além do perfil do paciente.

## Economia

A avaliação econômica é uma análise de cenários, não custo-efetividade formal.
Com custos deflacionados para dez/2024, o cenário base (top 20%, RRR de 10%)
teve 477 óbitos evitados, custo de R$ 7,35 milhões, R$ 15.390 por óbito
evitado e 4,1% do custo da coorte. O efeito de intervenção é assumido, não
estimado.

## Limitações

- Dados administrativos, sujeitos a erro de codificação e sub-registro.
- Ausência de vinculação individual entre SIH e SIM.
- Variáveis de estrutura e processo não estão disponíveis.
- A calibração muda ao longo do tempo e exige recalibração local.
- A validação externa é retrospectiva, restrita a um estado e não inclui
  variáveis regionais do Espírito Santo.
- O modelo não estabelece causalidade.
- A ausência de raça/cor é informativa e não deve ser tratada como aleatória.
- O modelo não mede qualidade assistencial individual.

## Ética, LGPD e governança

- Dados secundários, públicos e anonimizados.
- Sem identificadores individuais.
- Sem uso para decisão clínica individual.
- Sem ranking punitivo de serviços.
- Supervisão humana obrigatória.
- Transparência, auditabilidade e documentação de limites.
- Recalibração e monitoramento periódicos.

## Proveniência

Scripts, configuração, métricas, figuras, modelo e hashes estão em
`09_machine_learning/`. Semente 20261203.
