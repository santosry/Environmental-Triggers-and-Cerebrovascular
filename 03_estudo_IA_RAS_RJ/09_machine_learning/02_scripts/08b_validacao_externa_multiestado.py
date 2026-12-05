# -*- coding: utf-8 -*-
"""Validacao externa do modelo transportavel em ES, MG e SP (2022-2024)."""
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
ESTADOS = {
    "ES": ML / "01_dados" / "externo_es" / "ml_externo_es.csv",
    "MG": ML / "01_dados" / "externo_mg" / "ml_externo_mg.csv.gz",
    "SP": ML / "01_dados" / "externo_sp" / "ml_externo_sp.csv.gz",
}
OUT = ML / "04_tabelas"; RES = ML / "03_resultados"
for d in (OUT, RES): d.mkdir(parents=True, exist_ok=True)
SEED = 20261203
PARAMS = dict(num_leaves=15, learning_rate=0.03, n_estimators=400, min_child_samples=100)
PATIENT = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia"]
HOSP = ["nat_jur_lab", "complex_lab", "log_hospital_volume"]
CAT_BASE = ["sexo", "raca_cor", "cid4", "car_int"]
CAT_HOSP = CAT_BASE + ["nat_jur_lab", "complex_lab"]

def logit(p):
    p = np.clip(p, 1e-6, 1-1e-6); return np.log(p/(1-p))
def calib(y,p):
    fit = sm.GLM(y, sm.add_constant(logit(p)), family=sm.families.Binomial()).fit()
    return float(fit.params[0]), float(fit.params[1])
def met(y,p):
    return {"n": int(len(y)), "eventos": int(np.sum(y)), "prevalencia": float(np.mean(y)),
            "auc": float(roc_auc_score(y,p)), "pr_auc": float(average_precision_score(y,p)),
            "brier": float(brier_score_loss(y,p))}
def fit_platt(p,y): return LogisticRegression(max_iter=1000).fit(logit(p).reshape(-1,1),y)
def app_platt(m,p): return m.predict_proba(logit(p).reshape(-1,1))[:,1]
def fit_iso(p,y): return IsotonicRegression(out_of_bounds="clip").fit(p,y)
def app_iso(m,p): return m.predict(p)
def escolher(p,y):
    kf=KFold(n_splits=5,shuffle=True,random_state=SEED); scores={}
    for nome,fit,app in [("platt",fit_platt,app_platt),("isotonica",fit_iso,app_iso)]:
        vals=[]
        for tr,va in kf.split(p):
            m=fit(p[tr],y[tr]); vals.append(brier_score_loss(y[va],app(m,p[va])))
        scores[nome]=float(np.mean(vals))
    nome="platt" if scores["platt"]<=scores["isotonica"] else "isotonica"
    fit=fit_platt if nome=="platt" else fit_iso
    app=app_platt if nome=="platt" else app_iso
    return nome, fit(p,y), app, scores

def prep_cats(frames, cols):
    for c in cols:
        cats=sorted(set().union(*[set(f[c].dropna().astype(str)) for f in frames]))
        for f in frames: f[c]=pd.Categorical(f[c].astype(str),categories=cats)
    return frames

def main():
    rj=pd.read_csv(RJ,low_memory=False); rj["raca_cor"]=rj["raca_cor"].fillna("Sem informacao")
    rj=rj[rj["cid3"].isin(["I60","I61","I62","I63","I64"])].copy()
    frames=[rj]
    for uf,path in ESTADOS.items():
        d=pd.read_csv(path,low_memory=False); d["raca_cor"]=d["raca_cor"].fillna("Sem informacao")
        d=d[d["cid4"].astype(str).str.startswith(("I60","I61","I62","I63","I64"))].copy()
        d["DT_INTER_d"]=pd.to_datetime(d["DT_INTER_d"],errors="coerce")
        d=d.sort_values(["CNES","DT_INTER_d","N_AIH"]).copy()
        d["hospital_volume"]=d.groupby("CNES").cumcount()
        med=float(d.loc[d["hospital_volume"]>0,"hospital_volume"].median())
        d["hospital_volume"]=d["hospital_volume"].fillna(med)
        d["log_hospital_volume"]=np.log1p(d["hospital_volume"])
        d["estado"]=uf; frames.append(d)
    frames=prep_cats(frames, sorted(set(CAT_HOSP)))
    rj=frames[0]; estados={f["estado"].iloc[0]:f for f in frames[1:]}
    linhas=[]
    for nome,feats,cats in [("so_paciente",PATIENT,CAT_BASE),
                            ("paciente_hospital",PATIENT+HOSP,CAT_HOSP)]:
        fit=rj[rj.ano<=2020].copy(); cal=rj[rj.ano==2021].copy()
        model=LGBMClassifier(objective="binary",random_state=SEED,n_jobs=-1,verbosity=-1,
                             subsample=0.8,colsample_bytree=0.8,reg_lambda=1.0,**PARAMS)
        model.fit(fit[feats],fit.obito_hospitalar,categorical_feature=cats)
        p_cal=model.predict_proba(cal[feats])[:,1]
        metodo,calibrador,app,scores=escolher(p_cal,cal.obito_hospitalar.values)
        for uf,d in estados.items():
            p=model.predict_proba(d[feats])[:,1]
            pc=app(calibrador,p)
            m=met(d.obito_hospitalar.values,pc)
            m.update({"modelo":nome,"estado":uf,"conjunto":"2022-2024 bruto",
                      "calibracao":metodo,"intercepto":calib(d.obito_hospitalar.values,pc)[0],
                      "inclinacao":calib(d.obito_hospitalar.values,pc)[1]})
            linhas.append(m)
            dcal=d[d.ano==2022].copy(); dtest=d[d.ano>=2023].copy()
            pcal=model.predict_proba(dcal[feats])[:,1]
            met2,cal2,app2,_=escolher(pcal,dcal.obito_hospitalar.values)
            ptest=model.predict_proba(dtest[feats])[:,1]
            ptc=app2(cal2,ptest)
            m=met(dtest.obito_hospitalar.values,ptc)
            m.update({"modelo":nome,"estado":uf,"conjunto":"2023-2024 recalibrado local",
                      "calibracao":met2,"intercepto":calib(dtest.obito_hospitalar.values,ptc)[0],
                      "inclinacao":calib(dtest.obito_hospitalar.values,ptc)[1]})
            linhas.append(m)
    tab=pd.DataFrame(linhas)
    tab.to_csv(OUT/"ml_validacao_externa_multiestado.csv",index=False)
    print(tab.to_string(index=False))

if __name__=="__main__": main()
