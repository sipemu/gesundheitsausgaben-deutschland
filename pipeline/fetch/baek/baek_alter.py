"""Tabellen 5-8 'Berufstätige / Ärztinnen / Stationär / Niedergelassene Ärzt*innen nach Gebietsbezeichnungen und
Altersgruppen' (Stand 31.12. of the report year) -> .cache/raw/baek/altersstruktur.csv
(year,tabelle,gebiet,altersgruppe,value,source_url,page). Rows: Allgemeinmedizin, Innere Medizin, Insgesamt."""
import csv, re, subprocess
from baek_anerkennungen import FILES, RAW, num

NUM = r"(\d{1,3}(?:[ .]\d{3})+|\d+)"
CHG = r"([–-]?\s?\d+[,.]\d\s?%?)"
TABS = {"Berufstätige Ärztinnen/Ärzte": "5 berufstätig", "Berufstätige Ärztinnen und Ärzte": "5 berufstätig",
        "Berufstätige Ärztinnen nach": "6 berufstätig, nur Ärztinnen",
        "Stationär tätige": "7 stationär", "Niedergelassene": "8 niedergelassen"}
AGES = ["insgesamt", "bis 34", "35-39", "40-49", "50-59", "60-65", "über 65"]
ROWS = {"Allgemeinmedizin", "Innere Medizin", "Insgesamt", "Innere und Allgemeinmedizin (Hausarzt)"}
out = []
for f, (rep, url) in FILES.items():
    txt = subprocess.run(["pdftotext", "-layout", str(RAW / f), "-"], capture_output=True, text=True).stdout
    tab, done = None, set()
    for pno, page in enumerate(txt.split("\f"), start=1):
        for line in page.splitlines():
            if "nach Gebietsbezeichnungen und Altersgruppen" in line and "Abbildung" not in line:
                tab = next((v for k, v in TABS.items() if k in line), None)
                continue
            if tab is None:
                continue
            m = re.match(r"^\s*(\D+?)\s{2,}" + NUM + r"\s+" + CHG + r"\s+" + r"\s+".join([NUM] * 6) + r"\s*$", line)
            if not m or m.group(1).strip() not in ROWS or (tab, m.group(1).strip()) in done:
                continue
            g = m.group(1).strip(); done.add((tab, g))
            vals = [num(m.group(2))] + [num(v) for v in m.groups()[3:]]
            assert sum(vals[1:]) == vals[0], (f, tab, g, vals)
            for a, v in zip(AGES, vals):
                out.append(dict(year=rep, tabelle=tab, gebiet=g, altersgruppe=a, value=v, source_url=url, page=pno))
            if g == "Insgesamt":
                tab = None
    print(f, len(done), sorted(done) if len(done) < 12 else "")
with open(RAW / "altersstruktur.csv", "w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=list(out[0])); w.writeheader(); w.writerows(out)
