#!/usr/bin/env bash
# Download the KBV files for the „Hausärzte“ tab into .cache/raw/kbv (sequential, 1 s apart),
# then turn them into tidy CSVs with kbv_to_csv.py. See NOTES.md (terms of use: attribution in KBV's form).
#
#   pipeline/fetch/kbv/fetch_kbv.sh [RAW_DIR]     (default .cache/raw/kbv)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
RAW="${1:-$HERE/../../../.cache/raw/kbv}"
mkdir -p "$RAW/honorar" "$RAW/bar"
UA="Mozilla/5.0 (X11; Linux x86_64) gesundheit-dashboard research fetch"
get() { curl -sSfL -A "$UA" -o "$2" "$1"; echo "OK $(basename "$2") $(stat -c %s "$2") B"; sleep 1; }

# Honorarbericht nach § 87c SGB V: Kennzahlen der Abrechnungsgruppen je KV und Quartal (XLSX), the latest report (PDF) and the FAQ
HB=https://www.kbv.de/documents/infothek/zahlen-und-fakten/honorarbericht
get "$HB/honorarbericht-tabellen.xlsx" "$RAW/honorar/honorarbericht-tabellen.xlsx"
get "$HB/kbv-honorarbericht-q3-2024.pdf" "$RAW/honorar/kbv-honorarbericht-q3-2024.pdf"
get "$HB/faq-honorarbericht.pdf" "$RAW/honorar/faq-honorarbericht.pdf"

# Statistische Informationen aus dem Bundesarztregister (Stand 31.12. of each year), table volumes
BAR=https://www.kbv.de/documents/infothek/zahlen-und-fakten/Bundesarztregister
for y in 2013 2014 2015 2016 2017 2018 2019 2020 2021 2022 2023 2024; do
  get "$BAR/Tabellen%20Statistische%20Informationen%20$y.xlsx" "$RAW/bar/bar_$y.xlsx"
done
get "$BAR/tabellen-statistische-informationen-bar-2025.xlsx" "$RAW/bar/bar_2025.xlsx"
get "$BAR/Erlaeuterungen_BAR-Statistik.pdf" "$RAW/bar/Erlaeuterungen_BAR-Statistik.pdf"

python3 "$HERE/kbv_to_csv.py" "$RAW"
