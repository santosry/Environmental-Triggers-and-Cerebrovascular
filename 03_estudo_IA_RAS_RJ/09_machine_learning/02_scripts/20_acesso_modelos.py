# -*- coding: utf-8 -*-
"""Testa acesso territorial (distancia a municipio com UTI) nos modelos."""
from pathlib import Path
import warnings
import numpy as np, pandas as pd, lightgbm as lgb
from sklearn.metrics import roc_auc_score, brier_score_loss, average_precision_score, mean_absolute_error, mean_squared_error, r2_score
warnings.filterwarnings("ignore")
ML=Path(__file__).resolve().parent.parent; DADOS=ML/"01_dados"; TAB=ML/"04_tabelas"; RES=ML/"03_resultados"; R=20261203
acc_reg=pd.read_csv(ML.parent/"01_dados"/"acesso"/"acesso_uti_regiao_ano.csv")
acc_mun=pd.read_csv(ML.parent/"01_dados"/"acesso"/"acesso_uti_municipio_ano.csv",dtype={"ibge6":str})
acc_mun["ibge6"]=acc_mun.ibge6.str.zfill(6)
# demanda
dem=pd.read_csv(DADOS/"ml_internacoes_cnes_sidra.csv")
dem["ano_mes"]=pd.to_datetime(dem.ano_mes); dem["regiao_saude"]=dem.regiao_saude.astype("category")
dem=dem.merge(acc_reg,left_on=["regiao_saude","ano"],right_on=["macro_regiao","ano"],how="left",suffixes=("","_acc"))
dem["regiao_saude"]=dem["regiao_saude"].astype("category")
dem=dem.sort_values(["regiao_saude","ano_mes"])
for c in ["dist_uti_media","dist_uti_min","pct_pop_50km","pct_pop_100km"]:
    dem[f"{c}_lag1"]=dem.groupby("regiao_saude")[c].shift(1).fillna(dem[c])
base=["regiao_saude","mes_sin","mes_cos","log_populacao","hospitais_lag1","taxa_lag1","taxa_ma3","taxa_lag12","taxa_ma12","pandemia"]
acc=["dist_uti_media_lag1","dist_uti_min_lag1","pct_pop_50km_lag1","pct_pop_100km_lag1"]
tr=dem[(dem.ano>=2015)&(dem.ano<=2021)]; te=dem[(dem.ano>=2022)&(dem.ano<=2024)]
params=dict(objective="regression",n_estimators=300,learning_rate=0.03,num_leaves=7,min_child_samples=30,subsample=0.8,colsample_bytree=0.8,reg_lambda=1.0,random_state=R,n_jobs=-1,verbosity=-1)
def mr(y,p): return dict(n=len(y),mae=mean_absolute_error(y,p),rmse=np.sqrt(mean_squared_error(y,p)),r2=r2_score(y,p),mape=100*np.mean(np.abs((y-p)/np.clip(y,1e-6,None))))
rows=[]
for nome,fs in [("base",base),("base_acesso",base+acc)]:
    m=lgb.LGBMRegressor(**params); m.fit(tr[fs],tr.log_taxa,categorical_feature=["regiao_saude"])
    p=np.expm1(m.predict(te[fs])); x=mr(te.taxa_internacao.values,p); x["modelo"]=nome; rows.append(x)
pd.DataFrame(rows).to_csv(TAB/"ml_acesso_demanda_metricas.csv",index=False)
print("Demanda acesso\n",pd.DataFrame(rows).to_string(index=False))
# mortalidade 30d
mor=pd.read_csv(DADOS/"ml_mortalidade_30d.csv.gz",low_memory=False)
mor["MUNIC_RES6"]=mor.MUNIC_RES6.astype(str).str.zfill(6)
mor=merge_acc=mor.merge(acc_mun[["ibge6","ano","dist_uti_km"]],left_on=["MUNIC_RES6","ano"],right_on=["ibge6","ano"],how="left")
mor["dist_uti_km"]=mor.dist_uti_km.fillna(mor.dist_uti_km.median())
mor["dist_uti_50"]= (mor.dist_uti_km>50).astype(int); mor["dist_uti_100"]=(mor.dist_uti_km>100).astype(int)
cat=["sexo","raca_cor","cid4","car_int","regiao_saude","nat_jur_lab","complex_lab"]
for c in cat: mor[c]=mor[c].astype("category")
F=["idade_anos","sexo","raca_cor","cid4","car_int","fluxo_inter","pandemia","regiao_saude","nat_jur_lab","complex_lab","log_hospital_volume","alfabetizacao_2022","log_renda_media","log_renda_mediana","log_densidade"]
acc2=["dist_uti_km","dist_uti_50","dist_uti_100"]
fit=mor[mor.ano<=2020]; cal=mor[mor.ano==2021]; tst=mor[mor.ano>=2022]
yfit=fit.obito_30d_hosp; ycal=cal.obito_30d_hosp; yte=tst.obito_30d_hosp
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import KFold
def logit(p): p=np.clip(p,1e-6,1-1e-6); return np.log(p/(1-p))
rows=[]
for nome,fs in [("base",F),("base_acesso",F+acc2)]:
    m=lgb.LGBMClassifier(objective="binary",num_leaves=15,learning_rate=0.03,n_estimators=400,min_child_samples=100,random_state=R,n_jobs=-1,verbosity=-1,subsample=0.8,colsample_bytree=0.8,reg_lambda=1.0)
    m.fit(fit[fs],yfit,categorical_feature=cat)
    pc=m.predict_proba(cal[fs])[:,1]; kf=KFold(5,shuffle=True,random_state=R); bp=[]; bi=[]
    for a,b in kf.split(pc):
        lr=LogisticRegression(max_iter=1000).fit(logit(pc[a]).reshape(-1,1),ycal.iloc[a]); bp.append(brier_score_loss(ycal.iloc[b],lr.predict_proba(logit(pc[b]).reshape(-1,1))[:,1]))
        iso=IsotonicRegression(out_of_bounds="clip").fit(pc[a],ycal.iloc[a]); bi.append(brier_score_loss(ycal.iloc[b],iso.predict(pc[b])))
    if np.mean(bp)<=np.mean(bi):
        calmod=LogisticRegression(max_iter=1000).fit(logit(pc).reshape(-1,1),ycal); p=calmod.predict_proba(logit(m.predict_proba(tst[fs])[:,1]).reshape(-1,1))[:,1]
    else:
        calmod=IsotonicRegression(out_of_bounds="clip").fit(pc,ycal); p=calmod.predict(m.predict_proba(tst[fs])[:,1])
    rows.append(dict(modelo=nome,n=len(yte),eventos=int(yte.sum()),auc=roc_auc_score(yte,p),pr_auc=average_precision_score(yte,p),brier=brier_score_loss(yte,p)))
pd.DataFrame(rows).to_csv(TAB/"ml_acesso_mortalidade_metricas.csv",index=False)
print("Mortalidade 30d acesso\n",pd.DataFrame(rows).to_string(index=False))
