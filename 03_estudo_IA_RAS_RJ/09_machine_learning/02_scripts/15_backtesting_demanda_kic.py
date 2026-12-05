# -*- coding: utf-8 -*-
"""Backtesting com origem móvel para o modelo de demanda."""
from __future__ import annotations
from pathlib import Path
import numpy as np
import pandas as pd
from lightgbm import LGBMRegressor
from sklearn.metrics import mean_absolute_error, mean_squared_error, r2_score

ML = Path(__file__).resolve().parent.parent
FEATURES = ["regiao_saude","mes_sin","mes_cos","log_populacao","hospitais_lag1","taxa_lag1","taxa_ma3","taxa_lag12","taxa_ma12","pandemia"]
CAT = ["regiao_saude"]
RANDOM_STATE = 20261203

def metricas(y,p):
    y=np.asarray(y,float); p=np.asarray(p,float)
    return {"n":int(len(y)),"mae":float(mean_absolute_error(y,p)),
            "rmse":float(np.sqrt(mean_squared_error(y,p))),
            "r2":float(r2_score(y,p)),
            "mape":float(np.mean(np.abs((y-p)/np.clip(y,1e-6,None)))*100)}

df=pd.read_csv(ML/"01_dados"/"ml_internacoes_mensais.csv")
df["ano_mes"]=pd.to_datetime(df["ano_mes"])
df["regiao_saude"]=df["regiao_saude"].astype("category")
df=df.sort_values(["regiao_saude","ano_mes"]).reset_index(drop=True)
df["taxa_naive"]=df.groupby("regiao_saude")["taxa_internacao"].shift(12)
linhas=[]
for ano_teste in (2022,2023,2024):
    treino=df[(df["ano"]>=2015)&(df["ano"]<ano_teste)].copy()
    teste=df[df["ano"]==ano_teste].copy()
    model=LGBMRegressor(objective="regression",n_estimators=300,learning_rate=0.03,num_leaves=7,
                        min_child_samples=30,subsample=0.8,colsample_bytree=0.8,reg_lambda=1.0,
                        random_state=RANDOM_STATE,n_jobs=-1,verbosity=-1)
    model.fit(treino[FEATURES],treino["log_taxa"].values,categorical_feature=CAT)
    resid=treino["log_taxa"].values-model.predict(treino[FEATURES])
    smear=float(np.mean(np.exp(resid)))
    p=np.expm1(model.predict(teste[FEATURES])+np.log(smear))
    for nome, pred in [("lgbm",p),("naive_sazonal",teste["taxa_naive"].values)]:
        mask=~np.isnan(pred)
        m=metricas(teste["taxa_internacao"].values[mask],pred[mask])
        m.update({"ano_teste":ano_teste,"modelo":nome})
        linhas.append(m)
out=pd.DataFrame(linhas)
out.to_csv(ML/"04_tabelas"/"ml_internacoes_backtesting_kic.csv",index=False)
print(out.to_string(index=False))
