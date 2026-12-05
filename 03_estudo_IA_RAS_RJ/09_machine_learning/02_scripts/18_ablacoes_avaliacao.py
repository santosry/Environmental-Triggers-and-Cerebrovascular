# -*- coding: utf-8 -*-
"""Ablacoes CNES/SIDRA, DCA com bootstrap agrupado e equidade."""
from pathlib import Path
import warnings
import numpy as np
import pandas as pd
import lightgbm as lgb
from sklearn.metrics import roc_auc_score, brier_score_loss, average_precision_score, mean_absolute_error, mean_squared_error, r2_score
warnings.filterwarnings("ignore")
ML = Path(__file__).resolve().parent.parent
DADOS = ML/"01_dados"; TAB = ML/"04_tabelas"; RES = ML/"03_resultados"
R = 20261203

def met_reg(y,p):
    return dict(n=len(y), mae=mean_absolute_error(y,p), rmse=np.sqrt(mean_squared_error(y,p)),
                r2=r2_score(y,p), mape=100*np.mean(np.abs((y-p)/np.clip(y,1e-6,None))))

def ablacao_demanda():
    df = pd.read_csv(DADOS/"ml_internacoes_cnes_sidra.csv")
    df["ano_mes"]=pd.to_datetime(df["ano_mes"]); df["regiao_saude"]=df["regiao_saude"].astype("category")
    df=df.sort_values(["regiao_saude","ano_mes"]).reset_index(drop=True)
    base=["regiao_saude","mes_sin","mes_cos","log_populacao","hospitais_lag1","taxa_lag1","taxa_ma3","taxa_lag12","taxa_ma12","pandemia"]
    cnes=["leitos_por_100k_lag1","uti_por_100k_lag1","uti_por_100leitos_lag1","n_hosp_uti_lag1","pct_hosp_uti_lag1"]
    sidra=["pct_60mais","pct_0_14","pct_fem","indice_envelhecimento","alfabetizacao_2022","log_renda_media","log_densidade"]
    tr=df[(df.ano>=2015)&(df.ano<=2021)]; te=df[(df.ano>=2022)&(df.ano<=2024)]
    params=dict(objective="regression",n_estimators=300,learning_rate=0.03,num_leaves=7,min_child_samples=30,
                subsample=0.8,colsample_bytree=0.8,reg_lambda=1.0,random_state=R,n_jobs=-1,verbosity=-1)
    linhas=[]
    for nome,fs in [("base",base),("base_cnes",base+cnes),("base_sidra",base+sidra),("base_cnes_sidra",base+cnes+sidra)]:
        m=lgb.LGBMRegressor(**params); m.fit(tr[fs],tr["log_taxa"],categorical_feature=["regiao_saude"])
        p=np.expm1(m.predict(te[fs])); x=met_reg(te["taxa_internacao"].values,p); x["modelo"]=nome; linhas.append(x)
        pd.DataFrame({"y":te["taxa_internacao"].values,"p":p,"ano":te["ano"].values,"regiao_saude":te["regiao_saude"].astype(str).values}).to_csv(RES/f"previsoes_ablacao_{nome}.csv",index=False)
    tab=pd.DataFrame(linhas); tab.to_csv(TAB/"ml_cnes_ablacao_demanda.csv",index=False)
    print(tab.to_string(index=False))

def dca_equidade():
    prev=pd.read_csv(RES/"previsoes_mortalidade_cnes.csv")
    y=prev["obito_hospitalar"].values.astype(int)
    groups=prev["CNES"].astype(str).values
    rng=np.random.default_rng(R)
    ug=np.unique(groups)
    idx_by_g={g:np.where(groups==g)[0] for g in ug}
    thresholds=np.arange(0.05,0.51,0.05)
    linhas=[]
    for nome in ["p_atual","p_atual_cnes"]:
        p=prev[nome].values
        for t in thresholds:
            def nb(yy,pp):
                pred=pp>=t; tp=np.sum(pred&(yy==1)); fp=np.sum(pred&(yy==0))
                return tp/len(yy)-fp/len(yy)*t/(1-t)
            obs=nb(y,p); boots=[]
            for _ in range(100):
                gs=rng.choice(ug,size=len(ug),replace=True)
                ii=np.concatenate([idx_by_g[g] for g in gs])
                boots.append(nb(y[ii],p[ii]))
            linhas.append(dict(modelo=nome,limiar=float(t),net_benefit=float(obs),nb_lo=float(np.percentile(boots,2.5)),nb_hi=float(np.percentile(boots,97.5))))
    pd.DataFrame(linhas).to_csv(TAB/"ml_cnes_dca.csv",index=False)
    print("DCA ok")
    eq=[]
    for col in ["sexo","raca_cor","regiao_saude"]:
        for g in prev[col].astype(str).unique():
            ii=np.where(prev[col].astype(str).values==g)[0]
            if len(ii)<50 or y[ii].min()==y[ii].max(): continue
            for nome in ["p_atual","p_atual_cnes"]:
                p=prev[nome].values[ii]; yy=y[ii]
                eq.append(dict(variavel=col,grupo=g,modelo=nome,n=len(ii),eventos=int(yy.sum()),
                               auc=roc_auc_score(yy,p),brier=brier_score_loss(yy,p),
                               pr_auc=average_precision_score(yy,p)))
    pd.DataFrame(eq).to_csv(TAB/"ml_cnes_equidade.csv",index=False)
    print("Equidade ok")

def reperfusao():
    coorte=pd.read_csv(ML.parent/"01_dados"/"processados"/"coorte_glmm_2014_2024.csv",usecols=["ano","PROC_REA"],low_memory=False)
    coorte["PROC_REA"]=coorte["PROC_REA"].astype(str).str.zfill(10)
    cod={"trombolise":"0303040300","trombectomia":"0403070171","avc_geral":"0303040149"}
    linhas=[]
    for nome,c in cod.items():
        s=coorte[coorte.PROC_REA==c]
        linhas.append(dict(procedimento=nome,codigo_sigtap=c,n=len(s),pct=100*len(s)/len(coorte),anos=",".join(map(str,sorted(s.ano.unique()))) if len(s) else ""))
    pd.DataFrame(linhas).to_csv(TAB/"ml_sigtap_reperfusao.csv",index=False)
    print(pd.DataFrame(linhas).to_string(index=False))

if __name__=="__main__":
    ablacao_demanda()
    dca_equidade()
    reperfusao()
