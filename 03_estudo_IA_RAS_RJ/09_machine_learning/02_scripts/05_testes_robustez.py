# -*- coding: utf-8 -*-
"""Testes de robustez do modelo de óbito.

Cobre:
- comparação LightGBM × XGBoost × Random Forest × EBM;
- sensibilidade com UTI e diagnósticos secundários;
- curva de decisão e benefício líquido;
- custo-consequência por decil de risco;
- calibração por subgrupo;
- análise de missingness e imputação múltipla de raça/cor.
"""
from __future__ import annotations

import ast
import json
import warnings
from pathlib import Path

import lightgbm as lgb
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from interpret.glassbox import ExplainableBoostingClassifier
from lightgbm import LGBMClassifier
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestClassifier
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    average_precision_score,
    brier_score_loss,
    roc_auc_score,
)
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder
import statsmodels.api as sm
from xgboost import XGBClassifier

warnings.filterwarnings("ignore")

ML = Path(__file__).resolve().parent.parent
DADOS = ML / "01_dados" / "ml_mortalidade.csv.gz"
COORTE = ML.parent / "01_dados" / "processados" / "coorte_glmm_2014_2024.csv"
RES = ML / "03_resultados"
TAB = ML / "04_tabelas"
FIG = ML / "05_figuras"
REL = ML / "06_relatorios"
for d in (RES, TAB, FIG, REL):
    d.mkdir(parents=True, exist_ok=True)

SEED = 20261203
PARAMS = dict(num_leaves=15, learning_rate=0.03, n_estimators=400, min_child_samples=100)
PATIENT = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia"]
FULL = PATIENT + ["regiao_saude", "nat_jur_lab", "complex_lab", "log_hospital_volume"]
SDH = ["alfabetizacao_2022", "log_renda_media", "log_renda_mediana", "log_densidade"]
FULL_SDH = FULL + SDH
CAT = ["sexo", "raca_cor", "cid4", "car_int", "regiao_saude", "nat_jur_lab", "complex_lab"]


def logit(p):
    p = np.clip(p, 1e-6, 1 - 1e-6)
    return np.log(p / (1 - p))


def metricas(y, p):
    p = np.clip(p, 1e-7, 1 - 1e-7)
    return {
        "n": int(len(y)),
        "eventos": int(np.sum(y)),
        "prevalencia": float(np.mean(y)),
        "auc": float(roc_auc_score(y, p)),
        "pr_auc": float(average_precision_score(y, p)),
        "brier": float(brier_score_loss(y, p)),
    }


def calibracao(y, p):
    fit = sm.GLM(y, sm.add_constant(logit(p)), family=sm.families.Binomial()).fit()
    ci = fit.conf_int()
    return {
        "intercepto": float(fit.params[0]),
        "inclinacao": float(fit.params[1]),
        "intercepto_ep": float(fit.bse[0]),
        "inclinacao_ep": float(fit.bse[1]),
        "intercepto_ic95": [float(ci[0,0]), float(ci[0,1])],
        "inclinacao_ic95": [float(ci[1,0]), float(ci[1,1])],
    }


def fit_platt(p, y):
    return LogisticRegression(max_iter=1000).fit(logit(p).reshape(-1, 1), y)


def apply_platt(m, p):
    return m.predict_proba(logit(p).reshape(-1, 1))[:, 1]


def fit_iso(p, y):
    return IsotonicRegression(out_of_bounds="clip").fit(p, y)


def apply_iso(m, p):
    return m.predict(p)


def escolher_calibrador(p, y):
    from sklearn.model_selection import KFold
    kf = KFold(n_splits=5, shuffle=True, random_state=SEED)
    scores = {}
    for metodo in ("platt", "isotonic"):
        vals = []
        for tr, va in kf.split(p):
            cal = fit_platt(p[tr], y[tr]) if metodo == "platt" else fit_iso(p[tr], y[tr])
            pred = apply_platt(cal, p[va]) if metodo == "platt" else apply_iso(cal, p[va])
            vals.append(brier_score_loss(y[va], pred))
        scores[metodo] = float(np.mean(vals))
    metodo = "platt" if scores["platt"] <= scores["isotonic"] else "isotonic"
    cal = fit_platt(p, y) if metodo == "platt" else fit_iso(p, y)
    return metodo, cal, scores


def aplicar_calibrador(metodo, cal, p):
    return apply_platt(cal, p) if metodo == "platt" else apply_iso(cal, p)


def pre_processar(X):
    cat = [c for c in CAT if c in X.columns]
    num = [c for c in X.columns if c not in cat]
    pre = ColumnTransformer([
        ("cat", OneHotEncoder(handle_unknown="ignore", sparse_output=False), cat),
        ("num", "passthrough", num),
    ])
    return pre


def treinar_avaliar(nome, modelo, feats, fit, cal, test):
    y_fit = fit["obito_hospitalar"].astype(int)
    y_cal = cal["obito_hospitalar"].astype(int)
    y_test = test["obito_hospitalar"].astype(int)
    if nome in ("lgbm", "xgboost"):
        modelo.fit(fit[feats], y_fit)
    else:
        modelo.fit(fit[feats], y_fit)
    p_cal = modelo.predict_proba(cal[feats])[:, 1]
    p_test = modelo.predict_proba(test[feats])[:, 1]
    metodo, calib, scores = escolher_calibrador(p_cal, y_cal.values)
    p_test_cal = aplicar_calibrador(metodo, calib, p_test)
    m = metricas(y_test.values, p_test_cal)
    m.update({"modelo": nome, "calibracao_metodo": metodo, "brier_cv_platt": scores["platt"],
              "brier_cv_isotonic": scores["isotonic"]})
    m.update(calibracao(y_test.values, p_test_cal))
    return m, p_test_cal


def main():
    df = pd.read_csv(DADOS, low_memory=False)
    df["DT_INTER_d"] = pd.to_datetime(df["DT_INTER_d"], errors="coerce")
    for c in CAT:
        df[c] = df[c].astype("category")
    fit = df[df["ano"] <= 2020].copy()
    cal = df[df["ano"] == 2021].copy()
    test = df[df["ano"] >= 2022].copy()

    # 1. Missingness de raça/cor
    miss = fit.assign(raca_ausente=fit["raca_ausente"].astype(bool))
    tab_miss = miss.groupby("raca_ausente", observed=True).agg(
        n=("obito_hospitalar", "size"),
        obitos=("obito_hospitalar", "sum"),
        prevalencia=("obito_hospitalar", "mean"),
        idade_media=("idade_anos", "mean"),
        volume_medio=("hospital_volume_train", "mean"),
    ).reset_index()
    tab_miss["raca_ausente"] = tab_miss["raca_ausente"].map({True: "ausente", False: "informada"})
    tab_miss.to_csv(TAB / "ml_missingness_raca.csv", index=False)

    # 2. Comparação de algoritmos
    resultados = []
    preds = {}

    lgbm = LGBMClassifier(objective="binary", random_state=SEED, n_jobs=-1, verbosity=-1,
                          subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0, **PARAMS)
    m, p = treinar_avaliar("lightgbm_sdh", lgbm, FULL_SDH, fit, cal, test)
    resultados.append(m); preds["lightgbm_sdh"] = p

    xgb = XGBClassifier(
        n_estimators=400, learning_rate=0.03, max_depth=4, subsample=0.8,
        colsample_bytree=0.8, reg_lambda=1.0, tree_method="hist",
        enable_categorical=True, random_state=SEED, n_jobs=-1,
    )
    m, p = treinar_avaliar("xgboost_sdh", xgb, FULL_SDH, fit, cal, test)
    resultados.append(m); preds["xgboost_sdh"] = p

    pre = pre_processar(fit[FULL_SDH])
    rf = Pipeline([("pre", pre), ("model", RandomForestClassifier(
        n_estimators=250, max_depth=12, min_samples_leaf=50, n_jobs=-1, random_state=SEED))])
    m, p = treinar_avaliar("random_forest_sdh", rf, FULL_SDH, fit, cal, test)
    resultados.append(m); preds["random_forest_sdh"] = p

    pre2 = pre_processar(fit[FULL_SDH])
    ebm = Pipeline([("pre", pre2), ("model", ExplainableBoostingClassifier(
        random_state=SEED, max_rounds=400, interactions=10, learning_rate=0.02,
        max_bins=256, n_jobs=-1))])
    m, p = treinar_avaliar("ebm_sdh", ebm, FULL_SDH, fit, cal, test)
    resultados.append(m); preds["ebm_sdh"] = p

    tab_comp = pd.DataFrame(resultados)
    tab_comp.to_csv(TAB / "ml_comparacao_modelos.csv", index=False)
    prev = test[["N_AIH", "obito_hospitalar"]].copy()
    prev["p_LightGBM + SDH"] = preds["lightgbm_sdh"]
    prev["p_XGBoost + SDH"] = preds["xgboost_sdh"]
    prev["p_Random Forest + SDH"] = preds["random_forest_sdh"]
    prev["p_EBM + SDH"] = preds["ebm_sdh"]
    prev.to_csv(RES / "previsoes_teste_comparacao_modelos.csv", index=False)

    # 3. Sensibilidade clínica
    sens = []
    for nome, extra in [("com_uti", ["uti"]), ("com_diagsec", ["n_diag_sec"])]:
        model = LGBMClassifier(objective="binary", random_state=SEED, n_jobs=-1, verbosity=-1,
                               subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0, **PARAMS)
        m, _ = treinar_avaliar(nome, model, FULL_SDH + extra, fit, cal, test)
        sens.append(m)
    tab_sens = pd.DataFrame(sens)
    tab_sens.to_csv(TAB / "ml_sensibilidade_clinica.csv", index=False)

    # 4. DCA com o LightGBM SDH calibrado
    y_test = test["obito_hospitalar"].values
    p = preds["lightgbm_sdh"]
    thresholds = np.arange(0.01, 0.51, 0.01)
    dca = []
    n = len(y_test)
    prev = y_test.mean()
    for t in thresholds:
        pred = p >= t
        tp = np.sum((pred == 1) & (y_test == 1))
        fp = np.sum((pred == 1) & (y_test == 0))
        nb = tp / n - (fp / n) * (t / (1 - t))
        nb_all = prev - (1 - prev) * (t / (1 - t))
        dca.append({"limiar": float(t), "modelo": nb, "tratar_todos": nb_all, "tratar_nenhum": 0.0})
    pd.DataFrame(dca).to_csv(TAB / "ml_dca.csv", index=False)

    fig, ax = plt.subplots(figsize=(7.2, 5.0))
    d = pd.DataFrame(dca)
    cores = plt.cm.viridis(np.linspace(0.15, 0.85, 3))
    ax.plot(d["limiar"], d["modelo"], color=cores[0], lw=2, label="LightGBM + SDH")
    ax.plot(d["limiar"], d["tratar_todos"], color=cores[1], lw=1.4, ls="--", label="Tratar todos")
    ax.axhline(0, color=cores[2], lw=1.4, ls=":", label="Tratar nenhum")
    ax.set_xlabel("Limiar de probabilidade")
    ax.set_ylabel("Benefício líquido")
    ax.set_title("Curva de decisão")
    ax.legend(fontsize=9, frameon=False)
    ax.grid(alpha=0.2)
    fig.tight_layout()
    fig.savefig(FIG / "fig_ml_dca.png", dpi=300, bbox_inches="tight")
    plt.close(fig)

    # 5. Custo-consequência por decil de risco
    prev_test = pd.read_csv(RES / "previsoes_teste_mortalidade.csv")
    coorte = pd.read_csv(COORTE, usecols=["N_AIH", "VAL_TOT", "DIAS_PERM"], low_memory=False)
    custo = prev_test.merge(coorte, on="N_AIH", how="left")
    custo["decil"] = pd.qcut(custo["p_lgbm_completo_sdh_calibrado"], 10, labels=False, duplicates="drop") + 1
    tab_custo = custo.groupby("decil", observed=True).agg(
        n=("N_AIH", "size"),
        prob_media=("p_lgbm_completo_sdh_calibrado", "mean"),
        obitos=("obito_hospitalar", "sum"),
        custo_medio=("VAL_TOT", "mean"),
        custo_total=("VAL_TOT", "sum"),
        permanencia_media=("DIAS_PERM", "mean"),
    ).reset_index()
    tab_custo["share_custo"] = tab_custo["custo_total"] / tab_custo["custo_total"].sum()
    tab_custo.to_csv(TAB / "ml_custo_consequencia.csv", index=False)

    # 6. Calibração por subgrupo
    sub = []
    for col in ["sexo", "raca_cor", "regiao_saude"]:
        for grupo in test[col].dropna().astype(str).unique():
            idx = np.where(test[col].astype(str).to_numpy() == str(grupo))[0]
            if len(idx) < 50:
                continue
            sub.append({"variavel": col, "grupo": str(grupo), "n": len(idx),
                        **calibracao(y_test[idx], p[idx])})
    pd.DataFrame(sub).to_csv(TAB / "ml_calibracao_subgrupos.csv", index=False)

    # 7. Imputação múltipla de raça/cor (M=5)
    imput_feats = ["idade_anos", "sexo", "cid4", "car_int", "regiao_saude",
                   "nat_jur_lab", "complex_lab", "log_hospital_volume", "ano",
                   "fluxo_inter", "pandemia"]
    obs = fit["raca_ausente"].eq(0)
    race_model = LGBMClassifier(objective="multiclass", random_state=SEED, n_jobs=-1,
                                verbosity=-1, n_estimators=300, learning_rate=0.05,
                                num_leaves=15, min_child_samples=50)
    race_cats = [c for c in ["sexo", "cid4", "car_int", "regiao_saude", "nat_jur_lab", "complex_lab"] if c in imput_feats]
    race_model.fit(fit.loc[obs, imput_feats], fit.loc[obs, "raca_cor"].astype(str),
                   categorical_feature=race_cats)
    classes = np.asarray(race_model.classes_)
    probs_fit = race_model.predict_proba(fit.loc[~obs, imput_feats])
    probs_test = race_model.predict_proba(test[test["raca_ausente"].eq(1)][imput_feats])
    rng = np.random.default_rng(SEED)
    imp_metrics = []
    for m_imp in range(5):
        fit_i = fit.copy(); test_i = test.copy()
        fit_i["raca_cor"] = fit_i["raca_cor"].astype("object")
        test_i["raca_cor"] = test_i["raca_cor"].astype("object")
        fit_i.loc[~obs, "raca_cor"] = [rng.choice(classes, p=row) for row in probs_fit]
        test_missing = test_i["raca_ausente"].eq(1)
        test_i.loc[test_missing, "raca_cor"] = [rng.choice(classes, p=row) for row in probs_test]
        for d in (fit_i, test_i):
            d["raca_cor"] = d["raca_cor"].astype("category")
        model = LGBMClassifier(objective="binary", random_state=SEED, n_jobs=-1, verbosity=-1,
                               subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0, **PARAMS)
        mm, _ = treinar_avaliar(f"imputacao_{m_imp+1}", model, FULL_SDH, fit_i, cal, test_i)
        imp_metrics.append(mm)
    tab_imp = pd.DataFrame(imp_metrics)
    tab_imp.to_csv(TAB / "ml_imputacao_raca_metricas.csv", index=False)

    # Rubin rules for calibration coefficients across the 5 imputations.
    from scipy import stats
    rubin = []
    for coef, ep in [("intercepto", "intercepto_ep"), ("inclinacao", "inclinacao_ep")]:
        q = tab_imp[coef].to_numpy(float)
        u = tab_imp[ep].to_numpy(float) ** 2
        m = len(q)
        qbar = float(np.mean(q))
        ubar = float(np.mean(u))
        b = float(np.var(q, ddof=1))
        total = ubar + (1 + 1/m) * b
        df = (m - 1) * (1 + ubar / ((1 + 1/m) * b)) ** 2 if b > 0 else np.inf
        half = float(stats.t.ppf(0.975, df) * np.sqrt(total))
        rubin.append({"parametro": coef, "estimativa": qbar, "ep_total": float(np.sqrt(total)),
                      "ic95_inf": qbar - half, "ic95_sup": qbar + half,
                      "var_entre": b, "var_dentro": ubar})
    pd.DataFrame(rubin).to_csv(TAB / "ml_imputacao_raca_rubin.csv", index=False)

    print("Comparação de modelos:")
    print(tab_comp[["modelo", "auc", "pr_auc", "brier", "inclinacao"]].to_string(index=False))
    print("\nSensibilidade clínica:")
    print(tab_sens[["modelo", "auc", "pr_auc", "brier", "inclinacao"]].to_string(index=False))
    print("\nMissingness raça:")
    print(tab_miss.to_string(index=False))
    print("\nImputação raça (média):")
    print(tab_imp[["auc", "pr_auc", "brier"]].mean().to_string())
    print("\nCusto-consequência:")
    print(tab_custo.to_string(index=False))


if __name__ == "__main__":
    main()
