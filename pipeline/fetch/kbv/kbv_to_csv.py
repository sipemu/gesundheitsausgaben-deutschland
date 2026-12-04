#!/usr/bin/env python3
"""KBV downloads -> tidy CSVs (Bund only).

  kbv_to_csv.py [RAW_DIR]     (default .cache/raw/kbv)

honorar/honorarbericht-tabellen.xlsx  ->  honorar_bund.csv
    gruppe, kennzahl, quartal (e.g. 20243), year, q, value
    Column „Summe alle Bundesländer“ of the KBV table „Kennzahlen der Abrechnungsgruppen“, every
    Abrechnungsgruppe and Kennzahl, unchanged (euro values with their decimals as published).
honorar/honorarbericht-tabellen.xlsx  ->  honorar_kv.csv
    gruppe, kennzahl, quartal, year, q, kv, value
    The 17 KV columns (KV-Regionen, labelled as in the table: „Westfalen-Lippe“, „Nordrhein“, „Bayern“, …)
    and „Summe alle Bundesländer“ (kv = 'Bund', for the check), only the hausärztliche groups and the
    count Kennzahlen (Ärzte, Ärzte nach Teilnahmeumfang, Behandlungsfälle, Behandlungsfälle je Arzt, Honorarumsatz).

bar/bar_<year>.xlsx  ->  bar_bund.csv
    year (Stand 31.12.), gruppe (hausaerzte | kinder | aerzte), tabelle, measure, value
    gruppe hausaerzte = row „Hausärzte (ohne Kinderärzte)“ (to 2019) / „hausärztliche Versorgung
    (ohne Kinder- u. Jugendmed.)“ (from 2020): Allgemeinmedizin, praktische Ärzte und hausärztlich
    tätige Internisten, wie in der Bedarfsplanung (Zählung nach Personen).
    Tabelle 1.0: teilnahmestatus (insgesamt, zulassung, partner, angestellt_einrichtung,
    angestellt_praxis, ermaechtigt); Tabelle 3: age groups (count); Tabelle 8: Umfang der Teilnahme.
"""
import csv, pathlib, sys
import openpyxl

RAW = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parents[3] / ".cache/raw/kbv")


def num(v):
    if isinstance(v, (int, float)):
        return v
    return None


def honorar():
    wb = openpyxl.load_workbook(RAW / "honorar/honorarbericht-tabellen.xlsx", read_only=True)
    ws = wb.worksheets[0]
    head, n = None, 0
    with open(RAW / "honorar_bund.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["gruppe", "kennzahl", "quartal", "year", "q", "value"])
        for r in ws.iter_rows(values_only=True):
            if r[0] == "Abrechnungsgruppe":
                head = list(r)
                col = head.index("Summe alle Bundesländer")
                continue
            if head is None or not r[0] or not r[1] or not r[2]:
                continue
            qs = str(r[2])
            if not (len(qs) == 5 and qs.isdigit()):
                continue
            w.writerow([r[0].strip(), r[1].strip(), qs, qs[:4], qs[4], "" if num(r[col]) is None else r[col]])
            n += 1
    print(f"honorar_bund.csv: {n} rows")


KV_GROUPS = ("Allgemeinmediziner/hausärztliche Internisten", "Kinder- und Jugendmedizin", "Summe Hausärztlicher Versorgungsbereich")
KV_KENNZAHLEN = ("Anzahl Ärzte", "Anzahl Ärzte (nach Teilnahmeumfang)", "Anzahl Behandlungsfälle",
                 "Anzahl Behandlungsfälle je Arzt", "Honorarumsatz in Euro")


def honorar_kv():
    wb = openpyxl.load_workbook(RAW / "honorar/honorarbericht-tabellen.xlsx", read_only=True)
    ws = wb.worksheets[0]
    head, n = None, 0
    with open(RAW / "honorar_kv.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["gruppe", "kennzahl", "quartal", "year", "q", "kv", "value"])
        for r in ws.iter_rows(values_only=True):
            if r[0] == "Abrechnungsgruppe":
                head = list(r)
                cols = [(i, h.strip()) for i, h in enumerate(head) if i >= 3 and h and not h.startswith("Summe")]
                cols.append((head.index("Summe alle Bundesländer"), "Bund"))
                assert len(cols) == 18, cols
                continue
            if head is None or not r[0] or not r[1] or not r[2]:
                continue
            qs = str(r[2])
            if not (len(qs) == 5 and qs.isdigit()) or r[0].strip() not in KV_GROUPS or r[1].strip() not in KV_KENNZAHLEN:
                continue
            for i, kv in cols:
                w.writerow([r[0].strip(), r[1].strip(), qs, qs[:4], qs[4], kv, "" if num(r[i]) is None else r[i]])
                n += 1
    print(f"honorar_kv.csv: {n} rows")


def find_sheet(wb, code):
    """The sheet whose title block carries exactly 'Tabelle <code>' (sheet names differ between years)."""
    for ws in wb.worksheets:
        for r in ws.iter_rows(values_only=True, max_row=6):
            if any(isinstance(c, str) and c.strip() == f"Tabelle {code}" for c in r):
                return ws
    raise KeyError(code)


GROUPS = {
    "hausaerzte": ("Hausärzte (ohne Kinderärzte)", "hausärztliche Versorgung (ohne Kinder"),
    "kinder": ("Kinderärzte", "Kinder- und Jugendmediziner", "Kinder- und Jugendmedizin"),
    "aerzte": ("Summe Arztgruppen", "Summe ärztliche Fachgruppen"),
}


def group_of(r):
    for c in r:
        if isinstance(c, str):
            s = c.replace("davon:", "").strip()
            for g, labels in GROUPS.items():
                if any(s == l or s.startswith(l + " ") or (l.endswith("(ohne Kinder") and s.startswith(l)) for l in labels):
                    return g
    return None


def numbers(r):
    return [c for c in r[2:] if isinstance(c, (int, float))]


def bar():
    out = []
    for p in sorted((RAW / "bar").glob("bar_*.xlsx")):
        year = int(p.stem.split("_")[1])
        wb = openpyxl.load_workbook(p, read_only=True)
        t10, t3, t8 = find_sheet(wb, "1.0"), find_sheet(wb, "3"), find_sheet(wb, "8")
        seen = set()
        for r in t10.iter_rows(values_only=True):
            g = group_of(r)
            if g and g not in seen:
                seen.add(g)
                v = numbers(r)  # total, change %, zulassung, partner, angest. einrichtung, angest. praxis (gesamt, ohne LB, mit LB), ermächtigt
                for k, i in (("insgesamt", 0), ("zulassung", 2), ("partner", 3), ("angestellt_einrichtung", 4), ("angestellt_praxis", 5), ("ermaechtigt", 8)):
                    out.append([year, g, "1.0", k, v[i]])
        assert seen == set(GROUPS), (p, seen)
        seen = set()
        for r in t3.iter_rows(values_only=True):
            g = group_of(r)
            if g and g not in seen:
                seen.add(g)
                v = numbers(r)
                for k, i in (("alter_bis34", 0), ("alter_35_39", 2), ("alter_40_49", 4), ("alter_50_59", 6), ("alter_60_65", 8), ("alter_ueber65", 10)):
                    out.append([year, g, "3", k, v[i]])
        assert seen == set(GROUPS), (p, seen)
        head = " ".join(str(c) for r in t8.iter_rows(values_only=True, max_row=10) for c in r if c)
        cats = (["zulassung_haelftig", "zulassung_dreiviertel", "zulassung_voll"] if "dreiviertel" in head else ["zulassung_haelftig", "zulassung_voll"]) + \
               ["angestellt_bis10h", "angestellt_10_20h", "angestellt_20_30h", "angestellt_ueber30h"]
        seen = set()
        for r in t8.iter_rows(values_only=True):
            g = group_of(r)
            if g and g not in seen:
                seen.add(g)
                v = numbers(r)
                for i, k in enumerate(cats):
                    out.append([year, g, "8", k, v[2 * i]])
        assert seen == set(GROUPS), (p, seen)
    with open(RAW / "bar_bund.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["year", "gruppe", "tabelle", "measure", "value"])
        w.writerows(out)
    print(f"bar_bund.csv: {len(out)} rows")


if __name__ == "__main__":
    honorar()
    honorar_kv()
    bar()
