# -*- coding: utf-8 -*-
"""Prepara as bases de machine learning da Frente 03.

Saídas:
- 01_dados/ml_mortalidade.csv.gz: uma linha por internação, com desfecho
  óbito_hospitalar e variáveis disponíveis na admissão.
- 01_dados/ml_internacoes_mensais.csv: uma linha por região de saúde e mês,
  com taxa de internação e variáveis de demanda.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pandas as pd

ML = Path(__file__).resolve().parent.parent
BASE = ML.parent
COORTE = BASE / "01_dados" / "processados" / "coorte_glmm_2014_2024.csv"
POP = ML / "01_dados" / "populacao_sidra_municipio_rj_2010_2025.csv"
OUT_MORT = ML / "01_dados" / "ml_mortalidade.csv.gz"
OUT_INT = ML / "01_dados" / "ml_internacoes_mensais.csv"
OUT_DIC = ML / "01_dados" / "DICIONARIO_ML.md"

RANDOM_STATE = 20261203


def preparar_mortalidade() -> pd.DataFrame:
    cols = [
        "N_AIH", "CNES", "DT_INTER_d", "ano", "obito_hospitalar", "MUNIC_RES6",
        "idade_anos", "sexo", "raca_cor", "subtipo", "cid3", "cid4", "car_int",
        "regiao_saude", "fluxo_inter", "nat_jur_lab", "complex_lab", "uti", "n_diag_sec",
    ]
    df = pd.read_csv(COORTE, usecols=cols, low_memory=False)
    # Coorte principal de mortalidade: AVC agudo (I60-I64).
    df = df[df["cid3"].isin(["I60", "I61", "I62", "I63", "I64"])].copy()
    df["DT_INTER_d"] = pd.to_datetime(df["DT_INTER_d"], errors="coerce")
    df["mes"] = df["DT_INTER_d"].dt.month
    df["raca_ausente"] = df["raca_cor"].isna().astype(int)
    df["raca_cor"] = df["raca_cor"].fillna("Sem informacao")
    df["pandemia"] = df["ano"].isin([2020, 2021]).astype(int)

    # Volume hospitalar estritamente passado: número de internações anteriores
    # do mesmo CNES, sem usar o registro atual nem anos futuros.
    df = df.sort_values(["CNES", "DT_INTER_d", "N_AIH"]).copy()
    df["hospital_volume_train"] = df.groupby("CNES").cumcount()
    mediana_volume = float(df.loc[df["hospital_volume_train"] > 0, "hospital_volume_train"].median())
    df["hospital_volume_train"] = df["hospital_volume_train"].fillna(mediana_volume)
    df["log_hospital_volume"] = np.log1p(df["hospital_volume_train"])

    # Indicadores municipais do Censo 2022 (SIDRA/geobr).
    ind_path = ML / "01_dados" / "indicadores_municipais_sidra_2022.csv"
    if ind_path.exists():
        ind = pd.read_csv(ind_path, dtype={"ibge6": str})
        df["MUNIC_RES6"] = df["MUNIC_RES6"].astype("Int64").astype(str).str.zfill(6)
        df = df.merge(ind.drop(columns=["ibge7"]), left_on="MUNIC_RES6", right_on="ibge6", how="left")
        df["log_densidade"] = np.log1p(df["densidade_2022"])
        df["log_renda_media"] = np.log1p(df["renda_media_2022"])
        df["log_renda_mediana"] = np.log1p(df["renda_mediana_2022"])
    else:
        for c in ["alfabetizacao_2022", "log_renda_media", "log_renda_mediana", "log_densidade"]:
            df[c] = np.nan

    cat_cols = [
        "sexo", "raca_cor", "subtipo", "cid3", "cid4", "car_int", "regiao_saude",
        "nat_jur_lab", "complex_lab",
    ]
    for c in cat_cols:
        df[c] = df[c].astype("category")

    out = df[
        [
            "N_AIH", "CNES", "MUNIC_RES6", "DT_INTER_d", "ano", "mes", "obito_hospitalar",
            "idade_anos", "sexo", "raca_cor", "raca_ausente", "subtipo", "cid3", "cid4", "car_int",
            "regiao_saude", "fluxo_inter", "nat_jur_lab", "complex_lab",
            "pandemia", "hospital_volume_train", "log_hospital_volume", "uti", "n_diag_sec",
            "alfabetizacao_2022", "log_renda_media", "log_renda_mediana", "log_densidade",
        ]
    ].copy()
    out.to_csv(OUT_MORT, index=False, compression="gzip")
    return out


def preparar_internacoes() -> pd.DataFrame:
    use = ["DT_INTER_d", "regiao_saude", "CNES", "ano"]
    df = pd.read_csv(COORTE, usecols=use, low_memory=False)
    df["DT_INTER_d"] = pd.to_datetime(df["DT_INTER_d"], errors="coerce")
    df = df[df["DT_INTER_d"].notna()].copy()
    df["ano_mes"] = df["DT_INTER_d"].dt.to_period("M").dt.to_timestamp()

    mensal = (
        df.groupby(["regiao_saude", "ano_mes"], observed=True)
        .size()
        .rename("internacoes")
        .reset_index()
    )

    meses = pd.date_range("2014-01-01", "2024-12-01", freq="MS")
    regioes = sorted(df["regiao_saude"].dropna().unique())
    grade = pd.MultiIndex.from_product([regioes, meses], names=["regiao_saude", "ano_mes"]).to_frame(index=False)
    painel = grade.merge(mensal, on=["regiao_saude", "ano_mes"], how="left")
    painel["internacoes"] = painel["internacoes"].fillna(0).astype(int)

    pop = pd.read_csv(POP, usecols=["macro_regiao", "ano", "populacao"])
    pop = pop.rename(columns={"macro_regiao": "regiao_saude"})
    pop = pop.groupby(["regiao_saude", "ano"], as_index=False)["populacao"].sum()
    painel["ano"] = painel["ano_mes"].dt.year
    painel = painel.merge(pop, on=["regiao_saude", "ano"], how="left")
    painel["taxa_internacao"] = painel["internacoes"] / painel["populacao"] * 100000

    # Hospitais por região-ano e defasagem de um ano.
    hosp = (
        df.groupby(["regiao_saude", "ano"], observed=True)["CNES"]
        .nunique()
        .rename("hospitais_ano")
        .reset_index()
    )
    hosp["hospitais_lag1"] = hosp.groupby("regiao_saude")["hospitais_ano"].shift(1)
    painel = painel.merge(hosp[["regiao_saude", "ano", "hospitais_lag1"]], on=["regiao_saude", "ano"], how="left")

    painel = painel.sort_values(["regiao_saude", "ano_mes"]).reset_index(drop=True)
    painel["taxa_lag1"] = painel.groupby("regiao_saude")["taxa_internacao"].shift(1)
    painel["taxa_ma3"] = (
        painel.groupby("regiao_saude")["taxa_internacao"]
        .transform(lambda s: s.shift(1).rolling(3, min_periods=1).mean())
    )
    painel["taxa_lag12"] = painel.groupby("regiao_saude")["taxa_internacao"].shift(12)
    painel["taxa_ma12"] = (
        painel.groupby("regiao_saude")["taxa_internacao"]
        .transform(lambda s: s.shift(1).rolling(12, min_periods=6).mean())
    )
    painel["mes"] = painel["ano_mes"].dt.month
    painel["mes_sin"] = np.sin(2 * np.pi * painel["mes"] / 12)
    painel["mes_cos"] = np.cos(2 * np.pi * painel["mes"] / 12)
    painel["pandemia"] = painel["ano"].isin([2020, 2021]).astype(int)
    painel["log_populacao"] = np.log(painel["populacao"])
    painel["log_taxa"] = np.log1p(painel["taxa_internacao"])

    # 2014 não tem hospitais_lag1; retirar para evitar preenchimento artificial.
    painel = painel[painel["ano"] >= 2015].copy()
    painel = painel.dropna(subset=["populacao", "taxa_lag1", "taxa_ma3", "taxa_lag12", "taxa_ma12", "hospitais_lag1"])
    painel = painel.sort_values(["regiao_saude", "ano_mes"]).reset_index(drop=True)
    painel.to_csv(OUT_INT, index=False)
    return painel


def main() -> None:
    mort = preparar_mortalidade()
    inter = preparar_internacoes()
    dic = f"""# Dicionário das bases de ML

## Mortalidade

Arquivo: `ml_mortalidade.csv.gz`  
Linhas: {len(mort):,}  
Desfecho: `obito_hospitalar` (0/1).  
Features de admissão: `idade_anos`, `sexo`, `raca_cor`, `subtipo`, `car_int`, `fluxo_inter`, `pandemia`.  
Features de hospital/território: `regiao_saude`, `nat_jur_lab`, `complex_lab`, `hospital_volume_train`, `log_hospital_volume`.  
Excluídas por serem posteriores ao desfecho: `DIAS_PERM`, `VAL_TOT`, `uti` (UTI usada apenas em sensibilidade).  
`raca_cor` ausente foi codificada como `Sem informacao`.

Indicadores municipais (Censo 2022, SIDRA/geobr): `alfabetizacao_2022`, `log_renda_media`, `log_renda_mediana` e `log_densidade`.

## Internações mensais

Arquivo: `ml_internacoes_mensais.csv`  
Linhas: {len(inter):,}  
Unidade: região de saúde × mês (2015-01 a 2024-12).  
Desfecho: `taxa_internacao` por 100 mil habitantes; modelo treinado em `log_taxa`.  
Features: `regiao_saude`, `mes_sin`, `mes_cos`, `log_populacao`, `hospitais_lag1`, `taxa_lag1`, `taxa_ma3`, `pandemia`.  
Todas as defasagens usam apenas meses anteriores.

## Semente

`RANDOM_STATE = {RANDOM_STATE}`

## Proveniência

Coorte: `01_dados/processados/coorte_glmm_2014_2024.csv`, restrita a I60–I64 para mortalidade  
População: `09_machine_learning/01_dados/populacao_sidra_municipio_rj_2010_2025.csv` (IBGE/SIDRA).
"""
    OUT_DIC.write_text(dic, encoding="utf-8")
    print("Mortalidade:", len(mort), "linhas")
    print("Internações mensais:", len(inter), "linhas")
    print("Salvo em", ML / "01_dados")


if __name__ == "__main__":
    main()
