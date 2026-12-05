# -*- coding: utf-8 -*-
"""Verifica os PDFs das referências contra manifest_referencias_sha256.csv."""
from __future__ import annotations
import csv, hashlib, sys
from pathlib import Path

BASE = Path(__file__).resolve().parent
MANIFEST = BASE / "manifest_referencias_sha256.csv"
REFS = BASE / "referencias"

def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

def main() -> int:
    erros = []
    with MANIFEST.open(newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    for row in rows:
        path = REFS / row["arquivo"]
        if not path.exists():
            erros.append(f"AUSENTE: {row['arquivo']}")
        elif path.stat().st_size != int(row["bytes"]):
            erros.append(f"TAMANHO: {row['arquivo']}")
        elif sha256(path) != row["sha256"]:
            erros.append(f"SHA256: {row['arquivo']}")
    if erros:
        print("FALHA")
        for e in erros: print(" -", e)
        return 1
    print(f"OK: {len(rows)} referências verificadas; todos os hashes coincidem.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
