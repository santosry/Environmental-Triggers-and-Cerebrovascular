# -*- coding: utf-8 -*-
"""Recalibração em janelas móveis do modelo de óbito.

Compara:
- modelo fixo: treino 2014-2018, calibração 2019, teste 2020-2024;
- modelo rolante: para cada ano t, treino até t-2, calibração em t-1, teste em t.
"""
from __future__ import annotations
import warnings
from pathlib import Path
import lightgbm as lgb
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from lightgbm import LGBMClassifier
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import average_precision_score, brier_score_loss, roc_auc_score
import statsmodels.api as sm

warnings.filterwarnings("ignore")
ML = Path(__file__).resolve().parent.parent
DADOS = ML / "01_dados" / "ml_mortalidade.csv.gz"
RES = ML / "03_resultados"; TAB = ML / "04_tabelas"; FIG = ML / "05_figuras"
for d in (RES, TAB, FIG): d.mkdir(parents=True, exist_ok=True)
SEED = 20261203
PARAMS = dict(num_leaves=15, learning_rate=0.03, n_estimators=400, min_child_samples=100)
PATIENT = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia"]
FULL = PATIENT + ["regiao_saude", "nat_jur_lab", "complex_lab", "log_hospital_volume"]
SDH = ["alfabetizacao_2022", "log_renda_media", "log_renda_mediana", "log_densidade"]
FEATS = FULL + SDH
CAT = ["sexo", "raca_cor", "cid4", "car_int", "regiao_saude", "nat_jur_lab", "complex_lab"]

def logit(p):
    p = np.clip(p, 1e-6, 1 - 1e-6); return np.log(p / (1 - p))
def calib(y, p):
    ols = sm.OLS(y, sm.add_constant(logit(p))).fit()
    return float(ols.params[0]), float(ols.params[1])
def fit_cal(p, y, metodo):
    if metodo == "platt":
        return LogisticRegression(max_iter=1000).fit(logit(p).reshape(-1, 1), y)
    return IsotonicRegression(out_of_bounds="clip").fit(p, y)
def apply_cal(m, p, metodo):
    return m.predict_proba(logit(p).reshape(-1, 1))[:, 1] if metodo == "platt" else m.predict(p)
def metricas(y, p):
    return {
        "n": int(len(y)), "eventos": int(y.sum()), "prevalencia": float(y.mean()),
        "auc": float(roc_auc_score(y, p)), "pr_auc": float(average_precision_score(y, p)),
        "brier": float(brier_score_loss(y, p)),
    }

def treinar_predict(df, train_years, cal_year, test_year):
    tr = df[df.ano.isin(train_years)]
    ca = df[df.ano == cal_year]
    te = df[df.ano == test_year]
    m = LGBMClassifier(objective="binary", random_state=SEED, n_jobs=-1, verbosity=-1,
                       subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0, **PARAMS)
    m.fit(tr[FEATS], tr.obito_hospitalar, categorical_feature=CAT)
    p_ca = m.predict_proba(ca[FEATS])[:, 1]
    p_te = m.predict_proba(te[FEATS])[:, 1]
    # escolhe calibrador por Brier na calibração (treino/validação interna simples)
    best = None
    for metodo in ("platt", "isotonic"):
        cal = fit_cal(p_ca, ca.obito_hospitalar.values, metodo)
        b = brier_score_loss(ca.obito_hospitalar.values, apply_cal(cal, p_ca, metodo))
        if best is None or b < best[2]:
            best = (metodo, cal, b)
    metodo, cal, _ = best
    p_cal = apply_cal(cal, p_te, metodo)
    out = metricas(te.obito_hospitalar.values, p_cal)
    out.update({"metodo_calibracao": metodo, "intercepto": calib(te.obito_hospitalar.values, p_cal)[0],
                "inclinacao": calib(te.obito_hospitalar.values, p_cal)[1],
                "modelo": "rolante" if train_years[-1] < test_year - 1 else "fixo",
                "ano_teste": int(test_year)})
    return out

def main():
    df = pd.read_csv(DADOS, low_memory=False)
    for c in CAT: df[c] = df[c].astype("category")
    linhas = []
    # fixo: treino 2014-2018, calibração 2019, teste 2020-2024
    for ano in range(2020, 2025):
        linhas.append(treinar_predict(df, list(range(2014, 2019)), 2019, ano) | {"modelo": "fixo"})
    # rolante: treino até t-2, calibração t-1, teste t
    for ano in range(2020, 2025):
        linhas.append(treinar_predict(df, list(range(2014, ano - 1)), ano - 1, ano) | {"modelo": "rolante"})
    tab = pd.DataFrame(linhas)
    tab.to_csv(TAB / "ml_calibracao_rolante.csv", index=False)
    fig, axes = plt.subplots(1, 3, figsize=(15, 4.5))
    cores = plt.cm.viridis(np.linspace(0.2, 0.8, 2))
    for cor, modelo in zip(cores, ["fixo", "rolante"]):
        d = tab[tab.modelo == modelo].sort_values("ano_teste")
        axes[0].plot(d["ano_teste"], d["brier"], marker="o", color=cor, label=modelo)
        axes[1].plot(d["ano_teste"], d["inclinacao"], marker="o", color=cor, label=modelo)
        axes[2].plot(d["ano_teste"], d["auc"], marker="o", color=cor, label=modelo)
    axes[0].set_title("Brier"); axes[1].set_title("Inclinação da calibração"); axes[2].set_title("AUC")
    for ax in axes:
        ax.set_xlabel("Ano de teste"); ax.grid(alpha=0.2); ax.legend(fontsize=8, frameon=False)
    fig.tight_layout(); fig.savefig(FIG / "fig_ml_calibracao_rolante.png", dpi=300, bbox_inches="tight")
    plt.close(fig)
    print(tab[["modelo","ano_teste","auc","pr_auc","brier","inclinacao"]].to_string(index=False))

if __name__ == "__main__":
    main()
