# -*- coding: utf-8 -*-
"""Modelo de obito em 30 dias (desfecho primario: obito hospitalar <=30 dias)."""
from pathlib import Path
import warnings
import numpy as np, pandas as pd
import lightgbm as lgb
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score, brier_score_loss, average_precision_score, log_loss
from sklearn.model_selection import KFold
warnings.filterwarnings("ignore")
ML=Path(__file__).resolve().parent.parent; DADOS=ML/"01_dados"; TAB=ML/"04_tabelas"; RES=ML/"03_resultados"
R=20261203
# merge
base=pd.read_csv(ML.parent/"01_dados"/"processados"/"coorte_30d.csv",low_memory=False)
base["CNES"]=base["CNES"].astype(str).str.zfill(7)
base["DT_INTER_d"]=pd.to_datetime(base["DT_INTER"]).dt.strftime("%Y-%m-%d")
ml=pd.read_csv(DADOS/"ml_mortalidade.csv.gz",low_memory=False)
ml["CNES"]=ml["CNES"].astype(str).str.zfill(7)
ml["DT_INTER_d"]=pd.to_datetime(ml["DT_INTER_d"]).dt.strftime("%Y-%m-%d")
# a base de ML foi gerada na mesma ordem da coorte; usar id de linha e conferir N_AIH
base["row_id"]=range(len(base)); ml["row_id"]=range(len(ml))
assert (base["N_AIH"].astype(str).values==ml["N_AIH"].astype(str).values).all()
use=["row_id","obito_30d_hosp","obito_30d_sim","DIAS_PERM","tipo_link","id_sim"]
x=ml.merge(base[use],on="row_id",how="left")
print("linhas ml",len(ml),"merge",len(x),"sem 30d",x.obito_30d_hosp.isna().sum())
x["obito_30d_hosp"]=x["obito_30d_hosp"].fillna(0).astype(int)
x["obito_30d_sim"]=x["obito_30d_sim"].fillna(0).astype(int)
x.to_csv(DADOS/"ml_mortalidade_30d.csv.gz",index=False,compression="gzip")
# features
cat=["sexo","raca_cor","cid4","car_int","regiao_saude","nat_jur_lab","complex_lab"]
for c in cat: x[c]=x[c].astype("category")
F=["idade_anos","sexo","raca_cor","cid4","car_int","fluxo_inter","pandemia","regiao_saude",
   "nat_jur_lab","complex_lab","log_hospital_volume","alfabetizacao_2022","log_renda_media",
   "log_renda_mediana","log_densidade"]
fit=x[x.ano<=2020]; cal=x[x.ano==2021]; te=x[x.ano>=2022]
yfit=fit["obito_30d_hosp"]; ycal=cal["obito_30d_hosp"]; yte=te["obito_30d_hosp"]
params=dict(objective="binary",num_leaves=15,learning_rate=0.03,n_estimators=400,
            min_child_samples=100,random_state=R,n_jobs=-1,verbosity=-1,subsample=0.8,
            colsample_bytree=0.8,reg_lambda=1.0)
m=lgb.LGBMClassifier(**params); m.fit(fit[F],yfit,categorical_feature=cat)
def logit(p): p=np.clip(p,1e-6,1-1e-6); return np.log(p/(1-p))
pcal=m.predict_proba(cal[F])[:,1]
# choose calibrator by CV
kf=KFold(5,shuffle=True,random_state=R); bp=[]; bi=[]
for tr,va in kf.split(pcal):
    lr=LogisticRegression(max_iter=1000).fit(logit(pcal[tr]).reshape(-1,1),ycal.iloc[tr])
    bp.append(brier_score_loss(ycal.iloc[va],lr.predict_proba(logit(pcal[va]).reshape(-1,1))[:,1]))
    iso=IsotonicRegression(out_of_bounds="clip").fit(pcal[tr],ycal.iloc[tr])
    bi.append(brier_score_loss(ycal.iloc[va],iso.predict(pcal[va])))
if np.mean(bp)<=np.mean(bi):
    cal=LogisticRegression(max_iter=1000).fit(logit(pcal).reshape(-1,1),ycal)
    p=cal.predict_proba(logit(m.predict_proba(te[F])[:,1]).reshape(-1,1))[:,1]; metodo="platt"
else:
    cal=IsotonicRegression(out_of_bounds="clip").fit(pcal,ycal)
    p=cal.predict(m.predict_proba(te[F])[:,1]); metodo="isotonic"
# metrics
def metrics(y,p):
    p=np.clip(p,1e-7,1-1e-7)
    return dict(n=len(y),eventos=int(y.sum()),prevalencia=float(y.mean()),
                auc=roc_auc_score(y,p),pr_auc=average_precision_score(y,p),
                brier=brier_score_loss(y,p),log_loss=log_loss(y,p))
def calib(y,p):
    p=np.clip(p,1e-6,1-1e-6); z=np.log(p/(1-p)); X=np.column_stack([np.ones(len(z)),z])
    b=np.linalg.lstsq(X,y,rcond=None)[0]; r=y-X@b; s2=r@r/max(len(y)-2,1)
    se=np.sqrt(np.diag(s2*np.linalg.inv(X.T@X)))
    return dict(intercepto=b[0],intercepto_lo=b[0]-1.96*se[0],intercepto_hi=b[0]+1.96*se[0],
                inclinacao=b[1],inclinacao_lo=b[1]-1.96*se[1],inclinacao_hi=b[1]+1.96*se[1])
# cluster bootstrap
rng=np.random.default_rng(R); ug=te.CNES.unique(); boot=[]
for _ in range(300):
    gs=rng.choice(ug,size=len(ug),replace=True)
    idx=np.concatenate([np.where(te.CNES.values==g)[0] for g in gs])
    yy=yte.values[idx]; pp=p[idx]
    if yy.min()==yy.max(): continue
    boot.append([roc_auc_score(yy,pp),brier_score_loss(yy,pp),average_precision_score(yy,pp)])
ci=np.percentile(np.array(boot),[2.5,97.5],axis=0)
res=metrics(yte.values,p); res.update(calib(yte.values,p)); res.update(dict(modelo="lgbm_30d",calibrador=metodo,
    auc_lo=ci[0,0],auc_hi=ci[1,0],brier_lo=ci[0,1],brier_hi=ci[1,1],pr_auc_lo=ci[0,2],pr_auc_hi=ci[1,2]))
pd.DataFrame([res]).to_csv(TAB/"ml_30d_metricas.csv",index=False)
prev=te[["N_AIH","CNES","ano","sexo","raca_cor","regiao_saude","obito_hospitalar","obito_30d_hosp","obito_30d_sim"]].copy()
prev["p_30d"]=p; prev["p_hosp"]=m.predict_proba(te[F])[:,1]
prev.to_csv(RES/"previsoes_30d.csv",index=False)
print(pd.DataFrame([res]).to_string(index=False))
