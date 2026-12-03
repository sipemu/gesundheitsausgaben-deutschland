#!/usr/bin/env bash
# Destatis „Statistischer Bericht – Kostenstrukturstatistik im medizinischen Bereich“ (XLSX, one per reporting year)
# into .cache/raw/destatis/kostenstruktur, then kostenstruktur_to_csv.py -> kostenstruktur_long.csv.
# GENESIS 52571-* holds only 2003 and 2007; the reports since 2022 are annual XLSX files. See NOTES.md, section „Kostenstruktur“.
#
#   pipeline/fetch/destatis/fetch_kostenstruktur.sh [DIR]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DIR="${1:-$HERE/../../../.cache/raw/destatis/kostenstruktur}"
mkdir -p "$DIR"
B=https://www.destatis.de/DE/Themen/Branchen-Unternehmen/Dienstleistungen/Publikationen/Downloads-Dienstleistungen-Kostenstruktur
# Artikelnummer 2020161<yy>7005 = Berichtsjahr 20<yy>
for y in 2022 2023 2024; do
  curl -sSfL -A "Mozilla/5.0 (X11; Linux x86_64) gesundheit-dashboard research fetch" \
       -o "$DIR/kostenstruktur-med-bereich-$y.xlsx" "$B/statistischer-bericht-kostenstruktur-med-bereich-2020161${y:2:2}7005.xlsx?__blob=publicationFile"
  echo "OK $y $(stat -c %s "$DIR/kostenstruktur-med-bereich-$y.xlsx") B"; sleep 1
done
python3 "$HERE/kostenstruktur_to_csv.py" "$DIR"
