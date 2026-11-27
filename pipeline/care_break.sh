#!/usr/bin/env bash
# Pflege vorher/nachher: die altersstandardisierte Pflegequote vor und nach dem Pflegestärkungsgesetz II
# (1.1.2017, Pflegegrade statt Pflegestufen) und der fortgeschriebene Trend 1999–2015 (von pipeline/build.sh
# nach dem Pflege-Schritt aufgerufen):
#
#   pipeline/care_break.sh --raw DIR --out DIR [--work DIR]
#
#   1 care_break_prep.sql  direkte Standardisierung (Bevölkerung 31.12.2015), CSVs für den Fit
#   2 credentia fit 'log_q ~ 1 + t'  (t = Jahr − 2015; nur 1999–2015, neun Stichtage), dann 4000 Draws
#                          der Vorhersage 2017 … (credentia predict, mit Restschwankung)
#   3 care_break.sql       care_std, care_break_age, care_break_fit (.parquet)
#   4 Szenario „Trends von 1999–2015 fortgesetzt“ (ohne PSG II): credentia predict der Quote für jedes Jahr ab 2016,
#                          credentia fit 'log_e ~ 1 + t' (reale SPV-Ausgaben je Pflegebedürftigem, Preise 2015, 1999–2015)
#                          und predict; care_cf.sql: care_cf, care_cf_fit, care_cf_total (Gesamtausgaben, s = 1 und 0,5) (.parquet), Draws je Nummer gepaart (unabhängig)
#
# Braucht in <out>: care_quote.parquet (build_care.sql), spv_years, cpi, gar_cube, estimates, macro; credentia (CREDENTIA überschreibt).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
RAW="" OUT="" WORK="$REPO/.cache/work/care"
while [ $# -gt 0 ]; do
  case "$1" in
    --raw) RAW="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --work) WORK="$2"; shift 2 ;;
    *) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done
DUCKDB="${DUCKDB:-duckdb}"
CRED="${CREDENTIA:-$REPO/.cache/tools/credentia-v0.15.0/credentia-v0.15.0-x86_64-unknown-linux-gnu/credentia}"
[ -x "$CRED" ] || { echo "care_break: no credentia at $CRED (scripts/fetch-credentia.sh)" >&2; exit 1; }
rm -rf "$WORK" && mkdir -p "$WORK"
V="SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$OUT'; SET VARIABLE work = '$WORK';"
"$DUCKDB" -cmd "$V" -f "$HERE/care_break_prep.sql" </dev/null
"$CRED" fit 'log_q ~ 1 + t' --data "$WORK/care_fit.csv" --save "$WORK/state.json" > "$WORK/fit.json"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d["converged"] else "care_break: the trend fit did not converge")' "$WORK/fit.json"
"$CRED" predict --state "$WORK/state.json" --data "$WORK/care_pred.csv" --draws 4000 --seed 7 \
  --out "$WORK/draws.csv" --keep year > "$WORK/pred.json" 2>/dev/null
"$DUCKDB" -cmd "$V" -f "$HERE/care_break.sql" </dev/null
# Szenario „Trends von 1999–2015 fortgesetzt“: Quote (dasselbe Modell, jedes Jahr ab 2016) und reale Ausgaben je Pflegebedürftigem
"$CRED" predict --state "$WORK/state.json" --data "$WORK/cf_pred.csv" --draws 4000 --seed 11 \
  --out "$WORK/cfq_draws.csv" --keep year > "$WORK/cfq_pred.json" 2>/dev/null
"$CRED" fit 'log_e ~ 1 + t' --data "$WORK/cf_eur_fit.csv" --save "$WORK/cfe_state.json" > "$WORK/cfe_fit.json"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d["converged"] else "care_break: the per-recipient fit did not converge")' "$WORK/cfe_fit.json"
"$CRED" predict --state "$WORK/cfe_state.json" --data "$WORK/cf_pred.csv" --draws 4000 --seed 12 \
  --out "$WORK/cfe_draws.csv" --keep year > "$WORK/cfe_pred.json" 2>/dev/null
"$DUCKDB" -cmd "$V" -f "$HERE/care_cf.sql" </dev/null
echo "care_break: care_std, care_break_age, care_break_fit, care_cf, care_cf_fit, care_cf_total"
