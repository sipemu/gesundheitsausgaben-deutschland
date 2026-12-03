#!/usr/bin/env python3
"""Destatis „Statistischer Bericht – Kostenstrukturstatistik im medizinischen Bereich“ (XLSX) -> one long CSV.

  kostenstruktur_to_csv.py [DIR]     (default .cache/raw/destatis/kostenstruktur)

Reads every kostenstruktur-med-bereich-<year>.xlsx in DIR and writes DIR/kostenstruktur_long.csv:
  report (year of the report), sheet, year, fachgebiet, variable, value
from the report's machine-readable „csv-52571-*“ sheets (Destatis: „Inhalte der Layout-Tabellen …
in strukturierter Form ohne Formatierungen“):
  * the per-practice tables by Fachgebiet (header column 3 = Organisationsformen_Fachgebiet), only the
    rows „insgesamt“ (all Organisationsformen-Merkmale, all Einnahmengrößenklassen); every column melted.
  * the time comparison (columns Einnahmen_Aufwendungen_Reinertrag, Jahr, Wert_in_1000_Euro).
Values as published; „/“ (keine Angabe, da Zahlenwert nicht sicher genug) and „–“ become empty.
"""
import csv, pathlib, re, sys
import openpyxl

DIR = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parents[3] / ".cache/raw/destatis/kostenstruktur")


def val(v):
    return v if isinstance(v, (int, float)) else ""


out = []
for p in sorted(DIR.glob("kostenstruktur-med-bereich-*.xlsx")):
    report = int(re.search(r"(\d{4})\.xlsx$", p.name).group(1))
    wb = openpyxl.load_workbook(p, read_only=True)
    for ws in wb.worksheets:
        if not ws.title.startswith("csv-52571"):
            continue
        rows = ws.iter_rows(values_only=True)
        head = [h for h in next(rows)]
        if len(head) > 5 and head[3] == "Organisationsformen_Fachgebiet":
            cols = [(i, h) for i, h in enumerate(head) if i >= 6 and h]
            for r in rows:
                if r[4] == "insgesamt" and r[5] == "insgesamt" and r[3]:
                    for i, h in cols:
                        out.append([report, ws.title, r[1], r[3].strip(), h, val(r[i])])
        elif "Einnahmen_Aufwendungen_Reinertrag" in head and "Wert_in_1000_Euro" in head:
            ig, iv, iy, iw = (head.index("Praxen_nach_Fachgebieten"), head.index("Einnahmen_Aufwendungen_Reinertrag"),
                              head.index("Jahr"), head.index("Wert_in_1000_Euro"))
            for r in rows:
                if r[ig] and r[iv]:
                    out.append([report, ws.title, r[iy], r[ig].strip(), r[iv].strip() + "_je_Praxis_in_1000_Euro", val(r[iw])])
with open(DIR / "kostenstruktur_long.csv", "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["report", "sheet", "year", "fachgebiet", "variable", "value"])
    w.writerows(out)
print(f"kostenstruktur_long.csv: {len(out)} rows")
