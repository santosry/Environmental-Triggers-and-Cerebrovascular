# -*- coding: utf-8 -*-
"""Diagnóstico de calibração, bootstrap por hospital e DCA por ano."""
from pathlib import Path
import numpy as np
import pandas as pd
from sklearn.metrics import roc_auc_score, average_precision_score, brier_score_loss
import statsmodels.api as sm

ML=Path(__file__).resolve().parent.parent
p=pd.read_csv(ML/'03_resultados'/'previsoes_teste_mortalidade.csv')
y=p['obito_hospitalar'].astype(int).values
yhat=p['p_lgbm_completo_calibrado'].clip(1e-7,1-1e-7).values
cl=p['CNES'].astype(str).values
rng=np.random.default_rng(20261203)

def metr(yy,pp):
    return dict(auc=roc_auc_score(yy,pp),pr_auc=average_precision_score(yy,pp),brier=brier_score_loss(yy,pp))
def calib(yy,pp):
    pp=np.clip(pp,1e-6,1-1e-6); lg=np.log(pp/(1-pp)); ols=sm.OLS(yy,sm.add_constant(lg)).fit()
    return dict(intercepto=float(ols.params[0]),inclinacao=float(ols.params[1]),
                intercepto_ic95=[float(x) for x in ols.conf_int()[0]],
                inclinacao_ic95=[float(x) for x in ols.conf_int()[1]])
def boot_cluster(yy,pp,cc,n=500):
    clus=np.unique(cc); d={k:np.where(cc==k)[0] for k in clus}; vals={'auc':[],'pr_auc':[],'brier':[]}
    for _ in range(n):
        pick=rng.choice(clus,len(clus),replace=True)
        idx=np.concatenate([d[k] for k in pick])
        yb,pb=yy[idx],pp[idx]
        if yb.min()==yb.max(): continue
        for k,v in metr(yb,pb).items(): vals[k].append(v)
    return {k:[float(np.percentile(v,2.5)),float(np.percentile(v,97.5))] for k,v in vals.items()}
# main
m=metr(y,yhat); m.update({'n':len(y),'eventos':int(y.sum()),'prevalencia':float(y.mean()),'cenario':'modelo_completo','ic95_cluster':boot_cluster(y,yhat,cl,500),'calibracao':calib(y,yhat)})
pd.DataFrame([m]).to_csv(ML/'04_tabelas'/'ml_calibracao_diagnostico_kic.csv',index=False)
# by year
linhas=[]
for ano,d in p.groupby('ano'):
    yy=d['obito_hospitalar'].astype(int).values; pp=d['p_lgbm_completo_calibrado'].clip(1e-7,1-1e-7).values
    mm=metr(yy,pp); mm.update({'ano':int(ano),'n':len(d),'eventos':int(yy.sum()),**calib(yy,pp)})
    th=0.20; pred=pp>=th; tp=(pred & (yy==1)).sum()/len(yy); fp=(pred & (yy==0)).sum()/len(yy)
    nb=tp-fp*th/(1-th); nb_all=yy.mean()-(1-yy.mean())*th/(1-th)
    mm.update({'nb_limiar_020':float(nb),'nb_tratar_todos':float(nb_all),'nb_tratar_nenhum':0.0})
    linhas.append(mm)
pd.DataFrame(linhas).to_csv(ML/'04_tabelas'/'ml_dca_ano_kic.csv',index=False)
# equity with cluster CI
linhas=[]
for col in ['sexo','raca_cor','regiao_saude']:
    for g,d in p.groupby(col):
        yy=d['obito_hospitalar'].astype(int).values; pp=d['p_lgbm_completo_calibrado'].clip(1e-7,1-1e-7).values
        if len(yy)<50 or yy.min()==yy.max(): continue
        mm=metr(yy,pp); mm.update({'variavel':col,'grupo':str(g),'n':len(d),'eventos':int(yy.sum()),'ic95_cluster':boot_cluster(yy,pp,d['CNES'].astype(str).values,200),'calibracao':calib(yy,pp)})
        linhas.append(mm)
pd.DataFrame(linhas).to_csv(ML/'04_tabelas'/'ml_equidade_ic95_kic.csv',index=False)
print(pd.DataFrame([m]).to_string(index=False))
print(pd.DataFrame(linhas).head().to_string(index=False))
