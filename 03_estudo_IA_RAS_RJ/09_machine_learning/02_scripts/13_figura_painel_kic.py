# -*- coding: utf-8 -*-
"""Painel multifacetado do paper IV KIC 2027."""
from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from sklearn.metrics import roc_curve, roc_auc_score, brier_score_loss

ML = Path(__file__).resolve().parent.parent
EVENT = ML.parent.parent / "IV_KIC_Saude_Brasil_2027"
RES = ML / "03_resultados"; TAB = ML / "04_tabelas"
FIG = EVENT / "figuras"; FIG.mkdir(parents=True, exist_ok=True)

plt.rcParams.update({
    "font.family": "DejaVu Sans", "font.size": 11,
    "axes.titlesize": 12, "axes.labelsize": 11,
    "xtick.labelsize": 9, "ytick.labelsize": 9, "legend.fontsize": 8,
})

# Internal predictions
p = pd.read_csv(RES / "previsoes_teste_comparacao_modelos.csv")
y = p["obito_hospitalar"].values
models = ["p_LightGBM + SDH", "p_XGBoost + SDH", "p_Random Forest + SDH", "p_EBM + SDH"]
labels = ["LightGBM", "XGBoost", "Random Forest", "EBM"]
colors = plt.cm.viridis(np.linspace(0.12, 0.88, len(models)))

fig, axes = plt.subplots(3, 2, figsize=(9, 12.5))
ax = axes[0, 0]
for c, m, lab in zip(colors, models, labels):
    fpr, tpr, _ = roc_curve(y, p[m])
    ax.plot(fpr, tpr, color=c, lw=1.8, label=f"{lab} (AUC {roc_auc_score(y,p[m]):.3f})")
ax.plot([0,1],[0,1], ls="--", color="gray", lw=1)
ax.set_xlabel("1 - especificidade"); ax.set_ylabel("sensibilidade")
ax.set_title("A. Curvas ROC no teste temporal")
ax.legend(loc="lower right", frameon=False); ax.grid(alpha=0.2)

ax = axes[0, 1]
def calib_curve(y, p, n=10):
    b = pd.qcut(p, n, labels=False, duplicates="drop")
    d = pd.DataFrame({"y": y, "p": p, "b": b}).groupby("b").agg(prev=("p","mean"), obs=("y","mean")).reset_index()
    return d
for c, m, lab in zip(colors[:2], models[:2], labels[:2]):
    d = calib_curve(y, p[m].values)
    ax.plot(d.prev, d.obs, marker="o", color=c, lw=1.6, label=lab)
ax.plot([0,1],[0,1], ls="--", color="gray", lw=1)
ax.set_xlabel("probabilidade prevista"); ax.set_ylabel("frequência observada")
ax.set_title("B. Calibração no teste")
ax.legend(frameon=False); ax.grid(alpha=0.2)

ax = axes[1, 0]
imp = pd.read_csv(TAB / "ml_mortalidade_shap_importancia.csv").head(10).iloc[::-1]
ax.barh(imp["variavel"], imp["mean_abs_shap"], color=plt.cm.viridis(np.linspace(0.2, 0.85, len(imp))))
ax.set_xlabel("|SHAP| médio"); ax.set_title("C. Importância SHAP do LightGBM")
ax.grid(axis="x", alpha=0.2)

ext = pd.read_csv(TAB / "ml_validacao_externa_multiestado.csv")
estados = ["ES", "MG", "SP"]
patient = ext[(ext.modelo == "so_paciente") & (ext.conjunto == "2022-2024 bruto")].set_index("estado").loc[estados]
hospital = ext[(ext.modelo == "paciente_hospital") & (ext.conjunto == "2022-2024 bruto")].set_index("estado").loc[estados]
x = np.arange(len(estados)); w = 0.36
ax = axes[1, 1]
ax.bar(x-w/2, patient.auc, w, color=colors[0], label="Só paciente")
ax.bar(x+w/2, hospital.auc, w, color=colors[2], label="Paciente + hospital")
for i,(a,b) in enumerate(zip(patient.auc, hospital.auc)):
    ax.text(i-w/2, a+0.006, f"{a:.3f}", ha="center", fontsize=8)
    ax.text(i+w/2, b+0.006, f"{b:.3f}", ha="center", fontsize=8)
ax.set_xticks(x); ax.set_xticklabels(["ES","MG","SP"])
ax.set_ylim(0.55, 0.70); ax.set_ylabel("AUC")
ax.set_title("D. Transportabilidade por estado")
ax.legend(frameon=False); ax.grid(axis="y", alpha=0.2)

ax = axes[2, 0]
recal = ext[(ext.modelo == "so_paciente") & (ext.conjunto == "2023-2024 recalibrado local")].set_index("estado").loc[estados]
ax.bar(x-w/2, patient.brier, w, color=colors[0], label="Brier bruto")
ax.bar(x+w/2, recal.brier, w, color=colors[3], label="Brier recalibrado")
for i,(a,b) in enumerate(zip(patient.brier, recal.brier)):
    ax.text(i-w/2, a+0.002, f"{a:.3f}", ha="center", fontsize=8)
    ax.text(i+w/2, b+0.002, f"{b:.3f}", ha="center", fontsize=8)
ax.set_xticks(x); ax.set_xticklabels(["ES","MG","SP"])
ax.set_ylabel("Brier"); ax.set_title("E. Calibração na transportabilidade")
ax.legend(frameon=False); ax.grid(axis="y", alpha=0.2)

dem = pd.read_csv(RES / "previsoes_internacoes_mensais.csv")
dem["ano_mes"] = pd.to_datetime(dem["ano_mes"])
dem = dem[dem.ano_mes >= "2022-01-01"].copy()
def _wavg(g, col):
    return np.average(g[col], weights=g["populacao"])
g = dem.groupby("ano_mes").apply(
    lambda d: pd.Series({"obs": _wavg(d, "taxa_internacao"), "pred": _wavg(d, "p_lgbm")}),
    include_groups=False
).reset_index()
axes[2,1].plot(g.ano_mes, g.obs, color=colors[1], lw=1.8, label="Observado")
axes[2,1].plot(g.ano_mes, g.pred, color=colors[0], lw=1.8, ls="--", label="Previsto")
axes[2,1].set_title("F. Demanda mensal no teste")
axes[2,1].set_xlabel("Mês"); axes[2,1].set_ylabel("Taxa por 100 mil (média ponderada)")
axes[2,1].legend(frameon=False); axes[2,1].grid(alpha=0.2)
axes[2,1].tick_params(axis="x", rotation=45)

fig.tight_layout()
out = FIG / "figura1_ia_desempenho.jpg"
fig.savefig(out, dpi=300, bbox_inches="tight", pil_kwargs={"quality": 95})
plt.close(fig)
print("Figura salva:", out)
