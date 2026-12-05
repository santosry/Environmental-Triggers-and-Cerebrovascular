# -*- coding: utf-8 -*-
"""Modelo de IA para demanda de internações mensais por região de saúde.

- Treino: 2015-2021.
- Teste: 2022-2024.
- Alvo: taxa de internação por 100 mil habitantes (modelo em log1p).
- Baseline: naive sazonal (mesmo mês do ano anterior) e regressão linear.
- IA: LightGBM regressor.
- Explicabilidade: SHAP.
"""
from __future__ import annotations

import json
import platform
import sys
import warnings
from pathlib import Path

import lightgbm as lgb
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import shap
import sklearn
from lightgbm import LGBMRegressor
from sklearn.compose import ColumnTransformer
from sklearn.linear_model import LinearRegression
from sklearn.metrics import mean_absolute_error, mean_squared_error, r2_score
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder

warnings.filterwarnings("ignore")

ML = Path(__file__).resolve().parent.parent
DADOS = ML / "01_dados" / "ml_internacoes_mensais.csv"
RES = ML / "03_resultados"
TAB = ML / "04_tabelas"
FIG = ML / "05_figuras"
REL = ML / "06_relatorios"
for d in (RES, TAB, FIG, REL):
    d.mkdir(parents=True, exist_ok=True)

RANDOM_STATE = 20261203
FEATURES = ["regiao_saude", "mes_sin", "mes_cos", "log_populacao", "hospitais_lag1", "taxa_lag1", "taxa_ma3", "taxa_lag12", "taxa_ma12", "pandemia"]
CAT = ["regiao_saude"]


def metricas(y: np.ndarray, p: np.ndarray) -> dict:
    y = np.asarray(y, dtype=float)
    p = np.asarray(p, dtype=float)
    return {
        "n": int(len(y)),
        "mae": float(mean_absolute_error(y, p)),
        "rmse": float(np.sqrt(mean_squared_error(y, p))),
        "r2": float(r2_score(y, p)),
        "mape": float(np.mean(np.abs((y - p) / np.clip(y, 1e-6, None))) * 100),
    }


def main() -> None:
    df = pd.read_csv(DADOS)
    df["ano_mes"] = pd.to_datetime(df["ano_mes"])
    df["regiao_saude"] = df["regiao_saude"].astype("category")
    df = df.sort_values(["regiao_saude", "ano_mes"]).reset_index(drop=True)

    # Naive sazonal: mesmo mês do ano anterior.
    df["taxa_naive"] = df.groupby("regiao_saude")["taxa_internacao"].shift(12)

    treino = df[(df["ano"] >= 2015) & (df["ano"] <= 2021)].copy()
    teste = df[(df["ano"] >= 2022) & (df["ano"] <= 2024)].copy()
    y_treino = treino["log_taxa"].values
    y_teste = teste["taxa_internacao"].values

    # Regressão linear baseline
    pre = ColumnTransformer(
        [("cat", OneHotEncoder(handle_unknown="ignore"), CAT)],
        remainder="passthrough",
    )
    lin = Pipeline([("pre", pre), ("model", LinearRegression())])
    lin.fit(treino[FEATURES], y_treino)
    p_lin = np.expm1(lin.predict(teste[FEATURES]))

    # LightGBM
    model = LGBMRegressor(
        objective="regression",
        n_estimators=300,
        learning_rate=0.03,
        num_leaves=7,
        min_child_samples=30,
        subsample=0.8,
        colsample_bytree=0.8,
        reg_lambda=1.0,
        random_state=RANDOM_STATE,
        n_jobs=-1,
        verbosity=-1,
    )
    model.fit(treino[FEATURES], y_treino, categorical_feature=CAT)
    # Correção de retransformação de Duan (smearing) estimada no treino.
    resid_treino = y_treino - model.predict(treino[FEATURES])
    smearing = float(np.mean(np.exp(resid_treino)))
    p_lgbm = np.expm1(model.predict(teste[FEATURES]) + np.log(smearing))
    model.booster_.save_model(str(RES / "modelo_internacoes_lgbm.txt"))
    (REL / "ml_internacoes_smearing.json").write_text(
        json.dumps({"smearing_factor": smearing}, ensure_ascii=False, indent=2), encoding="utf-8")

    preds = {
        "naive_sazonal": teste["taxa_naive"].values,
        "regressao_linear": p_lin,
        "lgbm": p_lgbm,
    }
    linhas = []
    for nome, p in preds.items():
        mask = ~np.isnan(p)
        m = metricas(y_teste[mask], p[mask])
        m["modelo"] = nome
        linhas.append(m)
    tab = pd.DataFrame(linhas)
    tab.to_csv(TAB / "ml_internacoes_metricas.csv", index=False)

    prev = teste[["regiao_saude", "ano_mes", "ano", "mes", "internacoes", "populacao", "taxa_internacao", "taxa_naive"]].copy()
    for nome, p in preds.items():
        prev[f"p_{nome}"] = p
    prev.to_csv(RES / "previsoes_internacoes_mensais.csv", index=False)

    # SHAP
    explainer = shap.TreeExplainer(model)
    X_shap = teste[FEATURES].copy()
    sv = explainer.shap_values(X_shap)
    if isinstance(sv, list):
        sv = sv[0]
    importancias = (
        pd.DataFrame(sv, columns=FEATURES).abs().mean().sort_values(ascending=False)
        .rename("mean_abs_shap").reset_index().rename(columns={"index": "variavel"})
    )
    importancias.to_csv(TAB / "ml_internacoes_shap_importancia.csv", index=False)

    # Figura: série agregada observada vs prevista e importância SHAP
    fig, axes = plt.subplots(1, 2, figsize=(14, 5))
    agg = prev.groupby("ano_mes", as_index=False).agg(
        observado=("taxa_internacao", "mean"),
        lgbm=("p_lgbm", "mean"),
        naive=("p_naive_sazonal", "mean"),
        linear=("p_regressao_linear", "mean"),
    )
    cores = plt.cm.viridis(np.linspace(0.15, 0.85, 4))
    axes[0].plot(agg["ano_mes"], agg["observado"], color=cores[0], lw=2, label="Observado")
    axes[0].plot(agg["ano_mes"], agg["lgbm"], color=cores[1], lw=1.6, label="LightGBM")
    axes[0].plot(agg["ano_mes"], agg["naive"], color=cores[2], lw=1.2, ls="--", label="Naive sazonal")
    axes[0].plot(agg["ano_mes"], agg["linear"], color=cores[3], lw=1.2, ls=":", label="Regressão linear")
    axes[0].set_xlabel("mês")
    axes[0].set_ylabel("taxa média por 100 mil")
    axes[0].set_title("Demanda observada e prevista")
    axes[0].legend(fontsize=8, frameon=False)
    axes[0].grid(alpha=0.2)

    top = importancias.head(8).iloc[::-1]
    axes[1].barh(top["variavel"], top["mean_abs_shap"], color=plt.cm.viridis(np.linspace(0.2, 0.85, len(top))))
    axes[1].set_xlabel("|SHAP| médio")
    axes[1].set_title("Importância SHAP")
    axes[1].grid(axis="x", alpha=0.2)
    fig.tight_layout()
    fig.savefig(FIG / "fig_ml_internacoes_demanda.png", dpi=300, bbox_inches="tight")
    plt.close(fig)

    config = {
        "random_state": RANDOM_STATE,
        "features": FEATURES,
        "categoricas": CAT,
        "treino": "2015-2021",
        "teste": "2022-2024",
        "alvo": "log1p(taxa_internacao por 100 mil); predição com correção de Duan",
        "versoes": {
            "python": sys.version,
            "plataforma": platform.platform(),
            "pandas": pd.__version__,
            "numpy": np.__version__,
            "sklearn": sklearn.__version__,
            "lightgbm": lgb.__version__,
            "shap": shap.__version__,
        },
    }
    (REL / "ml_internacoes_config.json").write_text(json.dumps(config, ensure_ascii=False, indent=2), encoding="utf-8")
    print(tab.to_string(index=False))
    print(importancias.head(10).to_string(index=False))


if __name__ == "__main__":
    main()
