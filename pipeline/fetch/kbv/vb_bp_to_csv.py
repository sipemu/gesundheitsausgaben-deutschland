#!/usr/bin/env python3
"""KBV Versichertenbefragung, Terminservicestellen and Bedarfsplanung -> tidy CSVs.

Writes (all UTF-8, comma):
  .cache/raw/kbv/versichertenbefragung/vb_long.csv
  .cache/raw/kbv/versichertenbefragung/tss/tss_bund.csv
  .cache/raw/kbv/bedarfsplanung/bp_kv.csv
  .cache/raw/kbv/bedarfsplanung/bp_bund.csv
  .cache/raw/kbv/bedarfsplanung/mb_hausaerzte_2025.csv   (Mittelbereich -> KV, derived)

The survey values were read by hand from the charts of the FGW reports (PDF page = page of the PDF
file, not the printed page number); see pipeline/fetch/kbv/NOTES.md section 3. Nothing is estimated:
every number below is printed in the report cited next to it. Bedarfsplanung values come from the
downloaded XLS/JSON files, the table in BT-Drs. 21/1315 is transcribed (NOTES section 4).
"""
import csv
import json
import os
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
VB = os.path.join(ROOT, ".cache/raw/kbv/versichertenbefragung")
BP = os.path.join(ROOT, ".cache/raw/kbv/bedarfsplanung")

WB = "https://web.archive.org/web/"
SRC = {  # year -> (url actually read, file name)
    2006: WB + "20201028113327/https://www.kbv.de/media/sp/Versichertenbefragung_2006-08-15_1_.pdf",
    2008: WB + "20170714041439/http://www.kbv.de/media/sp/080820_befragung_berichtband.pdf",
    2010: WB + "20170714033710/http://www.kbv.de/media/sp/V.befragung_2010_Ergebnisbericht.pdf",
    2011: WB + "20170714011504/http://www.kbv.de/media/sp/KBV_Versichertenbefragung_2011_Ergebnisbericht.pdf",
    2013: WB + "20160325231641/http://www.kbv.de/media/sp/KBV_2013_Berichtband.pdf",
    2014: WB + "2020/https://www.kbv.de/media/sp/MHH-Studie-2014_Bericht_24072014.pdf",
    2015: WB + "2020/https://www.kbv.de/media/sp/Versichertenbefragung_2015_Berichtband_Bund.pdf",
    2016: WB + "20170714014021/http://www.kbv.de/media/sp/2016_Berichtband.pdf",
    2017: WB + "20201101181546/https://www.kbv.de/media/sp/Berichtband_KBV-Versichertenbefragung_2017.pdf",
    2018: WB + "20181213132423/http://www.kbv.de/media/sp/Berichtband_KBV_Versichertenbefragung_2018.pdf",
    2019: WB + "20190918102316/https://www.kbv.de/media/sp/Berichtband_Ergebnisse_der_Versichertenbefragung_2019.pdf",
    2020: WB + "20201102064950/https://www.kbv.de/media/sp/Berichtband_Ergebnisse_KBV_Versichertenbefragung_2020.pdf",
    2021: WB + "20221117141825/https://www.kbv.de/media/sp/2021_KBV-Versichertenbefragung_Berichtband.pdf",
}

# Question wording: FGW Tabellenband 2015 (Fragen 19, 41, 42, 9, 10); the chart titles of all other
# years carry the same short titles.
Q_HAT = ("Haben Sie einen Hausarzt, zu dem Sie gewöhnlich gehen, wenn Sie krank sind oder einen "
         "ärztlichen Rat benötigen? (Anm. FGW: wer in den letzten 12 Monaten beim Hausarzt war, wurde auf 'ja' kodiert)")
Q_GENUG = "Wie ist das dort, wo Sie wohnen, gibt es da genügend Hausärzte oder zu wenig Hausärzte?"
Q_PROB = "Und hatten Sie persönlich deshalb schon einmal Probleme, einen geeigneten Hausarzt zu finden?"
Q_WAIT = "Wie lange hat es gedauert, bis Sie für Ihren letzten Praxisbesuch einen Termin bekommen haben?"
Q_ZUL = "Und hat es Ihnen zu lange gedauert, bis Sie einen Termin bekommen haben?"

B_ALL = "alle Befragten 18-79 J."
B_ZUWENIG = "18-79 J., die sagen, am Wohnort gebe es zu wenig Hausärzte"
B_VISIT = "18-79 J., im letzten Jahr beim Arzt; letzter Praxisbesuch (alle Arztgruppen)"
B_VISIT_HA = "18-79 J., im letzten Jahr beim Arzt; letzter Praxisbesuch beim Hausarzt"
B_VISIT_HA_AKUT = "18-79 J., letzter Praxisbesuch beim Hausarzt wegen aktuellen Problems"
B_HA_2006 = "Befragte 2006, die im letzten Jahr ausschließlich beim Hausarzt waren (abweichende Basis)"
B_WAIT1 = "18-79 J., beim Arzt; letzter Besuch; Wartezeit mind. einen Tag (alle Arztgruppen)"
B_WAIT1_HA = "18-79 J., beim Arzt; letzter Besuch beim Hausarzt; Wartezeit mind. einen Tag"

rows = []


def add(year, measure, measure_de, value, base, question, src_year, page, unit="pct"):
    rows.append(dict(year=year, measure=measure, measure_de=measure_de, value=value, unit=unit,
                     base=base, question=question, source_url=SRC[src_year], page=page))


# --- has a Hausarzt: series chart in the 2015 report (PDF p. 34)
for y, v in {2006: 93, 2008: 95, 2009: 94, 2011: 94, 2015: 96}.items():
    add(y, "hat_hausarzt", "hat einen Hausarzt (ja)", v, B_ALL, Q_HAT, 2015, 34)

# --- enough Hausärzte at home / problems finding one (asked 2013, 2015, 2017, 2019)
for y, (ja, nein, pdf, pg) in {2013: (76, 19, 2013, 30), 2015: (76, 20, 2015, 34),
                               2017: (73, 22, 2017, 34), 2019: (68, 27, 2019, 26)}.items():
    add(y, "genug_hausaerzte_wohnort", "genügend Hausärzte in Wohnortnähe (ja)", ja, B_ALL, Q_GENUG, pdf, pg)
    add(y, "zu_wenig_hausaerzte_wohnort", "zu wenig Hausärzte in Wohnortnähe", nein, B_ALL, Q_GENUG, pdf, pg)
for y, v in {2013: 22, 2015: 26, 2017: 32, 2019: 30}.items():  # series chart 2019 p. 26
    add(y, "probleme_hausarzt_finden", "deshalb schon einmal Probleme, geeigneten Hausarzt zu finden (ja)",
        v, B_ZUWENIG, Q_PROB, 2019, 26)
for y, (v, pdf, pg) in {2013: (4, 2013, 30), 2017: (7, 2017, 34), 2019: (8, 2019, 26)}.items():  # report text
    add(y, "probleme_hausarzt_finden_alle", "Probleme, geeigneten Hausarzt zu finden, in % aller Befragten (Text)",
        v, B_ALL, Q_PROB, pdf, pg)

# --- waiting time for an appointment, all doctors: series chart 2021 p. 11
for y, (a, b, c) in {2008: (50, 18, 31), 2010: (48, 16, 34), 2011: (48, 19, 32), 2013: (48, 18, 32),
                     2014: (45, 17, 37), 2015: (47, 15, 37), 2016: (47, 15, 36), 2017: (42, 16, 40),
                     2018: (45, 15, 39), 2019: (45, 15, 38), 2020: (49, 12, 37), 2021: (40, 18, 40)}.items():
    add(y, "alle_termin_sofort_oder_ohne", "alle Ärzte: keine Wartezeit / (Praxis) ohne Termin", a, B_VISIT, Q_WAIT, 2021, 11)
    add(y, "alle_termin_bis_3_tage", "alle Ärzte: Wartezeit bis 3 Tage", b, B_VISIT, Q_WAIT, 2021, 11)
    add(y, "alle_termin_ueber_3_tage", "alle Ärzte: Wartezeit über 3 Tage", c, B_VISIT, Q_WAIT, 2021, 11)

# --- "zu lange gedauert", all doctors, base: waited at least one day: series chart 2021 p. 13
for y, v in {2006: 17, 2008: 20, 2010: 17, 2011: 22, 2013: 17, 2014: 19, 2015: 19, 2016: 19,
             2017: 19, 2018: 20, 2019: 20, 2020: 20, 2021: 18}.items():
    add(y, "alle_zu_lange", "alle Ärzte: Wartezeit auf Termin zu lange (ja)", v, B_WAIT1, Q_ZUL, 2021, 13)

# --- Hausarzt: detailed categories (chart "bei Hausarzt / bei Facharzt")
CATS = [("ha_termin_keine_wartezeit", "Hausarzt: keine Wartezeit (sofort Termin)"),
        ("ha_termin_1_tag", "Hausarzt: ein Tag"),
        ("ha_termin_2_3_tage", "Hausarzt: 2 bis 3 Tage"),
        ("ha_termin_bis_1_woche", "Hausarzt: bis eine Woche"),
        ("ha_termin_bis_3_wochen", "Hausarzt: bis 3 Wochen"),
        ("ha_termin_ueber_3_wochen", "Hausarzt: über 3 Wochen"),
        ("ha_ohne_termin", "Hausarzt: ohne Termin / Termin unnötig"),
        ("ha_praxis_ohne_termine", "Hausarzt: Praxis macht keine Termine")]
HA = {2006: (15, (49, 9, 11, 7, 3, 1, 14, 5)), 2008: (15, (39, 8, 11, 9, 6, 3, 21, 3)),
      2010: (17, (40, 8, 10, 11, 5, 3, 19, 2)), 2011: (18, (40, 9, 13, 9, 6, 3, 18, 2)),
      2013: (18, (39, 10, 11, 8, 6, 3, 19, 3)), 2014: (19, (37, 7, 13, 11, 6, 4, 18, 3)),
      2016: (16, (38, 8, 11, 10, 7, 4, 19, 2)), 2017: (19, (34, 8, 11, 11, 7, 5, 19, 3)),
      2018: (13, (37, 9, 10, 11, 7, 4, 19, 2)), 2019: (17, (37, 8, 11, 10, 7, 4, 19, 2)),
      2020: (13, (39, 7, 7, 8, 5, 5, 24, 3)), 2021: (12, (33, 10, 14, 14, 7, 4, 14, 2))}
for y, (pg, vals) in HA.items():
    for (m, de), v in zip(CATS, vals):
        add(y, m, de, v, B_HA_2006 if y == 2006 else B_VISIT_HA, Q_WAIT, y, pg)

# --- Hausarzt: 3 groups as printed (chart "Wartezeiten für Termin" by Arztgruppe)
for y, (pg, a, b, c) in {2013: (19, 58, 21, 17), 2014: (19, 58, 20, 22), 2015: (18, 60, 18, 21),
                         2016: (17, 60, 19, 20), 2017: (20, 56, 20, 23), 2018: (14, 58, 19, 22),
                         2019: (18, 58, 19, 21)}.items():
    add(y, "ha_termin_sofort_oder_ohne", "Hausarzt: keine Wartezeit / (Praxis) ohne Termin", a, B_VISIT_HA, Q_WAIT, y, pg)
    add(y, "ha_termin_bis_3_tage", "Hausarzt: Wartezeit bis 3 Tage", b, B_VISIT_HA, Q_WAIT, y, pg)
    add(y, "ha_termin_ueber_3_tage", "Hausarzt: Wartezeit über 3 Tage", c, B_VISIT_HA, Q_WAIT, y, pg)

# --- Hausarzt, acute problem
for y, (pg, a, b, c) in {2014: (20, 73, 17, 11), 2015: (19, 72, 17, 11), 2016: (18, 73, 18, 9),
                         2017: (21, 72, 18, 10)}.items():
    add(y, "ha_akut_sofort_oder_ohne", "Hausarzt, aktuelles Problem: keine Wartezeit / ohne Termin", a, B_VISIT_HA_AKUT, Q_WAIT, y, pg)
    add(y, "ha_akut_bis_3_tage", "Hausarzt, aktuelles Problem: bis 3 Tage", b, B_VISIT_HA_AKUT, Q_WAIT, y, pg)
    add(y, "ha_akut_ueber_3_tage", "Hausarzt, aktuelles Problem: über 3 Tage", c, B_VISIT_HA_AKUT, Q_WAIT, y, pg)

# --- Hausarzt "zu lange" (report text; 2021 chart)
for y, (pg, v) in {2010: (19, 12), 2011: (20, 13), 2017: (22, 13), 2018: (15, 13), 2019: (20, 14),
                   2021: (13, 12)}.items():
    add(y, "ha_zu_lange", "Hausarzt: Wartezeit auf Termin zu lange (ja)", v, B_WAIT1_HA, Q_ZUL, y, pg)

rows.sort(key=lambda r: (r["measure"], r["year"]))
with open(os.path.join(VB, "vb_long.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["year", "measure", "measure_de", "value", "unit", "base", "question",
                                      "source_url", "page"])
    w.writeheader()
    w.writerows(rows)

# ------------------------------------------------------------------ Terminservicestellen
import pandas as pd  # noqa: E402

TSS_URL = "https://www.kbv.de/infothek/zahlen-und-fakten/gesundheitsdaten/statistik-terminservicestellen"
t = pd.read_excel(os.path.join(VB, "tss/I.1.5.1.xls"), header=None)
years = [int(v) for v in t.iloc[3, 1:].tolist()]
out = []
for _, r in t.iterrows():
    name = str(r.iloc[0])
    if name in ("Hausärzte", "Alle Arztgruppen", "U-Untersuchungen Kinder- und Jugendärzte/ Hausärzte"):
        key = {"Hausärzte": "tss_hausaerzte", "Alle Arztgruppen": "tss_alle_arztgruppen",
               "U-Untersuchungen Kinder- und Jugendärzte/ Hausärzte": "tss_u_untersuchungen_kjm_ha"}[name]
        for y, v in zip(years, r.iloc[1:].tolist()):
            out.append(dict(year=y, measure=key, value=int(v), unit="Anzahl berechtigte Vermittlungswünsche/Terminbuchungen",
                            source_url=TSS_URL, page="XLS I.1.5.1 (Letzte Aktualisierung 14.07.2026)"))
out.sort(key=lambda r: (r["measure"], r["year"]))
with open(os.path.join(VB, "tss/tss_bund.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["year", "measure", "value", "unit", "source_url", "page"])
    w.writeheader()
    w.writerows(out)

# ------------------------------------------------------------------ Bedarfsplanung
LAND = {"Schleswig-Holstein": "DE-SH", "Hamburg": "DE-HH", "Bremen": "DE-HB", "Niedersachsen": "DE-NI",
        "Westfalen-Lippe": "DE-NW", "Nordrhein": "DE-NW", "Hessen": "DE-HE", "Rheinland-Pfalz": "DE-RP",
        "Baden-Württemberg": "DE-BW", "Bayerns": "DE-BY", "Berlin": "DE-BE", "Saarland": "DE-SL",
        "Mecklenburg-Vorpommern": "DE-MV", "Brandenburg": "DE-BB", "Sachsen-Anhalt": "DE-ST",
        "Thüringen": "DE-TH", "Sachsen": "DE-SN"}
GD_NM = "https://www.kbv.de/infothek/zahlen-und-fakten/gesundheitsdaten/bedarfsplanung-versorgungsgrade-niederlassungsmoeglichkeiten"
GD_UV = "https://www.kbv.de/infothek/zahlen-und-fakten/gesundheitsdaten/bedarfsplanung-landesbeschluesse-ueber-unterversorgung"
BTD = "https://dserver.bundestag.de/btd/21/013/2101315.pdf"
kv_rows, bund = [], []

# Niederlassungsmöglichkeiten Hausärzte 31.12.2025 (KBV Gesundheitsdaten, XLS I.1.2.5)
nm = pd.read_excel(os.path.join(BP, "I.1.2.5.xls"), header=None)
for _, r in nm.iterrows():
    k = str(r.iloc[0])
    if k in LAND:
        kv_rows.append(dict(stand="2025-12-31", kv=k, land_code=LAND[k], measure="offene_sitze",
                            value=float(r.iloc[1]), source_url=GD_NM, page="XLS I.1.2.5, Spalte Hausärzte"))
    elif k == "Bundesgebiet insgesamt":
        if abs(sum(r["value"] for r in kv_rows if r["stand"] == "2025-12-31") - float(r.iloc[1])) > 1e-6:
            sys.exit("I.1.2.5: KV sum != Bundesgebiet")
        bund.append(dict(stand="2025-12-31", measure="offene_sitze_hausaerzte", value=float(r.iloc[1]),
                         source_url=GD_NM, note="Niederlassungsmöglichkeiten Hausärzte, BPL-Umfrage der KVen; XLS I.1.2.5"))

# BT-Drs. 21/1315 p. 7: Niederlassungsmöglichkeiten Hausärzte 2020-2024 (KBV, Ende 4. Quartal)
T = {"Baden-Württemberg": (662, 766, 804, 920, 952), "Bayerns": (365, 398, 442, 487, 508),
     "Berlin": (139, 142, 142, 142, 122), "Brandenburg": (315, 322, 327, 318, 324),
     "Bremen": (12, 21, 25, 23, 36), "Hamburg": (0, 0, 0, 9, 0), "Hessen": (268, 263, 251, 270, 285),
     "Mecklenburg-Vorpommern": (105, 95, 86, 81, 77), "Niedersachsen": (451, 466, 546, 549, 577),
     "Nordrhein": (192, 122, 464, 428, 489), "Rheinland-Pfalz": (263, 321, 307, 341, 321),
     "Saarland": (74, 81, 82, 82, 85), "Sachsen": (344, 365, 426, 419, 376),
     "Sachsen-Anhalt": (278, 247, 255, 249, 206), "Schleswig-Holstein": (48, 59, 64, 77, 69),
     "Thüringen": (43, 64, 70, 95, 112), "Westfalen-Lippe": (306, 372, 575, 598, 645)}
TOT = (3861, 4101, 4863, 5082, 5181)
# Checked against the PDF image: the printed KV values add up to 3-6 more than the printed
# "Bundesgebiet gesamt" in every year (3865/4104/4866/5088/5184), presumably rounding of quarter
# seats. Both are kept as printed; a larger gap means a transcription error.
for i, y in enumerate(range(2020, 2025)):
    s = sum(v[i] for v in T.values())
    if not 0 <= s - TOT[i] <= 6:
        sys.exit(f"BT-Drs. 21/1315: KV sum {s} vs Bundesgebiet {TOT[i]} for {y}")
    for k, v in T.items():
        kv_rows.append(dict(stand=f"{y}-12-31", kv=k, land_code=LAND[k], measure="offene_sitze", value=v[i],
                            source_url=BTD, page=7))
    bund.append(dict(stand=f"{y}-12-31", measure="offene_sitze_hausaerzte", value=TOT[i], source_url=BTD,
                     note="BT-Drs. 21/1315 S. 7 (PDF p. 7): Auswertung der KBV zu den Meldungen der KVen zum Ende des 4. Quartals"))

# BT-Drs. 21/1315 p. 8 (Stand 31.12.2024)
for m, v, n in [("planungsbereiche_hausaerzte", 985, "Mittelbereiche (Planungsbereich Hausärzte)"),
                ("mb_unterversorgung", 15, "Mittelbereiche mit festgestellter Unterversorgung (Landesausschuss)"),
                ("mb_drohende_unterversorgung", 87, "Mittelbereiche mit drohender Unterversorgung"),
                ("mb_vg_ueber_110", 200, "Planungsbereiche mit Versorgungsgrad > 110 % (gesperrt)"),
                ("aerzte_ueber_sperrgrenze", 485, "rechnerisch Hausärzte oberhalb der Sperrgrenze")]:
    bund.append(dict(stand="2024-12-31", measure=m, value=v, source_url=BTD,
                     note="BT-Drs. 21/1315 S. 8 (PDF p. 8), Bedarfsplanungsumfrage der KBV: " + n))
bund.append(dict(stand="", measure="offene_sitze_hausaerzte_rund", value=5000,
                 source_url="https://www.kbv.de/positionen/dossiers/sicherstellung",
                 note="KBV-Dossier Sicherstellung: 'Schon heute sind rund 5.000 Hausarztsitze bundesweit nicht besetzt.' ohne Stand; gelesen 2026-12-04"))

# Mittelbereiche 31.12.2025 (KBV WFS layer behind the map of I.1.2.4) -> KV by point-in-polygon (derived)
mb = json.load(open(os.path.join(BP, "wfs_vg_ha_25_mittelbereiche.json")))["features"]
props = [f["properties"] for f in mb]
bund += [dict(stand="2025-12-31", measure="planungsbereiche_hausaerzte", value=len(props), source_url=GD_NM,
              note="Anzahl Mittelbereiche mit Versorgungsgrad Hausärzte (XLS I.1.2.4 / WFS-Layer)"),
         dict(stand="2025-12-31", measure="mb_unterversorgung", value=sum(p["uv_ha_25"] for p in props), source_url=GD_UV,
              note="Summe Flag Unterversorgung Hausärzte über Mittelbereiche (XLS I.1.2.6 / WFS-Layer)"),
         dict(stand="2025-12-31", measure="mb_drohende_unterversorgung", value=sum(p["duv_ha_25"] for p in props), source_url=GD_UV,
              note="Summe Flag drohende Unterversorgung Hausärzte über Mittelbereiche (XLS I.1.2.6 / WFS-Layer)"),
         dict(stand="2025-12-31", measure="mb_zusaetzlicher_lokaler_bedarf", value=sum(p["lvb_ha_25"] for p in props), source_url=GD_UV,
              note="Summe Flag zusätzlicher lokaler Versorgungsbedarf Hausärzte (XLS I.1.2.6 / WFS-Layer)"),
         dict(stand="2025-12-31", measure="mb_vg_unter_75", value=sum(p["vg_ha_25"] < 75 for p in props), source_url=GD_NM,
              note="Zählung Mittelbereiche mit Versorgungsgrad Hausärzte < 75 % (ohne Ermächtigte); abgeleitet"),
         dict(stand="2025-12-31", measure="mb_vg_ab_110", value=sum(p["vg_ha_25"] >= 110 for p in props), source_url=GD_NM,
              note="Zählung Mittelbereiche mit Versorgungsgrad Hausärzte >= 110 %; abgeleitet")]

sql = f"""
LOAD spatial;
CREATE TABLE kv AS SELECT * FROM ST_Read('{BP}/.tmp_kv.geojson');
CREATE TABLE mb AS SELECT * FROM ST_Read('{BP}/.tmp_mb.geojson');
COPY (SELECT mb.fid AS ogc_fid, mb.mbname, kv.kvname AS kv, mb.vg_ha_25 AS versorgungsgrad_pct,
             mb.uv_ha_25 AS unterversorgung, mb.duv_ha_25 AS drohende_unterversorgung,
             mb.lvb_ha_25 AS zusaetzlicher_lokaler_bedarf, mb.ak_ha_25 AS vg_ueber_140
      FROM mb LEFT JOIN kv ON ST_Contains(kv.geom, ST_PointOnSurface(mb.geom)) ORDER BY kv, mbname)
TO '{BP}/mb_hausaerzte_2025.csv' (HEADER);
"""
for src, dst, keep in [("wfs_kv_regionen.json", ".tmp_kv.geojson", ["kvname"]),
                       ("wfs_vg_ha_25_mittelbereiche_geom.json", ".tmp_mb.geojson",
                        ["ogc_fid", "mbname", "vg_ha_25", "uv_ha_25", "duv_ha_25", "lvb_ha_25", "ak_ha_25"])]:
    d = json.load(open(os.path.join(BP, src)))
    for f in d["features"]:  # GDAL clashes on the property ogc_fid vs the feature id
        p = f["properties"]
        f["properties"] = {("fid" if k == "ogc_fid" else k): p[k] for k in keep}
        f.pop("id", None)
    d.pop("crs", None)
    json.dump(d, open(os.path.join(BP, dst), "w"))
subprocess.run(["duckdb", "-c", sql], check=True)
for tmp in (".tmp_kv.geojson", ".tmp_mb.geojson"):
    os.remove(os.path.join(BP, tmp))

m = pd.read_csv(os.path.join(BP, "mb_hausaerzte_2025.csv"))
if m["kv"].isna().any() or len(m) != len(props):
    sys.exit("Mittelbereich without KV after spatial join")
WFS = "https://gis.kbv.de/webgis/data/geoserver.php (WFS-Layer des Kartenmoduls I.1.2.4)"
for k, g in m.groupby("kv"):
    for meas, val in [("planungsbereiche_derived", len(g)),
                      ("unterversorgt_derived", int(g.unterversorgung.sum())),
                      ("drohend_unterversorgt_derived", int(g.drohende_unterversorgung.sum())),
                      ("zusaetzlicher_lokaler_bedarf_derived", int(g.zusaetzlicher_lokaler_bedarf.sum())),
                      ("mb_vg_unter_75_derived", int((g.versorgungsgrad_pct < 75).sum())),
                      ("mb_vg_unter_100_derived", int((g.versorgungsgrad_pct < 100).sum())),
                      ("versorgungsgrad_median_pct_derived", round(float(g.versorgungsgrad_pct.median()), 1)),
                      ("versorgungsgrad_min_pct_derived", float(g.versorgungsgrad_pct.min()))]:
        kv_rows.append(dict(stand="2025-12-31", kv=k, land_code=LAND[k], measure=meas, value=val, source_url=WFS,
                            page="Mittelbereiche -> KV per Punkt-in-Polygon (mb_hausaerzte_2025.csv)"))

kv_rows.sort(key=lambda r: (r["measure"], r["stand"], r["kv"]))
with open(os.path.join(BP, "bp_kv.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["stand", "kv", "land_code", "measure", "value", "source_url", "page"])
    w.writeheader()
    w.writerows(kv_rows)
bund.sort(key=lambda r: (r["measure"], r["stand"]))
with open(os.path.join(BP, "bp_bund.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["stand", "measure", "value", "source_url", "note"])
    w.writeheader()
    w.writerows(bund)
print(f"vb_long {len(rows)}, tss {len(out)}, bp_kv {len(kv_rows)}, bp_bund {len(bund)}")
