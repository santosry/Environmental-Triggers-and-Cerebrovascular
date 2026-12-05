# -*- coding: utf-8 -*-
"""Intervalos conformais para demanda e obito em 30 dias."""
from pathlib import Path
import warnings
import numpy as np, pandas as pd, lightgbm as lgb
warnings.filterwarnings("ignore")
ML=Path(__file__).resolve().parent.parent; DADOS=ML/"01_dados"; TAB=ML/"04_tabelas"; R=20261203
# demanda: treino 2015-2020, calibracao 2021, teste 2022-2024
d=pd.read_csv(DADOS/"ml_internacoes_cnes_sidra.csv"); d["ano_mes"]=pd.to_datetime(d.ano_mes); d["regiao_saude"]=d.regiao_saude.astype("category")
base=["regiao_saude","mes_sin","mes_cos","log_populacao","hospitais_lag1","taxa_lag1","taxa_ma3","taxa_lag12","taxa_ma12","pandemia"]
tr=d[(d.ano>=2015)&(d.ano<=2020)]; ca=d[d.ano==2021]; te=d[d.ano>=2022]
params=dict(objective="regression",n_estimators=300,learning_rate=0.03,num_leaves=7,min_child_samples=30,subsample=0.8,colsample_bytree=0.8,reg_lambda=1.0,random_state=R,n_jobs=-1,verbosity=-1)
m=lgb.LGBMRegressor(**params); m.fit(tr[base],tr.log_taxa,categorical_feature=["regiao_saude"])
pc=m.predict(ca[base]); pt=m.predict(te[base]); yc=ca.log_taxa.values; yt=te.log_taxa.values
q=np.quantile(np.abs(yc-pc),0.90)
lo=np.expm1(pt-q); hi=np.expm1(pt+q); y=te.taxa_internacao.values
cov=((y>=lo)&(y<=hi)).mean(); width=np.mean(hi-lo)
pd.DataFrame([dict(desfecho="demanda",nivel=0.90,n=len(y),cobertura=cov,largura_media=width,q=q)]).to_csv(TAB/"ml_conformal_demanda.csv",index=False)
# obito 30d: ajuste 2014-2020, calibracao 2021, teste 2022-2024
x=pd.read_csv(DADOS/"ml_mortalidade_30d.csv.gz",low_memory=False)
cat=["sexo","raca_cor","cid4","car_int","regiao_saude","nat_jur_lab","complex_lab"]
for c in cat: x[c]=x[c].astype("category")
F=["idade_anos","sexo","raca_cor","cid4","car_int","fluxo_inter","pandemia","regiao_saude","nat_jur_lab","complex_lab","log_hospital_volume","alfabetizacao_2022","log_renda_media","log_renda_mediana","log_densidade"]
fit=x[x.ano<=2020]; cal=x[x.ano==2021]; tst=x[x.ano>=2022]
m=lgb.LGBMClassifier(objective="binary",num_leaves=15,learning_rate=0.03,n_estimators=400,min_child_samples=100,random_state=R,n_jobs=-1,verbosity=-1,subsample=0.8,colsample_bytree=0.8,reg_lambda=1.0)
m.fit(fit[F],fit.obito_30d_hosp,categorical_feature=cat)
pc=m.predict_proba(cal[F])[:,1]; pt=m.predict_proba(tst[F])[:,1]; yc=cal.obito_30d_hosp.values; yt=tst.obito_30d_hosp.values
q=np.quantile(np.abs(yc-pc),0.90); lo=np.clip(pt-q,0,1); hi=np.clip(pt+q,0,1)
cov=((yt>=lo)&(yt<=hi)).mean(); width=np.mean(hi-lo)
pd.DataFrame([dict(desfecho="obito_30d",nivel=0.90,n=len(yt),cobertura=cov,largura_media=width,q=q)]).to_csv(TAB/"ml_conformal_mortalidade.csv",index=False)
print("demanda",cov,width,q); print("obito",((yt>=lo)&(yt<=hi)).mean(),width,q)
