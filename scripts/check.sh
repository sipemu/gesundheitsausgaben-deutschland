#!/usr/bin/env bash
# `dashboard --check --strict --data <root>` of every dashboard listed in
# dashboards/blueprint.json and the stories geschichte/ and hausaerzte/, with the pinned anofox-visualization CLI.
#
#   scripts/check.sh [--blueprint DIR] [--data DIR] [--json]
#
#   --blueprint DIR  the blueprint folder (default: dashboards, geschichte and hausaerzte)
#   --data DIR       the data root (default data/v1, from pipeline/build.sh)
#   --json           print the diagnostics as JSON
#
# Fails on any error or warning, and on a Catalog Error (a panel reading a
# view that was never created). Environment: DUCKDB (default `duckdb`).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
. "$HERE/tools-dir.sh"
BPS=("$REPO/dashboards" "$REPO/geschichte" "$REPO/hausaerzte") DATA="$REPO/data/v1" JSON=()
while [ $# -gt 0 ]; do
  case "$1" in
    --blueprint) BPS=("$2"); shift 2 ;;
    --data) DATA="$2"; shift 2 ;;
    --json) JSON=(--json); shift ;;
    *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done
[ -f "$DATA/meta.json" ] || { echo "check.sh: no $DATA/meta.json (run pipeline/build.sh)" >&2; exit 1; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" && ln -s "$(command -v "${DUCKDB:-duckdb}")" "$TMP/bin/duckdb" && export PATH="$TMP/bin:$PATH"
fail=0
for BP in "${BPS[@]}"; do
[[ "$BP" = /* ]] || BP="$REPO/$BP"
[ -f "$BP/blueprint.json" ] || continue
DASHBOARD="$(tools_dir "$BP")/dashboard"
[ -x "$DASHBOARD" ] || { echo "check.sh: no $DASHBOARD (run scripts/fetch-tools.sh --blueprint $(basename "$BP"))" >&2; exit 1; }
# the plugins the site build ships (web/plugins.json: factor graphs, #1218)
PLUGINS=()
for w in "$(tools_dir "$BP")"/web/modules/*/plugin.wasm; do [ -f "$w" ] && PLUGINS+=(--plugin "$w"); done
for dash in $(python3 -c 'import json,sys; print(" ".join(d["file"] for d in json.load(open(sys.argv[1]))["dashboards"]))' "$BP/blueprint.json"); do
  echo "== $(basename "$BP")/$dash"
  "$DASHBOARD" "${PLUGINS[@]}" --check --strict --data "$DATA" "${JSON[@]}" "$BP/$dash" >"$TMP/out" 2>&1 || fail=1
  cat "$TMP/out"
  grep -q 'Catalog Error' "$TMP/out" && { echo "check.sh: a panel reads a view or table that was never created" >&2; fail=1; }
  # --check passes these, but `dashboard --site --data` (scripts/build-site.sh)
  # refuses every CREATE but TEMP TABLE/VIEW … AS <query>
  if grep -inE '^[[:space:]]*CREATE[[:space:]]+(OR[[:space:]]+REPLACE[[:space:]]+)?(TEMP(ORARY)?[[:space:]]+)?MACRO' "$BP/$dash"; then
    echo "check.sh: $dash defines a MACRO: the site build (--site --data) refuses it; inline it or use a TEMP VIEW" >&2; fail=1
  fi
done
done
exit $fail
