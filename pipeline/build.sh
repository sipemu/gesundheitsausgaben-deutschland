#!/usr/bin/env bash
# Build the data root from the raw downloads in .cache/raw and publish it by rename:
#
#   pipeline/build.sh [--raw DIR] [--out DIR]
#
#   --raw DIR  the downloads (default .cache/raw; see README "Data sources")
#   --out DIR  the data root (default data/v1); written to <out>.tmp first,
#              so a failed build leaves the previous one in place
#
# Runs one build_<source>.sql per source folder that exists:
#   destatis/  build_destatis.sql  health spending, disease costs, hospitals, care, staff, macro, prices
#   gkv/       build_gkv.sql       statutory health and care insurance finances 2024–2026
#   bund/      build_bund.sql      federal budget, Einzelplan 15
#   regional/  build_regional.sql  spending per Land (GGRdL)
#   intl/      build_intl.sql      OECD and Eurostat comparison
#   gbe/       build_gbe.sql       price-adjusted health spending and health price index (Destatis via GBE-Bund)
#   then build_cpi_monthly.sql: monthly CPI (61111-0002) plus the BMWE projection (estimates.csv) -> cpi_monthly.parquet
#   then build_hausaerzte.sql: GKV-Honorar, Kostenstruktur, Zahl der Hausärzte, HzV (kbv/, destatis/kostenstruktur/, gkv/) -> ha_*.parquet
#   then build_hausaerzte_story.sql: the Hausärzte story (hausaerzte/): Arztzeit, Zu- und Abgänge, Bedarf, Szenario 2035,
#     cited figures from pipeline/hausaerzte/*.csv, OECD intl/oecd_gp.csv, map of the Planungsbereiche and age per Kreis
#     (kbv/bedarfsplanung/pb_geometrie_2025.csv, kbv/regional/kreis_hausaerzte.csv from pipeline/fetch/kbv/fetch_regional.sh) -> hag_*.parquet
#   then care_break.sh: Pflege vorher/nachher (care_std, care_break_*), build_care_reform.sql: PSG II 2016 → 2018 (care_reform*), and demography/run.sh: age-structure correction and outlook with credentia (demo_*.parquet)
# then translate.sql (German category names from i18n_de.csv) and
# writes <out>/meta.json (build time, files, coverage per source).
# Environment: DUCKDB (a DuckDB CLI; default .cache/tools/duckdb-v1.5.6/duckdb, else `duckdb`).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
RAW="$REPO/.cache/raw" OUT="$REPO/data/v1"
while [ $# -gt 0 ]; do
  case "$1" in
    --raw) RAW="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    *) sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done
DEFAULT_DUCKDB="$REPO/.cache/tools/duckdb-v1.5.6/duckdb"
[ -x "$DEFAULT_DUCKDB" ] || DEFAULT_DUCKDB=duckdb
DUCKDB="${DUCKDB:-$DEFAULT_DUCKDB}"
TMP="$OUT.tmp"
rm -rf "$TMP" && mkdir -p "$TMP"
for src in destatis gkv bund regional intl gbe; do
  [ -d "$RAW/$src" ] || { echo "build.sh: no $RAW/$src, skipping $src" >&2; continue; }
  echo "== $src"
  "$DUCKDB" -cmd "SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$TMP'; SET VARIABLE icd_csv = '$HERE/icd_names.csv'; SET VARIABLE estimates_csv = '$HERE/estimates.csv';" \
    -f "$HERE/build_$src.sql" </dev/null
done
# Monatlicher Verbraucherpreisindex, fortgeschrieben mit der Projektion der Bundesregierung (insurance.sql)
if [ -f "$RAW/destatis/61111-0002.csv" ]; then
  echo "== cpi monthly"
  "$DUCKDB" -cmd "SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$TMP'; SET VARIABLE estimates_csv = '$HERE/estimates.csv';" -f "$HERE/build_cpi_monthly.sql" </dev/null
fi
# Pflege: Zerlegung der Pflegebedürftigen und der SPV-Leistungsausgaben (braucht destatis und gkv)
if [ -f "$RAW/destatis/22421-0001.csv" ] && [ -f "$TMP/spv_years.parquet" ]; then
  echo "== care"
  "$DUCKDB" -cmd "SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$TMP';" -f "$HERE/build_care.sql" </dev/null
  # Pflege vorher/nachher (PSG II 2017): altersstandardisierte Quote und Trend 1999–2015 (credentia)
  echo "== care break"
  DUCKDB="$DUCKDB" "$HERE/care_break.sh" --raw "$RAW" --out "$TMP"
fi
# Pflegereform 2017 (PSG II): Sprung der SPV-Leistungsausgaben 2016 → 2018 zerlegt (BMG-Empfängerstatistik, Leistungsbeträge)
if [ -f "$RAW/gkv/spv_empfaenger_leistungsart.csv" ] && [ -f "$TMP/spv_years.parquet" ] && [ -f "$RAW/destatis/12411-0005.csv" ]; then
  echo "== care reform"
  "$DUCKDB" -cmd "SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$TMP'; SET VARIABLE betraege_csv = '$HERE/spv_leistungsbetraege.csv';" -f "$HERE/build_care_reform.sql" </dev/null
fi
# Hausärzte: KBV-Honorarbericht, Destatis-Kostenstruktur, Bundesarztregister, KJ1 § 73b (Kassen und Haushalt, Tab „Hausärzte“)
if [ -f "$RAW/kbv/honorar_bund.csv" ] && [ -f "$RAW/kbv/bar_bund.csv" ] && [ -f "$RAW/destatis/kostenstruktur/kostenstruktur_long.csv" ] && [ -f "$TMP/macro.parquet" ]; then
  echo "== hausaerzte"
  "$DUCKDB" -cmd "SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$TMP';" -f "$HERE/build_hausaerzte.sql" </dev/null
fi
# Hausärzte-Geschichte (hausaerzte/): Arztzeit, Zu- und Abgänge, Bedarf, Szenario 2035 mit Hebeln, zitierte Zahlen
# (pipeline/hausaerzte/*.csv), OECD (intl/oecd_gp.csv) -> hag_*.parquet; braucht ha_* und die Bevölkerungstabellen
if [ -f "$TMP/ha_aerzte.parquet" ] && [ -f "$RAW/destatis/12421-0002.csv" ] && [ -f "$RAW/intl/oecd_gp.csv" ]; then
  echo "== hausaerzte story"
  "$DUCKDB" -cmd "SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$TMP'; SET VARIABLE hdir = '$HERE/hausaerzte'; SET VARIABLE i18n_csv = '$HERE/i18n_de.csv';" -f "$HERE/build_hausaerzte_story.sql" </dev/null
fi
# Demografie-Korrektur und Ausblick (credentia), when the population tables are there
if [ -f "$RAW/destatis/12421-0002.csv" ]; then
  echo "== demography"
  DUCKDB="$DUCKDB" "$HERE/demography/run.sh" --raw "$RAW" --out "$TMP"
fi
# German category names (pipeline/i18n_de.csv), then meta.json
"$DUCKDB" -cmd "SET VARIABLE out = '$TMP'; SET VARIABLE i18n_csv = '$HERE/i18n_de.csv';" -f "$HERE/translate.sql" </dev/null
"$DUCKDB" -cmd "SET VARIABLE out = '$TMP';" -f "$HERE/meta.sql" </dev/null
rm -rf "$OUT.old"
[ -d "$OUT" ] && mv "$OUT" "$OUT.old"
mv "$TMP" "$OUT"
rm -rf "$OUT.old"
echo "data root: $OUT"
