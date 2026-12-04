# -*- coding: utf-8 -*-
"""Figura comparativa dos melhores modelos (LightGBM, XGBoost, RF, EBM).

Gera a Figura 1 do manuscrito com curvas ROC, calibracao e importancia SHAP.
"""
from __future__ import annotations
import warnings
from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from interpret.glassbox import ExplainableBoostingClassifier
from lightgbm import LGBMClassifier
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestClassifier
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import brier_score_loss, roc_auc_score, roc_curve
from sklearn.model_selection import KFold
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder
from xgboost import XGBClassifier

warnings.filterwarnings("ignore")
ML = Path(__file__).resolve().parent.parent
DADOS = ML / "01_dados" / "ml_mortalidade.csv.gz"
SHAP_IMP = ML / "04_tabelas" / "ml_mortalidade_shap_importancia.csv"
RES = ML / "03_resultados"; FIG = ML / "05_figuras"
EVENT_FIG = ML.parent.parent / "IV_KIC_Saude_Brasil_2027" / "figuras"
for d in (RES, FIG, EVENT_FIG): d.mkdir(parents=True, exist_ok=True)
SEED = 20261203
PARAMS = dict(num_leaves=15, learning_rate=0.03, n_estimators=400, min_child_samples=100)
PATIENT = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia"]
FULL = PATIENT + ["regiao_saude", "nat_jur_lab", "complex_lab", "log_hospital_volume"]
SDH = ["alfabetizacao_2022", "log_renda_media", "log_renda_mediana", "log_densidade"]
FEATS = FULL + SDH
CAT = ["sexo", "raca_cor", "cid4", "car_int", "regiao_saude", "nat_jur_lab", "complex_lab"]


def logit(p):
    p = np.clip(p, 1e-6, 1 - 1e-6)
    return np.log(p / (1 - p))


def fit_platt(p, y):
    return LogisticRegression(max_iter=1000).fit(logit(p).reshape(-1, 1), y)


def apply_platt(m, p):
    return m.predict_proba(logit(p).reshape(-1, 1))[:, 1]


def fit_iso(p, y):
    return IsotonicRegression(out_of_bounds="clip").fit(p, y)


def apply_iso(m, p):
    return m.predict(p)


def escolher(p, y):
    kf = KFold(n_splits=5, shuffle=True, random_state=SEED)
    scores = {}
    for nome, fit, apply in [("platt", fit_platt, apply_platt), ("isotonica", fit_iso, apply_iso)]:
        vals = []
        for tr, va in kf.split(p):
            m = fit(p[tr], y[tr])
            vals.append(brier_score_loss(y[va], apply(m, p[va])))
        scores[nome] = float(np.mean(vals))
    nome = "platt" if scores["platt"] <= scores["isotonica"] else "isotonica"
    fit = fit_platt if nome == "platt" else fit_iso
    apply = apply_platt if nome == "platt" else apply_iso
    return nome, fit(p, y), apply


def pre_processar(X):
    cat = [c for c in CAT if c in X.columns]
    num = [c for c in X.columns if c not in cat]
    return ColumnTransformer([
        ("cat", OneHotEncoder(handle_unknown="ignore", sparse_output=False), cat),
        ("num", "passthrough", num),
    ])


def curva_calib(y, p, n=10):
    bins = pd.qcut(p, n, labels=False, duplicates="drop")
    d = pd.DataFrame({"y": y, "p": p, "b": bins}).groupby("b").agg(
        media_prevista=("p", "mean"), fracao_observada=("y", "mean"), n=("y", "size")
    ).reset_index()
    return d


def main():
    df = pd.read_csv(DADOS, low_memory=False)
    for c in CAT:
        df[c] = df[c].astype("category")
    fit = df[df.ano <= 2020].copy()
    cal = df[df.ano == 2021].copy()
    test = df[df.ano >= 2022].copy()
    y_fit = fit.obito_hospitalar.astype(int)
    y_cal = cal.obito_hospitalar.astype(int)
    y_test = test.obito_hospitalar.astype(int)

    modelos = {
        "LightGBM + SDH": LGBMClassifier(objective="binary", random_state=SEED, n_jobs=-1,
                                         verbosity=-1, subsample=0.8, colsample_bytree=0.8,
                                         reg_lambda=1.0, **PARAMS),
        "XGBoost + SDH": XGBClassifier(n_estimators=400, learning_rate=0.03, max_depth=4,
                                       subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0,
                                       tree_method="hist", enable_categorical=True,
                                       random_state=SEED, n_jobs=-1),
        "Random Forest + SDH": Pipeline([("pre", pre_processar(fit[FEATS])),
                                         ("model", RandomForestClassifier(
                                             n_estimators=250, max_depth=12, min_samples_leaf=50,
                                             n_jobs=-1, random_state=SEED))]),
        "EBM + SDH": Pipeline([("pre", pre_processar(fit[FEATS])),
                               ("model", ExplainableBoostingClassifier(
                                   random_state=SEED, max_rounds=400, interactions=10,
                                   learning_rate=0.02, max_bins=256, n_jobs=-1))]),
    }
    preds = {}
    linhas = []
    for nome, modelo in modelos.items():
        modelo.fit(fit[FEATS], y_fit)
        p_cal = modelo.predict_proba(cal[FEATS])[:, 1]
        p_test = modelo.predict_proba(test[FEATS])[:, 1]
        metodo, cal_model, apply = escolher(p_cal, y_cal.values)
        p_test_cal = apply(cal_model, p_test)
        preds[nome] = p_test_cal
        linhas.append({"modelo": nome, "metodo_calibracao": metodo,
                       "auc": roc_auc_score(y_test, p_test_cal),
                       "brier": brier_score_loss(y_test, p_test_cal)})
    pd.DataFrame(linhas).to_csv(RES / "ml_comparacao_modelos_figura.csv", index=False)
    pd.DataFrame({"N_AIH": test.N_AIH.values, "obito_hospitalar": y_test.values,
                  **{f"p_{k}": v for k, v in preds.items()}}
                 ).to_csv(RES / "previsoes_teste_comparacao_modelos.csv", index=False)

    fig, axes = plt.subplots(1, 3, figsize=(15, 5.2))
    cores = plt.cm.viridis(np.linspace(0.12, 0.88, len(preds)))
    for cor, (nome, p) in zip(cores, preds.items()):
        fpr, tpr, _ = roc_curve(y_test, p)
        axes[0].plot(fpr, tpr, color=cor, lw=1.8,
                     label=f"{nome} (AUC {roc_auc_score(y_test, p):.3f})")
    axes[0].plot([0, 1], [0, 1], ls="--", color="gray", lw=1)
    axes[0].set_xlabel("1 - especificidade")
    axes[0].set_ylabel("sensibilidade")
    axes[0].set_title("Curva ROC")
    axes[0].legend(fontsize=7.5, frameon=False)
    axes[0].grid(alpha=0.2)

    for cor, (nome, p) in zip(cores, preds.items()):
        cc = curva_calib(y_test.values, p)
        axes[1].plot(cc.media_prevista, cc.fracao_observada, marker="o", color=cor,
                     lw=1.5, label=nome)
    axes[1].plot([0, 1], [0, 1], ls="--", color="gray", lw=1)
    axes[1].set_xlabel("probabilidade prevista")
    axes[1].set_ylabel("fracao observada")
    axes[1].set_title("Calibracao")
    axes[1].grid(alpha=0.2)

    imp = pd.read_csv(SHAP_IMP).head(12).iloc[::-1]
    axes[2].barh(imp["variavel"], imp["mean_abs_shap"],
                 color=plt.cm.viridis(np.linspace(0.2, 0.85, len(imp))))
    axes[2].set_xlabel("|SHAP| medio")
    axes[2].set_title("Importancia SHAP (LightGBM)")
    axes[2].grid(axis="x", alpha=0.2)

    fig.tight_layout()
    fig.savefig(FIG / "fig_ml_comparacao_modelos.png", dpi=300, bbox_inches="tight")
    fig.savefig(EVENT_FIG / "figura1_ia_desempenho.jpg", dpi=300,
                bbox_inches="tight", pil_kwargs={"quality": 95})
    plt.close(fig)
    print(pd.DataFrame(linhas).to_string(index=False))


if __name__ == "__main__":
    main()
