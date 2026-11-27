#!/usr/bin/env python3
"""Extract Einzelplan 15 (BMG) and health-related Sondervermoegen titles from
the bundeshaushalt.de open-data files in this folder into tidy CSVs.

Outputs (long format, one row per jahr x stand x titel):
  ep15_titel.csv          all Titel of Einzelplan 15
  sv_gesundheit_titel.csv health-related Titel in Kapitel 6093 (SV Infrastruktur und Klimaneutralitaet)
"""
import csv
import re
import xml.etree.ElementTree as ET
from pathlib import Path

HERE = Path(__file__).parent

SOLL_FILES = [
    # (jahr, stand, file)
    (2024, "soll", "2024_soll_HH_2024_ALL.csv"),
    (2025, "soll", "2025_soll_HH_2025_ALL.csv"),
    (2026, "soll", "2026_soll_HH_2026_ALL.csv"),
    (2027, "regierungsentwurf", "2027_soll_draft_HH_2027_RegE_ALL.csv"),
]
IST_FILES = [
    (2024, "ist", "2024_ist_rechnung_2024.xml"),
    (2025, "ist", "2025_ist_rechnung_2025.xml"),
]
SV_PATTERN = re.compile(r"krankenh|gesundheit|pflege|klinik", re.I)

COLS = [
    "jahr", "stand", "einzelplan", "einnahmen_ausgaben", "ea_art", "kapitel",
    "kapitel_name", "titel", "titel_name", "funktion", "titelgruppe",
    "titelgruppe_name", "flexibilisiert", "seite", "betrag_tsd_eur", "quelle",
]


def read_soll(jahr, stand, fn):
    """Positional parse: the files have a ragged trailing part (titelgruppe,
    tgr-text present only on some rows; 2027 adds 'bereichsausnahme')."""
    with open(HERE / fn, encoding="utf-8-sig", newline="") as fh:
        rows = list(csv.reader(fh, delimiter=";"))
    header = [h.strip() for h in rows[0]]
    i_soll = header.index("soll")
    out = []
    for r in rows[1:]:
        if len(r) <= i_soll:
            continue
        rec = dict(
            jahr=jahr, stand=stand, einzelplan=r[0], einnahmen_ausgaben=r[2],
            ea_art=r[3], kapitel=r[4], kapitel_name=r[5], titel=r[6],
            funktion=r[7], titel_name=r[8], flexibilisiert=r[9],
            seite=r[i_soll - 1],
            betrag_tsd_eur=float(r[i_soll]) if r[i_soll] else 0.0,
            titelgruppe=r[i_soll + 1] if len(r) > i_soll + 1 else "",
            titelgruppe_name=r[i_soll + 2] if len(r) > i_soll + 2 else "",
            quelle=fn,
        )
        out.append(rec)
    return out


def de_num(s):
    """'37.254.842,39-' -> -37254842.39 (EUR)"""
    s = s.strip()
    neg = s.endswith("-")
    s = s.rstrip("-").replace(".", "").replace(",", ".")
    v = float(s) if s else 0.0
    return -v if neg else v


def read_ist(jahr, stand, fn, kap_names):
    root = ET.parse(HERE / fn).getroot()
    out = []
    for ep in root.findall("einzelplan"):
        for kap in ep.findall("kapitel"):
            for side in kap:
                if side.tag not in ("einnahmen", "ausgaben"):
                    continue
                ea = "E" if side.tag == "einnahmen" else "A"
                # titel sit under einnahmen-ausgaben-art, under titelgruppe, or directly under the side
                stack = [(side, "", None)]
                while stack:
                    node, art_txt, g = stack.pop()
                    for t in node:
                        if t.tag == "einnahmen-ausgaben-art":
                            stack.append((t, t.findtext("text", ""), g))
                        elif t.tag == "titelgruppe":
                            stack.append((t, art_txt, t))
                        elif t.tag == "titel":
                            ist = t.find("ist")
                            out.append(dict(
                                jahr=jahr, stand=stand, einzelplan=ep.get("nr"),
                                einnahmen_ausgaben=ea, ea_art=art_txt,
                                kapitel=kap.get("nr"),
                                kapitel_name=kap_names.get(kap.get("nr"), ""),
                                titel=t.get("nr"), titel_name=t.findtext("text", ""),
                                funktion=t.get("fkt"),
                                titelgruppe=g.get("nr") if g is not None else "",
                                titelgruppe_name=g.findtext("text", "") if g is not None else "",
                                flexibilisiert=t.get("flexibilisiert"), seite=t.get("seite"),
                                betrag_tsd_eur=round(de_num(ist.get("wert")) / 1000, 5) if ist is not None else None,
                                quelle=fn,
                            ))
    return out


def main():
    allrows, kap_names = [], {}
    for jahr, stand, fn in SOLL_FILES:
        rows = read_soll(jahr, stand, fn)
        for r in rows:
            kap_names.setdefault(r["kapitel"], r["kapitel_name"])
        allrows += rows
    for jahr, stand, fn in IST_FILES:
        allrows += read_ist(jahr, stand, fn, kap_names)
    # dedupe (a titel could be reached twice via nested iter)
    seen, uniq = set(), []
    for r in allrows:
        k = (r["jahr"], r["stand"], r["kapitel"], r["titel"], r["einnahmen_ausgaben"], r["titelgruppe"])
        if k in seen:
            continue
        seen.add(k)
        uniq.append(r)
    ep15 = [r for r in uniq if r["einzelplan"] == "15"]
    sv = [r for r in uniq if r["kapitel"] == "6093" and SV_PATTERN.search(r["titel_name"] + " " + r["titelgruppe_name"])]
    for name, rows in (("ep15_titel.csv", ep15), ("sv_gesundheit_titel.csv", sv)):
        with open(HERE / name, "w", encoding="utf-8", newline="") as fh:
            w = csv.DictWriter(fh, COLS)
            w.writeheader()
            w.writerows(rows)
        print(name, len(rows))


if __name__ == "__main__":
    main()
