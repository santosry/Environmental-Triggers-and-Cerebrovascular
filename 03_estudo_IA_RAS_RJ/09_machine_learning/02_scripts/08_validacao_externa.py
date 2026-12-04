# -*- coding: utf-8 -*-
"""Validacao externa do modelo de obito em outro estado (ES, 2022-2024).

Treina modelos transportaveis no RJ (2014-2020), calibra em 2021 e avalia
no ES. Compara modelo so-paciente e modelo paciente+hospital, sem regiao
de saude e sem indicadores municipais, que nao sao transportaveis.
"""
from __future__ import annotations
import warnings
from pathlib import Path
import numpy as np
import pandas as pd
from lightgbm import LGBMClassifier
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import average_precision_score, brier_score_loss, roc_auc_score
from sklearn.model_selection import KFold
import statsmodels.api as sm

warnings.filterwarnings("ignore")
ML = Path(__file__).resolve().parent.parent
RJ = ML / "01_dados" / "ml_mortalidade.csv.gz"
ES = ML / "01_dados" / "externo_es" / "ml_externo_es.csv"
RES = ML / "03_resultados"; TAB = ML / "04_tabelas"; FIG = ML / "05_figuras"
for d in (RES, TAB, FIG): d.mkdir(parents=True, exist_ok=True)
SEED = 20261203
PARAMS = dict(num_leaves=15, learning_rate=0.03, n_estimators=400, min_child_samples=100)
PATIENT = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia"]
HOSP = ["nat_jur_lab", "complex_lab", "log_hospital_volume"]
CAT_BASE = ["sexo", "raca_cor", "cid4", "car_int"]
CAT_HOSP = CAT_BASE + ["nat_jur_lab", "complex_lab"]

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
    return {"n": int(len(y)), "eventos": int(np.sum(y)), "prevalencia": float(np.mean(y)),
            "auc": float(roc_auc_score(y, p)), "pr_auc": float(average_precision_score(y, p)),
            "brier": float(brier_score_loss(y, p))}
def escolher(p, y):
    kf = KFold(n_splits=5, shuffle=True, random_state=SEED)
    scores = {}
    for metodo in ("platt", "isotonic"):
        vals = []
        for tr, va in kf.split(p):
            m = fit_cal(p[tr], y[tr], metodo)
            vals.append(brier_score_loss(y[va], apply_cal(m, p[va], metodo)))
        scores[metodo] = float(np.mean(vals))
    metodo = "platt" if scores["platt"] <= scores["isotonic"] else "isotonic"
    return metodo, fit_cal(p, y, metodo), scores

def preparar_categorias(rj, es, cols):
    for c in cols:
        cats = sorted(set(rj[c].dropna().astype(str)) | set(es[c].dropna().astype(str)))
        rj[c] = pd.Categorical(rj[c].astype(str), categories=cats)
        es[c] = pd.Categorical(es[c].astype(str), categories=cats)
    return rj, es

def avaliar(nome, feats, cats, rj, es):
    fit = rj[rj.ano <= 2020].copy(); cal = rj[rj.ano == 2021].copy(); test_rj = rj[rj.ano >= 2022].copy()
    model = LGBMClassifier(objective="binary", random_state=SEED, n_jobs=-1, verbosity=-1,
                           subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0, **PARAMS)
    model.fit(fit[feats], fit.obito_hospitalar, categorical_feature=cats)
    p_cal = model.predict_proba(cal[feats])[:, 1]
    metodo, calibrador, scores = escolher(p_cal, cal.obito_hospitalar.values)
    linhas = []
    es_cal = es[es.ano == 2022].copy()
    es_test = es[es.ano >= 2023].copy()
    for conjunto, df in [("RJ 2022-2024", test_rj), ("ES 2022-2024", es),
                         ("ES 2023-2024 (bruto)", es_test)]:
        p = model.predict_proba(df[feats])[:, 1]
        pc = apply_cal(calibrador, p, metodo)
        m = metricas(df.obito_hospitalar.values, pc)
        m.update({"modelo": nome, "conjunto": conjunto, "calibracao": metodo,
                  "intercepto": calib(df.obito_hospitalar.values, pc)[0],
                  "inclinacao": calib(df.obito_hospitalar.values, pc)[1]})
        linhas.append(m)
        if conjunto.startswith("ES"):
            pd.DataFrame({"N_AIH": df.N_AIH.values, "obito_hospitalar": df.obito_hospitalar.values,
                          "p_externo": pc}).to_csv(RES / f"previsoes_externo_es_{nome}.csv", index=False)
    # Recalibracao local no ES: calibra em 2022, testa 2023-2024.
    p_ecal = model.predict_proba(es_cal[feats])[:, 1]
    met2, cal2, _ = escolher(p_ecal, es_cal.obito_hospitalar.values)
    p_etest = model.predict_proba(es_test[feats])[:, 1]
    p_etest_c = apply_cal(cal2, p_etest, met2)
    m = metricas(es_test.obito_hospitalar.values, p_etest_c)
    m.update({"modelo": nome, "conjunto": "ES 2023-2024 (recalibrado local)",
              "calibracao": met2, "intercepto": calib(es_test.obito_hospitalar.values, p_etest_c)[0],
              "inclinacao": calib(es_test.obito_hospitalar.values, p_etest_c)[1]})
    linhas.append(m)
    return linhas

def main():
    rj = pd.read_csv(RJ, low_memory=False)
    es = pd.read_csv(ES, low_memory=False)
    rj["raca_cor"] = rj["raca_cor"].fillna("Sem informacao")
    es["raca_cor"] = es["raca_cor"].fillna("Sem informacao")
    rj, es = preparar_categorias(rj, es, sorted(set(CAT_HOSP)))
    linhas = []
    linhas += avaliar("so_paciente", PATIENT, CAT_BASE, rj, es)
    linhas += avaliar("paciente_hospital", PATIENT + HOSP, CAT_HOSP, rj, es)
    tab = pd.DataFrame(linhas)
    tab.to_csv(TAB / "ml_validacao_externa.csv", index=False)
    print(tab[["modelo","conjunto","n","eventos","prevalencia","auc","pr_auc","brier","intercepto","inclinacao"]].to_string(index=False))

if __name__ == "__main__":
    main()
