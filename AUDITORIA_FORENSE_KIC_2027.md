# Auditoria científica forense — IV KIC Saúde Brasil 2027

Data: 5 de dezembro de 2026.  
Manuscrito: `IV_KIC_Saude_Brasil_2027/paper_iv_kic_2027.docx`.

## Documento A — Relatório de auditoria

### 1. Problemas confirmados e corrigidos

| # | Problema | Gravidade | Evidência | Correção |
|---|---|---|---|---|
| A1 | Inclinação de calibração calculada por regressão linear (OLS) e interpretada como calibration slope | Crítica | `02_treinar_mortalidade.py` usava `sm.OLS(y ~ logit(p))` | Substituída por regressão logística (`sm.GLM` binomial) |
| A2 | Coorte de mortalidade misturava I60-I69, G45 e G46 | Crítica | Contagem por CID; G45/G46 e I69 não são AVC agudo | Análise principal restrita a I60-I64 |
| A3 | Volume hospitalar calculado com período futuro à calibração | Alta | `01_preparar_dados_ml.py` usava 2014-2021 | Substituído por volume cumulativo de internações anteriores do mesmo CNES |
| A4 | Métricas de demanda sem correção de retransformação logarítmica | Alta | `03_treinar_internacoes.py` usava `expm1` sem Duan | Aplicada correção de Duan |
| A5 | INMET/BrazilMet citados sem variáveis meteorológicas no modelo | Alta | Menção em Software | Menção e referências removidas |
| A6 | Vinculação SIH-SIM descrita como determinística com referência probabilística | Alta | Contradição textual | Referência trocada para GUILD; chaves e taxas explicitadas |
| A7 | Códigos CID-10 com numeral 1 no lugar de I | Média | OCR em versão anterior | Verificado e corrigido |
| A8 | Tabela 1 agregava 9 regiões em 3 grupos e rotulava “Norte e Noroeste” sem incluir Baixada | Alta | Soma das regiões | Tabela refeita com 9 regiões + total da macrorregião única |
| A9 | Tabela 2 sem intervalos de confiança e com linhas fundidas | Média | Inspeção do DOCX | Tabela refeita com IC95% e linhas separadas |
| A10 | Figuras 2 e 3 com título embutido; Figura 1F em escala de volume absoluto | Média | Inspeção das imagens | Figuras regeneradas sem título; 1F passou a taxa média ponderada |
| A11 | Erros gramaticais e de estilo (SDH, pós-adesão, No mais, alvo, Keywords) | Baixa | Revisão textual | Corrigidos |

### 2. Problemas prováveis que permanecem como limitação

| # | Problema | Gravidade | Situação |
|---|---|---|---|
| B1 | Imputação de raça/cor usa cinco sorteios de classificador LightGBM; não é imputação múltipla no sentido clássico | Alta | Documentada como exploração; coeficientes de calibração pooled por Rubin; AUC/Brier resumidos por média e amplitude |
| B2 | Análise bayesiana de calibração utiliza desfecho em 30 dias da coorte completa, não apenas I60-I64 | Média | Esclarecido no texto como análise separada |
| B3 | Sem análise formal de sensibilidade a priors bayesianos | Média | Declarada nas limitações |
| B4 | Validação externa aguda com AUC 0,588-0,622 e calibração insuficiente | Alta | Reportada; modelo não deve ser usado sem recalibração |
| B5 | Análise econômica descritiva, não custo-efetividade formal | Média | Texto corrigido |
| B6 | SHAP é explicabilidade preditiva, não causal | Média | Declarado |

### 3. Hipóteses que precisariam de investigação adicional

- Sensibilidade da vinculação SIH-SIM com janelas de 30/60/90 dias.
- Efeito de diferentes definições de volume hospitalar.
- Modelos espaciais bayesianos alternativos com diferentes grafos.
- Recalibração hospitalar prospectiva.
- Dependência SHAP entre idade, I64 e volume.

### 4. Limitações estruturais dos dados

- Ausência de NIHSS, neuroimagem, comorbidades detalhadas e reperfusão no SIH.
- I64 em 60,2%.
- Raça/cor ausente em 28,1%.
- SIH e SIM sem identificador único.
- MP2,5 apenas mensal.
- Sem dados prospectivos.
- Não há registro individual de exposição.

### 5. Melhorias metodológicas recomendadas

- Usar imputação múltipla adequada (MICE ou similar), não sorteios isolados.
- Reestimar o modelo bayesiano de 30 dias para I60-I64.
- Realizar sensibilidade a priors em INLA.
- Adicionar Brier Skill Score e log loss à Tabela 2.
- Incluir curva PR.
- Adicionar dependência SHAP e explicações locais.
- Incluir fluxograma de seleção.
- Publicar arquivo de ambiente (`renv.lock`/`requirements.txt`).
- Criar testes automáticos de consistência.

---

## Documento B — Plano de correção metodológica

1. **Coorte**: separar coorte descritiva completa (I60-I69 + G45/G46) da coorte analítica de mortalidade (I60-I64). **Concluído.**
2. **Desfecho**: manter óbito hospitalar como desfecho primário; óbito em 30 dias como análise exploratória. **Concluído.**
3. **Volume hospitalar**: usar apenas informações anteriores ao registro. **Concluído.**
4. **Demanda**: corrigir retransformação por Duan e usar taxa média ponderada. **Concluído.**
5. **Calibração**: usar regressão logística para intercepto/inclinação. **Concluído.**
6. **Imputação**: documentar que não é imputação múltipla clássica; usar Rubin para coeficientes de calibração. **Concluído com limitação.**
7. **Figuras**: remover títulos embutidos e escalas ambíguas. **Concluído.**
8. **Referências**: verificar DOI e correspondência. **Concluído em parte; verificação bibliográfica integral recomendada.**
9. **Paginação**: 15 páginas. **Concluído.**
10. **Formatação**: referências com espaçamento simples e tabelas sem recuo. **Concluído.**

---

## Documento C — Resultados reproduzidos

| Resultado publicado | Origem | Valor reproduzido | Status |
|---|---|---|---|
| Internações descritivas | coorte SIH/SIM | 222.832 | OK |
| Óbitos hospitalares descritivos | coorte SIH | 42.426 (19,04%) | OK |
| Coorte de mortalidade aguda | SIH I60-I64 | 174.227 | OK |
| Ajuste / calibração / teste | SIH I60-I64 | 97.291 / 16.874 / 60.062 | OK |
| Óbitos no teste | SIH I60-I64 | 11.823 (19,7%) | OK |
| AUC LightGBM + DSS | previsões | 0,631 (0,626-0,637) | OK |
| PR-AUC LightGBM + DSS | previsões | 0,285 (0,278-0,291) | OK |
| Brier LightGBM + DSS | previsões | 0,154 (0,152-0,155) | OK |
| Calibração LightGBM + DSS | GLM binomial | intercepto -0,429; inclinação 0,792 | OK |
| Demanda com Duan | previsões | MAE 2,30; R² 0,694 | OK |
| Demanda ingênua | painel | MAE 2,95; R² 0,516 | OK |
| Validação externa aguda | estados | ES 0,588; MG 0,588; SP 0,622 | OK |
| Bayesian 30 dias | INLA | inclinação 0,807; intercepto -0,56 | OK, com ressalva B2 |
| Espacial BYM2 | INLA | densidade 0,100; distância UTI 0,0035 | OK |
| Rubin (calibração) | 5 imputações | intercepto -0,520; inclinação 0,751 | OK |

Números corrigidos em relação às versões anteriores:

- AUC 0,678 → 0,631 (modelo agudo I60-I64).
- Brier 0,140 → 0,154 (modelo agudo).
- Inclinação 0,037 → 0,792 (métrica logística).
- MAE 2,36 → 2,30 (com Duan).
- Validação externa 0,628-0,646 → 0,588-0,622 (coorte aguda).

---

## Documento D — Projeto computacional revisado

Scripts alterados e rastreados no repositório:

- `01_preparar_dados_ml.py`
- `02_treinar_mortalidade.py`
- `03_treinar_internacoes.py`
- `05_testes_robustez.py`
- `08b_validacao_externa_multiestado.py`
- `13_figura_painel_kic.py`
- `14_sensibilidade_coorte_kic.py`
- `15_backtesting_demanda_kic.py`

Configurações e saídas:

- `ml_mortalidade_config.json`
- `ml_internacoes_config.json`
- `ml_internacoes_smearing.json`
- `ml_imputacao_raca_rubin.csv`
- `ml_comparacao_modelos.csv`
- `ml_validacao_externa_multiestado.csv`
- `ml_sensibilidade_coorte_kic.csv`
- `previsoes_teste_mortalidade.csv`
- `previsoes_teste_comparacao_modelos.csv`
- `previsoes_internacoes_mensais.csv`

---

## Documento E — Manuscrito revisado

Local: `IV_KIC_Saude_Brasil_2027/paper_iv_kic_2027.docx`.

- 15 páginas;
- 31 referências;
- 3 tabelas;
- 2 figuras;
- resumo 246 palavras;
- abstract 244 palavras;
- coorte principal de mortalidade I60-I64;
- Duan na demanda;
- Rubin para coeficientes de calibração.

---

## Documento F — Checklist de submissão

| Item | Situação |
|---|---|
| TRIPOD+AI | Atendido em relato; validação temporal, calibração e uso declarados |
| PROBAST+AI | Limitações de risco de viés declaradas |
| FUTURE-AI | Governança, equidade, monitoramento e supervisão humana citados |
| STROBE/RECORD | Desenho observacional com

| STROBE/RECORD | Desenho observacional com dados rotineiros |
| SAGER | Sexo/idade analisados como sensibilidade |
| FAIR | Repositório, manifestos e dados derivados |
| LGPD/CNS 510 | Dados secundários, públicos e anonimizados |
| CNPq 2.664/2026 e 3.004/2026 | Declaração de IA |
| Reprodução numérica | 15 páginas; resultados conferidos |
| Referências | 31 referências, todas citadas |
| Figuras | 2 figuras sem título embutido |
| Tabelas | 3 tabelas; sem recuo de primeira linha |
| Referências simples | Sim |

---

## Avaliação objetiva final

**O que estava correto:** desenho temporal, separação treino/calibração/teste, uso de LightGBM com validação agrupada, governança e transparência.

**O que estava inadequado:** calibração OLS, coorte heterogênea, volume com potencial vazamento, métricas sem Duan, terminologia territorial, tabelas sem ICs, figuras com título.

**O que foi corrigido:** todos os itens acima.

**O que não pôde ser corrigido:** ausência de dados clínicos, imputação múltipla clássica, sensibilidade a priors, validação prospectiva e desempenho clínico elevado.

**Resultados que mudaram:** AUC, Brier, calibração, demanda e validação externa, conforme Documento C.

**Conclusões que precisam ser abandonadas:** qualquer afirmação de que o modelo de óbito possui discriminação clinicamente útil ou que a IA supera de forma relevante modelos simples. O modelo de demanda é o componente mais estável.

**Contribuição efetivamente demonstrada:** o estudo mostra que, com dados administrativos do SUS e coorte restrita a AVC agudo, modelos explicáveis fornecem discriminação modesta e exigem recalibração local; a demanda mensal com defasagens e correção de Duan é útil para planejamento. A contribuição principal é a demonstração metodológica da necessidade de validação, calibração e transparência.
