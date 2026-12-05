# -*- coding: utf-8 -*-
"""Modelo de IA para óbito hospitalar.

Desenho:
- Treino: 2014-2020.
- Calibração: 2021 (ano reservado, nunca usado no ajuste).
- Teste: 2022-2024.
- Validação cruzada agrupada por hospital (CNES) no treino.
- Baseline: regressão logística.
- IA: LightGBM com calibração Platt ou isotônica escolhida por Brier em
  validação cruzada no ano de calibração.
- Explicabilidade: SHAP.
- Auditoria de equidade por sexo, raça/cor e região.
"""
from __future__ import annotations

import json
import platform
import sys
import warnings
from pathlib import Path

import lightgbm as lgb
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import shap
import sklearn
from lightgbm import LGBMClassifier
from sklearn.calibration import calibration_curve
from sklearn.compose import ColumnTransformer
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    average_precision_score,
    brier_score_loss,
    log_loss,
    roc_auc_score,
    roc_curve,
)
from sklearn.model_selection import GroupKFold, KFold
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler
import statsmodels.api as sm

warnings.filterwarnings("ignore")

ML = Path(__file__).resolve().parent.parent
DADOS = ML / "01_dados" / "ml_mortalidade.csv.gz"
RES = ML / "03_resultados"
TAB = ML / "04_tabelas"
FIG = ML / "05_figuras"
REL = ML / "06_relatorios"
for d in (RES, TAB, FIG, REL):
    d.mkdir(parents=True, exist_ok=True)

RANDOM_STATE = 20261203
N_BOOT = 500
SHAP_N = 5000

PATIENT = ["idade_anos", "sexo", "raca_cor", "cid4", "car_int", "fluxo_inter", "pandemia"]
FULL = PATIENT + ["regiao_saude", "nat_jur_lab", "complex_lab", "log_hospital_volume"]
SDH = ["alfabetizacao_2022", "log_renda_media", "log_renda_mediana", "log_densidade"]
FULL_SDH = FULL + SDH
CAT_PATIENT = ["sexo", "raca_cor", "cid4", "car_int"]
CAT_FULL = CAT_PATIENT + ["regiao_saude", "nat_jur_lab", "complex_lab"]


def metricas(y: np.ndarray, p: np.ndarray) -> dict:
    p = np.clip(p, 1e-7, 1 - 1e-7)
    return {
        "n": int(len(y)),
        "eventos": int(y.sum()),
        "prevalencia": float(y.mean()),
        "auc": float(roc_auc_score(y, p)),
        "pr_auc": float(average_precision_score(y, p)),
        "brier": float(brier_score_loss(y, p)),
        "log_loss": float(log_loss(y, p)),
    }


def bootstrap_ci(y: np.ndarray, p: np.ndarray, n_boot: int = N_BOOT) -> dict:
    rng = np.random.default_rng(RANDOM_STATE)
    vals = {"auc": [], "pr_auc": [], "brier": []}
    for _ in range(n_boot):
        idx = rng.integers(0, len(y), len(y))
        yy, pp = y[idx], p[idx]
        if yy.min() == yy.max():
            continue
        vals["auc"].append(roc_auc_score(yy, pp))
        vals["pr_auc"].append(average_precision_score(yy, pp))
        vals["brier"].append(brier_score_loss(yy, pp))
    return {k: [float(np.percentile(v, 2.5)), float(np.percentile(v, 97.5))] for k, v in vals.items()}


def calibracao(y: np.ndarray, p: np.ndarray) -> dict:
    p = np.clip(p, 1e-6, 1 - 1e-6)
    logit = np.log(p / (1 - p))
    fit = sm.GLM(y, sm.add_constant(logit), family=sm.families.Binomial()).fit()
    ci = fit.conf_int()
    return {
        "intercepto": float(fit.params[0]),
        "inclinacao": float(fit.params[1]),
        "intercepto_ic95": [float(ci[0, 0]), float(ci[0, 1])],
        "inclinacao_ic95": [float(ci[1, 0]), float(ci[1, 1])],
    }


def calibrar_curva(y: np.ndarray, p: np.ndarray) -> pd.DataFrame:
    frac_pos, mean_pred = calibration_curve(y, p, n_bins=10, strategy="quantile")
    return pd.DataFrame({"media_prevista": mean_pred, "fracao_observada": frac_pos})


def logit(p: np.ndarray) -> np.ndarray:
    p = np.clip(p, 1e-6, 1 - 1e-6)
    return np.log(p / (1 - p))


def ajustar_platt(p: np.ndarray, y: np.ndarray) -> LogisticRegression:
    lr = LogisticRegression(max_iter=1000)
    lr.fit(logit(p).reshape(-1, 1), y)
    return lr


def aplicar_platt(lr: LogisticRegression, p: np.ndarray) -> np.ndarray:
    return lr.predict_proba(logit(p).reshape(-1, 1))[:, 1]


def ajustar_iso(p: np.ndarray, y: np.ndarray) -> IsotonicRegression:
    return IsotonicRegression(out_of_bounds="clip").fit(p, y)


def aplicar_iso(iso: IsotonicRegression, p: np.ndarray) -> np.ndarray:
    return iso.predict(p)


def cv_brier(p: np.ndarray, y: np.ndarray, metodo: str) -> float:
    kf = KFold(n_splits=5, shuffle=True, random_state=RANDOM_STATE)
    scores = []
    for tr, va in kf.split(p):
        if metodo == "platt":
            cal = ajustar_platt(p[tr], y[tr])
            pp = aplicar_platt(cal, p[va])
        else:
            cal = ajustar_iso(p[tr], y[tr])
            pp = aplicar_iso(cal, p[va])
        scores.append(brier_score_loss(y[va], pp))
    return float(np.mean(scores))


def escolher_calibrador(p: np.ndarray, y: np.ndarray) -> tuple[str, object, dict]:
    b_platt = cv_brier(p, y, "platt")
    b_iso = cv_brier(p, y, "isotonic")
    metodo = "platt" if b_platt <= b_iso else "isotonic"
    cal = ajustar_platt(p, y) if metodo == "platt" else ajustar_iso(p, y)
    return metodo, cal, {"brier_cv_platt": b_platt, "brier_cv_isotonic": b_iso, "escolhido": metodo}


def aplicar_calibrador(metodo: str, cal: object, p: np.ndarray) -> np.ndarray:
    return aplicar_platt(cal, p) if metodo == "platt" else aplicar_iso(cal, p)


def avaliar_subgrupos(df: pd.DataFrame, y: np.ndarray, p: np.ndarray) -> pd.DataFrame:
    linhas = []
    for col in ["sexo", "raca_cor", "regiao_saude"]:
        for grupo in df[col].dropna().astype(str).unique():
            idx = np.where(df[col].astype(str).to_numpy() == str(grupo))[0]
            if len(idx) < 50:
                continue
            yy, pp = y[idx], p[idx]
            if yy.min() == yy.max():
                continue
            m = metricas(yy, pp)
            m.update({"variavel": col, "grupo": str(grupo)})
            linhas.append(m)
    return pd.DataFrame(linhas)


def treinar_logistica(X_train, y_train, X_test, cat_cols):
    num_cols = [c for c in X_train.columns if c not in cat_cols]
    pre = ColumnTransformer(
        [
            ("cat", OneHotEncoder(handle_unknown="ignore"), cat_cols),
            ("num", StandardScaler(), num_cols),
        ]
    )
    pipe = Pipeline([("pre", pre), ("model", LogisticRegression(max_iter=2000, solver="lbfgs"))])
    pipe.fit(X_train, y_train)
    return pipe, pipe.predict_proba(X_test)[:, 1]


def treinar_lgbm_grid(X_train, y_train, groups, cat_cols):
    grade = []
    for num_leaves in (15, 31):
        for learning_rate in (0.03, 0.05):
            for n_estimators in (400, 700):
                grade.append(dict(
                    num_leaves=num_leaves,
                    learning_rate=learning_rate,
                    n_estimators=n_estimators,
                    min_child_samples=100,
                ))
    cv = GroupKFold(n_splits=5)
    resultados = []
    for params in grade:
        aucs = []
        for tr, va in cv.split(X_train, y_train, groups):
            model = LGBMClassifier(
                objective="binary",
                random_state=RANDOM_STATE,
                n_jobs=-1,
                verbosity=-1,
                subsample=0.8,
                colsample_bytree=0.8,
                reg_lambda=1.0,
                **params,
            )
            model.fit(X_train.iloc[tr], y_train.iloc[tr], categorical_feature=cat_cols)
            p = model.predict_proba(X_train.iloc[va])[:, 1]
            aucs.append(roc_auc_score(y_train.iloc[va], p))
        resultados.append({**params, "auc_cv_media": float(np.mean(aucs)), "auc_cv_dp": float(np.std(aucs))})
    res = pd.DataFrame(resultados).sort_values("auc_cv_media", ascending=False)
    best = res.iloc[0].to_dict()
    params = {
        "num_leaves": int(best["num_leaves"]),
        "learning_rate": float(best["learning_rate"]),
        "n_estimators": int(best["n_estimators"]),
        "min_child_samples": int(best["min_child_samples"]),
    }
    return params, res


def main() -> None:
    df = pd.read_csv(DADOS, low_memory=False)
    df["DT_INTER_d"] = pd.to_datetime(df["DT_INTER_d"], errors="coerce")
    for c in CAT_FULL:
        df[c] = df[c].astype("category")

    fit = df[df["ano"] <= 2020].copy()
    cal = df[df["ano"] == 2021].copy()
    test = df[df["ano"] >= 2022].copy()
    y_fit = fit["obito_hospitalar"].astype(int)
    y_cal = cal["obito_hospitalar"].astype(int)
    y_test = test["obito_hospitalar"].astype(int)

    print(f"Ajuste {len(fit):,} | calibração {len(cal):,} | teste {len(test):,}")
    print(f"Eventos ajuste {y_fit.sum():,} | calibração {y_cal.sum():,} | teste {y_test.sum():,}")

    # Baseline logístico no mesmo período de ajuste.
    _, p_logit = treinar_logistica(fit[FULL], y_fit, test[FULL], CAT_FULL)

    # Busca de hiperparâmetros no período de ajuste, agrupada por CNES.
    params, grid = treinar_lgbm_grid(fit[FULL], y_fit, fit["CNES"], CAT_FULL)
    print("Melhores parâmetros:", params)
    grid.to_csv(TAB / "ml_mortalidade_grid_busca.csv", index=False)

    preds = {"logistica": p_logit}
    calib_info = {"logistica": {"metodo": "nenhum"}}
    models = {}
    for nome, feats, cats in [
        ("lgbm_paciente", PATIENT, CAT_PATIENT),
        ("lgbm_completo", FULL, CAT_FULL),
        ("lgbm_completo_sdh", FULL_SDH, CAT_FULL),
    ]:
        model = LGBMClassifier(
            objective="binary",
            random_state=RANDOM_STATE,
            n_jobs=-1,
            verbosity=-1,
            subsample=0.8,
            colsample_bytree=0.8,
            reg_lambda=1.0,
            **params,
        )
        model.fit(fit[feats], y_fit, categorical_feature=cats)
        models[nome] = model
        model.booster_.save_model(str(RES / f"modelo_{nome}.txt"))
        p_cal = model.predict_proba(cal[feats])[:, 1]
        p_test = model.predict_proba(test[feats])[:, 1]
        metodo, calibrador, info = escolher_calibrador(p_cal, y_cal.values)
        preds[f"{nome}_calibrado"] = aplicar_calibrador(metodo, calibrador, p_test)
        calib_info[f"{nome}_calibrado"] = info
        print(nome, "calibração:", info)

    # Métricas
    metricas_todas = []
    calib = []
    for nome, p in preds.items():
        m = metricas(y_test.values, p)
        m["modelo"] = nome
        m["ic95"] = bootstrap_ci(y_test.values, p)
        m["calibracao"] = calibracao(y_test.values, p)
        metricas_todas.append(m)
        cc = calibrar_curva(y_test.values, p)
        cc["modelo"] = nome
        calib.append(cc)
    tab_metricas = pd.DataFrame(metricas_todas)
    tab_metricas.to_csv(TAB / "ml_mortalidade_metricas.csv", index=False)
    pd.concat(calib, ignore_index=True).to_csv(TAB / "ml_mortalidade_calibracao.csv", index=False)

    # Previsões de teste
    prev = test[["N_AIH", "CNES", "ano", "sexo", "raca_cor", "regiao_saude", "obito_hospitalar"]].copy()
    for nome, p in preds.items():
        prev[f"p_{nome}"] = p
    prev.to_csv(RES / "previsoes_teste_mortalidade.csv", index=False)

    # Equidade com o modelo completo calibrado
    sub = avaliar_subgrupos(test, y_test.values, preds["lgbm_completo_sdh_calibrado"])
    sub.to_csv(TAB / "ml_mortalidade_equidade.csv", index=False)

    # SHAP no modelo completo (não calibrado; calibração não altera a estrutura)
    rng = np.random.default_rng(RANDOM_STATE)
    idx = rng.choice(len(test), size=min(SHAP_N, len(test)), replace=False)
    X_shap = test[FULL_SDH].iloc[idx].copy()
    explainer = shap.TreeExplainer(models["lgbm_completo_sdh"])
    sv = explainer.shap_values(X_shap)
    if isinstance(sv, list):
        sv = sv[1]
    shap_df = pd.DataFrame(sv, columns=FULL_SDH)
    importancias = (
        shap_df.abs().mean().sort_values(ascending=False).rename("mean_abs_shap").reset_index()
        .rename(columns={"index": "variavel"})
    )
    importancias.to_csv(TAB / "ml_mortalidade_shap_importancia.csv", index=False)
    shap_df.assign(N_AIH=test["N_AIH"].iloc[idx].values).to_csv(RES / "ml_mortalidade_shap_sample.csv", index=False)

    # Figura combinada
    fig, axes = plt.subplots(1, 3, figsize=(15, 5.2))
    nomes_plot = ["logistica", "lgbm_paciente_calibrado", "lgbm_completo_calibrado", "lgbm_completo_sdh_calibrado"]
    cores = plt.cm.viridis(np.linspace(0.15, 0.85, len(nomes_plot)))
    for cor, nome in zip(cores, nomes_plot):
        p = preds[nome]
        fpr, tpr, _ = roc_curve(y_test, p)
        axes[0].plot(fpr, tpr, color=cor, lw=1.8, label=f"{nome} (AUC {roc_auc_score(y_test, p):.3f})")
    axes[0].plot([0, 1], [0, 1], ls="--", color="gray", lw=1)
    axes[0].set_xlabel("1 - especificidade")
    axes[0].set_ylabel("sensibilidade")
    axes[0].set_title("Curva ROC")
    axes[0].legend(fontsize=8, frameon=False)
    axes[0].grid(alpha=0.2)

    for cor, nome in zip(cores, nomes_plot):
        cc = calibrar_curva(y_test.values, preds[nome])
        axes[1].plot(cc["media_prevista"], cc["fracao_observada"], marker="o", color=cor, lw=1.5, label=nome)
    axes[1].plot([0, 1], [0, 1], ls="--", color="gray", lw=1)
    axes[1].set_xlabel("probabilidade prevista")
    axes[1].set_ylabel("fração observada")
    axes[1].set_title("Calibração")
    axes[1].grid(alpha=0.2)

    top = importancias.head(12).iloc[::-1]
    axes[2].barh(top["variavel"], top["mean_abs_shap"], color=plt.cm.viridis(np.linspace(0.2, 0.85, len(top))))
    axes[2].set_xlabel("|SHAP| médio")
    axes[2].set_title("Importância SHAP")
    axes[2].grid(axis="x", alpha=0.2)

    fig.tight_layout()
    fig.savefig(FIG / "fig_ml_mortalidade_desempenho.png", dpi=300, bbox_inches="tight")
    plt.close(fig)

    plt.figure(figsize=(9, 6))
    shap.summary_plot(sv, X_shap, show=False, max_display=12)
    plt.tight_layout()
    plt.savefig(FIG / "fig_ml_mortalidade_shap_beeswarm.png", dpi=300, bbox_inches="tight")
    plt.close()

    config = {
        "random_state": RANDOM_STATE,
        "features_paciente": PATIENT,
        "features_completas": FULL,
        "features_sdh": FULL_SDH,
        "categoricas_paciente": CAT_PATIENT,
        "categoricas_completas": CAT_FULL,
        "ajuste": "2014-2020",
        "calibracao": "2021",
        "teste": "2022-2024",
        "validacao_cruzada": "GroupKFold(5) por CNES",
        "hiperparametros": params,
        "calibracao_escolhida": calib_info,
        "versoes": {
            "python": sys.version,
            "plataforma": platform.platform(),
            "pandas": pd.__version__,
            "numpy": np.__version__,
            "sklearn": sklearn.__version__,
            "lightgbm": lgb.__version__,
            "shap": shap.__version__,
        },
    }
    (REL / "ml_mortalidade_config.json").write_text(json.dumps(config, ensure_ascii=False, indent=2), encoding="utf-8")
    print(tab_metricas[["modelo", "auc", "pr_auc", "brier", "log_loss"]].to_string(index=False))
    print("SHAP top:")
    print(importancias.head(10).to_string(index=False))
    print("Arquivos salvos em", ML)


if __name__ == "__main__":
    main()
