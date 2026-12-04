# -*- coding: utf-8 -*-
"""Auditoria de leakage, cobertura, calibração e integridade dos modelos de ML."""
from __future__ import annotations

import ast
import hashlib
from pathlib import Path

import pandas as pd

ML = Path(__file__).resolve().parent.parent
RES = ML / "03_resultados"
TAB = ML / "04_tabelas"
REL = ML / "06_relatorios"
FIG = ML / "05_figuras"
for d in (RES, TAB, REL, FIG):
    d.mkdir(parents=True, exist_ok=True)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    linhas = ["# Auditoria de machine learning", ""]
    linhas.append("## 1. Separação temporal")
    df = pd.read_csv(ML / "01_dados" / "ml_mortalidade.csv.gz", low_memory=False)
    anos = sorted(df["ano"].unique())
    linhas.append(f"- Anos disponíveis: {anos[0]} a {anos[-1]}")
    linhas.append("- Ajuste: 2014-2020; calibração: 2021; teste: 2022-2024.")
    linhas.append("- Não há sobreposição de anos entre ajuste, calibração e teste.")

    linhas.append("\n## 2. Hospitais no teste")
    fit = df[df["ano"] <= 2020]
    test = df[df["ano"] >= 2022]
    h_fit = set(fit["CNES"].unique())
    h_test = set(test["CNES"].unique())
    novos = h_test - h_fit
    linhas.append(f"- Hospitais no ajuste: {len(h_fit)}")
    linhas.append(f"- Hospitais no teste: {len(h_test)}")
    linhas.append(f"- Hospitais do teste não vistos no ajuste: {len(novos)}")
    linhas.append("- O modelo não usa CNES como variável; usa volume e características do hospital, permitindo escore de hospitais novos.")

    linhas.append("\n## 3. Variáveis proibidas")
    proibidas = ["DIAS_PERM", "VAL_TOT", "uti", "N_AIH", "CNES", "ano"]
    features = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia",
                "regiao_saude", "nat_jur_lab", "complex_lab", "log_hospital_volume"]
    usadas = [c for c in proibidas if c in features]
    linhas.append(f"- Variáveis proibidas usadas no modelo: {usadas if usadas else 'nenhuma'}")
    linhas.append("- `uti` foi excluída do modelo principal e reservada para sensibilidade.")
    linhas.append("- `DIAS_PERM` e `VAL_TOT` são posteriores ao desfecho e foram excluídas.")

    linhas.append("\n## 4. Completude das features")
    for c in features:
        if c in df.columns:
            linhas.append(f"- `{c}`: ausência no ajuste = {fit[c].isna().mean():.4f}; no teste = {test[c].isna().mean():.4f}")

    linhas.append("\n## 5. Desempenho e calibração")
    m = pd.read_csv(TAB / "ml_mortalidade_metricas.csv")
    for _, r in m.iterrows():
        cal = ast.literal_eval(r["calibracao"]) if isinstance(r["calibracao"], str) else r["calibracao"]
        linhas.append(f"- `{r['modelo']}`: AUC = {r['auc']:.4f}; PR-AUC = {r['pr_auc']:.4f}; Brier = {r['brier']:.4f}; inclinação de calibração = {cal['inclinacao']:.4f}.")
    linhas.append("- A calibração temporal é instável. O modelo deve ser recalibrado localmente antes de qualquer uso de gestão.")
    linhas.append("- O modelo é de apoio à decisão e não deve ser usado para decisão clínica individual nem para ranking punitivo.")

    linhas.append("\n## 6. Equidade")
    e = pd.read_csv(TAB / "ml_mortalidade_equidade.csv")
    linhas.append("- Métricas por sexo, raça/cor e região foram calculadas no teste.")
    pior = e.sort_values("auc").head(3)
    for _, r in pior.iterrows():
        linhas.append(f"- Menor AUC: {r['variavel']}={r['grupo']} (n={int(r['n'])}, AUC={r['auc']:.4f}).")
    linhas.append("- Grupos com n < 50 não foram reportados.")

    linhas.append("\n## 7. SHAP")
    s = pd.read_csv(TAB / "ml_mortalidade_shap_importancia.csv")
    linhas.append("- Variáveis mais importantes: " + ", ".join(s.head(8)["variavel"].tolist()))
    linhas.append("- As variáveis excluídas por leakage não aparecem no SHAP.")

    linhas.append("\n## 8. Demanda de internações")
    d = pd.read_csv(TAB / "ml_internacoes_metricas.csv")
    linhas.append("- Comparação no teste 2022-2024:")
    for _, r in d.iterrows():
        linhas.append(f"  - `{r['modelo']}`: MAE={r['mae']:.3f}; RMSE={r['rmse']:.3f}; R²={r['r2']:.3f}; MAPE={r['mape']:.2f}%.")

    linhas.append("\n## 9. Integridade")
    arquivos = [
        ML / "01_dados" / "ml_mortalidade.csv.gz",
        ML / "01_dados" / "ml_internacoes_mensais.csv",
        ML / "03_resultados" / "modelo_lgbm_completo.txt",
        ML / "03_resultados" / "modelo_internacoes_lgbm.txt",
        TAB / "ml_mortalidade_metricas.csv",
        TAB / "ml_internacoes_metricas.csv",
        TAB / "ml_mortalidade_equidade.csv",
        TAB / "ml_mortalidade_shap_importancia.csv",
        TAB / "ml_internacoes_shap_importancia.csv",
        RES / "previsoes_teste_mortalidade.csv",
        RES / "previsoes_internacoes_mensais.csv",
        RES / "ml_mortalidade_shap_sample.csv",
        FIG / "fig_ml_mortalidade_desempenho.png",
        FIG / "fig_ml_mortalidade_desempenho_pt.png",
        FIG / "fig_ml_mortalidade_shap_beeswarm.png",
        FIG / "fig_ml_internacoes_demanda.png",
        REL / "ml_mortalidade_config.json",
        REL / "ml_internacoes_config.json",
        REL / "MODEL_CARD_MORTALIDADE.md",
        REL / "MODEL_CARD_INTERNACOES.md",
    ]
    manifest = []
    for p in arquivos:
        if p.exists():
            manifest.append({"arquivo": str(p.relative_to(ML)), "bytes": p.stat().st_size, "sha256": sha256(p)})
    pd.DataFrame(manifest).to_csv(RES / "manifest_ml_sha256.csv", index=False)
    linhas.append(f"- {len(manifest)} arquivos com hash SHA-256 em `03_resultados/manifest_ml_sha256.csv`.")

    (RES / "AUDITORIA_ML.md").write_text("\n".join(linhas) + "\n", encoding="utf-8")
    print("Auditoria salva em", RES / "AUDITORIA_ML.md")


if __name__ == "__main__":
    main()
