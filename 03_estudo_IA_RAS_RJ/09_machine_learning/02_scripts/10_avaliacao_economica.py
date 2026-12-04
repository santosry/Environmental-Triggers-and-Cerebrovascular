# -*- coding: utf-8 -*-
"""Avaliacao economica preliminar: custo por obito evitado e impacto orcamentario.

Nao e um ensaio de custo-efetividade. E uma analise de cenarios, com
pressupostos explicitos, para estimar o valor de uma auditoria guiada pelo
modelo e o custo de implantacao. Custos do SIH sao deflacionados para
dezembro/2024 pelo IPCA (fatores do projeto).
"""
from __future__ import annotations
import warnings
from pathlib import Path
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

warnings.filterwarnings("ignore")
ML = Path(__file__).resolve().parent.parent
TEST = ML / "03_resultados" / "previsoes_teste_mortalidade.csv"
COORTE = ML.parent / "01_dados" / "processados" / "coorte_glmm_2014_2024.csv"
FATOR = ML.parent / "05_tabelas" / "fatores_deflacao_ipca.csv"
TAB = ML / "04_tabelas"; FIG = ML / "05_figuras"; RES = ML / "03_resultados"
for d in (TAB, FIG, RES): d.mkdir(parents=True, exist_ok=True)

# Pressupostos explicitos (reais de dez/2024)
BASE = dict(q=0.20, rrr=0.10, audit=500.0, maintenance=100_000.0,
            implementation=250_000.0, life_years=10.0)
GDP_PC = 50_000.0  # limiar ilustrativo, nao uma estimativa oficial do PIB 2024


def carregar():
    prev = pd.read_csv(TEST, usecols=["N_AIH", "ano", "obito_hospitalar",
                                      "p_lgbm_completo_sdh_calibrado"])
    co = pd.read_csv(COORTE, usecols=["N_AIH", "VAL_TOT"], low_memory=False)
    co = co.drop_duplicates("N_AIH")
    fator = pd.read_csv(FATOR, usecols=["ano", "fator_para_dez2024_media"])
    df = prev.merge(co, on="N_AIH", how="left")
    df = df.merge(fator, on="ano", how="left")
    df["custo_defl"] = df["VAL_TOT"] * df["fator_para_dez2024_media"]
    df = df.dropna(subset=["custo_defl", "p_lgbm_completo_sdh_calibrado"])
    df = df.sort_values("p_lgbm_completo_sdh_calibrado", ascending=False).reset_index(drop=True)
    return df


def cenario(df, q, rrr, audit, maintenance, implementation, life_years):
    n = len(df)
    n_target = max(1, int(round(q * n)))
    target = df.iloc[:n_target]
    deaths_total = float(df["obito_hospitalar"].sum())
    deaths_target = float(target["obito_hospitalar"].sum())
    deaths_random = q * deaths_total
    additional = deaths_target - deaths_random
    deaths_averted = deaths_target * rrr
    program = maintenance + implementation / 3.0 + audit * n_target
    cost_death = program / deaths_averted if deaths_averted > 0 else np.nan
    cost_ly = cost_death / life_years if life_years > 0 else np.nan
    incr_cost = maintenance + implementation / 3.0
    icer_random = incr_cost / (additional * rrr) if additional * rrr > 0 else np.nan
    total_cost = float(df["custo_defl"].sum())
    return {
        "q": q, "rrr": rrr, "custo_auditoria_paciente": audit,
        "manutencao_ano": maintenance, "implantacao": implementation,
        "anos_vida_por_obito": life_years, "n": n, "n_auditados": n_target,
        "obitos_total": deaths_total, "obitos_no_alvo": deaths_target,
        "obitos_esperados_aleatorio": deaths_random,
        "obitos_adicionais_detectados": additional,
        "obitos_evitados": deaths_averted,
        "custo_programa": program,
        "custo_por_obito_evitado": cost_death,
        "custo_por_ano_de_vida": cost_ly,
        "icer_vs_auditoria_aleatoria": icer_random,
        "percentual_custo_total_coorte": program / total_cost if total_cost > 0 else np.nan,
        "fracao_obitos_capturados": deaths_target / deaths_total if deaths_total > 0 else np.nan,
    }


def main():
    df = carregar()
    custos = pd.DataFrame([{
        "n": len(df), "obitos": int(df["obito_hospitalar"].sum()),
        "custo_corrente_total": float(df["VAL_TOT"].sum()),
        "custo_deflacionado_total": float(df["custo_defl"].sum()),
        "custo_deflacionado_medio": float(df["custo_defl"].mean()),
        "custo_deflacionado_mediano": float(df["custo_defl"].median()),
        "ano_referencia": 2024,
    }])
    custos.to_csv(TAB / "ml_economia_custos.csv", index=False)

    cenarios = []
    for q in (0.10, 0.20, 0.30):
        for rrr in (0.05, 0.10, 0.20):
            cenarios.append(cenario(df, q, rrr, BASE["audit"], BASE["maintenance"],
                                    BASE["implementation"], BASE["life_years"]))
    cen = pd.DataFrame(cenarios)
    cen.to_csv(TAB / "ml_economia_cenarios.csv", index=False)

    base = cenario(df, **BASE)
    sens = []
    for nome, valores in {
        "q": (0.10, 0.20, 0.30),
        "rrr": (0.05, 0.10, 0.20),
        "custo_auditoria_paciente": (300.0, 500.0, 1000.0),
        "manutencao_ano": (50_000.0, 100_000.0, 200_000.0),
        "implantacao": (0.0, 250_000.0, 500_000.0),
        "anos_vida_por_obito": (5.0, 10.0, 15.0),
    }.items():
        mapa = {"q": "q", "rrr": "rrr", "custo_auditoria_paciente": "audit",
                "manutencao_ano": "maintenance", "implantacao": "implementation",
                "anos_vida_por_obito": "life_years"}
        for v in valores:
            p = dict(BASE); p[mapa[nome]] = v
            row = cenario(df, **p)
            row["parametro"] = nome; row["valor"] = v
            sens.append(row)
    sens = pd.DataFrame(sens)
    sens.to_csv(TAB / "ml_economia_sensibilidade.csv", index=False)

    # figura
    fig, axes = plt.subplots(1, 2, figsize=(12.5, 4.8))
    cores = plt.cm.viridis(np.linspace(0.2, 0.8, 3))
    for q, cor in zip((0.10, 0.20, 0.30), cores):
        d = cen[cen.q == q].sort_values("rrr")
        axes[0].plot(d.rrr * 100, d.custo_por_obito_evitado, marker="o", color=cor,
                     label=f"Top {int(q*100)}%")
    axes[0].axhline(GDP_PC, ls="--", color="gray", lw=1, label="R$ 50 mil (ilustrativo)")
    axes[0].set_xlabel("Reducao relativa de mortalidade no grupo auditado (%)")
    axes[0].set_ylabel("Custo por obito evitado (R$ dez/2024)")
    axes[0].set_title("Custo por obito evitado")
    axes[0].legend(fontsize=8, frameon=False); axes[0].grid(alpha=0.2)
    d = cen[cen.rrr == 0.10].sort_values("q")
    axes[1].bar(d.q * 100, d.percentual_custo_total_coorte * 100, color=cores)
    axes[1].set_xlabel("Percentual da coorte auditada (%)")
    axes[1].set_ylabel("Custo do programa (% do custo da coorte)")
    axes[1].set_title("Impacto orcamentario")
    axes[1].grid(axis="y", alpha=0.2)
    fig.tight_layout(); fig.savefig(FIG / "fig_ml_economia_custo_efetividade.png",
                                    dpi=300, bbox_inches="tight")
    plt.close(fig)

    with open(RES / "log_economia.txt", "w", encoding="utf-8") as f:
        f.write("CUSTOS DEFLACIONADOS\n")
        f.write(custos.to_string(index=False) + "\n\n")
        f.write("CENARIO BASE\n")
        f.write(pd.DataFrame([base]).T.to_string() + "\n\n")
        f.write("CENARIOS\n")
        f.write(cen[["q","rrr","obitos_no_alvo","obitos_evitados","custo_programa",
                     "custo_por_obito_evitado","custo_por_ano_de_vida",
                     "icer_vs_auditoria_aleatoria","percentual_custo_total_coorte"]].to_string(index=False) + "\n")
    print(custos.to_string(index=False))
    print("\nCenario base:")
    print(pd.Series(base).to_string())


if __name__ == "__main__":
    main()
