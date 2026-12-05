# LEIA-ME (atalho) — Frente 03

> 📖 A documentação completa está em **[`README.md`](README.md)**.
> Este arquivo mantém apenas o atalho e a ordem de execução mais usada.

**Projeto:** morbimortalidade cerebrovascular, RAS e IA no Rio de Janeiro, 2014–2024.
Inclui GLMM logístico multinível, LightGBM + SHAP, validação de transportabilidade,
análise espacial e modelos bayesianos.

## Ordem rápida

### GLMM e análises territoriais

```powershell
$R = "C:\Program Files\R\R-4.6.1\bin\Rscript.exe"

& $R "02_scripts\01_baixar_microdatasus.R"
& $R "02_scripts\02_montar_coorte.R"
& $R "02_scripts\03_tabelas_descritivas.R"
& $R "02_scripts\04_isu_regiao_saude.R"
& $R "02_scripts\05_glmm_principal.R"
& $R "02_scripts\06_glmm_uti.R"
& $R "02_scripts\08_glmm_robustez.R"
& $R "02_scripts\09_conferencia_motores.R"
& $R "02_scripts\10_figuras.R"
```

### IA, validação e Bayesian

```bash
cd 09_machine_learning

python 02_scripts/01_preparar_dados_ml.py
python 02_scripts/02_treinar_mortalidade.py
python 02_scripts/03_treinar_internacoes.py
python 02_scripts/04_auditoria_ml.py

python 02_scripts/17_analise_cnes_sidra_espacial.py
python 02_scripts/19_modelo_30d.py
python 02_scripts/21_conformal.py

Rscript 02_scripts/34_linkage_sih_sim.R
Rscript 02_scripts/36_forecast_demanda.R
Rscript 02_scripts/37_gam_painel.R
Rscript 02_scripts/38_avaliacao_pacotes.R
Rscript 02_scripts/40_bayes_calibracao_inla.R
Rscript 02_scripts/41_bayes_espacial_inla.R
Rscript 02_scripts/42_figura_bayes_painel.R
```

## Referências rápidas

| Item | Caminho |
|---|---|
| Documentação completa | [`README.md`](README.md) |
| Pipeline de IA | [`09_machine_learning/README.md`](09_machine_learning/README.md) |
| Relatório CNES/SIDRA/espacial/Bayes | [`09_machine_learning/06_relatorios/RELATORIO_CNES_SIDRA_ESPACIAL.md`](09_machine_learning/06_relatorios/RELATORIO_CNES_SIDRA_ESPACIAL.md) |
| Relatório final | [`12_relatorios/RELATORIO_FINAL.md`](12_relatorios/RELATORIO_FINAL.md) |
| Auditorias | [`10_auditoria/`](10_auditoria/) |
| Manuscrito da Frente 03 | [`08_manuscrito/`](08_manuscrito/) |
| Literatura do IV KIC | [`07_literatura/kic_2027/`](07_literatura/kic_2027/) |

> ⚠️ Carregar `glmmTMB` e `lme4` na mesma sessão R encerra o processo; a conferência
> entre motores roda em processo isolado (`09_conferencia_motores.R --worker`).

⬅️ [Voltar ao README do monorepo](../README.md)
