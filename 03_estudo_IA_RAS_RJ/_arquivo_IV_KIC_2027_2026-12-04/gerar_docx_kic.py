# -*- coding: utf-8 -*-
"""Gera o DOCX do trabalho do IV KIC Saúde Brasil 2027 a partir do Markdown.

Formatação: A4, Times New Roman 12, 1,5 entre linhas, recuo de 1,25 cm,
resumo/abstract em espaçamento simples, tabelas e figuras no padrão IBGE.
O corpo é anonimizado; a página de autores é gerada em arquivo separado.
"""

from __future__ import annotations

import re
from pathlib import Path

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt

BASE = Path(__file__).resolve().parent
MD = BASE / "MANUSCRITO_KIC_2027.md"
OUT = BASE / "MANUSCRITO_KIC_2027.docx"
PAGE_AUTORES = BASE / "PAGINA_AUTORES_KIC_2027.docx"

FONT = "Times New Roman"


def set_run_font(run, size: float, bold: bool = False, italic: bool = False) -> None:
    run.font.name = FONT
    run._element.get_or_add_rPr().rFonts.set(qn("w:eastAsia"), FONT)
    run.font.size = Pt(size)
    run.bold = bold
    run.italic = italic


def add_runs(paragraph, text: str, size: float = 12, bold: bool = False) -> None:
    """Adiciona texto com **negrito** e <sup>sobrescrito</sup>."""
    partes = re.split(r"(\*\*.*?\*\*|<sup>.*?</sup>)", text)
    for parte in partes:
        if not parte:
            continue
        if parte.startswith("**") and parte.endswith("**"):
            run = paragraph.add_run(parte[2:-2])
            set_run_font(run, size, bold=True)
        elif parte.startswith("<sup>") and part_ends(parte, "</sup>"):
            run = paragraph.add_run(parte[5:-6])
            set_run_font(run, size, bold=bold)
            run.font.superscript = True
        else:
            run = paragraph.add_run(parte)
            set_run_font(run, size, bold=bold)


def part_ends(text: str, suffix: str) -> bool:
    return text.endswith(suffix)


def set_paragraph_format(
    p,
    *,
    align=WD_ALIGN_PARAGRAPH.JUSTIFY,
    line=1.5,
    before=0,
    after=0,
    indent=1.25,
    keep_next=False,
) -> None:
    pf = p.paragraph_format
    pf.alignment = align
    pf.line_spacing = line
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    pf.first_line_indent = Cm(indent)
    pf.keep_with_next = keep_next


def limpar_metadados(doc: Document, titulo: str) -> None:
    cp = doc.core_properties
    cp.author = ""
    cp.last_modified_by = ""
    cp.title = titulo
    cp.subject = "IV KIC Saúde Brasil 2027"
    cp.comments = ""
    cp.category = ""
    cp.keywords = ""


def configure_document(doc: Document) -> None:
    section = doc.sections[0]
    section.page_width = Cm(21.0)
    section.page_height = Cm(29.7)
    section.top_margin = Cm(2.5)
    section.bottom_margin = Cm(2.5)
    section.left_margin = Cm(2.5)
    section.right_margin = Cm(2.5)

    style = doc.styles["Normal"]
    style.font.name = FONT
    style.font.size = Pt(12)
    style.element.rPr.rFonts.set(qn("w:eastAsia"), FONT)
    pf = style.paragraph_format
    pf.line_spacing = 1.5
    pf.space_before = Pt(0)
    pf.space_after = Pt(0)
    pf.first_line_indent = Cm(1.25)
    pf.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY


def add_heading(doc: Document, text: str, level: int = 2) -> None:
    p = doc.add_paragraph()
    set_paragraph_format(
        p,
        align=WD_ALIGN_PARAGRAPH.LEFT,
        line=1.5,
        before=12 if level == 2 else 6,
        after=6 if level == 2 else 3,
        indent=0,
        keep_next=True,
    )
    add_runs(p, text, size=12, bold=True)


def add_centered(doc: Document, text: str, size: float, bold: bool = False) -> None:
    p = doc.add_paragraph()
    set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.0, indent=0)
    add_runs(p, text, size=size, bold=bold)


def add_blank(doc: Document, n: int = 1) -> None:
    for _ in range(n):
        p = doc.add_paragraph()
        set_paragraph_format(p, line=1.0, indent=0)


def set_abnt_table_borders(table) -> None:
    """Bordas ABNT: topo/base e separador do cabecalho; sem linhas verticais."""
    tblPr = table._tbl.tblPr
    borders = OxmlElement("w:tblBorders")
    for edge in ("top", "bottom"):
        el = OxmlElement(f"w:{edge}")
        el.set(qn("w:val"), "single")
        el.set(qn("w:sz"), "8")
        el.set(qn("w:space"), "0")
        el.set(qn("w:color"), "000000")
        borders.append(el)
    for edge in ("left", "right", "insideV", "insideH"):
        el = OxmlElement(f"w:{edge}")
        el.set(qn("w:val"), "nil")
        borders.append(el)
    tblPr.append(borders)
    for cell in table.rows[0].cells:
        tcPr = cell._tc.get_or_add_tcPr()
        tcBorders = OxmlElement("w:tcBorders")
        bottom = OxmlElement("w:bottom")
        bottom.set(qn("w:val"), "single")
        bottom.set(qn("w:sz"), "8")
        bottom.set(qn("w:space"), "0")
        bottom.set(qn("w:color"), "000000")
        tcBorders.append(bottom)
        tcPr.append(tcBorders)


def add_table(doc: Document, lines: list[str]) -> None:
    caption = lines[0]
    p = doc.add_paragraph()
    set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=6, after=3, indent=0, keep_next=True)
    add_runs(p, caption, size=10, bold=True)

    rows: list[list[str]] = []
    source = ""
    for line in lines[1:]:
        stripped = line.strip()
        if not stripped:
            continue
        if stripped.startswith("Fonte:"):
            source = stripped
            continue
        if re.fullmatch(r"\|?\s*:?-{3,}.*", stripped):
            continue
        if stripped.startswith("|"):
            cells = [c.strip() for c in stripped.strip("|").split("|")]
            rows.append(cells)
    if not rows:
        return

    ncols = max(len(r) for r in rows)
    table = doc.add_table(rows=len(rows), cols=ncols)
    table.style = "Table Grid"
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_abnt_table_borders(table)
    trPr = table.rows[0]._tr.get_or_add_trPr()
    trPr.append(OxmlElement("w:tblHeader"))

    larguras = {
        7: [3.4, 2.1, 2.1, 2.4, 2.2, 2.0, 2.2],
        4: [7.0, 2.5, 3.2, 2.8],
    }.get(ncols)
    if larguras:
        table.autofit = False
        for j, largura in enumerate(larguras):
            table.columns[j].width = Cm(largura)

    for row in table.rows:
        trPr = row._tr.get_or_add_trPr()
        trPr.append(OxmlElement("w:cantSplit"))

    for i, row in enumerate(rows):
        for j in range(ncols):
            text = row[j] if j < len(row) else ""
            cell = table.cell(i, j)
            cell.text = ""
            cp = cell.paragraphs[0]
            set_paragraph_format(
                cp,
                align=WD_ALIGN_PARAGRAPH.LEFT if j == 0 else WD_ALIGN_PARAGRAPH.CENTER,
                line=1.0,
                before=0,
                after=0,
                indent=0,
            )
            add_runs(cp, text, size=12, bold=(i == 0))

    if source:
        p = doc.add_paragraph()
        set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=2, after=6, indent=0)
        add_runs(p, source, size=10)


def add_figure(doc: Document, lines: list[str]) -> None:
    path = (BASE / lines[0].strip()).resolve()
    caption = lines[1] if len(lines) > 1 else ""
    source = lines[2] if len(lines) > 2 else ""
    if path.exists():
        p = doc.add_paragraph()
        set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.0, before=6, after=2, indent=0, keep_next=True)
        p.add_run().add_picture(str(path), width=Cm(16.0))
    if caption:
        p = doc.add_paragraph()
        set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=2, after=2, indent=0)
        add_runs(p, caption, size=10, bold=False)
    if source:
        p = doc.add_paragraph()
        set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=0, after=6, indent=0)
        add_runs(p, source, size=10)


def build_manuscript() -> None:
    lines = MD.read_text(encoding="utf-8").splitlines()
    doc = Document()
    configure_document(doc)

    # Folha de rosto
    add_blank(doc, 5)
    add_centered(doc, "IV KIC SAÚDE BRASIL 2027", 16, bold=True)
    add_blank(doc, 2)
    add_centered(
        doc,
        "Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024",
        14,
        bold=True,
    )
    add_blank(doc, 2)
    add_centered(doc, "Eixo temático 1 — Inteligência artificial e realidade mista em saúde", 12)
    add_blank(doc, 1)
    add_centered(doc, "Trabalho completo", 12)
    doc.add_page_break()

    # A folha de rosto já foi criada acima; pula o bloco equivalente no Markdown.
    i = 0
    while i < len(lines) and lines[i].strip() != "[PAGEBREAK]":
        i += 1
    if i < len(lines):
        i += 1
    in_single = False
    in_refs = False
    while i < len(lines):
        line = lines[i].rstrip()
        stripped = line.strip()

        if not stripped:
            i += 1
            continue

        if stripped == "[PAGEBREAK]":
            doc.add_page_break()
            i += 1
            continue

        if stripped == "[SINGLE]":
            in_single = True
            i += 1
            continue
        if stripped == "[END_SINGLE]":
            in_single = False
            i += 1
            continue

        if stripped.startswith("[CENTER_BOLD_16]"):
            add_centered(doc, stripped[16:-17], 16, bold=True)
            i += 1
            continue
        if stripped.startswith("[CENTER_BOLD_14]"):
            add_centered(doc, stripped[16:-17], 14, bold=True)
            i += 1
            continue
        if stripped.startswith("[CENTER]"):
            add_centered(doc, stripped[8:-9], 12)
            i += 1
            continue

        if stripped == "[TABLE]":
            block = []
            i += 1
            while i < len(lines) and lines[i].strip() != "[/TABLE]":
                block.append(lines[i])
                i += 1
            add_table(doc, block)
            i += 1
            continue

        if stripped == "[FIGURE]":
            block = []
            i += 1
            while i < len(lines) and lines[i].strip() != "[/FIGURE]":
                block.append(lines[i])
                i += 1
            add_figure(doc, block)
            i += 1
            continue

        if stripped.startswith("## "):
            titulo = stripped[3:].strip()
            in_refs = titulo.upper() == "REFERÊNCIAS"
            p = doc.add_paragraph()
            set_paragraph_format(
                p,
                align=WD_ALIGN_PARAGRAPH.CENTER if in_single else WD_ALIGN_PARAGRAPH.LEFT,
                line=1.0 if in_single else 1.5,
                before=6 if in_single else 12,
                after=6,
                indent=0,
                keep_next=True,
            )
            add_runs(p, titulo, size=12, bold=True)
            i += 1
            continue

        if stripped.startswith("### "):
            add_heading(doc, stripped[4:].strip(), level=3)
            i += 1
            continue

        # Parágrafo normal
        p = doc.add_paragraph()
        if in_single:
            set_paragraph_format(
                p,
                align=WD_ALIGN_PARAGRAPH.JUSTIFY,
                line=1.0,
                before=0,
                after=6,
                indent=0,
            )
        elif in_refs:
            set_paragraph_format(
                p,
                align=WD_ALIGN_PARAGRAPH.LEFT,
                line=1.5,
                before=0,
                after=3,
                indent=0,
            )
            p.paragraph_format.left_indent = Cm(0.75)
            p.paragraph_format.first_line_indent = Cm(-0.75)
        else:
            set_paragraph_format(p)
        add_runs(p, stripped, size=12)
        i += 1

    limpar_metadados(
        doc,
        "Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024",
    )
    doc.save(OUT)


def build_author_page() -> None:
    doc = Document()
    configure_document(doc)
    add_blank(doc, 2)
    add_centered(doc, "IV KIC SAÚDE BRASIL 2027", 14, bold=True)
    add_blank(doc, 1)
    add_centered(
        doc,
        "Aprendizado de máquina explicável com calibração temporal e transportabilidade entre redes na predição de óbito e demanda cerebrovascular no SUS do Rio de Janeiro, 2014–2024",
        13,
        bold=True,
    )
    add_blank(doc, 2)

    def titulo(texto: str) -> None:
        p = doc.add_paragraph()
        set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=8, after=2, indent=0)
        add_runs(p, texto, size=11, bold=True)

    def texto(t: str) -> None:
        p = doc.add_paragraph()
        set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=0, after=2, indent=0)
        add_runs(p, t, size=11)

    titulo("Autores")
    texto("Ryan de Paulo Santos¹; Camila Henriques Nunes¹; Diego da Silva Sales¹; Enrique Medina-Acosta²")
    titulo("Afiliações")
    texto("¹ Instituto Federal de Educação, Ciência e Tecnologia Fluminense, Campus Campos Guarus, Campos dos Goytacazes, Rio de Janeiro, Brasil.")
    texto("² Universidade Estadual do Norte Fluminense Darcy Ribeiro, Laboratório de Biotecnologia, Campos dos Goytacazes, Rio de Janeiro, Brasil.")
    titulo("Autor para correspondência")
    texto("Ryan de Paulo Santos")
    texto("Instituto Federal de Educação, Ciência e Tecnologia Fluminense, Campus Campos Guarus, Campos dos Goytacazes, Rio de Janeiro, Brasil")
    texto("E-mail: ryan.paulo@gsuite.iff.edu.br")
    texto("ORCID: https://orcid.org/0009-0005-6770-2001")
    titulo("Contribuições de autoria (CRediT)")
    texto("Ryan de Paulo Santos: Conceptualization; Data curation; Formal analysis; Investigation; Methodology; Project administration; Resources; Software; Validation; Visualization; Writing – original draft; Writing – review & editing.")
    texto("Camila Henriques Nunes: Funding acquisition; Supervision; Writing – review & editing.")
    texto("Diego da Silva Sales: Supervision; Writing – review & editing.")
    texto("Enrique Medina-Acosta: Validation.")
    titulo("Financiamento")
    texto("Conselho Nacional de Desenvolvimento Científico e Tecnológico (CNPq), processo 170192/2026-1.")
    titulo("Conflito de interesses")
    texto("Os autores declaram não haver conflito de interesses.")
    titulo("Disponibilidade de dados e código")
    texto("Dados públicos do SIH/SUS, SIM e CNES. Recortes, dicionário de variáveis, scripts, tabelas e figuras disponíveis em: https://github.com/santosry/gatilhos_ambientais_e_vasculares")
    titulo("Declaração de uso de IA")
    texto("Os autores declaram que ferramentas de inteligência artificial foram utilizadas apenas como apoio à redação e à revisão linguística, sob responsabilidade editorial dos autores.")

    limpar_metadados(doc, "IV KIC Saúde Brasil 2027 — página de autores")
    doc.save(PAGE_AUTORES)


def main() -> None:
    build_manuscript()
    build_author_page()
    print(f"Gerado: {OUT}")
    print(f"Gerado: {PAGE_AUTORES}")


if __name__ == "__main__":
    main()
