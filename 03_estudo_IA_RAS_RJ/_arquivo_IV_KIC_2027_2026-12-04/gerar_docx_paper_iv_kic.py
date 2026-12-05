# -*- coding: utf-8 -*-
"""Renderiza paper_iv_kic_2027.docx.md em DOCX no padrao do evento."""
from __future__ import annotations
import re
from pathlib import Path
from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.shared import Cm, Pt
import gerar_docx_kic as g

BASE = Path(__file__).resolve().parent
MD = BASE / "paper_iv_kic_2027.docx.md"
OUT = BASE / "paper_iv_kic_2027.docx"
FIG = BASE / "figuras" / "figura1_ia_desempenho.jpg"

def rich(p, text, size=12, bold=False):
    text = text.replace("\\", "")
    parts = re.split(r"(\*\*.*?\*\*|\*.*?\*|<sup>.*?</sup>)", text)
    for part in parts:
        if not part:
            continue
        if part.startswith("**") and part.endswith("**"):
            r = p.add_run(part[2:-2]); g.set_run_font(r, size, bold=True)
        elif part.startswith("<sup>") and part.endswith("</sup>"):
            r = p.add_run(part[5:-6]); g.set_run_font(r, size, bold=bold)
            r.font.superscript = True
        elif part.startswith("*") and part.endswith("*"):
            r = p.add_run(part[1:-1]); g.set_run_font(r, size, bold=bold, italic=True)
        else:
            r = p.add_run(part); g.set_run_font(r, size, bold=bold)

def para(doc, text, size=12, bold=False, align=WD_ALIGN_PARAGRAPH.JUSTIFY, indent=1.25, line=1.5, before=0, after=0):
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=align, line=line, before=before, after=after, indent=indent)
    rich(p, text, size=size, bold=bold)
    return p

def heading(doc, text, size=12, before=8, after=4):
    p = doc.add_paragraph()
    g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5, before=before, after=after, indent=0, keep_next=True)
    rich(p, text, size=size, bold=True)

def table_from_lines(doc, title, rows, source):
    lines = [title, "| " + " | ".join(rows[0]) + " |", "|" + "|".join(["---"] * len(rows[0])) + "|"]
    for r in rows[1:]:
        lines.append("| " + " | ".join(r) + " |")
    lines.append(source)
    g.add_table(doc, lines)

def main():
    raw = MD.read_text(encoding="utf-8").splitlines()
    lines = [l for l in raw if not l.startswith("[image1]:")]
    doc = Document(); g.configure_document(doc)
    i = 0
    first = True
    in_abstract = False
    while i < len(lines):
        s = lines[i].strip()
        if not s:
            i += 1; continue
        # Title block
        if first and s.startswith("**IV KIC"):
            para(doc, s.strip("* "), size=12, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER, indent=0, line=1.5, after=250)
            i += 1; first = False; continue
        if s.startswith("**Aprendizado de máquina"):
            para(doc, s.strip("* "), size=12, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER, indent=0, line=1.5, after=6)
            i += 1; continue
        if s.startswith("Eixo temático"):
            i += 1; continue
        if s == "**Trabalho completo**":
            para(doc, "Trabalho completo", size=12, bold=False, align=WD_ALIGN_PARAGRAPH.CENTER, indent=0, line=1.5, after=4)
            doc.add_page_break()
            i += 1; continue
        # Image
        if s.startswith("!["):
            cap = lines[i+1].strip() if i+1 < len(lines) else ""
            src = lines[i+2].strip() if i+2 < len(lines) else ""
            g.add_figure(doc, [str(FIG.relative_to(BASE)), cap.replace("**","").replace("*","").strip(), src.replace("**","").replace("*","").strip()])
            i += 3; continue
        # Table title + table, tolerating blank lines
        if s.startswith("**Tabela"):
            j = i + 1
            while j < len(lines) and not lines[j].strip():
                j += 1
            if j < len(lines) and lines[j].strip().startswith("|"):
                title = s.replace("**","").replace("\\","").strip()
                rows = []
                while j < len(lines):
                    row = lines[j].strip()
                    if not row:
                        j += 1
                        if j < len(lines) and not lines[j].strip().startswith("|"):
                            break
                        continue
                    if not row.startswith("|"):
                        break
                    cells = [c.strip() for c in row.strip("|").split("|")]
                    if not all(re.fullmatch(r":?-{3,}:?", c) for c in cells):
                        rows.append(cells)
                    j += 1
                while j < len(lines) and not lines[j].strip():
                    j += 1
                source = ""
                if j < len(lines) and lines[j].strip().startswith("**Fonte**"):
                    source = lines[j].replace("**","").replace("\\","").strip()
                    j += 1
                table_from_lines(doc, title, rows, source)
                i = j; continue
        # References: each line is a separate entry
        if s.replace("*","").strip() == "REFERÊNCIAS":
            heading(doc, "REFERÊNCIAS", size=12, before=10, after=4)
            for r in lines[i+1:]:
                rr = r.strip().replace("\\", "")
                if rr:
                    p = doc.add_paragraph(); g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=0, after=2, indent=0)
                    rich(p, rr.replace("et al.", "*et al.*"), size=12, bold=False)
            break
        # Section headings (bold-only lines)
        if s.startswith("**") and s.endswith("**") and not s.startswith("**Tabela") and not s.startswith("**Figura") and not s.startswith("**Fonte"):
            sec = s.strip("* ").strip()
            if sec in ("RESUMO", "ABSTRACT"):
                if sec == "RESUMO":
                    doc.add_page_break()
                in_abstract = True
            elif sec == "INTRODUÇÃO":
                doc.add_page_break()
                in_abstract = False
            heading(doc, sec, size=12, before=10, after=4)
            i += 1; continue
        # Abstract section labels (label + text on same line)
        if s.startswith(("**Objetivo", "**Métodos", "**Resultados", "**Conclusões",
                          "**Objective", "**Methods", "**Results", "**Conclusions")):
            para(doc, s, size=12, line=1.0, indent=0)
            i += 1; continue
        # Reference lines
        if re.match(r"^\d+\?\.\s", s) or re.match(r"^\d+\.\s", s):
            p = doc.add_paragraph(); g.set_paragraph_format(p, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=0, after=2, indent=0)
            rich(p, s.replace("\\", "").replace("et al.", "*et al.*"), size=12, bold=False)
            i += 1; continue
        # Each non-empty source line is its own paragraph.
        para(doc, s, size=12, indent=0 if in_abstract else 1.25, line=1.0 if in_abstract else 1.5)
        i += 1
    for p in doc.paragraphs:
        p.paragraph_format.space_before = Pt(0)
        p.paragraph_format.space_after = Pt(0)
    g.limpar_metadados(doc, "IV KIC Saúde Brasil 2027")
    doc.save(OUT)
    print("Gerado:", OUT)

if __name__ == "__main__":
    main()
