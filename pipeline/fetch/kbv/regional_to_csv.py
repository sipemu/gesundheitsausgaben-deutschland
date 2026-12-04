#!/usr/bin/env python3
"""Regional Hausärzte data -> tidy CSVs for build_hausaerzte_story.sql (section 11).

  regional_to_csv.py [RAW_DIR]      (default .cache/raw; files from fetch_regional.sh and fetch_kbv.sh)

Writes:
  <raw>/kbv/regional/kreis_hausaerzte.csv
      year, typ (kreis | kv), key (Kreis: AGS, 5 digits; KV: KBV code), name, and for the
      „Hausärztliche Fachgruppen“ of KBV-Gesundheitsdaten I.1.1.8: weiblich_pct, ueber65_pct, alter_mean,
      vertragsaerzte_pct, angestellte_pct, teilnahme_je_kopf, je_100k; ew (BBSR Einwohner, Kreise, latest year only).
      2019–2025 (the sheets with one layout).
  <raw>/kbv/bedarfsplanung/pb_geometrie_2025.csv
      kbv_id, pb_name, n_gemeinden, ew (BBSR, Gemeinden zum Gebietsstand 31.12.2025; NULL for the three
      Berlin Planungsbereiche), krs_ags / krs_name / krs_share (the Kreis with most of the population and its
      share; 1 = ganz in einem Kreis), wkt (WGS84, simplified).
      Geometry: BKG VG250 Gemeinden (Berlin: Bezirke of the Geoportal Berlin) dissolved per hausärztlichem
      Planungsbereich. Each Gemeinde / Bezirk goes to the KBV Planungsbereich that contains its
      ST_PointOnSurface (KBV WFS layer, used for this assignment only). Simplified with a 600 m tolerance
      (ETRS89/UTM32), coordinates rounded to 0.001° (about 100 m): „Geometrie verändert (vereinfacht,
      zusammengefasst)“.
"""
import csv
import os
import subprocess
import sys
import json
import tempfile

import openpyxl
import xlrd

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
RAW = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(ROOT, ".cache/raw")
DUCKDB = os.environ.get("DUCKDB", os.path.join(ROOT, ".cache/tools/duckdb-v1.5.6/duckdb"))
if not os.path.exists(DUCKDB):
    DUCKDB = "duckdb"

# ------------------------------------------------------------------ 1 KBV I.1.1.8: Hausärzte je Kreis und KV
FIELDS = {"Anteil weibliche Ärzte in %": "weiblich_pct", "Anteil Ärzte >65 Jahre in %": "ueber65_pct",
          "Durchschnitts-alter Ärzte": "alter_mean", "Anteil Vertragsärzte in %": "vertragsaerzte_pct",
          "Anteil angestellte Ärzte in %": "angestellte_pct", "Teilnahme-umfang pro Kopf": "teilnahme_je_kopf",
          "Arztdichte (Ärzte je 100.000 EW)": "je_100k"}
book = xlrd.open_workbook(os.path.join(RAW, "kbv/regional/I.1.1.8.xls"), logfile=open(os.devnull, "w"))
rows = []
for year in range(2019, 2100):
    if str(year) not in book.sheet_names():
        break
    sh = book.sheet_by_name(str(year))
    grp, sub = sh.row_values(3), sh.row_values(4)
    cols = {FIELDS[s]: i for i, (g, s) in enumerate(zip(grp, sub)) if g == "Hausärztliche Fachgruppen" and s in FIELDS}
    if len(cols) != len(FIELDS):
        sys.exit(f"I.1.1.8 {year}: Hausärzte columns not found ({cols})")
    for r in range(5, sh.nrows):
        v = sh.row_values(r)
        typ = {"Kreise": "kreis", "KV-Region": "kv"}.get(v[2])
        if not typ:
            continue
        key = f"{int(v[0]):05d}" if typ == "kreis" else str(int(v[0]))
        rows.append(dict(year=year, typ=typ, key=key, name=v[1], **{k: v[i] for k, i in cols.items()}))
n_k = {y: sum(1 for r in rows if r["year"] == y and r["typ"] == "kreis") for y in {r["year"] for r in rows}}
if min(n_k.values()) < 390:
    sys.exit(f"I.1.1.8: too few Kreise {n_k}")
# ------------------------------------------------------------------ 2 BBSR: Gemeinde -> Kreis, Einwohner
wb = openpyxl.load_workbook(os.path.join(RAW, "bbsr/raumgliederungen-referenzen-2025.xlsx"), read_only=True)
ws = wb["Gemeindereferenz (inkl. Kreise)"]
it = ws.iter_rows(values_only=True)
head = next(it)
next(it)  # long labels
ix = {c: head.index(c) for c in ("GEM2025", "bev25", "KRS2025", "KRS_NAME", "GMB2025", "GMB_NAME")}
tmp = tempfile.mkdtemp(prefix="pbgeo_", dir=os.path.join(ROOT, ".cache"))
gem_csv = os.path.join(tmp, "gem.csv")
with open(gem_csv, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["ags", "ew", "krs_ags", "krs_name"])
    krs_ew = {}
    for r in it:
        if r[ix["GEM2025"]]:
            w.writerow([r[ix["GEM2025"]], r[ix["bev25"]], str(r[ix["KRS2025"]])[:5], r[ix["KRS_NAME"]]])
            k = str(r[ix["KRS2025"]])[:5]
            krs_ew[k] = krs_ew.get(k, 0) + int(r[ix["bev25"]] or 0)

# Kreis table, with the BBSR population (Gebietsstand 31.12.2025) in the latest year for weighting
last = max(r["year"] for r in rows)
for r in rows:
    r["ew"] = krs_ew.get(r["key"]) if r["typ"] == "kreis" and r["year"] == last else None
if sum(1 for r in rows if r["ew"]) != n_k[last]:
    sys.exit("I.1.1.8: Kreise without BBSR population: " + ", ".join(r["key"] for r in rows if r["year"] == last and r["typ"] == "kreis" and not r["ew"]))
with open(os.path.join(RAW, "kbv/regional/kreis_hausaerzte.csv"), "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["year", "typ", "key", "name"] + list(FIELDS.values()) + ["ew"])
    w.writeheader()
    w.writerows(rows)

# ------------------------------------------------------------------ 3 KBV Planungsbereiche (WFS) for the assignment
d = json.load(open(os.path.join(RAW, "kbv/bedarfsplanung/wfs_vg_ha_25_mittelbereiche_geom.json")))
for feat in d["features"]:  # GDAL clashes on the property ogc_fid vs the feature id
    p = feat["properties"]
    feat["properties"] = {"kbv_id": p["ogc_fid"], "pb_name": " ".join(p["mbname"].split())}
    feat.pop("id", None)
d.pop("crs", None)
json.dump(d, open(os.path.join(tmp, "kbv_pb.geojson"), "w"))
b = json.load(open(os.path.join(RAW, "berlin/bezirke.json")))
b.pop("crs", None)
json.dump(b, open(os.path.join(tmp, "bezirke.geojson"), "w"))

out = os.path.join(RAW, "kbv/bedarfsplanung/pb_geometrie_2025.csv")
sql = f"""
LOAD spatial;
CREATE TABLE gew AS FROM read_csv('{gem_csv}', all_varchar = true);
CREATE TABLE gem AS
SELECT AGS AS ags, ST_GeomFromWKB(ST_AsWKB(ST_Union_Agg(geom))) AS geom   -- plain GEOMETRY, no CRS: all in EPSG:25832
FROM ST_Read('{RAW}/bkg/vg250_ebenen_1231/DE_VG250.gpkg', layer = 'vg250_gem') WHERE GF = 4 AND AGS <> '11000000' GROUP BY AGS
UNION ALL
SELECT name, ST_GeomFromWKB(ST_AsWKB(geom)) FROM ST_Read('{tmp}/bezirke.geojson');   -- Berlin: 12 Bezirke (EPSG:25832)
CREATE TABLE pb AS SELECT kbv_id, pb_name, ST_Transform(ST_GeomFromWKB(ST_AsWKB(geom)), 'EPSG:3857', 'EPSG:25832', always_xy := true) AS geom
FROM ST_Read('{tmp}/kbv_pb.geojson');
CREATE TABLE asg AS
SELECT g.ags, p.kbv_id, p.pb_name, g.geom, w.ew::BIGINT AS ew, coalesce(w.krs_ags, '11000') AS krs_ags, coalesce(w.krs_name, 'Berlin') AS krs_name
FROM gem g JOIN pb p ON ST_Contains(p.geom, ST_PointOnSurface(g.geom))
LEFT JOIN gew w ON w.ags = g.ags;
CREATE TABLE krs AS
SELECT kbv_id, krs_ags, any_value(krs_name) AS krs_name, sum(ew) AS ew, count(*) AS n FROM asg GROUP BY ALL;
COPY (
  SELECT a.kbv_id, any_value(a.pb_name) AS pb_name, count(*) AS n_gemeinden,
         CASE WHEN bool_or(a.ags LIKE '11000%') THEN NULL ELSE sum(a.ew) END AS ew,
         (SELECT arg_max(k.krs_ags, coalesce(k.ew, k.n)) FROM krs k WHERE k.kbv_id = a.kbv_id) AS krs_ags,
         (SELECT arg_max(k.krs_name, coalesce(k.ew, k.n)) FROM krs k WHERE k.kbv_id = a.kbv_id) AS krs_name,
         (SELECT round(max(coalesce(k.ew, k.n)) / sum(coalesce(k.ew, k.n)), 3) FROM krs k WHERE k.kbv_id = a.kbv_id) AS krs_share,
         ST_AsText(ST_MakeValid(ST_ReducePrecision(
             ST_Transform(ST_SimplifyPreserveTopology(ST_Union_Agg(a.geom), 600), 'EPSG:25832', 'EPSG:4326', always_xy := true), 0.001))) AS wkt
  FROM asg a GROUP BY a.kbv_id ORDER BY a.kbv_id
) TO '{out}' (HEADER);
SELECT count(*) AS pb, (SELECT count(*) FROM pb) AS kbv, sum(length(wkt)) AS wkt_bytes FROM read_csv('{out}');
"""
subprocess.run([DUCKDB, "-c", sql], check=True)
for fn in os.listdir(tmp):
    os.remove(os.path.join(tmp, fn))
os.rmdir(tmp)
print(f"kreis_hausaerzte {len(rows)} rows; {out}")
