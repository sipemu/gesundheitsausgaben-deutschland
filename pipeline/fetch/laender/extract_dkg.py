#!/usr/bin/env python3
"""Extract KHG-Investitionsfoerderung per Land from the DKG Bestandsaufnahme 2025 PDF
(Tabelle 14: Foerdermittel gesamt, Tabelle 16: Einzelfoerderung, Tabelle 17: Pauschalfoerderung,
years 2019-2024) into a tidy CSV.  Needs `pdftotext` (poppler).

Columns are assigned by character position (pdftotext -layout), calibrated on the
complete 'Deutschland' row, because some cells are blank (e.g. Brandenburg 2022 in Tab. 16).
"""
import csv
import re
import subprocess
from pathlib import Path

HERE = Path(__file__).parent
PDF = HERE / "DKG_Bestandsaufnahme_2025.pdf"

ISO = {
    "Baden-Württemberg": "DE-BW", "Bayern": "DE-BY", "Berlin": "DE-BE", "Brandenburg": "DE-BB",
    "Bremen": "DE-HB", "Hamburg": "DE-HH", "Hessen": "DE-HE", "Mecklenburg-Vorpommern": "DE-MV",
    "Niedersachsen": "DE-NI", "Nordrhein-Westfalen": "DE-NW", "Rheinland-Pfalz": "DE-RP",
    "Saarland": "DE-SL", "Sachsen": "DE-SN", "Sachsen-Anhalt": "DE-ST", "Schleswig-Holstein": "DE-SH",
    "Thüringen": "DE-TH", "Deutschland": "DE",
}
ALIAS = {"Meckl.-Vorpommern": "Mecklenburg-Vorpommern"}

TABLES = {
    # start marker, measure, column labels
    "Tabelle 14:": ("khg_foerdermittel_gesamt",
                    ["2019", "2020", "2021", "2022", "2023", "2024", "avg_1991_2024", "avg_2012_2024", "real_change_vs_1991_pct"]),
    "Tabelle 16:": ("khg_einzelfoerderung",
                    ["2019", "2020", "2021", "2022", "2023", "2024", "avg_1994_2024", "avg_2010_2024"]),
    "Tabelle 17:": ("khg_pauschalfoerderung",
                    ["2019", "2020", "2021", "2022", "2023", "2024", "avg_1994_2024", "avg_2010_2024"]),
}
NUM = re.compile(r"-?[\d.]+,\d+%?|(?<=\s)-(?=\s|$)")


def parse_num(tok):
    if tok == "-":
        return None
    pct = tok.endswith("%")
    v = float(tok.rstrip("%").replace(".", "").replace(",", "."))
    return v


def page_text():
    return subprocess.run(["pdftotext", "-layout", str(PDF), "-"], capture_output=True, text=True, check=True).stdout.splitlines()


def extract(lines, marker, cols):
    start = next(i for i, l in enumerate(lines) if l.startswith(marker))
    end = next(i for i in range(start, len(lines)) if lines[i].lstrip().startswith("Deutschland"))
    first = next(i for i in range(start, end) if lines[i].lstrip().startswith("Baden-"))
    block = lines[first - 1:end + 1]  # one dummy line before the first Land row
    # calibrate column end positions from Deutschland row
    drow = block[-1]
    ends = [m.end() for m in NUM.finditer(drow)]
    assert len(ends) == len(cols), (marker, len(ends), drow)
    rows, pending, last = [], "", None
    for l in block[1:]:
        toks = list(NUM.finditer(" " + l))
        name = (" " + l)[:toks[0].start()].strip() if toks else l.strip()
        if not toks:
            if name and last is not None and last["_name"].endswith("-"):
                last["_name"] = last["_name"][:-1] + name.lower() if name[0].islower() else last["_name"] + name
                pending = ""
            elif name:
                pending = (pending + " " + name).strip()
            continue
        full = (pending + name) if pending.endswith("-") else (pending + " " + name).strip()
        pending = ""
        vals = {}
        for t in toks:
            j = min(range(len(ends)), key=lambda k: abs(ends[k] - (t.end() - 1)))
            vals[cols[j]] = parse_num(t.group())
        last = {"_name": full, **vals}
        rows.append(last)
    for r in rows:
        r["_name"] = r["_name"].rstrip("*").strip()
        r["_name"] = ALIAS.get(r["_name"], r["_name"])
    return rows


def main():
    lines = page_text()
    out = []
    for marker, (measure, cols) in TABLES.items():
        rows = extract(lines, marker, cols)
        for r in rows:
            land = r["_name"]
            assert land in ISO, (marker, land)
            for c in cols:
                if c not in r:
                    v, note = None, "blank in source"
                else:
                    v, note = r[c], ("'-' in source (not reported separately)" if r[c] is None else "")
                out.append(dict(measure=measure, land=land, iso_3166_2=ISO[land], period=c,
                                unit="pct" if c.endswith("pct") else "mio_eur", value=v, note=note,
                                source=f"DKG Bestandsaufnahme 2025, {marker.rstrip(':')}"))
        print(marker, measure, len(rows), "Laender rows")
    with open(HERE / "dkg_khg_foerdermittel_laender.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, list(out[0]))
        w.writeheader()
        w.writerows(out)
    print("rows", len(out))


if __name__ == "__main__":
    main()
