#!/usr/bin/env bash
# Fetch a Regionaldatenbank (regionalstatistik.de) table as GENESIS flat-file CSV (ffcsv)
# without login, by replaying the web UI (the GENESIS REST webservice needs a registered account):
#   table list (881*) -> table link -> "Werteabruf" (default selection = all years, all Länder) -> download option=ffcsv
# usage: fetch_regionalstatistik.sh <table-code> <outfile>
set -euo pipefail
code=$1; out=$2
jar=$(mktemp); trap 'rm -f "$jar"' EXIT
base="https://www.regionalstatistik.de/genesis/online"
ua="Mozilla/5.0"
G=/usr/bin/grep
# the server answers the list URL with either the table list or the start page (different backend
# nodes, sticky per session cookie) -> retry with a fresh session until the list comes back
for try in 1 2 3 4 5 6 7 8; do
  sleep 1
  : > "$jar"
  p0=$(curl -sL -A "$ua" -b "$jar" -c "$jar" "$base?operation=tables&code=${code:0:3}*&levelindex=0&levelid=1")
  $G -q "code=$code" <<<"$p0" && break
done
href=$($G -oE "href=\"[^\"]*operation=table&amp;code=$code&amp;bypass=true[^\"]*\"" <<<"$p0" | head -1 | sed -e 's/^href="//' -e 's/"$//' -e 's/&amp;/\&/g')
sleep 1
p1=$(curl -sL -A "$ua" -b "$jar" -c "$jar" "$href")
lid=$($G -oE 'name="levelid" value="[0-9]+"' <<<"$p1" | head -1 | $G -oE '[0-9]+')
lix=$($G -oE 'name="levelindex" value="[0-9]+"' <<<"$p1" | head -1 | $G -oE '[0-9]+')
sleep 1
p2=$(curl -sL -A "$ua" -b "$jar" -c "$jar" "$base?operation=abruftabelleBearbeiten&levelindex=$lix&levelid=$lid&auswahloperation=abruftabelleAuspraegungAuswaehlen&auswahlverzeichnis=ordnungsstruktur&auswahlziel=werteabruf&code=$code&auswahltext=&werteabruf=starten")
dl=$($G -oE 'ergebnistabelleDownload&amp;levelindex=[0-9]+&amp;levelid=[0-9]+' <<<"$p2" | head -1 | sed 's/&amp;/\&/g')
[ -n "$dl" ] || { echo "no download link for $code" >&2; exit 1; }
sleep 1
curl -sL -A "$ua" -b "$jar" -c "$jar" -X POST "$base?operation=$dl&option=ffcsv" -o "$out"
