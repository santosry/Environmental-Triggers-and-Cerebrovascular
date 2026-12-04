# -*- coding: utf-8 -*-
"""Protocolo de recalibracao local: Platt, isotonica e beta-calibracao.

Avalia o modelo transportavel (apenas variaveis do paciente) em:
- RJ: ajuste 2014-2020, calibracao 2021, teste 2022-2024.
- ES: ajuste RJ 2014-2020, calibracao ES 2022, teste ES 2023-2024.

Monitora Brier, inclinacao e intercepto por metodo, periodo e subgrupo.
"""
from __future__ import annotations
import warnings
from pathlib import Path
import numpy as np
import pandas as pd
from lightgbm import LGBMClassifier
from scipy.optimize import minimize
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import average_precision_score, brier_score_loss, roc_auc_score
from sklearn.model_selection import KFold
import statsmodels.api as sm
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

warnings.filterwarnings("ignore")
ML = Path(__file__).resolve().parent.parent
RJ = ML / "01_dados" / "ml_mortalidade.csv.gz"
ES = ML / "01_dados" / "externo_es" / "ml_externo_es.csv"
RES = ML / "03_resultados"; TAB = ML / "04_tabelas"; FIG = ML / "05_figuras"
for d in (RES, TAB, FIG): d.mkdir(parents=True, exist_ok=True)
SEED = 20261203
PARAMS = dict(num_leaves=15, learning_rate=0.03, n_estimators=400, min_child_samples=100)
PATIENT = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia"]
CAT = ["sexo", "raca_cor", "cid4", "car_int"]


def logit(p):
    p = np.clip(p, 1e-6, 1 - 1e-6)
    return np.log(p / (1 - p))


def calib(y, p):
    ols = sm.OLS(y, sm.add_constant(logit(p))).fit()
    return float(ols.params[0]), float(ols.params[1])


def metricas(y, p):
    return {"n": int(len(y)), "eventos": int(np.sum(y)), "prevalencia": float(np.mean(y)),
            "auc": float(roc_auc_score(y, p)), "pr_auc": float(average_precision_score(y, p)),
            "brier": float(brier_score_loss(y, p))}


def fit_platt(p, y):
    return LogisticRegression(max_iter=1000).fit(logit(p).reshape(-1, 1), y)


def apply_platt(m, p):
    return m.predict_proba(logit(p).reshape(-1, 1))[:, 1]


def fit_iso(p, y):
    return IsotonicRegression(out_of_bounds="clip").fit(p, y)


def apply_iso(m, p):
    return m.predict(p)


def fit_beta(p, y):
    p = np.clip(p, 1e-6, 1 - 1e-6)
    x1, x2 = np.log(p), -np.log(1 - p)
    def nll(theta):
        a, b, c = theta
        z = a * x1 + b * x2 + c
        return float(np.mean(np.logaddexp(0, z) - y * z))
    res = minimize(nll, [1.0, 1.0, 0.0], method="L-BFGS-B",
                   bounds=[(0, None), (0, None), (None, None)])
    return res.x


def apply_beta(theta, p):
    p = np.clip(p, 1e-6, 1 - 1e-6)
    a, b, c = theta
    z = a * np.log(p) - b * np.log(1 - p) + c
    return 1 / (1 + np.exp(-z))


def escolher(p, y):
    kf = KFold(n_splits=5, shuffle=True, random_state=SEED)
    metodos = {
        "platt": (fit_platt, apply_platt),
        "isotonica": (fit_iso, apply_iso),
        "beta": (fit_beta, apply_beta),
    }
    scores = {}
    for nome, (fit, apply) in metodos.items():
        vals = []
        for tr, va in kf.split(p):
            m = fit(p[tr], y[tr])
            vals.append(brier_score_loss(y[va], apply(m, p[va])))
        scores[nome] = float(np.mean(vals))
    melhor = min(scores, key=scores.get)
    fit, apply = metodos[melhor]
    return melhor, fit(p, y), scores, apply


def preparar_categorias(rj, es):
    for c in CAT:
        cats = sorted(set(rj[c].dropna().astype(str)) | set(es[c].dropna().astype(str)))
        rj[c] = pd.Categorical(rj[c].astype(str), categories=cats)
        es[c] = pd.Categorical(es[c].astype(str), categories=cats)
    return rj, es


def main():
    rj = pd.read_csv(RJ, low_memory=False)
    es = pd.read_csv(ES, low_memory=False)
    rj["raca_cor"] = rj["raca_cor"].fillna("Sem informacao")
    es["raca_cor"] = es["raca_cor"].fillna("Sem informacao")
    rj, es = preparar_categorias(rj, es)
    fit = rj[rj.ano <= 2020].copy()
    cal_rj = rj[rj.ano == 2021].copy()
    test_rj = rj[rj.ano >= 2022].copy()
    cal_es = es[es.ano == 2022].copy()
    test_es = es[es.ano >= 2023].copy()

    model = LGBMClassifier(objective="binary", random_state=SEED, n_jobs=-1, verbosity=-1,
                           subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0, **PARAMS)
    model.fit(fit[PATIENT], fit.obito_hospitalar, categorical_feature=CAT)
    p_cal_rj = model.predict_proba(cal_rj[PATIENT])[:, 1]
    p_test_rj = model.predict_proba(test_rj[PATIENT])[:, 1]
    p_cal_es = model.predict_proba(cal_es[PATIENT])[:, 1]
    p_test_es = model.predict_proba(test_es[PATIENT])[:, 1]

    linhas = []
    preds = []
    for nome_coorte, y_cal, p_cal, y_test, p_test, df_test in [
        ("RJ", cal_rj.obito_hospitalar.values, p_cal_rj, test_rj.obito_hospitalar.values, p_test_rj, test_rj),
        ("ES", cal_es.obito_hospitalar.values, p_cal_es, test_es.obito_hospitalar.values, p_test_es, test_es),
    ]:
        melhor, cal_model, scores, apply = escolher(p_cal, y_cal)
        metodos = {
            "platt": (fit_platt, apply_platt),
            "isotonica": (fit_iso, apply_iso),
            "beta": (fit_beta, apply_beta),
        }
        for metodo, (fit_fn, apply_fn) in metodos.items():
            m_cal = fit_fn(p_cal, y_cal)
            pc = apply_fn(m_cal, p_test)
            m = metricas(y_test, pc)
            m.update({"coorte": nome_coorte, "metodo": metodo, "brier_cv": scores[metodo],
                      "intercepto": calib(y_test, pc)[0], "inclinacao": calib(y_test, pc)[1],
                      "metodo_escolhido": melhor})
            linhas.append(m)
        pc_best = apply(cal_model, p_test)
        preds.append(pd.DataFrame({"coorte": nome_coorte, "N_AIH": df_test.N_AIH.values,
                                   "ano": df_test.ano.values, "obito_hospitalar": y_test,
                                   "p_best": pc_best, "metodo": melhor}))
        for ano in sorted(df_test.ano.unique()):
            idx = (df_test.ano == ano).to_numpy()
            if idx.sum() < 50:
                continue
            m = metricas(y_test[idx], pc_best[idx])
            m.update({"coorte": nome_coorte, "metodo": melhor, "periodo": int(ano),
                      "intercepto": calib(y_test[idx], pc_best[idx])[0],
                      "inclinacao": calib(y_test[idx], pc_best[idx])[1]})
            linhas.append(m)
        cols = ["sexo", "raca_cor"] + (["regiao_saude"] if nome_coorte == "RJ" else [])
        for col in cols:
            for grupo in df_test[col].dropna().astype(str).unique():
                idx = df_test[col].astype(str).to_numpy() == str(grupo)
                if idx.sum() < 50:
                    continue
                m = metricas(y_test[idx], pc_best[idx])
                m.update({"coorte": nome_coorte, "metodo": melhor, "variavel": col,
                          "grupo": str(grupo), "intercepto": calib(y_test[idx], pc_best[idx])[0],
                          "inclinacao": calib(y_test[idx], pc_best[idx])[1]})
                linhas.append(m)

    tab = pd.DataFrame(linhas)
    tab.to_csv(TAB / "ml_recalibracao_protocolo.csv", index=False)
    pd.concat(preds).to_csv(RES / "previsoes_recalibracao_protocolo.csv", index=False)

    met = tab[tab["periodo"].isna() & tab["variavel"].isna()].copy()
    fig, axes = plt.subplots(1, 2, figsize=(13, 4.8))
    coortes = ["RJ", "ES"]
    x = np.arange(len(coortes))
    width = 0.25
    metodos_plot = ["platt", "isotonica", "beta"]
    cores = plt.cm.viridis(np.linspace(0.2, 0.8, 3))
    for i, metodo in enumerate(metodos_plot):
        vals = [met[(met.coorte == c) & (met.metodo == metodo)]["brier"].iloc[0] for c in coortes]
        axes[0].bar(x + (i - 1) * width, vals, width, color=cores[i], label=metodo)
    axes[0].set_xticks(x)
    axes[0].set_xticklabels(coortes)
    axes[0].set_ylabel("Brier no teste")
    axes[0].set_title("Brier por metodo de recalibracao")
    axes[0].legend(fontsize=8, frameon=False)
    axes[0].grid(axis="y", alpha=0.2)
    for c, cor in zip(coortes, cores[:2]):
        d = tab[(tab.coorte == c) & tab.periodo.notna()].sort_values("periodo")
        axes[1].plot(d.periodo, d.inclinacao, marker="o", color=cor,
                     label=f"{c} ({d.metodo.iloc[0]})")
    axes[1].set_xlabel("Ano de teste")
    axes[1].set_ylabel("Inclinacao da calibracao")
    axes[1].set_title("Calibracao por periodo")
    axes[1].grid(alpha=0.2)
    axes[1].legend(fontsize=8, frameon=False)
    fig.tight_layout()
    fig.savefig(FIG / "fig_ml_recalibracao_protocolo.png", dpi=300, bbox_inches="tight")
    plt.close(fig)

    print(tab[tab["periodo"].isna() & tab["variavel"].isna()][
        ["coorte", "metodo", "brier_cv", "brier", "intercepto", "inclinacao", "metodo_escolhido"]
    ].to_string(index=False))
    print("\nPeriodos:")
    print(tab[tab.periodo.notna()][["coorte", "periodo", "brier", "inclinacao"]].to_string(index=False))


if __name__ == "__main__":
    main()
