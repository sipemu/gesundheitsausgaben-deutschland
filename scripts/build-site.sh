#!/usr/bin/env bash
# Build the GitHub Pages site with the pinned release's `dashboard --site`:
# the browser app (DuckDB-Wasm), every dashboard of the blueprint, and the
# data, all with relative paths (so it works under /<repo>/).
#
#   scripts/build-site.sh [--blueprint DIR] [--data DIR] [--out DIR]
#
#   --blueprint DIR  the blueprint folder (default: dashboards)
#   --data DIR       the data root (default data/v1, from pipeline/build.sh)
#   --out DIR        the site (default: site/), replaced
#   --base PATH      where the site is served (default: /gesundheitsausgaben-deutschland/,
#                    GitHub project pages); scripts/preview.sh serves it there too
#
# The stories (geschichte/, hausaerzte/) are further blueprints, each built into
# its own folder of the main site after it (their links to the main pages,
# '/d/<id>', and to the stories, '](/<story>/)', point at MAIN_BASE, default
# /gesundheitsausgaben-deutschland/):
#   scripts/build-site.sh --blueprint geschichte --out site/geschichte --base /gesundheitsausgaben-deutschland/geschichte/
#   scripts/build-site.sh --blueprint hausaerzte --out site/hausaerzte --base /gesundheitsausgaben-deutschland/hausaerzte/
#
#   site/index.html          the home dashboard (locked.json "home")
#   site/d/<id>/             one page per dashboard (/d/<id>?v.x=… links)
#   site/dashboards/<id>.sql, site/site.json, site/data/
#
# The tools come from scripts/fetch-tools.sh (.cache/tools/<pin>/); queries
# for the nav picker run through DUCKDB (default `duckdb` on PATH).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
. "$HERE/tools-dir.sh"
BP="dashboards" DATA="" OUT="site" BASE="/gesundheitsausgaben-deutschland/"
while [ $# -gt 0 ]; do
  case "$1" in
    --blueprint) BP="$2"; shift 2 ;;
    --data) DATA="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --base) BASE="$2"; shift 2 ;;
    *) sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done
[[ "$BP" = /* ]] || BP="$REPO/$BP"
DATA="${DATA:-$REPO/data/v1}"
[[ "$OUT" = /* ]] || OUT="$REPO/$OUT"
TOOLS="$(tools_dir "$BP")"
[ -x "$TOOLS/dashboard" ] && [ -d "$TOOLS/web" ] || { echo "build-site.sh: no tools in $TOOLS (run scripts/fetch-tools.sh --blueprint $(basename "$BP"))" >&2; exit 1; }

# locked.json also holds server-only limits (max_rows, threads, …), which
# --site refuses (anofox-visualization#501): pass it the keys a site can use.
OPTS="$(mktemp --suffix .json)"
trap 'rm -f "$OPTS"' EXIT
# A "theme" that names a .json file (relative to the blueprint folder, e.g. the
# shared dashboards/theme.json) is inlined as the theme object.
python3 -c '
import json, os, sys
o = json.load(open(sys.argv[1]))
t = o.get("theme")
if isinstance(t, str) and t.endswith(".json"):
    o["theme"] = json.load(open(os.path.join(os.path.dirname(sys.argv[1]), t)))
json.dump({k: o[k] for k in ("path_vars", "nav_picker", "app", "home", "theme") if k in o}, open(sys.argv[2], "w"))' "$BP/locked.json" "$OPTS"

# only the data files the blueprint names (input.data_files), when it names them
FILES="$(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1])).get("input", {}).get("data_files", [])))' "$BP/blueprint.json")"
if [ -n "$FILES" ]; then
  SUB="$(mktemp -d)"
  trap 'rm -f "$OPTS"; rm -rf "$SUB"' EXIT
  for f in $FILES; do cp -r "$DATA/$f" "$SUB/"; done
  DATA="$SUB"
fi

rm -rf "$OUT"
# the plugins the web build ships (web/plugins.json: factor graphs, #1218);
# without them --site leaves out a dashboard that ::REQUIRES one
PLUGINS=()
for w in "$TOOLS"/web/modules/*/plugin.wasm; do [ -f "$w" ] && PLUGINS+=(--plugin "$w"); done
"$TOOLS/dashboard" "${PLUGINS[@]}" --site "$BP" "$OUT" --data "$DATA" --options "$OPTS" --app "$TOOLS/web"
# the dashboard pages (d/<id>/) read plugins.json next to themselves, but
# --site writes it at the root only: give each page one, its entries
# pointing back to the root (else a ::REQUIRES'd plugin is "not included")
if [ -f "$OUT/plugins.json" ]; then
  for d in "$OUT"/d/*/; do
    python3 -c 'import json,sys; print(json.dumps(["../../" + u for u in json.load(open(sys.argv[1]))]))' "$OUT/plugins.json" > "$d/plugins.json"
  done
fi

# The dashboards' drill-through links are '/d/<id>?v.x=…', as on the locked
# server. Published mode switches in place only for links under the site's
# own path, so under /<repo>/ they'd leave the site (anofox-visualization
# v2026.10.25, anofox-visualization#500): prefix them with BASE in the site's copies.
# Markdown links '](/d/<id>/)' likewise. A link to a page that is not in
# this blueprint (the story in geschichte/ links into the main pages) goes to
# the main site, MAIN_BASE (default /gesundheitsausgaben-deutschland/).
python3 - "$BP/blueprint.json" "$BASE" "${MAIN_BASE:-/gesundheitsausgaben-deutschland/}" "$OUT"/dashboards/*.sql <<'PY'
import json, os, re, sys
bp, base, main, files = sys.argv[1], sys.argv[2].rstrip("/"), sys.argv[3].rstrip("/"), sys.argv[4:]
own = {os.path.splitext(d["file"])[0] for d in json.load(open(bp))["dashboards"]}
def fix(m):
    return m.group(1) + (base if m.group(2) in own else main) + "/d/" + m.group(2)
for f in files:
    s = open(f, encoding="utf-8").read()
    open(f, "w", encoding="utf-8").write(re.sub(r"('|\]\()/d/([A-Za-z0-9_-]+)", fix, s))
PY
# links to a story ('](/geschichte/)', '](/hausaerzte/)': every folder next to dashboards/ with a
# blueprint.json), each built into its own folder under the main site: point them at MAIN_BASE,
# from the main pages and from the stories alike
MAIN="${MAIN_BASE:-/gesundheitsausgaben-deutschland/}"
for s in "$REPO"/*/blueprint.json; do
  st="$(basename "$(dirname "$s")")"
  [ "$st" = dashboards ] && continue
  sed -i "s#](/$st/#](${MAIN%/}/$st/#g" "$OUT"/dashboards/*.sql
done

# Larger chart text (dashboards/site.css): linked after the theme on every page
\cp -f "$BP/site.css" "$OUT/site.css"
find "$OUT" -name index.html -print0 | xargs -0 sed -i -E \
  's#<link rel="stylesheet" href="([^"]*)theme-base.css">#&<link rel="stylesheet" href="\1site.css">#'

touch "$OUT/.nojekyll"
echo "site in $OUT"
