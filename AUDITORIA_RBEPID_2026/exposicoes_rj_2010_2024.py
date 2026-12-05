#!/usr/bin/env python3
"""Verificação independente das distribuições de exposição (dados reais presentes).

Lê `01_DLNMs_RJ_cerebrovascular/data_processed/inmet_diario_macrorregiao.csv`
(2010–2024) e produz a tabela de percentis de temperatura e umidade por região
de saúde, usada na auditoria para demonstrar a ancoragem do MMT nos extremos.

Não gera resultados de modelo; apenas caracteriza as exposições disponíveis.
"""
import pandas as pd
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]  # raiz do monorepo
CSV = ROOT / "01_DLNMs_RJ_cerebrovascular" / "data_processed" / "inmet_diario_macrorregiao.csv"
OUT = Path(__file__).resolve().parent

df = pd.read_csv(CSV, parse_dates=["data"])
df = df[(df["data"] >= "2010-01-01") & (df["data"] <= "2024-12-31")]

print(f"Linhas 2010–2024: {len(df)} (esperado 9 × 5479 = {9 * 5479})")
assert len(df) == 9 * 5479

rows = []
for regiao in sorted(df["macro_regiao"].unique()):
    d = df[df["macro_regiao"] == regiao]
    t, u = d["temp_med"], d["ur_med"]
    rows.append({
        "regiao": regiao,
        "n": len(d),
        "temp_p0_1": round(t.quantile(0.001), 3),
        "temp_p10": round(t.quantile(0.10), 3),
        "temp_p50": round(t.quantile(0.50), 3),
        "temp_p90": round(t.quantile(0.90), 3),
        "temp_p99_9": round(t.quantile(0.999), 3),
        "ur_p0_1": round(u.quantile(0.001), 3),
        "ur_p10": round(u.quantile(0.10), 3),
        "ur_p50": round(u.quantile(0.50), 3),
        "ur_p90": round(u.quantile(0.90), 3),
        "ur_p99_9": round(u.quantile(0.999), 3),
    })

out = pd.DataFrame(rows)
out.to_csv(OUT / "percentis_exposicao_2010_2024.csv", index=False)

# Percentis reportados no pipeline (para conferência da ancoragem do MMT)
ancoragem = pd.DataFrame([
    # (região, exposição, MMT commitado no CSV, percentil commitado)
    ("Serrana", "temp_med", 25.380, 99.9),
    ("Norte", "temp_med", 29.575, 99.9),
    ("Medio Paraiba", "ur_med", 44.780, 0.1),
    ("Norte", "ur_med", 57.462, 0.1),
    ("Medio Paraiba", "temp_med", 30.422, 99.9),
    ("Metropolitana II", "ur_med", 98.859, 99.9),
    ("Noroeste", "temp_med", 29.754, 98.4),
    ("Metropolitana I", "temp_med", 29.614, 99.1),
], columns=["regiao", "exposicao", "mmt_commitado", "percentil_commitado"])

print("\nPercentis de exposição (2010–2024):")
print(out.to_string(index=False))
print("\nMMTs commitados no pipeline (irrestrito) vs. extremos da distribuição:")
for _, r in ancoragem.iterrows():
    sub = out[out["regiao"] == r["regiao"]].iloc[0]
    col = "temp_p0_1" if r["exposicao"] == "temp_med" else "ur_p0_1"
    col_hi = "temp_p99_9" if r["exposicao"] == "temp_med" else "ur_p99_9"
    print(f"  {r['regiao']:16s} {r['exposicao']:8s} MMT={r['mmt_commitado']:7.3f} "
          f"(P{r['percentil_commitado']}) | P0.1={sub[col]:.3f} P99.9={sub[col_hi]:.3f}")

print("\nVerificação concluída.")
