# Proveniência e auditabilidade — Frente 02

**Projeto:** Gatilhos ambientais e doenças cardiovasculares e cerebrovasculares no Rio de Janeiro  
**Frente:** 02_DLNMs_RJ_cardiovascular  
**Versão:** 1.0.0  
**Data de referência:** 30/11/2026  
**Pipeline de modelagem:** commit `fdd2c42046a38f08058705328b93816e136bcd3b`  
**Documentação e relatório:** versão de 30/11/2026, com hashes no manifesto  
**Semente:** 20260619

---

## 1. Objetivo

Documentar a cadeia de proveniência, os controles de integridade e os limites de auditabilidade da Frente 02, de modo que qualquer resultado do manuscrito possa ser rastreado até uma fonte, um script, um modelo e uma tabela.

---

## 2. Cadeia de proveniência

| Etapa | Entrada | Script ou ação | Saída | Evidência |
|---|---|---|---|---|
| Extração SIH/SIM | Microdados públicos DATASUS | Extração e agregação documentadas na Frente 01 | Eventos diários por município | `01_dados/intermediarios/`; `04_auditoria/qualidade_arquivos_brutos.csv` |
| Clima | INMET | Agregação diária por macrorregião | `temp_med`, `temp_min`, `temp_max`, `ur_med` | `04_auditoria/auditoria_clima_macro.csv` |
| População | IBGE/SIDRA e Censo 2022 | Agregação municipal e anual | `populacao_macrorregiao_ano` | `04_auditoria/auditoria_populacao_offset.csv` |
| PM2,5 | VIGIAR/MonitorAr | Série mensal por macrorregião | `pm25_macro_mensal.csv` | `12_baixar_pm25_vigiar.R`; `04_auditoria/pm25_fonte.csv` |
| Base analítica | Fontes anteriores | `03_construir_base_analitica.R` | 52.596 linhas; 9 macrorregiões × 5.844 dias | `11_validar_benchmark.R` |
| Modelos | Base analítica | `04_ajustar_dlnm.R` | 250 modelos cardio e 90 cerebro | `03_resultados/modelos/`; logs |
| Sensibilidade | Modelos | `05_sensibilidade.R`, `05b_sensibilidade_fdr.R`, `13_sensibilidade_pm25.R`, `14_pm25_tres_formas.R` | Tabelas de sensibilidade | `03_resultados/tabelas/sensibilidade_*` |
| Priorização | Modelos | `06_priorizacao.R` | 35 cardio e 12 cerebro com FDR < 0,05 | `priorizacao_resumo_categorias.csv` |
| Comparação | Bases cardio e cerebro | `07_comparar_cerebrovascular.R`, `08_comparacao_interacao.R`, `08b_sintese_comparacao.R` | 126 contrastes; 90 testes de interação | `comparacao_*` |
| Figuras e relatório | Resultados | `09_gerar_figuras.R`, `10_relatorio_tecnico.R` | 5 figuras e relatório técnico | `03_resultados/figuras/`, `03_resultados/relatorios/` |
| Validação | Artefatos | `11_validar_benchmark.R` | 35/35 verificações aprovadas | `04_auditoria/validacao_benchmark.csv` |

---

## 3. Integridade e reprodutibilidade

- **Manifesto SHA-256:** `04_auditoria/manifest_sha256.csv`, com 70 arquivos analíticos e produtos.
- **Manifesto com caminhos relativos:** `04_auditoria/manifest_sha256_relativo.csv`, com os mesmos 70 arquivos e caminhos relativos à raiz do repositório.
- **Manifesto portátil do manuscrito:** `Revista Brasileira de Epidemiologia/manifest_artefatos_sha256.csv`, com caminhos relativos.
- **Verificação:** os 70 arquivos do manifesto relativo foram conferidos e todos os hashes coincidem.
- **Validação:** 35/35 verificações aprovadas, incluindo refit de modelo, contagens, intervalos, datas, ausência de NA nos preditores e consistência estrutural.
- **Ambiente:** R 4.6.1; dlnm 2.4.10; MASS 7.3.66; sandwich 3.1.3; mgcv 1.9.4. Registro completo em `04_auditoria/sessionInfo.txt` e `04_auditoria/versoes_pacotes.csv`.
- **Semente:** 20260619.
- **Logs:** `03_resultados/logs/`.

### Ordem de execução

```bash
cd 02_DLNMs_RJ_cardiovascular
Rscript 02_scripts/02_auditar_dados.R
Rscript 02_scripts/03_construir_base_analitica.R
Rscript 02_scripts/04_ajustar_dlnm.R cardio
Rscript 02_scripts/04_ajustar_dlnm.R cerebro
Rscript 02_scripts/05_sensibilidade.R
Rscript 02_scripts/05b_sensibilidade_fdr.R
Rscript 02_scripts/06_priorizacao.R
Rscript 02_scripts/07_comparar_cerebrovascular.R
Rscript 02_scripts/08_comparacao_interacao.R
Rscript 02_scripts/08b_sintese_comparacao.R
Rscript 02_scripts/09_gerar_figuras.R
Rscript 02_scripts/10_relatorio_tecnico.R
Rscript 02_scripts/12_baixar_pm25_vigiar.R
Rscript 02_scripts/13_sensibilidade_pm25.R
Rscript 02_scripts/14_pm25_tres_formas.R
Rscript 02_scripts/11_validar_benchmark.R
```

---

## 4. Limites de auditabilidade

1. O manifesto original usa caminhos absolutos; há uma versão com caminhos relativos e um manifesto portátil do manuscrito.
2. Os dados brutos volumosos não são redistribuídos; novas extrações podem diferir se as fontes forem atualizadas.
3. O estudo não tem pré-registro formal.
4. Não há DOI persistente na versão atual; o identificador é o commit.
5. Não há contêiner reprodutível nem revisão independente de código.
6. A base agregada por macrorregião impede análises por sexo, idade, raça/cor e escolaridade.

---

## 5. FAIR

| Princípio | Implementação | Evidência |
|---|---|---|
| Findable | Título, autoria, ORCID, palavras-chave, versão, repositório, `CITATION.cff`, `datapackage.json` e citação do conjunto de dados | `README.md`, `CITATION.cff`, `datapackage.json` |
| Accessible | Repositório público, fontes públicas, condições de acesso e ética documentadas | `README.md`, `FAIR.md`, `LICENSE` |
| Interoperable | CSV/RDS, UTF-8, ISO 8601, CID-10, códigos IBGE, unidades explícitas, dicionário | `DICIONARIO_DADOS.md`, `datapackage.json` |
| Reusable | Licença MIT, scripts, semente, manifesto SHA-256, validação, logs e relatório técnico | `LICENSE`, `02_scripts/`, `04_auditoria/`, `03_resultados/relatorios/` |

**Lacunas:** ausência de DOI persistente e de ambiente empacotado. Essas lacunas estão declaradas e não são apresentadas como conformidade plena.

---

## 6. Contato

**Ryan de Paulo Santos** — ryan.paulo@gsuite.iff.edu.br
