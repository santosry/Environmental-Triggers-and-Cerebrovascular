# -*- coding: utf-8 -*-
"""Analises adicionais com CNES, SIDRA e avaliacao robusta."""
from __future__ import annotations

import warnings
from pathlib import Path

import lightgbm as lgb
import numpy as np
import pandas as pd
import shap
from sklearn.calibration import calibration_curve
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    average_precision_score, brier_score_loss, log_loss, mean_absolute_error,
    mean_squared_error, r2_score, roc_auc_score,
)
from sklearn.model_selection import KFold

warnings.filterwarnings("ignore")

ML = Path(__file__).resolve().parent.parent
DADOS = ML / "01_dados"
CNES_DIR = ML.parent / "01_dados" / "cnes"
SIDRA_IDADE = ML.parent / "01_dados" / "sidra_populacao_idade_sexo_2022.csv"
TAB = ML / "04_tabelas"
RES = ML / "03_resultados"
TAB.mkdir(exist_ok=True)
RES.mkdir(exist_ok=True)
RANDOM_STATE = 20261203
N_BOOT = 300


def carregar_cnes_sidra():
    cnes_reg = pd.read_csv(CNES_DIR / "cnes_regiao_ano.csv")
    cnes_reg["macro_regiao"] = cnes_reg["macro_regiao"].str.strip()
    sidra = pd.read_csv(SIDRA_IDADE, dtype={"ibge6": str, "ibge7": str})
    pop = pd.read_csv(DADOS / "populacao_sidra_municipio_rj_2010_2025.csv", dtype={"ibge6": str, "ibge7": str})
    ind = pd.read_csv(DADOS / "indicadores_municipais_sidra_2022.csv", dtype={"ibge6": str, "ibge7": str})
    pop["ibge6"] = pop["ibge6"].str.zfill(6)
    sidra["ibge6"] = sidra["ibge6"].str.zfill(6)
    ind["ibge6"] = ind["ibge6"].str.zfill(6)
    x = pop.merge(sidra, on="ibge6", how="left", suffixes=("", "_sidra"))
    x = x.merge(ind[["ibge6", "alfabetizacao_2022", "renda_media_2022", "renda_mediana_2022", "densidade_2022"]], on="ibge6", how="left")
    x["pop_60mais_est"] = x["populacao"] * x["pct_60mais"] / 100
    x["pop_0_14_est"] = x["populacao"] * x["pct_0_14"] / 100
    x["pop_fem_est"] = x["populacao"] * x["pct_fem"] / 100
    x["renda_media_pond"] = x["populacao"] * x["renda_media_2022"]
    x["renda_mediana_pond"] = x["populacao"] * x["renda_mediana_2022"]
    x["alfab_pond"] = x["populacao"] * x["alfabetizacao_2022"]
    x["dens_pond"] = x["populacao"] * x["densidade_2022"]
    reg = x.groupby(["macro_regiao", "ano"], as_index=False).agg(
        populacao=("populacao", "sum"),
        pop_60mais=("pop_60mais_est", "sum"),
        pop_0_14=("pop_0_14_est", "sum"),
        pop_fem=("pop_fem_est", "sum"),
        renda_media_pond=("renda_media_pond", "sum"),
        renda_mediana_pond=("renda_mediana_pond", "sum"),
        alfab_pond=("alfab_pond", "sum"),
        dens_pond=("dens_pond", "sum"),
    )
    reg["pct_60mais"] = 100 * reg["pop_60mais"] / reg["populacao"]
    reg["pct_0_14"] = 100 * reg["pop_0_14"] / reg["populacao"]
    reg["pct_fem"] = 100 * reg["pop_fem"] / reg["populacao"]
    reg["indice_envelhecimento"] = 100 * reg["pop_60mais"] / reg["pop_0_14"]
    reg["renda_media_2022"] = reg["renda_media_pond"] / reg["populacao"]
    reg["renda_mediana_2022"] = reg["renda_mediana_pond"] / reg["populacao"]
    reg["alfabetizacao_2022"] = reg["alfab_pond"] / reg["populacao"]
    reg["densidade_2022"] = reg["dens_pond"] / reg["populacao"]
    reg["log_renda_media"] = np.log1p(reg["renda_media_2022"])
    reg["log_renda_mediana"] = np.log1p(reg["renda_mediana_2022"])
    reg["log_densidade"] = np.log1p(reg["densidade_2022"])
    return cnes_reg, reg


def enriquecer_demanda():
    cnes_reg, sidra_reg = carregar_cnes_sidra()
    df = pd.read_csv(DADOS / "ml_internacoes_mensais.csv")
    df["ano_mes"] = pd.to_datetime(df["ano_mes"])
    df = df.merge(cnes_reg, left_on=["regiao_saude", "ano"], right_on=["macro_regiao", "ano"], how="left")
    df = df.merge(sidra_reg.drop(columns=["populacao"]), on=["macro_regiao", "ano"], how="left")
    for c in ["leitos_total", "leitos_sus", "uti_total", "uti_adulto", "uti_ped_neo", "leitos_compl", "n_hosp_uti", "n_estab", "n_urgencia", "n_atend_hosp"]:
        df[c] = df[c].fillna(0)
    df["leitos_por_100k"] = 1e5 * df["leitos_total"] / df["populacao"]
    df["uti_por_100k"] = 1e5 * df["uti_total"] / df["populacao"]
    df["uti_por_100leitos"] = np.where(df["leitos_total"] > 0, 100 * df["uti_total"] / df["leitos_total"], 0)
    df["pct_hosp_uti"] = df["pct_hosp_uti"].fillna(0)
    df["regiao_saude"] = df["regiao_saude"].astype("category")
    df = df.sort_values(["regiao_saude", "ano_mes"]).reset_index(drop=True)
    for c in ["leitos_total", "leitos_por_100k", "uti_total", "uti_por_100k", "uti_por_100leitos", "n_hosp_uti", "pct_hosp_uti", "leitos_compl"]:
        df[f"{c}_lag1"] = df.groupby("regiao_saude")[c].shift(1)
        df[f"{c}_lag1"] = df[f"{c}_lag1"].fillna(df[c])
    df.to_csv(DADOS / "ml_internacoes_cnes_sidra.csv", index=False)
    return df


def enriquecer_mortalidade():
    cnes = pd.read_csv(CNES_DIR / "cnes_features_ano.csv", dtype={"CNES": str, "CODUFMUN": str})
    cnes["CNES"] = cnes["CNES"].str.strip().str.zfill(7)
    cnes = cnes.sort_values(["CNES", "ano"]).drop_duplicates(["CNES", "ano"], keep="last")
    use = ["CNES", "ano", "leitos_total", "leitos_sus", "uti_total", "uti_adulto", "uti_ped_neo",
           "leitos_compl", "uti_por_100leitos", "uti_flag", "hospital_nivel", "urgencia", "atend_hosp"]
    cnes = cnes[use].copy()
    df = pd.read_csv(DADOS / "ml_mortalidade.csv.gz", low_memory=False)
    df["CNES"] = df["CNES"].astype(str).str.strip().str.zfill(7)
    antes = len(df)
    df = df.merge(cnes, on=["CNES", "ano"], how="left")
    for c in ["leitos_total", "leitos_sus", "uti_total", "uti_adulto", "uti_ped_neo", "leitos_compl", "uti_por_100leitos", "uti_flag", "hospital_nivel", "urgencia", "atend_hosp"]:
        df[c] = df[c].fillna(0)
    df["log_leitos_total"] = np.log1p(df["leitos_total"])
    df["log_uti_total"] = np.log1p(df["uti_total"])
    df["uti_por_100leitos"] = df["uti_por_100leitos"].clip(0, 100)
    match = (df["leitos_total"] > 0).mean()
    print(f"Mortalidade: {antes:,} linhas; match CNES com leitos: {100*match:.1f}%")
    df.to_csv(DADOS / "ml_mortalidade_cnes.csv.gz", index=False, compression="gzip")
    return df


def metricas_reg(y, p):
    return {
        "n": int(len(y)), "mae": float(mean_absolute_error(y, p)),
        "rmse": float(np.sqrt(mean_squared_error(y, p))), "r2": float(r2_score(y, p)),
        "mape": float(np.mean(np.abs((y - p) / np.clip(y, 1e-6, None))) * 100),
    }


def metricas_bin(y, p):
    p = np.clip(p, 1e-7, 1 - 1e-7)
    return {
        "n": int(len(y)), "eventos": int(y.sum()), "prevalencia": float(y.mean()),
        "auc": float(roc_auc_score(y, p)), "pr_auc": float(average_precision_score(y, p)),
        "brier": float(brier_score_loss(y, p)), "log_loss": float(log_loss(y, p)),
    }


def calibracao(y, p):
    p = np.clip(p, 1e-6, 1 - 1e-6)
    z = np.log(p / (1 - p))
    X = np.column_stack([np.ones(len(z)), z])
    beta = np.linalg.lstsq(X, y, rcond=None)[0]
    resid = y - X @ beta
    dof = max(len(y) - 2, 1)
    s2 = (resid @ resid) / dof
    cov = s2 * np.linalg.inv(X.T @ X)
    se = np.sqrt(np.diag(cov))
    return {
        "intercepto": float(beta[0]), "intercepto_lo": float(beta[0]-1.96*se[0]), "intercepto_hi": float(beta[0]+1.96*se[0]),
        "inclinacao": float(beta[1]), "inclinacao_lo": float(beta[1]-1.96*se[1]), "inclinacao_hi": float(beta[1]+1.96*se[1]),
    }


def bootstrap_agrupado(y, p, groups, n_boot=N_BOOT):
    rng = np.random.default_rng(RANDOM_STATE)
    ug = np.unique(groups)
    vals = {"auc": [], "brier": [], "pr_auc": []}
    for _ in range(n_boot):
        gs = rng.choice(ug, size=len(ug), replace=True)
        idx = np.concatenate([np.where(groups == g)[0] for g in gs])
        yy, pp = y[idx], p[idx]
        if yy.min() == yy.max():
            continue
        vals["auc"].append(roc_auc_score(yy, pp))
        vals["brier"].append(brier_score_loss(yy, pp))
        vals["pr_auc"].append(average_precision_score(yy, pp))
    return {k: (float(np.percentile(v, 2.5)), float(np.percentile(v, 97.5))) for k, v in vals.items() if v}


def ajustar_calibrador(p, y):
    def logit(x):
        x = np.clip(x, 1e-6, 1 - 1e-6)
        return np.log(x / (1 - x))
    kf = KFold(5, shuffle=True, random_state=RANDOM_STATE)
    b = {"platt": [], "isotonic": []}
    for tr, va in kf.split(p):
        lr = LogisticRegression(max_iter=1000).fit(logit(p[tr]).reshape(-1, 1), y[tr])
        b["platt"].append(brier_score_loss(y[va], lr.predict_proba(logit(p[va]).reshape(-1, 1))[:, 1]))
        iso = IsotonicRegression(out_of_bounds="clip").fit(p[tr], y[tr])
        b["isotonic"].append(brier_score_loss(y[va], iso.predict(p[va])))
    metodo = "platt" if np.mean(b["platt"]) <= np.mean(b["isotonic"]) else "isotonic"
    if metodo == "platt":
        cal = LogisticRegression(max_iter=1000).fit(logit(p).reshape(-1, 1), y)
        return metodo, lambda q: cal.predict_proba(logit(q).reshape(-1, 1))[:, 1]
    cal = IsotonicRegression(out_of_bounds="clip").fit(p, y)
    return metodo, lambda q: cal.predict(q)


def avaliar_demanda(df):
    df = df.sort_values(["regiao_saude", "ano_mes"]).reset_index(drop=True)
    base = ["regiao_saude", "mes_sin", "mes_cos", "log_populacao", "hospitais_lag1", "taxa_lag1", "taxa_ma3", "taxa_lag12", "taxa_ma12", "pandemia"]
    novos = ["leitos_por_100k_lag1", "uti_por_100k_lag1", "uti_por_100leitos_lag1",
             "n_hosp_uti_lag1", "pct_hosp_uti_lag1", "pct_60mais", "pct_0_14", "pct_fem",
             "indice_envelhecimento", "alfabetizacao_2022", "log_renda_media", "log_densidade"]
    feats = base + novos
    tr = df[(df.ano >= 2015) & (df.ano <= 2021)].copy()
    te = df[(df.ano >= 2022) & (df.ano <= 2024)].copy()
    cat = ["regiao_saude"]
    params = dict(objective="regression", n_estimators=300, learning_rate=0.03, num_leaves=7,
                  min_child_samples=30, subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0,
                  random_state=RANDOM_STATE, n_jobs=-1, verbosity=-1)
    linhas = []
    prev = te[["regiao_saude", "ano_mes", "ano", "internacoes", "populacao", "taxa_internacao"]].copy()
    for nome, fs in [("atual", base), ("atual_cnes_sidra", feats)]:
        m = lgb.LGBMRegressor(**params)
        m.fit(tr[fs], tr["log_taxa"], categorical_feature=cat)
        p = np.expm1(m.predict(te[fs]))
        x = metricas_reg(te["taxa_internacao"].values, p)
        x["modelo"] = nome
        linhas.append(x)
        prev[f"p_{nome}"] = p
        if nome == "atual_cnes_sidra":
            explainer = shap.TreeExplainer(m)
            sv = explainer.shap_values(te[fs])
            imp = pd.DataFrame(sv, columns=fs).abs().mean().sort_values(ascending=False).rename("mean_abs_shap").reset_index().rename(columns={"index": "variavel"})
            imp.to_csv(TAB / "ml_cnes_demanda_shap.csv", index=False)
    naive = te["taxa_lag12"].values
    mask = ~np.isnan(naive)
    x = metricas_reg(te["taxa_internacao"].values[mask], naive[mask])
    x["modelo"] = "naive_sazonal"
    linhas.append(x)
    prev["p_naive_sazonal"] = naive
    tab = pd.DataFrame(linhas)
    tab.to_csv(TAB / "ml_cnes_demanda_metricas.csv", index=False)
    prev.to_csv(RES / "previsoes_demanda_cnes_sidra.csv", index=False)
    anuais = []
    for ano in (2022, 2023, 2024):
        sub = prev[prev.ano == ano]
        for nome in ("atual", "atual_cnes_sidra", "naive_sazonal"):
            p = sub[f"p_{nome}"].values
            y = sub["taxa_internacao"].values
            mask = ~np.isnan(p)
            x = metricas_reg(y[mask], p[mask])
            x["ano"] = ano
            x["modelo"] = nome
            anuais.append(x)
    pd.DataFrame(anuais).to_csv(TAB / "ml_cnes_demanda_anuais.csv", index=False)
    print("\nDemanda:\n", tab.to_string(index=False))
    return tab


def avaliar_mortalidade(df):
    cat_full = ["sexo", "raca_cor", "cid4", "car_int", "regiao_saude", "nat_jur_lab", "complex_lab"]
    for c in cat_full:
        df[c] = df[c].astype("category")
    full_sdh = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia",
                "regiao_saude", "nat_jur_lab", "complex_lab", "log_hospital_volume",
                "alfabetizacao_2022", "log_renda_media", "log_renda_mediana", "log_densidade"]
    cnes = ["log_leitos_total", "log_uti_total", "uti_por_100leitos", "uti_flag", "hospital_nivel", "urgencia", "atend_hosp"]
    feats = full_sdh + cnes
    fit = df[df.ano <= 2020].copy()
    cal = df[df.ano == 2021].copy()
    te = df[df.ano >= 2022].copy()
    yfit = fit["obito_hospitalar"].astype(int)
    ycal = cal["obito_hospitalar"].astype(int)
    yte = te["obito_hospitalar"].astype(int)
    params = dict(objective="binary", num_leaves=15, learning_rate=0.03, n_estimators=400,
                  min_child_samples=100, random_state=RANDOM_STATE, n_jobs=-1, verbosity=-1,
                  subsample=0.8, colsample_bytree=0.8, reg_lambda=1.0)
    linhas = []
    prev = te[["N_AIH", "CNES", "ano", "sexo", "raca_cor", "regiao_saude", "obito_hospitalar"]].copy()
    for nome, fs in [("atual", full_sdh), ("atual_cnes", feats)]:
        m = lgb.LGBMClassifier(**params)
        m.fit(fit[fs], yfit, categorical_feature=cat_full)
        p_cal = m.predict_proba(cal[fs])[:, 1]
        metodo, calib = ajustar_calibrador(p_cal, ycal.values)
        p = calib(m.predict_proba(te[fs])[:, 1])
        prev[f"p_{nome}"] = p
        x = metricas_bin(yte.values, p)
        x["modelo"] = nome
        x["calibrador"] = metodo
        x.update(calibracao(yte.values, p))
        ci = bootstrap_agrupado(yte.values, p, te["CNES"].values)
        x["auc_lo"], x["auc_hi"] = ci.get("auc", (np.nan, np.nan))
        x["brier_lo"], x["brier_hi"] = ci.get("brier", (np.nan, np.nan))
        linhas.append(x)
        frac, mean = calibration_curve(yte.values, p, n_bins=10, strategy="quantile")
        pd.DataFrame({"modelo": nome, "media_prevista": mean, "fracao_observada": frac}).to_csv(TAB / f"ml_cnes_calibracao_{nome}.csv", index=False)
        if nome == "atual_cnes":
            explainer = shap.TreeExplainer(m)
            rng = np.random.default_rng(RANDOM_STATE)
            idx = rng.choice(len(te), size=min(5000, len(te)), replace=False)
            sv = explainer.shap_values(te[fs].iloc[idx])
            if isinstance(sv, list):
                sv = sv[1]
            imp = pd.DataFrame(sv, columns=fs).abs().mean().sort_values(ascending=False).rename("mean_abs_shap").reset_index().rename(columns={"index": "variavel"})
            imp.to_csv(TAB / "ml_cnes_mortalidade_shap.csv", index=False)
    tab = pd.DataFrame(linhas)
    tab.to_csv(TAB / "ml_cnes_mortalidade_metricas.csv", index=False)
    prev.to_csv(RES / "previsoes_mortalidade_cnes.csv", index=False)
    thresholds = np.arange(0.05, 0.51, 0.05)
    dca = []
    rng = np.random.default_rng(RANDOM_STATE)
    ug = np.unique(te["CNES"].values)
    for nome in ("atual", "atual_cnes"):
        p = prev[f"p_{nome}"].values
        for t in thresholds:
            def nb(y, q):
                pred = q >= t
                tp = np.sum(pred & (y == 1))
                fp = np.sum(pred & (y == 0))
                return tp / len(y) - fp / len(y) * t / (1 - t)
            obs = nb(yte.values, p)
            boots = []
            for _ in range(200):
                gs = rng.choice(ug, size=len(ug), replace=True)
                idx = np.concatenate([np.where(te["CNES"].values == g)[0] for g in gs])
                boots.append(nb(yte.values[idx], p[idx]))
            dca.append({"modelo": nome, "limiar": float(t), "net_benefit": float(obs),
                        "nb_lo": float(np.percentile(boots, 2.5)), "nb_hi": float(np.percentile(boots, 97.5))})
    pd.DataFrame(dca).to_csv(TAB / "ml_cnes_dca.csv", index=False)
    eq = []
    p = prev["p_atual_cnes"].values
    for col in ["sexo", "raca_cor", "regiao_saude"]:
        for g in te[col].astype(str).unique():
            idx = np.where(te[col].astype(str).values == g)[0]
            if len(idx) < 50 or yte.values[idx].min() == yte.values[idx].max():
                continue
            x = metricas_bin(yte.values[idx], p[idx])
            x.update({"variavel": col, "grupo": g})
            eq.append(x)
    pd.DataFrame(eq).to_csv(TAB / "ml_cnes_equidade.csv", index=False)
    print("\nMortalidade:\n", tab[["modelo", "auc", "auc_lo", "auc_hi", "brier", "brier_lo", "brier_hi", "intercepto", "inclinacao"]].to_string(index=False))
    return tab


def reperfusao():
    coorte = pd.read_csv(ML.parent / "01_dados" / "processados" / "coorte_glmm_2014_2024.csv",
                         usecols=["ano", "PROC_REA", "subtipo"], low_memory=False)
    coorte["PROC_REA"] = coorte["PROC_REA"].astype(str).str.zfill(10)
    codigos = {"trombolise": "0303040300", "trombectomia": "0403070171", "avc_geral": "0303040149"}
    linhas = []
    for nome, cod in codigos.items():
        sub = coorte[coorte.PROC_REA == cod]
        linhas.append({"procedimento": nome, "codigo_sigtap": cod, "n": int(len(sub)),
                       "pct": float(100 * len(sub) / len(coorte)),
                       "anos": ",".join(map(str, sorted(sub.ano.unique()))) if len(sub) else ""})
    pd.DataFrame(linhas).to_csv(TAB / "ml_sigtap_reperfusao.csv", index=False)
    print("\nReperfusao SIH:\n", pd.DataFrame(linhas).to_string(index=False))


def main():
    print("Enriquecendo demanda...")
    dem = enriquecer_demanda()
    print("Enriquecendo mortalidade...")
    mor = enriquecer_mortalidade()
    avaliar_demanda(dem)
    avaliar_mortalidade(mor)
    reperfusao()


if __name__ == "__main__":
    main()
