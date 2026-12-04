# Morbimortalidade por doenças cerebrovasculares, heterogeneidade e organização regional da assistência em saúde no Rio de Janeiro

---

## INTRODUÇÃO

As doenças cerebrovasculares estão entre as principais causas de morte e de perda de anos de vida saudável no Brasil <sup>1</sup>. No Sistema Único de Saúde (SUS), a resposta a essa carga depende da Rede de Atenção à Saúde (RAS), da regionalização e da pactuação interfederativa <sup>2,3</sup>.

A organização regional é particularmente importante para o cuidado cerebrovascular, porque o atendimento envolve urgência, leitos especializados, UTI e reabilitação <sup>4,5</sup>. A distribuição desigual desses recursos pode deslocar pacientes entre municípios e produzir resultados diferentes conforme o território e o estabelecimento de internação <sup>2,3</sup>.

O SIH/SUS, o SIM e o CNES permitem medir internações, óbitos, permanência, custos, fluxos e estabelecimentos <sup>8,9</sup>. Quando analisados com granularidade territorial e com métodos que separem a variação individual da variação entre serviços, esses dados podem revelar vazios assistenciais, concentração de casos e diferenças de letalidade entre hospitais <sup>9</sup>.

O objetivo foi analisar a morbimortalidade por doenças cerebrovasculares e a heterogeneidade da assistência hospitalar no SUS do Rio de Janeiro, entre 2014 e 2024, com ênfase na organização regional da RAS, produzindo indicadores territorializados para a gestão da rede.

## MÉTODOS

### Desenho e fontes

Trata-se de um estudo ecológico de séries temporais, retrospectivo, com dados secundários públicos de
faturamento, de 1º de janeiro de 2014 a 31 de dezembro de 2024 (11 anos). O relato segue a
iniciativa STROBE e a extensão RECORD para estudos baseados em dados de rotina <sup>9</sup>
coletados para fins administrativos. O checklist RECORD preenchido está em `RECORD_CHECKLIST.md`; a matriz FAIR, de proveniência e de auditabilidade está em `FAIR_PROVENIENCIA_AUDITORIA.md`. As internações vieram do SIH-RD/SUS (diagnóstico
principal CID-10 I60 a I69 e os blocos completos G45, com G45.0, G45.1, G45.2, G45.3,
G45.4, G45.8 e G45.9, e G46, com G46.0 a G46.8) e os óbitos do SIM (causa básica I60 a
I69 e os mesmos blocos G45/G46), em residentes no Rio de Janeiro, obtidos via
microdatasus <sup>8</sup>, com dados acessados em 3 de outubro de 2026. O recorte do SIM reteve a
mesma cobertura diagnóstica do SIH; os 43 óbitos com G45/G46 como causa básica (0,04%)
foram incluídos na série de mortalidade, que totaliza 106.799 óbitos.
As duas fontes foram analisadas separadamente, pois óbito hospitalar (campo MORTE do
SIH) e óbito por causa básica (SIM) são construtos distintos. Não houve vinculação
individual entre as bases; integrações ocorreram apenas em indicadores explicitamente
definidos, como a razão entre óbitos e internações.

A seleção da população seguiu um algoritmo explícito. De 11.947.354 registros brutos do
SIH-RD (todas as competências disponíveis), 320.739 apresentavam diagnóstico principal na
lista de códigos do estudo e residência no Rio de Janeiro (código IBGE iniciado em 33); a
restrição ao período de internação de 2014 a 2024 resultou em 222.832 internações. A
limpeza dos dados incluiu padronização de campos textuais, conversão de datas, exclusão
de duplicatas por chave composta (N_AIH, IDENT, DT_INTER, DT_SAIDA, DIAG_PRINC,
MUNIC_RES, SEXO e IDADE) e verificação de consistência interna, descrita adiante.

### Unidades territoriais e denominadores

Município de residência, agregado nas nove regiões de saúde e nas três macrorregiões do
estado. Foram usados denominadores populacionais do IBGE/SIDRA (tabela 6579, Censo 2022
e interpolação para anos sem estimativa oficial), auditados quanto a cobertura e
consistência. As taxas de internação usaram a população residente; as taxas de
mortalidade usaram o município de residência do óbito.

### Variáveis

Foram examinadas as variáveis de perfil (sexo, idade e faixa etária, raça/cor, com
incompletude explicitada, escolaridade, caráter da internação e subtipo CID-10), os
desfechos assistenciais (mortalidade hospitalar no SIH, dias de permanência e valor
total) e as variáveis de organização territorial (município e região de residência versus
internação, e estabelecimento identificado pelo CNES). Valores ausentes foram mantidos
como ausentes, sem rótulo substituto; quando a fonte usa códigos de "sem informação" ou
"ignorado", esses códigos também foram tratados como ausentes. Cada modelo usou os casos
completos das variáveis que emprega, e o número de observações de cada modelo foi
reportado. As comparações de variância foram feitas contra o modelo base reajustado na
mesma amostra. Campos amplamente disponíveis mostraram-se inutilizáveis: INFEHOSP está
integralmente vazio, CID_ASSO contém apenas 0000, INSTRU é constante em 222.831 de
222.832 registros e os diagnósticos secundários cobrem no máximo 17% dos registros.

### Análise estatística

Foram empregadas estatística descritiva, taxas por 100.000 habitantes e padronização
etária direta pelo método direto, usando a estrutura etária do Rio de Janeiro no Censo
2022 como referência (IBGE/SIDRA), para separar o efeito da composição etária regional.

A tendência temporal foi avaliada pelo teste não paramétrico de **Mann-Kendall**, com tau
de Kendall, e pela **inclinação de Sen** com intervalo de confiança de 95%. Como a série
tem apenas 11 pontos anuais (2014–2024), o poder do teste é limitado; por isso, a leitura
prioriza a magnitude da inclinação e sua incerteza, e não apenas o p-valor. A proporção
anual de óbito hospitalar foi avaliada pelo teste de tendência de **Cochran-Armitage**.

Diferenças de permanência e custo entre regiões e subtipos foram testadas por
**Kruskal-Wallis**, sem pós-hoc, com medianas, intervalos interquartis e tamanhos de
efeito. Associações categóricas foram testadas por **qui-quadrado de Pearson** (com
correção de Yates em tabelas 2×2). Como o n é muito grande, o p-valor isolado pode
detectar diferenças triviais; por isso, reportou-se também o **V de Cramér** com IC95%
bootstrap (2.000 reamostragens multinomiais), que expressa a magnitude da associação.
Correlações entre indicadores hospitalares foram estimadas por **Spearman**.

Para a mortalidade intra-hospitalar foi ajustado um modelo logístico multinível com
intercepto aleatório por estabelecimento, tendo como efeitos fixos idade padronizada,
sexo, subtipo diagnóstico, caráter da internação, uso de UTI, fluxo intermunicipal e
região de saúde de residência. Os coeficientes foram testados por **Wald** e apresentados
como OR com IC95%; aplicou-se a correção de **Benjamini-Hochberg (FDR)** aos 19
coeficientes, com famílias global, de paciente e de região. Interações pré-especificadas
(sexo × faixa de idade e subtipo × UTI) foram avaliadas por **teste de razão de
verossimilhança (LRT, χ²)**, e modelos alternativos foram comparados por AIC.

O ajuste usou glmmTMB com aproximação de Laplace, conferida contra lme4 e contra
quadratura de Gauss-Hermite. A heterogeneidade entre hospitais foi resumida pelo
coeficiente de correlação intraclasse, VPC = σ²/(σ²+π²/3), e pela median odds ratio,
MOR = exp(√(2σ²)·Φ⁻¹(0,75)), com IC95% de Wald. A discriminação foi medida pela área sob
a curva ROC. A calibração foi avaliada pelo **intercepto e pela inclinação de uma
regressão logística dos desfechos observados sobre os previstos**, com IC95%. O teste de
**Hosmer-Lemeshow** foi calculado em decis de risco apenas como diagnóstico descritivo:
com n da ordem de 222 mil, ele tem poder excessivo e rejeita quase qualquer modelo, não
sendo usado como critério de adequação.

O uso de UTI foi tratado de forma específica. Como o registro varia de 11,1% a 31,3%
entre regiões, cresce de 10,4% (2014) para 20,9% (2024) e é zero em 79 dos 168
estabelecimentos com volume relevante, a variável combina gravidade do paciente,
capacidade instalada e posição na rede. Por isso, o efeito foi separado em componente
intra-hospitalar e contextual (decomposição de Mundlak), e o modelo sem a variável foi
reportado como sensibilidade. A heterogeneidade foi representada em gráfico de funil com
limites ajustados pela variância entre hospitais. Adotou-se nível de significância de
0,05, com a ressalva da correção de FDR. Não foram feitas afirmações causais.

Análises de sensibilidade adicionais verificaram a robustez das conclusões: exclusão da
categoria I64, restrição a hospitais com volume mínimo de óbitos, exclusão da UTI e
decomposição de Mundlak, modelagem da idade por spline e por categorias, padronização
etária direta e inclusão de ano, volume hospitalar e interação região × ano no GLMM. Em
todos os cenários a heterogeneidade hospitalar permaneceu e a direção dos achados não se
alterou.

Uma auditoria de 84 verificações de consistência precedeu a interpretação, cobrindo a
coerência interna dos registros brutos, o recorte por CID, a coorte analítica, a
triangulação SIH e SIM, as fórmulas das tabelas e a higiene do repositório. Todas as 84
verificações foram concluídas com resultado aprovado e nenhum erro; a competência de
dezembro de 2025, ainda não publicada pelo DATASUS, não é utilizada na análise e não
afeta a janela de 2014 a 2024.

### Proveniência, FAIR e auditabilidade

A proveniência foi registrada desde a aquisição até a modelagem: fontes, datas de acesso, versões de pacotes, filtros de CID, chave de deduplicação, especificação dos modelos e versões do ambiente computacional. O dicionário de variáveis, os scripts, o manifesto SHA-256 e os logs de auditoria permitem reconstruir e verificar cada etapa. O conjunto adota práticas alinhadas aos princípios FAIR <sup>10</sup>: metadados e identificador versionado (Findable), dados públicos e código aberto (Accessible), códigos CID-10 e IBGE em formatos abertos (Interoperable) e scripts com manifesto para reuso (Reusable). As lacunas são declaradas: não há DOI persistente nesta versão e a disponibilidade depende do repositório público. O repositório é um compêndio de dados, metadados e código, não um preprint.

### Software e disponibilidade de dados

As análises foram conduzidas em R 4.6.1 e em Python 3.14.5. No R, a aquisição dos microdados públicos do SIH-RD/SUS e do SIM foi feita com o pacote microdatasus 2.5.0; a leitura, a filtragem por CID-10, a recodificação e a agregação dos registros, com data.table 1.18.4; o modelo misto logístico de mortalidade intra-hospitalar, com intercepto aleatório por estabelecimento, foi ajustado com glmmTMB 1.1.15.2 e reajustado com lme4 2.0.1 como conferência de robustez; a decomposição da variância, o coeficiente de correlação intraclasse e o R² de Nakagawa foram obtidos com performance 0.16.0; os termos não lineares de idade, com splines 4.6.1; os testes de tendência de Mann-Kendall, a inclinação de Sen e o teste de proporções de Cochran-Armitage, com trend 1.1.7; a área sob a curva ROC, com pROC 1.19.0.1; o V de Cramér com IC95% bootstrap foi calculado com funções próprias em R; e a construção das figuras empregou ggplot2 4.0.3, viridisLite 0.4.3, scales 1.4.0, patchwork 1.3.2 e ragg 1.5.2, este último para a gravação em PNG e JPEG a 300 dpi com acentuação. A malha municipal do IBGE/IPEA foi obtida com geobr 2.0.1 e manipulada com sf 1.1.3 e dplyr 1.2.1. Os scripts em Python apoiaram a consolidação independente dos microdados e o recálculo dos indicadores, com pandas 2.3.3 e numpy 2.4.6 (manipulação vetorial), pyreadr (leitura dos arquivos .rds), scipy 1.16.3 e pymannkendall 1.4.3 (testes estatísticos e tendência de Mann-Kendall), matplotlib 3.11.0 (figuras) e python-docx 1.2.0 (geração do manuscrito em Word).

Os microdados brutos são públicos (SIH-RD/SUS e SIM,
DATASUS), acessados em 3 de outubro de 2026; os denominadores populacionais (IBGE/SIDRA) e
a série do IPCA foram acessados em setembro de 2025. Os recortes por CID (SIH: I60 a I69
mais G45/G46; SIM: I60 a I69 mais G45/G46; residentes no Rio de Janeiro; 2014 a 2024), o
dicionário de variáveis, as tabelas e as figuras estão disponíveis no repositório do
projeto (https://github.com/santosry/gatilhos_ambientais_e_vasculares). Os
arquivos .rds brutos e as bases pesadas não são versionados por tamanho, e os scripts
estão em 02_scripts/.

### Ética

Dados secundários, agregados e anonimizados de domínio público (Resolução CNS 510/2016,
com dispensa de apreciação por Comitê de Ética em Pesquisa), em conformidade com a Lei
Geral de Proteção de Dados Pessoais. A concepção, a análise, a interpretação e a redação
final são de responsabilidade dos autores.

## RESULTADOS

Foram analisadas 222.832 internações por DCV em residentes do Rio de Janeiro entre 2014 e
2024, das quais 42.426 terminaram em óbito (19,04%). A mediana de idade foi de 67 anos e
51,4% dos pacientes eram homens; 87,6% das internações tiveram caráter de urgência. A composição diagnóstica foi: AVC não especificado (I64) em 60,2% dos casos, infarto cerebral (I63) em 6,3%, sequelas (I69) em 10,3% e hemorrágicos (I60 a I62) em 11,7%. A inclusão dos blocos G45/G46 acrescentou 19.070 internações (8,6%) e 2.138 óbitos, com 839 internações no G46 (Tabela 1).

**Tabela 1.** Perfil das internações por doenças cerebrovasculares segundo macrorregião de
residência. Rio de Janeiro, 2014–2024.

| Macrorregião | Internações | Óbito hospitalar (%) | Permanência mediana (dias) | Custo mediano (R$) | Idade mediana (anos) | Sexo masculino (%) |
|---|---:|---:|---:|---:|---:|---:|
| Metropolitana | 131.487 | 22,55 | 5 | 706,09 | 66 | 50,67 |
| Centro-Sul | 61.818 | 13,35 | 7 | 723,90 | 68 | 52,45 |
| Norte e Noroeste | 29.527 | 15,31 | 5 | 741,21 | 66 | 52,14 |

Fonte: SIH-RD/SUS (microdatasus), residentes no Rio de Janeiro, I60 a I69 e G45/G46.
Valores de custo em reais correntes.


A taxa de internação cresceu de 105,90 para 136,79 por 100.000 habitantes entre 2014 e
2024 (Mann-Kendall tau=+0,709; p=0,0031; inclinação de Sen +3,09/100.000 por ano, IC95% +0,94 a +5,64). No mesmo
intervalo, a mortalidade populacional por causa básica permaneceu estável, de 58,47 para 58,38 por
100.000 (tau=+0,127; p=0,640; Sen +0,13/100.000 por ano, IC95% −0,68 a +0,77), e a letalidade hospitalar apresentou leve queda (19,04% no conjunto; pico de 21,7%
em 2021; Cochran-Armitage p<0,001; Sen −0,15 ponto percentual por ano, IC95% −0,42 a +0,19). Apesar do p muito pequeno, a inclinação de Sen da letalidade tem IC que atravessa zero, o que é compatível com tendência de pequena magnitude. Após padronização etária direta, o padrão se
manteve (internação de 105,9 para 136,8/100.000; mortalidade de 58,2 para 58,3/100.000),
mas a ordenação regional foi alterada: a Baía da Ilha Grande subiu de 56,6 para 70,2/100.000 entre 2014 e 2024, enquanto o Noroeste caiu de 65,2 para 49,4/100.000 (Figura 1A).

**Figura 1.** Internação por doenças cerebrovasculares no Rio de Janeiro. (A) Taxa de internação e letalidade hospitalar, 2014–2024. (B) Taxa de internação por região de saúde em 2024, por 100.000 habitantes.

`06_figuras/manuscrito/figura1_taxa_internacao_mapa.jpg`

Fonte: SIH-RD/SUS (microdatasus), IBGE/SIDRA e malha municipal do geobr (IBGE/IPEA). Em (A), as linhas representam taxas por 100.000 habitantes e percentual de óbito hospitalar em escalas distintas; em (B), a cor representa a taxa de internação por 100.000 habitantes.

Quanto à organização territorial, 18,4% das internações ocorreram fora do município de residência (Figura 1B). O município do Rio de Janeiro concentrou 57.345 internações, seguido de São Gonçalo (16.136), Duque de Caxias (12.824)
e Nova Iguaçu (11.474), e dez estabelecimentos responderam por 34,2% de todas as
internações.  A permanência mediana foi de 6 dias, mas as internações por sequelas (I69)
chegaram a 30 dias. O custo total do período foi de cerca de R$ 440,4 milhões em valores correntes e R$ 576,4 milhões deflacionados para dezembro de 2024, com inflação acumulada de 79,6%<sup>7</sup>, e o custo médio por internação foi maior no Noroeste.

A variância entre estabelecimentos foi de σ² = 0,558, o que corresponde a 14,50% de toda
a variação na chance de morrer entre pacientes internados por DCV relacionada a
diferenças entre hospitais, e não a características individuais (IC95% 11,67–17,86), com MOR de 2,039. O modelo com intercepto aleatório teve AIC de 192.228, contra 198.715
do modelo sem efeito aleatório, diferença de 6.487 pontos para um único parâmetro adicional.

No que diz respeito aos fatores individuais, dos 19 coeficientes testados, 14 permaneceram significativos após a correção de FDR. A idade apresentou OR de 1,470 por aumento de um desvio-padrão (14,9 anos); o uso de UTI, marcador de gravidade e de registro, teve OR de 4,118; o caráter de urgência, OR de 2,279; e o subtipo hemorrágico, OR de 1,262. Associaram-se a menor chance de óbito a oclusão e outras causas (OR 0,337), as sequelas I69 (OR 0,667) e o AIT G45 (OR 0,563). O sexo masculino
não foi significativo (OR 1,017; q=0,192). Após ajuste por todo o perfil do paciente, o Médio
Paraíba apresentou o menor risco de óbito (OR 0,494) e a Metropolitana I, o maior (Tabela 2).

**Tabela 2.** Razões de chance ajustadas da mortalidade intra-hospitalar por doenças
cerebrovasculares. Modelo logístico multinível com intercepto aleatório por
estabelecimento. Rio de Janeiro, 2014–2024.

| Covariável | OR | IC95% | q (FDR) |
|---|---:|---:|---:|
| Idade (+1 DP = 14,9 anos) | 1,470 | 1,451–1,488 | < 1,0 × 10⁻³⁰⁰ |
| Subtipo hemorrágico (I60 a I62) | 1,262 | 1,214–1,312 | 4,48 × 10⁻³¹ |
| Subtipo isquêmico (I63) | 1,131 | 1,075–1,190 | 3,79 × 10⁻⁶ |
| Caráter de urgência | 2,279 | 2,098–2,476 | 7,18 × 10⁻⁸⁴ |
| Uso de UTI* | 4,118 | 3,982–4,257 | < 1,0 × 10⁻³⁰⁰ |
| Fluxo intermunicipal | 0,990 | 0,957–1,024 | 0,566 |
| Médio Paraíba (vs. Metropolitana I) | 0,494 | 0,438–0,557 | 1,43 × 10⁻³⁰ |

Fonte: elaboração própria. Referências: subtipo = I64; sexo = feminino; caráter =
eletiva; região = Metropolitana I. *OR sem leitura causal (marcador de gravidade e de
registro). n = 222.832 internações; 42.426 óbitos; 222 estabelecimentos.

A estimativa do componente hospitalar variou conforme as variáveis incluídas. Quando o
uso de UTI foi retirado, o ICC subiu para 17,59%; quando a UTI entrou, caiu para 14,50%.
Quando se acrescentaram os blocos disponíveis (raça/cor, natureza jurídica e
complexidade do procedimento), o ICC caiu de 14,71% para 11,83%, e esses blocos explicaram 22,2% da heterogeneidade (Tabela 3).

**Tabela 3.** Efeito da inclusão de blocos de variáveis sobre a heterogeneidade entre
hospitais (VPC/ICC), na mesma amostra de cada modelo. Rio de Janeiro, 2014–2024.

| Modelo | n | VPC/ICC base (%) | VPC/ICC modelo (%) | Δ ICC (p.p.) | Variância hospitalar explicada (%) |
|---|---:|---:|---:|---:|---:|
| M0, principal | 222.832 | 14,50 | 14,50 | – | – |
| M1, mais raça/cor | 171.157 | 14,71 | 14,72 | +0,01 | 0,0 |
| M2, mais natureza jurídica | 222.832 | 14,50 | 12,72 | −1,78 | 14,1 |
| M3, mais complexidade | 222.832 | 14,50 | 12,33 | −2,17 | 17,0 |
| M4, completo | 171.157 | 14,71 | 11,83 | −2,88 | 22,2 |

Fonte: elaboração própria (glmmTMB). A comparação é feita contra o modelo base
reajustado na mesma amostra de cada especificação.

Quanto à heterogeneidade entre serviços, dos 178 estabelecimentos com ao menos cinco óbitos esperados, limites de controle
ingênuos classificariam 82 como atípicos. Ao acomodar a variabilidade real entre
serviços, apenas 4 permaneceram fora dos limites (Figura 2). O registro de UTI é estruturalmente
heterogêneo: zero em 79 dos 168 estabelecimentos com volume relevante (47,0%), variando
de 0% a 37,5% entre o P10 e o P90 e crescendo de 10,4% (2014) para 20,9% (2024). Hospitais com
registro alto de UTI atenderam 19,6% de casos hemorrágicos, contra 1,7% nos que não registram,
e tiveram mortalidade de 22,5%, contra 11,0%. A decomposição de Mundlak mostrou que os
dois componentes são independentes e significativos (intra-hospitalar OR 4,118;
contextual OR 3,964).  Em 18 cenários alternativos, o ICC ficou entre 11,4% e 18,8%: sem UTI, 17,59%; excluindo a categoria I64, 18,81%; restrito a hospitais com dez ou mais óbitos, 11,44%; e apenas o bloco G45/G46, 16,14%. A conferência
entre motores mostrou concordância de 0,04% na variância hospitalar entre glmmTMB e lme4,
e a quadratura de Gauss-Hermite alterou os OR em no máximo 0,14%.

**Figura 2.** Heterogeneidade da letalidade intra-hospitalar entre estabelecimentos:
gráfico de funil com limites ajustados pela variabilidade real entre serviços. Rio de
Janeiro, 2014–2024.

`06_figuras/manuscrito/figura2_funnel_hospitais.jpg`

Fonte: elaboração própria. Limites de Poisson ingênuos classificariam 82 dos 178
estabelecimentos como atípicos; com os limites ajustados, apenas 4 permanecem fora.

Extensões do modelo principal mostraram que o ano e o volume hospitalar são testáveis, mas não alteram a conclusão principal. Incluir ano melhorou o ajuste (AIC 191.478 contra 192.228; LRT χ²=752,1; gl=1; p<0,001), com OR de 0,948 por ano (IC95% 0,945–0,952), mas elevou o ICC de 14,50% para 16,04%, sugerindo que parte da heterogeneidade hospitalar se expressa como tendências temporais distintas. O volume hospitalar teve efeito pequeno (OR 1,082 por 1.000 internações; IC95% 1,023–1,143; p=0,006; AIC 192.222; ICC 14,01%). No modelo com volume e ano, os OR foram 1,084 e 0,948, respectivamente (AIC 191.473; ICC 15,56%). A interação região × ano não convergiu (código 1) e não foi retida. Entre as interações pré-especificadas, sexo × faixa de idade (LRT χ²=353,1; gl=10; p<0,001; AIC 192.228 → 191.895) e subtipo × UTI (LRT χ²=498,1; gl=6; p<0,001; AIC 192.228 → 191.742) melhoraram o ajuste.


A discriminação do modelo foi moderada: AUC de 0,736 na previsão condicional (com o efeito aleatório de hospital) e de 0,682 na marginal (apenas efeitos fixos). A calibração condicional foi adequada, com intercepto de 0,010 (IC95% −0,010 a 0,031) e inclinação de 1,008 (IC95% 0,994 a 1,022); a marginal teve intercepto de 0,126 (0,098 a 0,153) e inclinação de 0,874 (0,859 a 0,889), como esperado pela desigualdade de Jensen. O Hosmer-Lemeshow foi significativo (p<0,001) em ambas as previsões, mas, com 222.832 internações, esse teste tem poder excessivo e foi tratado apenas como descritivo; a leitura de calibração baseia-se no intercepto e na inclinação.

Várias variáveis apresentaram limitações de preenchimento. INFEHOSP está
integralmente vazio; CID_ASSO contém apenas 0000; NATUREZA tem um único valor; INSTRU
aparece com 0% de ausência e é constante; e os diagnósticos secundários medem completude
de codificação antes de medirem comorbidade, com associação bruta ao óbito não
monotônica. A raça/cor teve 23,2% de ausência, com queda de 24,4% (2014) para 0,0%
(2024), e o grupo sem informação apresentou a maior mortalidade (24,22% contra 17,48%). Em análise ajustada, a raça/cor preta manteve associação discreta
(OR 1,056; IC95% 1,014–1,101), enquanto a parda não (OR 0,972; IC95% 0,939–1,006), e a diferença bruta entre hospitais públicos e empresariais foi OR 0,439 para empresariais.

Para dimensionar a magnitude das associações categóricas, o V de Cramér foi 0,124 (IC95% 0,120–0,128) para região de saúde, 0,158 (0,155–0,162) para CID-3, 0,189 (0,184–0,194) para número de diagnósticos secundários, 0,126 (0,122–0,129) para natureza jurídica, 0,039 (0,035–0,044) para raça/cor e 0,007 (0,003–0,012) para sexo. Assim, associações com p muito pequeno, como sexo e raça/cor, têm magnitude trivial ou pequena; as maiores magnitudes observadas foram para número de diagnósticos secundários e subtipo CID.

## DISCUSSÃO

Este estudo descreve, em 11 anos e com granularidade regional, a carga de DCV e a
organização da assistência no SUS fluminense, e três achados organizam a leitura, embora
sejam apresentados de forma integrada.

A desigualdade territorial é o primeiro deles. As taxas de internação variaram mais de
três vezes entre regiões em 2024 (90,6 a 319,5/100.000) e as taxas de mortalidade
populacional, de 43,8 a 68,9/100.000. Esse gradiente não é explicável apenas por demografia ou por codificação diagnóstica<sup>6</sup> e é coerente com desigualdades persistentes de oferta, acesso e organização em rede<sup>2,3</sup><sup>1,6</sup>. Para a gestão interfederativa, isso desloca a discussão da
doença para o território que a atende, que é exatamente o objeto da regionalização e da
pactuação intergestores.

O segundo achado refere-se à concentração e ao fluxo. Cerca de 34,2% das internações ocorreu
em dez estabelecimentos e 18,4% delas envolveram fluxo intermunicipal, o que indica
dependência de deslocamento para o cuidado cerebrovascular. Nesse olhar, esse padrão é compatível com
a escassez de recursos tempo-dependentes e de leitos especializados fora do polo metropolitano
e pode contribuir para ampliar o tempo porta-agulha e acentuar gradientes de desfecho<sup>2,4,5</sup>. Em termos operacionais, a direção dos fluxos é mais informativa que o volume, pois delimita vazios assistenciais e pode orientar a alocação de leitos e serviços. O Plano
Estadual de Saúde 2024-2027 prevê, entre as ações de regionalização, "implementar a
linha de cuidado do AVC" e "reavaliar a regionalização do serviço", com atuação conjunta
de municípios, Estado, consórcios intermunicipais e hospitais<sup>9</sup> (pág. 446).

O terceiro achado refere-se ao componente hospitalar. Cerca de um sétimo da variação da letalidade intra-hospitalar está relacionada ao
estabelecimento. Isso não significa que a maioria dos hospitais tenha desempenho ruim,
pois o gráfico de funil mostra que quase toda a variação é sistêmica e que apenas 4 dos
178 serviços permaneceram atípicos após ajuste. Posto isso, o desfecho está associado, em parte, ao hospital em que o paciente é internado. Como cerca de 22% dessa diferença é
explicada por características observáveis e o restante permanece sem explicação,
a hipótese mais plausível é a de diferenças de estrutura, processo e qualidade não
capturadas pelos dados administrativos. Portanto, para a RAS, o resultado sugere a necessidade de padronização de protocolos, centrais de regulação e qualificação do cuidado tempo-dependente, e não de ranqueamento simplista de serviços. A permanência de 30 dias nas internações por
sequelas (I69) e o gradiente de custo entre regiões completam o quadro e apontam para a
necessidade de reabilitação e de linha de cuidado pós-AVC<sup>4,7</sup>.

No que se refere ao apoio institucional e à gestão interfederativa, a associação parcial da letalidade com o hospital tem consequência prática para o apoiador institucional. Como a heterogeneidade não se concentra em poucos serviços atípicos, a resposta de gestão é coletiva e cooperativa, com protocolos únicos para o AVC, centrais de regulação que considerem o tempo porta-agulha, pactuação de referências entre regiões e qualificação continuada das equipes <sup>2,4</sup>. A concentração territorial da assistência, já visível nos fluxos e no funil hospitalar, é o objeto concreto dessa pactuação, e o apoiador atua na costura entre municípios, Estado e serviços, usando os indicadores aqui produzidos como linguagem comum na pactuação intergestores e no planejamento regional integrado <sup>2,4</sup>. Sem esse arranjo, o risco é transformar diferenças estruturais em ranqueamento punitivo de serviços, o que o gráfico de funil explicitamente desaconselha.

Do ponto de vista da gestão da informação e da Reforma Sanitária Digital, os achados sugerem que o uso efetivo dos dados já produzidos pelo SUS é tão importante quanto a criação de novos sistemas <sup>3,8,9</sup>. SIH, SIM e CNES, quando tratados com denominadores adequados, padronização etária, modelos multiníveis e correção para múltiplas comparações, produzem indicadores que podem servir como linguagem comum na pactuação intergestores e no planejamento regional integrado. A proveniência dos dados, o dicionário, os scripts, o manifesto SHA-256 e as 84 verificações de consistência permitem auditoria e reuso <sup>10</sup>.

Quanto às limitações, o delineamento ecológico impede inferência individual ou causal, e não houve vinculação individual entre as bases. Os dados foram coletados para fins administrativos e de faturamento, não para responder à pergunta deste estudo, de modo que sub-registro, erro de codificação e variação de prática entre serviços limitam a mensuração de exposições e desfechos <sup>6,8,9</sup>. A elevada proporção de I64 (60,2%) limita a comparação por subtipo; ainda assim, a sensibilidade que exclui essa categoria manteve a heterogeneidade hospitalar (ICC 18,81%; MOR 2,299). A padronização etária direta foi aplicada como análise de sensibilidade e preservou a direção dos resultados. A escolaridade é inválida para análise e a raça/cor apresenta ausência informativa; os diagnósticos secundários não permitem ajuste por comorbidade. O uso de UTI combina gravidade, capacidade e posição na rede, de modo que o ICC deve ser lido como faixa (14,50% a 17,59%) e não como valor único. Não foi possível incorporar variáveis de estrutura e processo, como ensino e habilitações; o volume hospitalar pôde ser testado, mas explicou pouco da heterogeneidade, e a inclusão do ano elevou o ICC para 16,04%, indicando que tendências temporais distintas entre serviços também compõem essa variação. Assim, a natureza da variação hospitalar residual, cerca de três quartos, não é identificável com os dados disponíveis. A análise de fluxos é descritiva e não permite inferir barreiras individuais de acesso nem causalidade. Os custos foram deflacionados pelo IPCA e também apresentados em valores correntes; a magnitude absoluta é sensível ao índice escolhido, ainda que o padrão regional seja descritivo. Por fim, o mapa é apresentado por região de saúde (nove unidades), de modo que a heterogeneidade intramunicipal não é visível, e a análise territorial baseou-se em agregados regionais e em matrizes de fluxo. Do ponto de vista inferencial, o tamanho da amostra impõe cautela. Com 222.832 internações, o qui-quadrado detecta diferenças triviais: sexo e raça/cor tiveram p muito pequeno, mas V de Cramér de 0,007 e 0,039, respectivamente, enquanto as maiores magnitudes ficaram com número de diagnósticos secundários (0,189) e subtipo CID (0,158). A série temporal tem apenas 11 pontos anuais; por isso, a inclinação de Sen e seu IC95% foram reportados ao lado de tau e p, e a tendência da letalidade, embora significativa pelo teste de Cochran-Armitage, tem IC da inclinação que atravessa zero. No modelo multinível, o teste de Hosmer-Lemeshow não foi usado como critério de adequação, pois com este n ele rejeita quase qualquer modelo; a calibração foi lida pelo intercepto e pela inclinação, que não dependem de um ponto de corte de p. Essas escolhas não eliminam o risco de sobreinterpretação, mas separam significância estatística de relevância prática.

Os resultados devem ser interpretados como associações ecológicas.

## CONCLUSÃO

As internações por DCV no Rio de Janeiro cresceram de 105,90 para 136,79/100.000 entre
2014 e 2024, com heterogeneidade regional expressiva de taxas, mortalidade, permanência e
custo. A mortalidade populacional permaneceu estável no mesmo período (58,47 para 58,38/100.000),
o desenho ecológico não permite atribuir essa estabilidade a mudanças de acesso ou sobrevivência. A concentração de 34,2% dos casos em dez estabelecimentos e o fluxo
intermunicipal de 18,4% indicam a necessidade de expandir a RAS para o cuidado
cerebrovascular tempo-dependente além do polo metropolitano.

Cerca de 14,50% da variação da letalidade intra-hospitalar está relacionada a diferenças
entre hospitais (IC95% 11,67–17,86; MOR 2,039). Cerca de 22% dessa variação é explicada por
características observáveis, e o restante permanece sem explicação
observável. Como a heterogeneidade não se concentra em poucos serviços atípicos, a resposta de gestão é coletiva, com padronização, regulação e qualificação, e não punitiva. Os achados oferecem
evidências territorializadas para o planejamento regional, a pactuação intergestores e a
organização da RAS no Rio de Janeiro.

---

## REFERÊNCIAS

1. Oliveira GMM, Brant LCC, Polanczyk CA, Malta DC, Biolo A, Nascimento BR, et al. Estatística Cardiovascular – Brasil 2023. Arq Bras Cardiol. 2024;121(2):e20240079. doi:10.36660/abc.20240079
2. Chaves LA, Andrade EIG, Santos AF. Configuration of Health Care Networks in the SUS: analysis based on primary and hospital care components. Cien Saude Colet. 2024;29(6):e18392022. doi:10.1590/1413-81232024296.18392022
3. Damaceno AN. Redes de Atenção à Saúde e a saúde digital: integração ou nova fragmentação? Physis. 2026;36(3):e360308. doi:10.1590/S0103-733120263603208pt
4. Brandão PC, Lanzoni GMM, Pinto ICM. Rede de atenção às urgências e emergências: atendimento ao acidente vascular cerebral. Acta Paul Enferm. 2023;36:eAPE00061. doi:10.37689/acta-ape/2023ao00061
5. Noll G, Schuh AFS, Valler L, Almeida AG, Brondani R, Martins MCO, et al. Improving stroke outcomes through progressive implementation of stroke unit care in Brazil: a longitudinal observational study. Front Stroke. 2026;5:1825941. doi:10.3389/fstro.2026.1825941
6. Carvalho LF. Códigos garbage como causa básica de óbito: estudo transversal, estado do Rio de Janeiro, 1998-2023. Epidemiol Serv Saude. 2026;35:e20251137. doi:10.1590/S2237-96222026v35e20251137.en
7. Bigoni A, Fahham L, Pereira ACPR, Oliveira IAG. Costs related to atherosclerotic cardiovascular disease in Brazil: analysis from the perspective of the society. BMC Health Serv Res. 2026;26(1):689. doi:10.1186/s12913-026-14315-6
8. Manassi Panitz L, Rodrigues W. Potencialidades e limitações do Sistema de Informações Hospitalares do Sistema Único de Saúde (SIH/SUS): revisão integrativa. DESAFIOS. 2024;11(8). doi:10.20873/dggp_2024_11_1
9. Emerson SD, McLinden T, Sereda P, Yonkman AM, Trigg J, Peterson S, et al. Secondary use of routinely collected administrative health data for epidemiologic research: answering research questions using data collected for a different purpose. Int J Popul Data Sci. 2024;9(1):2407. doi:10.23889/ijpds.v9i1.2407
10. Veiga VSO, Henning PC, Príncipe P, Santos LOBS. Um panorama dos princípios de dados FAIR: teoria, práticas e serviços. Inf Inf. 2024;29(4):267-82. doi:10.5433/1981-8920.2024v29n4p267
