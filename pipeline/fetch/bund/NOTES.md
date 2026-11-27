# Bundeshaushalt – Einzelplan 15 (BMG) and health titles in the Sondervermögen Infrastruktur

## Source
- Publisher: Bundesministerium der Finanzen, portal https://www.bundeshaushalt.de (Download-Portal).
- File listing API that the portal itself uses: `https://www.bundeshaushalt.de/internalapi/dataportal?year=<YYYY>`
  (config: `.../internalapi/dataportalConfig`). It returns JSON with `path` entries under `/static/daten/<year>/...`.
- Visualisation API (not used for the files here, but handy): `https://www.bundeshaushalt.de/internalapi/budgetData?year=2026&quota=target&account=expenses&unit=single&id=15`
  (`quota=actual` for Ist; `config?lang=de` lists years: Soll 2012–2027, Ist 2012–2025).
- Licence: the portal states "öffentliche Daten ohne urheberrechtlichen Schutz" – free reuse incl. commercial,
  copying, processing and merging. Requested attribution: point users to the official, legally binding budget
  documents (Bundeshaushaltsplan / Haushaltsrechnung). Suggested credit: "Quelle: Bundesministerium der Finanzen, bundeshaushalt.de".

## Files
| file | content | period/status |
|---|---|---|
| `2024_soll_HH_2024_ALL.csv` | full Bundeshaushaltsplan 2024 (Soll), all Titel incl. Sondervermögen Wirtschaftspläne | Soll 2024 |
| `2025_soll_HH_2025_ALL.csv` | same, 2025 (budget adopted Sept 2025) | Soll 2025 |
| `2025_soll_HH_2025.csv` | 2025 Kernhaushalt only (without the Anlagen/Wirtschaftspläne, Kap. 0690–0691, 1090–1092, 1490–1491, 1790–1791, 6090–6098); EP15 identical to ALL | Soll 2025 |
| `2026_soll_HH_2026_ALL.csv` | full Bundeshaushaltsplan 2026 | Soll 2026 |
| `2027_soll_draft_HH_2027_RegE_ALL.csv` | Regierungsentwurf 2027 (draft, not yet adopted) | RegE 2027 |
| `2024_ist_rechnung_2024.xml`, `2025_ist_rechnung_2025.xml` | Haushaltsrechnung (Ist) incl. Soll, per Titel, EUR | Ist 2024, Ist 2025 |
| `2024_ist_HR2024.xlsx`, `2025_ist_HR2025.xlsx` | Haushaltsrechnung overview workbooks (not parsed) | |
| `2025_soll_epl15.pdf`, `2026_soll_epl15.pdf`, `2027_soll_draft_epl15.pdf`, `2025_ist_epl15.pdf` | official EP15 documents (Erläuterungen, Verpflichtungsermächtigungen) | |
| `extract_ep15.py` | builds the tidy CSVs below | |
| **`ep15_titel.csv`** | tidy: every Titel of EP15, long format | 2024 Soll/Ist, 2025 Soll/Ist, 2026 Soll, 2027 RegE |
| **`sv_gesundheit_titel.csv`** | tidy: health-related Titel of Kap. 6093 (Sondervermögen Infrastruktur und Klimaneutralität) | 2025–2027 |

Fetch command (sequential, 1 s pause):
```sh
for p in 2024/soll/HH_2024_ALL.csv 2025/soll/HH_2025_ALL.csv 2025/soll/HH_2025.csv 2026/soll/HH_2026_ALL.csv \
         2027/soll/draft/HH_2027_RegE_ALL.csv 2024/ist/rechnung_2024.xml 2025/ist/rechnung_2025.xml \
         2024/ist/HR2024.xlsx 2025/ist/HR2025.xlsx 2025/soll/epl15.pdf 2026/soll/epl15.pdf \
         2027/soll/draft/epl15.pdf 2025/ist/epl15.pdf; do
  curl -sfL -A "Mozilla/5.0" "https://www.bundeshaushalt.de/static/daten/$p" -o "$(echo $p | tr / _)"; sleep 1
done
python3 extract_ep15.py
```
Also available, not downloaded: Regierungsentwürfe 2024/2025/2026 (`.../soll/draft/*.csv|xml`), Soll XML (`haushalt_<y>.xml`), Nachtragshaushalt 2023, years back to 2012.

## Structure of `ep15_titel.csv`
`jahr, stand (soll | ist | regierungsentwurf), einzelplan, einnahmen_ausgaben (E/A), ea_art (Gruppierungs-Hauptgruppe text), kapitel, kapitel_name, titel, titel_name, funktion (3-digit Funktionenplan code), titelgruppe, titelgruppe_name, flexibilisiert, seite, betrag_tsd_eur, quelle`
- Unit: **thousand EUR** (Soll CSVs are natively in T€; Ist XML is in EUR with German number format and trailing minus `1.234,56-` → converted to T€, negative allowed).
- Rows: 2539 (≈420–430 Titel per year × 6 year/status combinations). Read with `types={'kapitel':'VARCHAR','titel':'VARCHAR','funktion':'VARCHAR','titelgruppe':'VARCHAR'}` to keep leading zeros.
- Kapitel names for Ist rows are taken from the Soll CSVs (the XML has no Kapitel text).

## Quirks
- Source CSVs: `;`-separated, UTF-8 with BOM, header column is `soll ` (trailing space); rows are ragged
  (13 fields without Titelgruppe, 15 with – trailing `;`), so DuckDB's sniffer fails on the raw files – parse positionally (done in `extract_ep15.py`). 2027 adds a column `bereichsausnahme`.
- `*_ALL.csv` includes the Anlagen/Wirtschaftspläne of Sondervermögen (Kap. x090–x098, e.g. 6093 SV Infrastruktur, 6092 KTF); the Ausgaben total of ALL 2025 = 642.1 bn € vs. 502.5 bn € Kernhaushalt. For EP15 this makes no difference.
- 2027 is a **Regierungsentwurf** (cabinet draft, Bundestag not yet decided as of 2026‑11‑27).
- Loans (Titel 85601 Darlehen Gesundheitsfonds, 85602 Darlehen Ausgleichsfonds SPV) are Ausgaben in EP15 but are
  repayable; separate them from grants in the dashboard. Repayments appear as Einnahmen 17601 etc.
- Krankenhaus-Transformationsfonds: not in EP15. Federal contributions run via the Sondervermögen Infrastruktur und
  Klimaneutralität, Kap. 6093 (in EP 60 data): 88421 "Sofort-Transformationskosten Krankenhäuser" (2025: 1.5 bn Soll = Ist; 2026: 2.5 bn; 2027 RegE: 0) and 88422 "Zuweisung an den Transformationsfonds im Krankenhausbereich" (2026: 3.5 bn; 2027 RegE: 3.5 bn). Also 89453 KI-Reallabore/Gesundheitsdateninfrastruktur (65 M€ 2026) and, new in 2027 RegE, 88461 Digitalisierung der Langzeitpflege (320 M€). These rows are in `sv_gesundheit_titel.csv` (selected by regex krankenh|gesundheit|pflege|klinik on Kap. 6093).
- The GKV-funded half of the Transformationsfonds (Liquiditätsreserve Gesundheitsfonds, § 12b KHG) is not in the federal budget at all.

## Headline (Ausgaben, Mio. €)
| | 2024 Soll | 2024 Ist | 2025 Soll | 2025 Ist | 2026 Soll | 2027 RegE |
|---|---|---|---|---|---|---|
| EP15 total | 16,708.5 | 16,707.7 | 19,282.6 | 19,087.0 | 21,773.9 | 14,336.6 |
| 1501/63606 Bundeszuschuss Gesundheitsfonds (§ 221 SGB V) | 14,500 | 14,500 | 14,500 | 14,500 | 14,500 | 12,500 |
| 1501/85601 Darlehen Gesundheitsfonds | 0 | 0 | 2,300 | 2,300 | 2,300 | 0 |
| 1502/85602 Darlehen Ausgleichsfonds SPV | – | – | 500 | 500 | 3,200 | 0 |
| 1503/53107 Pandemiebereitschaftsverträge | 486.1 | 404.3 | 336.1 | 336.1 | 336.1 | 175.2 |
| RKI (Kap. 1517) | 173.2 | 170.0 | 192.0 | 181.5 | 210.2 | 227.2 |
| BfArM (1516) / PEI (1515) | 129.6 / 95.9 | 168.4 / 95.2 | 140.4 / 96.7 | 182.5 / 105.3 | 142.1 / 97.8 | 154.0 / 114.8 |
