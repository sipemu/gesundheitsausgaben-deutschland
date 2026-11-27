#!/usr/bin/env bash
# Download the pinned credentia releases (sipemu/credentia; formerly rxinfer,
# sipemu/rxinfer-rs), verify their checksums, unpack them:
#   * the command-line tool (linux x86_64) -> .cache/tools/credentia-<v>/;
#     pipeline/merit_daily.sh runs its .rxi models with it;
#   * the DuckDB extension (DuckDB v1.5.6, linux_amd64; unsigned) ->
#     .cache/tools/credentia-ext-<v>/credentia.duckdb_extension (the file
#     must have this name: DuckDB derives the entry point from it);
#     pipeline/merit_daily.sh fits the futures' models with credentia_fit
#     and draws the futures with credentia_simulate through it;
#   * the same release's browser builds for DuckDB-Wasm v1.5.6 (wasm_eh and
#     wasm_mvp, unsigned) as the tarball credentia-v1.5.6-localext.tar.gz
#     (localext/v1.5.6/<platform>/credentia.duckdb_extension.wasm), next to
#     the native one; scripts/build-site.sh unpacks it into a site whose
#     blueprint lists "wasm_extensions" (the decision showcase).
# Idempotent: does nothing when all three are already there.
#
#   scripts/fetch-credentia.sh [--print-path | --print-ext | --print-localext]
#
#   --print-path      print the CLI's path and exit (no download)
#   --print-ext       print the extension's path and exit (no download)
#   --print-localext  print the browser builds' tarball path and exit (no download)
#
# The releases are downloaded with `gh release download` when gh is installed
# (the repository is private: gh needs a login or GH_TOKEN with read access
# to sipemu/credentia), else with curl from the public release URL.
# Each checksum is checked twice: against the release's own and against the
# hash pinned below, so a re-uploaded asset is noticed.
set -euo pipefail
# --- the pins (the only place the versions are set) ---
CREDENTIA_VERSION=v0.15.0
CREDENTIA_SHA256=3967d0f7f6ef3d99d66a8a45982ccd225df114dd087705be8209fdb3747892fa
CREDENTIA_EXT_VERSION=ext-v0.15.1
CREDENTIA_EXT_SHA256=90c10ac3b8a9eaa7bc0bec39f59bd4de8566bb95965e7623d6455e2b4c8915a2
CREDENTIA_LOCALEXT_SHA256=abb09fe7776bce69e1c425a0cb36668cf5a1c536a747f234a8b69e8565778fb6
# ---
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
ASSET="credentia-$CREDENTIA_VERSION-x86_64-unknown-linux-gnu"
DIR="$REPO/.cache/tools/credentia-$CREDENTIA_VERSION"
BIN="$DIR/$ASSET/credentia"
EXT_ASSET="credentia-v1.5.6-linux_amd64.duckdb_extension"
EXT_DIR="$REPO/.cache/tools/credentia-$CREDENTIA_EXT_VERSION"
EXT="$EXT_DIR/credentia.duckdb_extension"
LOCALEXT="$EXT_DIR/credentia-v1.5.6-localext.tar.gz"
case "${1:-}" in
  --print-path) echo "$BIN"; exit 0 ;;
  --print-ext) echo "$EXT"; exit 0 ;;
  --print-localext) echo "$LOCALEXT"; exit 0 ;;
  "") ;;
  *) sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

fetch() {  # tag, asset or pattern...
  local tag="$1"; shift
  if command -v gh >/dev/null; then
    local p=(); for a in "$@"; do p+=(-p "$a"); done
    gh release download "$tag" -R sipemu/credentia "${p[@]}" --clobber
  else
    for a in "$@"; do curl -fsSL -o "$a" "https://github.com/sipemu/credentia/releases/download/$tag/$a"; done
  fi
}

if [ ! -x "$BIN" ]; then
  mkdir -p "$DIR" && cd "$DIR"
  fetch "$CREDENTIA_VERSION" "$ASSET.tar.gz" "$ASSET.tar.gz.sha256"
  sha256sum -c "$ASSET.tar.gz.sha256" >&2
  echo "$CREDENTIA_SHA256  $ASSET.tar.gz" | sha256sum -c - >&2
  rm -rf "$ASSET" && tar xzf "$ASSET.tar.gz"
  [ -x "$BIN" ] || { echo "fetch-credentia.sh: $BIN missing after unpacking" >&2; exit 1; }
  "$BIN" --help >/dev/null
fi
if [ ! -f "$EXT" ]; then
  mkdir -p "$EXT_DIR" && cd "$EXT_DIR"
  fetch "$CREDENTIA_EXT_VERSION" "$EXT_ASSET" SHA256SUMS
  grep " $EXT_ASSET\$" SHA256SUMS | sha256sum -c - >&2
  echo "$CREDENTIA_EXT_SHA256  $EXT_ASSET" | sha256sum -c - >&2
  cp "$EXT_ASSET" "$EXT"
fi
if [ ! -f "$LOCALEXT" ]; then
  mkdir -p "$EXT_DIR" && cd "$EXT_DIR"
  fetch "$CREDENTIA_EXT_VERSION" "$(basename "$LOCALEXT")" SHA256SUMS
  grep " $(basename "$LOCALEXT")\$" SHA256SUMS | sha256sum -c - >&2
  echo "$CREDENTIA_LOCALEXT_SHA256  $(basename "$LOCALEXT")" | sha256sum -c - >&2
  # the layout the site needs (the app's localext/<duckdb>/<platform>/ path)
  case "$(tar tzf "$LOCALEXT")" in *localext/v1.5.6/wasm_eh/credentia.duckdb_extension.wasm*) ;;
    *) rm -f "$LOCALEXT"; echo "fetch-credentia.sh: $LOCALEXT lacks localext/v1.5.6/wasm_eh/credentia.duckdb_extension.wasm" >&2; exit 1 ;;
  esac
fi
echo "$BIN"
