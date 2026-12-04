#!/usr/bin/env bash
# Publish the built site/ to the gh-pages branch (GitHub Pages serves it under /gesundheitsausgaben-deutschland/).
# Build first (the dashboards first, then the two stories):
#   scripts/build-site.sh
#   scripts/build-site.sh --blueprint geschichte --out site/geschichte --base /gesundheitsausgaben-deutschland/geschichte/
#   scripts/build-site.sh --blueprint hausaerzte --out site/hausaerzte --base /gesundheitsausgaben-deutschland/hausaerzte/
#   scripts/publish-pages.sh [--remote origin]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
REMOTE=origin
[ "${1:-}" = "--remote" ] && REMOTE="$2"
[ -f "$REPO/site/index.html" ] && [ -f "$REPO/site/geschichte/index.html" ] && [ -f "$REPO/site/hausaerzte/index.html" ] || { echo "publish-pages.sh: build the site and both stories first" >&2; exit 1; }
URL="$(git -C "$REPO" remote get-url "$REMOTE")"
REV="$(git -C "$REPO" rev-parse --short HEAD)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cp -r "$REPO/site/." "$TMP/"
touch "$TMP/.nojekyll"   # serve files and folders that start with _ as they are
git -C "$TMP" init -q -b gh-pages
git -C "$TMP" add -A
git -C "$TMP" -c user.name="$(git -C "$REPO" config user.name)" -c user.email="$(git -C "$REPO" config user.email)" \
  commit -q -m "Site aus $REV"
git -C "$TMP" push -q -f "$URL" gh-pages
echo "published site/ ($REV) to $REMOTE gh-pages"
