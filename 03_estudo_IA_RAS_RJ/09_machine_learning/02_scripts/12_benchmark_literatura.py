# -*- coding: utf-8 -*-
"""Benchmark com a literatura e figura de validacao externa."""
from __future__ import annotations
import warnings
from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from sklearn.metrics import roc_auc_score, roc_curve

warnings.filterwarnings("ignore")
ML = Path(__file__).resolve().parent.parent
LIT = ML / "07_literatura_externa" / "estudos_comparacao.csv"
PREV = ML / "03_resultados" / "previsoes_recalibracao_protocolo.csv"
OUT = ML / "07_literatura_externa"
FIG = ML / "05_figuras"
EVENT = ML.parent.parent / "IV_KIC_Saude_Brasil_2027" / "figuras"
for d in (OUT, FIG, EVENT): d.mkdir(parents=True, exist_ok=True)


def benchmark():
    df = pd.read_csv(LIT)
    d = df[df.auc_plot.notna()].copy()
    nosso = pd.DataFrame([
        {"estudo": "Nosso estudo (RJ, interno)", "auc_plot": 0.678, "tipo_dado": "Nosso estudo"},
        {"estudo": "Nosso estudo (ES, externo)", "auc_plot": 0.628, "tipo_dado": "Nosso estudo"},
    ])
    d = pd.concat([d[["estudo", "auc_plot", "tipo_dado"]], nosso], ignore_index=True)
    d = d.sort_values("auc_plot", ascending=True).reset_index(drop=True)
    tipos = list(dict.fromkeys(d.tipo_dado))
    cores = {t: c for t, c in zip(tipos, plt.cm.viridis(np.linspace(0.12, 0.88, len(tipos))))}
    fig, ax = plt.subplots(figsize=(9.2, 6.2))
    for i, row in d.iterrows():
        ax.plot([0, row.auc_plot], [i, i], color=cores[row.tipo_dado], lw=1.2, alpha=0.55)
        ax.scatter(row.auc_plot, i, color=cores[row.tipo_dado], s=55, zorder=3,
                   edgecolor="white", linewidth=0.7)
        ax.text(row.auc_plot + 0.008, i, f"{row.auc_plot:.3f}", va="center", fontsize=8)
    ax.set_yticks(range(len(d)))
    ax.set_yticklabels(d.estudo, fontsize=8)
    ax.axvline(0.678, color="black", ls="--", lw=1, alpha=0.7)
    ax.axvline(0.628, color="gray", ls=":", lw=1, alpha=0.8)
    ax.set_xlim(0.55, 1.0)
    ax.set_xlabel("AUC/AUROC reportada")
    ax.set_title("Benchmark de discriminação com a literatura")
    handles = [plt.Line2D([0], [0], marker="o", color="w", markerfacecolor=cores[t],
                          markersize=8, label=t) for t in tipos]
    ax.legend(handles=handles, fontsize=8, frameon=False, loc="lower right")
    ax.grid(axis="x", alpha=0.2)
    fig.tight_layout()
    fig.savefig(OUT / "fig_benchmark_auc.png", dpi=300, bbox_inches="tight")
    fig.savefig(EVENT / "figura2_benchmark_literatura.jpg", dpi=300,
                bbox_inches="tight", pil_kwargs={"quality": 95})
    plt.close(fig)


def validacao_externa():
    df = pd.read_csv(PREV)
    fig, axes = plt.subplots(1, 2, figsize=(12.5, 4.8))
    cores = plt.cm.viridis(np.linspace(0.2, 0.8, 2))
    for cor, coorte in zip(cores, ["RJ", "ES"]):
        d = df[df.coorte == coorte]
        y = d.obito_hospitalar.values; p = d.p_best.values
        fpr, tpr, _ = roc_curve(y, p)
        axes[0].plot(fpr, tpr, color=cor, lw=2,
                     label=f"{coorte} (AUC {roc_auc_score(y, p):.3f})")
        bins = pd.qcut(p, 10, labels=False, duplicates="drop")
        cal = pd.DataFrame({"y": y, "p": p, "b": bins}).groupby("b").agg(
            prev=("p", "mean"), obs=("y", "mean")).reset_index()
        axes[1].plot(cal.prev, cal.obs, marker="o", color=cor, lw=1.5, label=coorte)
    axes[0].plot([0, 1], [0, 1], ls="--", color="gray", lw=1)
    axes[0].set_xlabel("1 - especificidade"); axes[0].set_ylabel("sensibilidade")
    axes[0].set_title("ROC na validação externa"); axes[0].legend(fontsize=8, frameon=False)
    axes[0].grid(alpha=0.2)
    axes[1].plot([0, 1], [0, 1], ls="--", color="gray", lw=1)
    axes[1].set_xlabel("probabilidade prevista"); axes[1].set_ylabel("fração observada")
    axes[1].set_title("Calibração após recalibração local"); axes[1].legend(fontsize=8, frameon=False)
    axes[1].grid(alpha=0.2)
    fig.tight_layout()
    fig.savefig(FIG / "fig_ml_validacao_externa_roc_calibracao.png", dpi=300, bbox_inches="tight")
    fig.savefig(EVENT / "figuraS3_validacao_externa.jpg", dpi=300,
                bbox_inches="tight", pil_kwargs={"quality": 95})
    plt.close(fig)


if __name__ == "__main__":
    benchmark()
    validacao_externa()
    print("Figuras geradas.")
