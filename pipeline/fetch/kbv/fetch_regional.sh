#!/usr/bin/env bash
# Regional files for the Hausärzte map (story chapter „Regional“, tab „Hausärzte“), then regional_to_csv.py.
# Sources and terms: pipeline/fetch/kbv/NOTES.md, section 5.
#
#   pipeline/fetch/kbv/fetch_regional.sh [RAW_DIR]     (default .cache/raw)
#
#   kbv/regional/I.1.1.8.xls      KBV-Gesundheitsdaten „Regionale Verteilung der Ärzte“ (Kreise, ROR, KV; 2014–2025)
#   bkg/vg250_ebenen_1231/        BKG VG250 (Verwaltungsgebiete 1:250 000, Stand 31.12.), GeoPackage, dl-de/by-2-0
#   bbsr/raumgliederungen-referenzen-2025.xlsx   BBSR Raumgliederungen: Gemeinde -> Kreis, Mittelbereich, Einwohner
#   berlin/bezirke.json           Geoportal Berlin, ALKIS Bezirke (WFS), dl-de/zero-2.0
# The KBV WFS layer of the Mittelbereiche (kbv/bedarfsplanung/wfs_vg_ha_25_mittelbereiche_geom.json) comes
# from fetch_kbv.sh / NOTES section 4; it is used only to assign Gemeinden to Planungsbereiche, not published.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
RAW="${1:-$HERE/../../../.cache/raw}"
UA="Mozilla/5.0 (X11; Linux x86_64) gesundheit-dashboard"
mkdir -p "$RAW/kbv/regional" "$RAW/bkg" "$RAW/bbsr" "$RAW/berlin"
get() { curl -sSfL -A "$UA" -o "$2" "$1"; echo "OK $(basename "$2") $(stat -c %s "$2") B"; sleep 1; }

curl -sSfL -A "$UA" -X POST -d "reportId=I.1.1.8" -o "$RAW/kbv/regional/I.1.1.8.xls" https://www.kbv.de/health-data/download-excel
echo "OK I.1.1.8.xls"; sleep 1
get https://daten.gdz.bkg.bund.de/produkte/vg/vg250_ebenen_1231/aktuell/vg250_12-31.utm32s.gpkg.ebenen.zip "$RAW/bkg/vg250_12-31.utm32s.gpkg.ebenen.zip"
(cd "$RAW/bkg" && unzip -o -q vg250_12-31.utm32s.gpkg.ebenen.zip)
get "https://www.bbsr.bund.de/BBSR/DE/forschung/raumbeobachtung/Raumabgrenzungen/downloads/raumgliederungen-referenzen-2025.xlsx?__blob=publicationFile&v=3" \
    "$RAW/bbsr/raumgliederungen-referenzen-2025.xlsx"
get "https://gdi.berlin.de/services/wfs/alkis_bezirke?service=WFS&version=2.0.0&request=GetFeature&typeNames=alkis_bezirke:bezirksgrenzen&outputFormat=application/json&srsName=EPSG:25832" \
    "$RAW/berlin/bezirke.json"
python3 "$HERE/regional_to_csv.py" "$RAW"
