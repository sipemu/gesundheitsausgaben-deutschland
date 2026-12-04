#!/usr/bin/env bash
# Build the site as CI will and serve it locally under the same sub-path:
#
#   scripts/preview.sh [--port N] [--no-build]
#   -> http://127.0.0.1:8106/gesundheitsausgaben-deutschland/  (the stories: …/geschichte/, …/hausaerzte/)
#
# Needs a data root (pipeline/fetch.py, then pipeline/build.sh).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
PORT=8106 BUILD=1
while [ $# -gt 0 ]; do
  case "$1" in
    --port) PORT="$2"; shift 2 ;;
    --no-build) BUILD=0; shift ;;
    *) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
done
if [ "$BUILD" = 1 ]; then
  "$HERE/fetch-tools.sh" --blueprint dashboards >/dev/null
  "$HERE/build-site.sh"
  "$HERE/build-site.sh" --blueprint geschichte --out site/geschichte --base /gesundheitsausgaben-deutschland/geschichte/
  "$HERE/build-site.sh" --blueprint hausaerzte --out site/hausaerzte --base /gesundheitsausgaben-deutschland/hausaerzte/
fi
ROOT="$(mktemp -d)"
trap 'rm -rf "$ROOT"' EXIT
ln -s "$REPO/site" "$ROOT/gesundheitsausgaben-deutschland"
echo "preview: http://127.0.0.1:$PORT/gesundheitsausgaben-deutschland/  (Ctrl-C stops)"
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$ROOT"
