# -*- coding: utf-8 -*-
"""Gera o material suplementar do IV KIC Saude Brasil 2027."""
from __future__ import annotations

from pathlib import Path
import pandas as pd
from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH

import gerar_docx_kic as g

BASE = Path(__file__).resolve().parent
ML = BASE.parent / "03_estudo_IA_RAS_RJ" / "09_machine_learning"
OUT = BASE / "MATERIAL_SUPLEMENTAR_KIC_2027.docx"


def titulo(doc, text, size=12, before=8, after=4):
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5,
                           before=before, after=after, indent=0, keep_next=True)
    g.add_runs(p, text, size=size, bold=True)


def texto(doc, text):
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5,
                           before=0, after=0, indent=1.25)
    g.add_runs(p, text, size=12)


def ref(doc, text):
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0,
                           before=0, after=2, indent=0)
    g.add_runs(p, text, size=10)


def fmt(x, nd=4):
    try:
        return f"{float(x):.{nd}f}".replace(".", ",")
    except Exception:
        return str(x)


def milhar(x):
    try:
        return f"{int(round(float(x))):,}".replace(",", ".")
    except Exception:
        return str(x)


def table_s1(doc):
    df = pd.read_csv(ML / "07_literatura_externa" / "estudos_comparacao.csv")
    lines = [
        "Tabela S1. Estudos de comparação com métodos e desfechos semelhantes",
        "| Estudo | Contexto e dados | n | Desfecho e modelo | Métricas | Validação e observação |",
        "|---|---|---|---|---|---|",
    ]
    for _, r in df.iterrows():
        lines.append(
            f"| {r['estudo']} | {r['pais']}; {r['contexto']} | {r['n']} | "
            f"{r['desfecho']}; {r['metodo']} | {r['metricas']} | {r['validacao']}; {r['observacao']} |"
        )
    lines.append("Fonte: elaboração própria a partir de PubMed/Europe PMC e abstracts/textos completos. "
                 "NR = não relatado no abstract; AUC = área sob a curva ROC; DCA = análise de curva de decisão.")
    g.add_table(doc, lines)


def table_s2(doc):
    df = pd.read_csv(ML / "04_tabelas" / "ml_recalibracao_protocolo.csv")
    df = df[df["periodo"].isna() & df["variavel"].isna()].copy()
    lines = [
        "Tabela S2. Protocolo de recalibração local por método e coorte",
        "| Coorte | Método | Brier (CV) | Brier (teste) | Intercepto | Inclinação | Método escolhido |",
        "|---|---|---:|---:|---:|---:|---|",
    ]
    for _, r in df.iterrows():
        lines.append(
            f"| {r['coorte']} | {r['metodo']} | {fmt(r['brier_cv'])} | {fmt(r['brier'])} | "
            f"{fmt(r['intercepto'], 3)} | {fmt(r['inclinacao'], 3)} | {r['metodo_escolhido']} |"
        )
    lines.append("Fonte: elaboração própria. CV = validação cruzada de 5 folds no ano de calibração. "
                 "A inclinação ideal é 1,0; valores baixos indicam deriva temporal.")
    g.add_table(doc, lines)


def table_s3(doc):
    df = pd.read_csv(ML / "04_tabelas" / "ml_validacao_externa.csv")
    lines = [
        "Tabela S3. Validação externa e recalibração local no Espírito Santo",
        "| Modelo | Conjunto | n | Eventos | AUC | PR-AUC | Brier | Inclinação |",
        "|---|---|---:|---:|---:|---:|---:|---:|",
    ]
    nomes_modelo = {"so_paciente": "Só paciente", "paciente_hospital": "Paciente + hospital"}
    for _, r in df.iterrows():
        lines.append(
            f"| {nomes_modelo.get(r['modelo'], r['modelo'])} | {str(r['conjunto']).replace('-', '–')} | "
            f"{int(r['n'])} | {int(r['eventos'])} | {fmt(r['auc'], 3)} | {fmt(r['pr_auc'], 3)} | "
            f"{fmt(r['brier'], 3)} | {fmt(r['inclinacao'], 3)} |"
        )
    lines.append("Fonte: elaboração própria. O conjunto ES 2023–2024 (recalibrado local) usa 2022 para calibração. "
                 "A inclinação ideal é 1,0. No subconjunto 2023–2024, o Brier bruto foi 0,104 e o recalibrado 0,088; a comparação direta com 2022–2024 não é apropriada.")
    g.add_table(doc, lines)


def table_s4(doc):
    df = pd.read_csv(ML / "04_tabelas" / "ml_economia_sensibilidade.csv")
    lines = [
        "Tabela S4. Sensibilidade univariada da análise econômica",
        "| Parâmetro | Valor | Custo por óbito evitado (R$) | Custo por ano de vida ganho (R$) | % do custo da coorte |",
        "|---|---:|---:|---:|---:|",
    ]
    nomes = {"q": "Proporção auditada", "rrr": "RRR", "custo_auditoria_paciente": "Custo de auditoria/paciente",
             "manutencao_ano": "Manutenção anual", "implantacao": "Implantação",
             "anos_vida_por_obito": "Anos de vida por óbito"}
    def valor_txt(par, v):
        if par == "q":
            return f"{float(v)*100:.0f}%"
        if par == "rrr":
            return f"{float(v)*100:.0f}%"
        if par == "anos_vida_por_obito":
            return f"{float(v):.0f}"
        return f"R$ {float(v):,.0f}".replace(",", ".")
    for _, r in df.iterrows():
        lines.append(
            f"| {nomes.get(r['parametro'], r['parametro'])} | {valor_txt(r['parametro'], r['valor'])} | "
            f"{milhar(r['custo_por_obito_evitado'])} | {milhar(r['custo_por_ano_de_vida'])} | "
            f"{fmt(r['percentual_custo_total_coorte']*100, 2)} |"
        )
    lines.append("Fonte: elaboração própria. Cenário base: top 20% de risco, RRR de 10%, auditoria de R$ 500/paciente, "
                 "manutenção de R$ 100 mil/ano, implantação de R$ 250 mil e 10 anos de vida ganhos por óbito evitado. "
                 "Custos deflacionados para dezembro de 2024 pelo IPCA. Análise de cenários, não custo-efetividade formal.")
    g.add_table(doc, lines)


def table_s5(doc):
    lines = [
        "Tabela S5. Potenciais determinantes sociais, variáveis de acesso e variáveis que não devem ser tratadas como SDH",
        "| Dimensão | Variável | Fonte | Nível | Uso recomendado |",
        "|---|---|---|---|---|",
        "| SDH individual | Raça/cor | SIH e SIM | Pessoa | Marcador de racismo estrutural e auditoria de equidade; já usada |",
        "| SDH individual | Escolaridade | SIM e SIH | Pessoa | SDH; usar apenas se a completude for aceitável |",
        "| SDH individual | Ocupação e estado civil | SIM | Pessoa | SDH; análise exploratória |",
        "| SDH territorial | Município de residência | SIH e SIM | Município | SDH territorial e regionalização; já usada para região |",
        "| SDH municipal | Renda média, mediana e Gini | IBGE/SIDRA | Município | SDH; já incluída parcialmente |",
        "| SDH municipal | Alfabetização e escolaridade média | IBGE/SIDRA | Município | SDH; já incluída |",
        "| SDH municipal | Saneamento, água, esgoto e lixo | IBGE/SIDRA | Município | SDH; incorporar em versão futura |",
        "| SDH municipal | Densidade, urbanização e insegurança alimentar | IBGE/SIDRA | Município | SDH; incorporar em versão futura |",
        "| SDH municipal | Desemprego, informalidade e cobertura de programas sociais | IBGE/SIDRA e MDS | Município | SDH; incorporar em versão futura |",
        "| Acesso e regionalização | Fluxo intermunicipal e travessia de região | SIH | Pessoa e território | Acesso; já usada como fluxo binário |",
        "| Acesso e regionalização | Distância e tempo entre residência e hospital | geobr e CNES | Município | Acesso; implementar como análise de sensibilidade |",
        "| Estrutura da rede | Complexidade, natureza jurídica, volume e ensino | SIH e CNES | Hospital | Organização e acesso; não é SDH individual |",
        "| Estrutura da rede | Leitos, UTI, equipamentos e habilitações | CNES | Hospital | Oferta e acesso; incorporar em versão futura |",
        "| Clínica e processo | Tempo de permanência, UTI, diagnósticos secundários e custo | SIH | Pessoa e hospital | Não são SDH; usar como desfecho, processo ou sensibilidade; risco de vazamento pós-desfecho |",
        "Fonte: elaboração própria a partir dos manuais do SIH-RD, SIM e CNES e das bases IBGE/SIDRA. SDH = determinantes sociais da saúde. Variáveis clínicas e de processo não devem ser usadas como determinantes sociais nem como preditores disponíveis na admissão quando ocorrem após o desfecho.",
    ]
    g.add_table(doc, lines)


def main():
    doc = Document()
    g.configure_document(doc)
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=0, after=6, indent=0)
    g.add_runs(p, "IV KIC SAÚDE BRASIL 2027", size=16, bold=True)
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=0, after=6, indent=0)
    g.add_runs(p, "MATERIAL SUPLEMENTAR", size=14, bold=True)
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=0, after=12, indent=0)
    g.add_runs(p, "Comparação com a literatura, recalibração local, validação externa e análise econômica", size=12)
    texto(doc, "Este material complementa o manuscrito “Aprendizado de máquina explicável com calibração temporal e "
               "transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, "
               "2014–2024”. Não contém identificação dos autores e deve ser lido em conjunto com o corpo principal.")
    texto(doc, "A comparação com a literatura é narrativa e não uma meta-análise: os estudos diferem em população, "
               "desfecho, disponibilidade de variáveis clínicas, métrica e forma de validação. A Tabela S1 detalha os "
               "estudos; a Figura S1 posiciona a discriminação do nosso modelo no conjunto. A busca foi realizada em "
               "03/12/2026 nas bases PubMed/MEDLINE (E-utilities) e Europe PMC, com termos para AVC/cerebrovascular, "
               "aprendizado de máquina, SHAP/explicabilidade, mortalidade, validação externa/calibração e previsão de "
               "demanda. Foram incluídos estudos peer-reviewed de 2013–2026 que reportassem métrica de discriminação, "
               "calibração ou erro; foram excluídos estudos apenas de imagem, revisões sem modelo primário e trabalhos "
               "sem métrica extraível.")

    table_s1(doc)
    g.add_figure(doc, ["figuras/figura2_benchmark_literatura.jpg",
                       "Figura S1. Benchmark de AUC/AUROC com estudos de métodos e desfechos semelhantes.",
                       "Fonte: elaboração própria. As linhas tracejadas marcam o AUC interno (0,678) e externo (0,628) do nosso estudo."])

    texto(doc, "A comparação sugere três leituras. Primeiro, modelos com variáveis clínicas de UTI, incluindo NIHSS, "
               "exames laboratoriais e suporte orgânico, alcançam AUC de 0,86–0,91; nosso AUC de 0,678 é coerente com "
               "o uso de dados administrativos sem essas variáveis. Segundo, modelos com dados administrativos ou de "
               "registro, mais próximos do nosso, situam-se em AUC de 0,71–0,82; nosso resultado interno e o externo "
               "ficam na faixa inferior, mas não fora do esperado. Terceiro, a literatura raramente reporta inclinação "
               "e intercepto de calibração, e a queda de AUC em validação externa é comum; nosso protocolo de "
               "recalibração e a validação no Espírito Santo são contribuições metodológicas relevantes.")

    table_s2(doc)
    g.add_figure(doc, ["figuras/figuraS2_recalibracao_protocolo.jpg",
                       "Figura S2. Brier por método de recalibração e inclinação da calibração por período.",
                       "Fonte: elaboração própria. Platt, isotônica e beta-calibração; RJ e ES."])

    table_s3(doc)
    g.add_figure(doc, ["figuras/figuraS3_validacao_externa.jpg",
                       "Figura S3. ROC e calibração na validação externa do Espírito Santo.",
                       "Fonte: elaboração própria. Modelo transportável apenas com variáveis do paciente; recalibração local com 2022."])

    g.add_figure(doc, ["figuras/figuraS4_curva_decisao.jpg",
                       "Figura S4. Curva de decisão do modelo de óbito no teste temporal.",
                       "Fonte: elaboração própria. Benefício líquido em função do limiar; baseado nas probabilidades calibradas."])

    table_s4(doc)
    g.add_figure(doc, ["figuras/figuraS5_economia.jpg",
                       "Figura S5. Custo por óbito evitado e impacto orçamentário em cenários.",
                       "Fonte: elaboração própria. Custos deflacionados para dezembro de 2024; análise de cenários, não custo-efetividade formal."])

    table_s5(doc)

    titulo(doc, "Referências dos estudos comparados")
    refs = [
        "S1. Kurtz P, Peres IT, Soares M, Salluh JIF, Bozza FA, et al. Hospital length of stay and 30-day mortality prediction in stroke: a machine learning analysis of 17,000 ICU admissions in Brazil. Neurocrit Care. 2022;37(Suppl 2):313-21. doi:10.1007/s12028-022-01486-3",
        "S2. Luo X, Li B, Zhu R, Tai Y, Wang Z, He Q. Development and validation of an interpretable machine learning model for predicting in-hospital mortality for ischemic stroke patients in ICU. Int J Med Inform. 2025;198:105874. doi:10.1016/j.ijmedinf.2025.105874",
        "S3. Wei H, Huang X, Zhang Y, Jiang G, Ding R, Deng M, et al. Explainable machine learning for predicting neurological outcome in hemorrhagic and ischemic stroke patients in critical care. Front Neurol. 2024;15:1385013. doi:10.3389/fneur.2024.1385013",
        "S4. Che Nawi CMNH, Mohd Hairon S, Wan Yahya WNN, Wan Zaidi WA, Musa KI. Machine learning models for predicting stroke mortality in Malaysia: an application and comparative analysis. Cureus. 2023;15(12):e50426. doi:10.7759/cureus.50426",
        "S5. Su PY, Wei YC, Luo H, Liu CH, Huang WY, Chen KF, et al. Machine learning models for predicting influential factors of early outcomes in acute ischemic stroke: registry-based study. JMIR Med Inform. 2022;10(3):e32508. doi:10.2196/32508",
        "S6. García-Torrecillas JM, Lea-Pereira MC, Amaya-Pascasio L, Rosa-Garrido C, Quesada-López M, Reche-Lorite F, et al. External validation and recalibration of a mortality prediction model for patients with ischaemic stroke. J Clin Med. 2023;12(22):7168. doi:10.3390/jcm12227168",
        "S7. Abedi V, Avula V, Razavi SM, Bavishi S, Chaudhary D, Shahjouei S, et al. Predicting short and long-term mortality after acute ischemic stroke using EHR. J Neurol Sci. 2021;427:117560. doi:10.1016/j.jns.2021.117560",
        "S8. Lee J, Morishima T, Kunisawa S, Sasaki N, Otsubo T, Ikai H, et al. Derivation and validation of in-hospital mortality prediction models in ischaemic stroke patients using administrative data. Cerebrovasc Dis. 2013;35(1):73-80. doi:10.1159/000346090",
        "S9. Bacchi S, Oakden-Rayner L, Menon DK, Moey A, Jannes J, Kleinig T. Prospective and external validation of stroke discharge planning machine learning models. J Clin Neurosci. 2022;96:80-4. doi:10.1016/j.jocn.2021.12.031",
        "S10. Zhao M, Zhou Q, Zhang Q, Wang L, Wang P, Qin Y, et al. Development and external validation of an interpretable machine learning model for early prediction of stroke-associated pneumonia: a multicenter study. Int J Med Inform. 2026;219:106543. doi:10.1016/j.ijmedinf.2026.106543",
        "S11. Santhanam N, Kim HE, Rügamer D, Bender A, Muthers S, Cho CG, et al. Machine learning-based forecasting of daily acute ischemic stroke admissions using weather data. NPJ Digit Med. 2025;8(1):225. doi:10.1038/s41746-025-01619-w",
        "S12. De Souza ARM, Raposo LM, De Lacerda GCB, Godoy PH. Stroke deaths profile and its subtypes in Brazil: analysis using machine learning. Glob Heart. 2025;20(1):85. doi:10.5334/gh.1476",
    ]
    for r in refs:
        ref(doc, r)

    g.limpar_metadados(doc, "Material suplementar — IV KIC Saúde Brasil 2027")
    doc.save(OUT)
    print(f"Gerado: {OUT}")


if __name__ == "__main__":
    main()
