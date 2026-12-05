# -*- coding: utf-8 -*-
"""Sensibilidade do modelo de óbito: exclusão de G45/G46 e I64."""
from __future__ import annotations
import importlib.util
from pathlib import Path
import numpy as np
import pandas as pd
from lightgbm import LGBMClassifier

ML = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("mort", ML / "02_scripts" / "02_treinar_mortalidade.py")
mort = importlib.util.module_from_spec(spec); spec.loader.exec_module(mort)

df = pd.read_csv(ML / "01_dados" / "ml_mortalidade.csv.gz", low_memory=False)
df["DT_INTER_d"] = pd.to_datetime(df["DT_INTER_d"], errors="coerce")
for c in mort.CAT_FULL:
    df[c] = df[c].astype("category")
params = dict(num_leaves=15, learning_rate=0.03, n_estimators=400, min_child_samples=100)

cenarios = {
    "principal": df,
    "sem_G45_G46": df[~df["cid4"].astype(str).str.startswith(("G45", "G46"))],
    "sem_I64": df[~df["cid4"].astype(str).str.startswith("I64")],
    "sem_G45_G46_e_I64": df[~df["cid4"].astype(str).str.startswith(("G45", "G46", "I64"))],
    "apenas_I60_I64": df[df["cid4"].astype(str).str.startswith(("I60", "I61", "I62", "I63", "I64"))],
}
linhas = []
for nome, d in cenarios.items():
    fit = d[d["ano"] <= 2020]; cal = d[d["ano"] == 2021]; test = d[d["ano"] >= 2022]
    yfit = fit["obito_hospitalar"].astype(int); ycal = cal["obito_hospitalar"].astype(int); ytest = test["obito_hospitalar"].astype(int)
    model = LGBMClassifier(objective="binary", random_state=mort.RANDOM_STATE, n_jobs=-1,
                           verbosity=-1, subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0, **params)
    model.fit(fit[mort.FULL], yfit, categorical_feature=mort.CAT_FULL)
    p_cal = model.predict_proba(cal[mort.FULL])[:, 1]
    p_test = model.predict_proba(test[mort.FULL])[:, 1]
    metodo, calibrador, info = mort.escolher_calibrador(p_cal, ycal.values)
    p = mort.aplicar_calibrador(metodo, calibrador, p_test)
    m = mort.metricas(ytest.values, p)
    m["ic95"] = mort.bootstrap_ci(ytest.values, p)
    m["calibracao"] = mort.calibracao(ytest.values, p)
    m.update({"cenario": nome, "n_treino": len(fit), "eventos_treino": int(yfit.sum()),
              "n_teste": len(test), "eventos_teste": int(ytest.sum()),
              "calibrador": metodo})
    linhas.append(m)
    print(nome, "AUC", round(m["auc"], 3), "Brier", round(m["brier"], 3),
          "slope", round(m["calibracao"]["inclinacao"], 3), "n", len(test))
out = pd.DataFrame(linhas)
out.to_csv(ML / "04_tabelas" / "ml_sensibilidade_coorte_kic.csv", index=False)
print(out[["cenario","n_teste","eventos_teste","auc","pr_auc","brier","calibrador"]].to_string(index=False))
