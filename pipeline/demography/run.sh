#!/usr/bin/env bash
# Demografie-Korrektur und Ausblick mit credentia (von pipeline/build.sh aufgerufen):
#
#   pipeline/demography/run.sh --raw DIR --out DIR [--work DIR]
#
#   1 prepare.sql   Bevölkerung nach 5-Jahres-Altersgruppen (Fortschreibung 12411-0005,
#                   Vorausberechnung 12421-0002, Varianten V1–V5) und Kosten je Kopf nach Alter
#   2 credentia fit 'log_c ~ 1 + age + (1 | year)'   das Altersprofil der Krankheitskosten
#                   (2015, 2020, 2023, 2024; Jahre als zufälliger Effekt), dann 2000 Posterior-
#                   Draws des Profils für ein neues Jahr (credentia predict --expected)
#   3 index.sql     Altersstruktur-Index je Jahr, Variante und Draw; die Reihen für die Prognose
#   4 credentia forecast report   ln(Ausgaben je bedarfsgewichtetem Einwohner) und, zum
#                   Vergleich, ln(Ausgaben je Einwohner), 1992–2024, Horizont 11 Jahre (bis 2035),
#                   Kandidaten 'standard' (Struktur-, ETS- und ARIMA-Modelle), Stacking nach
#                   Backtest, Intervalle 80 % und 95 %
#   5 combine.sql   demo_*.parquet in den Datenordner
#   6 model.sql, credentia fit 'ga ~ 1 + pi' (Prior Durchreichung N(1; 0,3)), credentia predict
#                   --terms all (2000 Pfade je Szenario, mit den Draws von Achsenabschnitt, Durchreichung
#                   und Zufall), simulate.sql: sim_*.parquet (Szenarien Variante × Inflation × mehr
#                   Versorgung je Person: 0, 1, 2 % je Jahr oder wie bisher geschätzt)
#   6b Rückblick-Test: dasselbe Modell bis 2014 geschätzt, 2015–2024 simuliert (backtest.sql:
#                   sim_backtest)
#   7 steep_prep.sql, credentia fit 'log_c ~ 1 + age + t + (0 + t | age) + (1 | year)' (t = Jahr - 2024:
#                   ein Trend je Altersgruppe, zum gemeinsamen Trend hin geschrumpft), credentia predict
#                   (2000 Draws der Steigungen), steep.sql: die Versteilerung des Altersprofils in der
#                   Simulation: sim_paths_steep, sim_decomp_steep, sim_steep_effect, steep_profile
#
# Braucht in <out>: gar_cube.parquet, dis_age.parquet (build_destatis.sql), und den credentia-
# Befehl (scripts/fetch-credentia.sh, gepinnt; CREDENTIA überschreibt den Pfad).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
RAW="" OUT="" WORK="$REPO/.cache/work/demo"
while [ $# -gt 0 ]; do
  case "$1" in
    --raw) RAW="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --work) WORK="$2"; shift 2 ;;
    *) sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done
DUCKDB="${DUCKDB:-duckdb}"
CRED="${CREDENTIA:-$REPO/.cache/tools/credentia-v0.15.0/credentia-v0.15.0-x86_64-unknown-linux-gnu/credentia}"
[ -x "$CRED" ] || { echo "demography: no credentia at $CRED (scripts/fetch-credentia.sh)" >&2; exit 1; }
rm -rf "$WORK" && mkdir -p "$WORK"
# Bezugsjahr der Altersbereinigung (index.sql: Altersstruktur-Index d = 1 in diesem Jahr); die
# Dashboards setzen dasselbe Jahr als base_year (Preise und Bevölkerung der bereinigten Werte)
BASE_YEAR="${BASE_YEAR:-2017}"
V="SET VARIABLE raw = '$RAW'; SET VARIABLE out = '$OUT'; SET VARIABLE work = '$WORK'; SET VARIABLE base_year = $BASE_YEAR;"

"$DUCKDB" -cmd "$V" -f "$HERE/prepare.sql" </dev/null
"$CRED" fit 'log_c ~ 1 + age + (1 | year)' --data "$WORK/profile.csv" --save "$WORK/profile_state.json" > "$WORK/profile_fit.json"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d["converged"] else "demography: the profile fit did not converge")' "$WORK/profile_fit.json"
"$CRED" predict --state "$WORK/profile_state.json" --data "$WORK/profile_pred.csv" --expected --draws 2000 --seed 1 \
  --out "$WORK/profile_draws.csv" --keep age > "$WORK/profile_pred.json" 2>/dev/null
"$DUCKDB" -cmd "$V" -f "$HERE/index.sql" </dev/null
"$CRED" forecast report --actuals "$WORK/actuals.csv" --period 1 --horizon 11 --models standard \
  --out-dir "$WORK/fc" --quiet --json > "$WORK/report.json"
"$DUCKDB" -cmd "$V" -f "$HERE/combine.sql" </dev/null
# Treibermodell und Simulation: ga (altersbereinigtes Wachstum je Einwohner) ~ 1 + pi (Preisdruck),
# Prior der Durchreichung Normal(1, 0.3); 2000 Pfade je Szenario (Variante × Inflation)
"$DUCKDB" -cmd "$V" -f "$HERE/model.sql" </dev/null
"$CRED" fit 'ga ~ 1 + pi' --data "$WORK/model.csv" --prior 'b_pi=Normal(1, 0.3)' --save "$WORK/drv_state.json" > "$WORK/drv_fit.json"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d["converged"] else "demography: the driver model did not converge")' "$WORK/drv_fit.json"
"$CRED" predict --state "$WORK/drv_state.json" --data "$WORK/scen.csv" --draws 2000 --seed 2 \
  --terms all --out "$WORK/sims.parquet" --keep scen_id,year > "$WORK/sims.json" 2>/dev/null
"$DUCKDB" -cmd "$V" -f "$HERE/simulate.sql" </dev/null
# Rückblick-Test: wie gut hätte dieses Modell, 2014 geschätzt, die Ausgaben 2015–2024 getroffen?
"$CRED" fit 'ga ~ 1 + pi' --data "$WORK/bt_fit.csv" --prior 'b_pi=Normal(1, 0.3)' --save "$WORK/bt_state.json" > "$WORK/bt_fit.json"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d["converged"] else "demography: the backtest fit did not converge")' "$WORK/bt_fit.json"
"$CRED" predict --state "$WORK/bt_state.json" --data "$WORK/bt_pred.csv" --draws 2000 --seed 4 \
  --out "$WORK/bt_sims.parquet" --keep year > "$WORK/bt_sims.json" 2>/dev/null
"$DUCKDB" -cmd "$V" -f "$HERE/backtest.sql" </dev/null
# Versteilerung: die Kosten je Kopf der Älteren wuchsen 2015–2024 schneller als die der Jüngeren.
# Altersprofil mit einem Trend je Altersgruppe ('(0 + t | age)', Steigungen zum gemeinsamen Trend t hin
# geschrumpft; die Jahre bleiben ein zufälliger Effekt). Verglichen mit 'log_c ~ 1 + age + (1 | year)'
# (festes Profil) und 'log_c ~ 1 + age + age:t + (1 | year)' (Steigungen ungeschrumpft): nach 2015, 2020
# und 2023 geschätzt sagt es das relative Profil 2024 am besten voraus (RMSE 1,5 % gegen 1,9 % und 2,1 %),
# der Rest sinkt von 0,026 auf 0,019, die Streuung der Steigungen 0,45 % je Jahr [0,35; 0,58].
# Nur die relative Steigung (β_a - β̄) geht in die Simulation (steep.sql), den gemeinsamen Trend hat der
# Achsenabschnitt des Treibermodells schon.
"$DUCKDB" -cmd "$V" -f "$HERE/steep_prep.sql" </dev/null
"$CRED" fit 'log_c ~ 1 + age + t + (0 + t | age) + (1 | year)' --data "$WORK/profile_t.csv" --save "$WORK/steep_state.json" > "$WORK/steep_fit.json"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d["converged"] else "demography: the steepening fit did not converge")' "$WORK/steep_fit.json"
"$CRED" predict --state "$WORK/steep_state.json" --data "$WORK/steep_pred.csv" --expected --draws 2000 --seed 3 \
  --out "$WORK/steep_draws.csv" --keep age,t > "$WORK/steep_pred.json" 2>/dev/null
"$DUCKDB" -cmd "$V" -f "$HERE/steep.sql" </dev/null
echo "demography: demo_profile, demo_index, demo_history, demo_forecast, demo_facts, sim_paths, sim_sample, sim_decomp, sim_coef, sim_backtest, sim_paths_steep, sim_decomp_steep, sim_steep_effect, steep_profile"
