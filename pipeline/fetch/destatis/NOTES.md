# Destatis GENESIS-Online: raw downloads

Fetched 2026-11-27 for the "where does the money go" health-spending dashboard.
Every table is in this directory as `<code>.csv` (unzipped flat CSV), plus the raw HTTP response `<code>.ffcsv.zip`,
the table metadata `<code>.structure.json` and the exact POST body `<code>.request.json`.
`fetch_genesis.py` re-fetches any table: `python3 fetch_genesis.py 23611-0004 23611-0001 ...` (sequential, 1.5 s apart).

**Licence:** Datenlizenz Deutschland – Namensnennung – Version 2.0 (dl-de/by-2-0, https://www.govdata.de/dl-de/by-2-0).
**Attribution:** "Quelle: Statistisches Bundesamt (Destatis), GENESIS-Online, Tabelle <code>, Abruf 27.11.2026".
(`structure.json` also has `© Statistisches Bundesamt (Destatis), 2026`.)

## How the data was fetched (the GAST webservice no longer serves data)

The official webservice `https://genesis.destatis.de/genesisWS/rest/2020/` with `username: GAST / password: GAST`
headers now only answers `helloworld/*` and `find/find`. Every `data/*`, `metadata/*` and `catalogue/*` call returns
HTTP 401 with `{"Code":15,"Content":"Sie sind nicht berechtigt diesen Service aufzurufen ..."}`.
Per the Webservice documentation v5.1 (01.06.2026, https://genesis.destatis.de/datenbank/online/docs/GENESIS-Webservices_Einfuehrung.pdf)
data calls need a registered (free) account or its personal 32-character API token. `job=true` (batch) needs
username and password, not the token.

```sh
# works with GAST (search only):
curl -s -X POST "https://genesis.destatis.de/genesisWS/rest/2020/find/find" -H "username: GAST" -H "password: GAST" \
     -d "term=Gesundheitsausgaben&category=tables&pagelength=100&language=de"
# fails with GAST (Code 15):
curl -s -X POST "https://genesis.destatis.de/genesisWS/rest/2020/data/tablefile" -H "username: GAST" -H "password: GAST" \
     -d "name=23611-0004&area=all&compress=false&format=ffcsv&language=de"
```

What we used instead is the anonymous JSON API that the GENESIS-Online web interface
(https://genesis.destatis.de/datenbank/online/table/<code>) calls. The base path comes from
`/datenbank/online/environment.json`. It returns exactly the "Download → CSV (flat)" a browser visitor gets:

```sh
CODE=23611-0004
# 1) table structure (variables, value codes, default selection = initialState)
curl -s "https://genesis.destatis.de/genesis/api/rest/tables/$CODE/structure" \
     -H "User-Agent: Mozilla/5.0" -H "Referer: https://genesis.destatis.de/datenbank/online/table/$CODE" \
     -o $CODE.structure.json
# 2) body = structure.initialState, with every variable block widened to ALL values (see fetch_genesis.py:build_body)
#    -> saved as $CODE.request.json
# 3) flat-CSV download (ZIP containing <code>_de_flat.csv)
curl -s -X POST "https://genesis.destatis.de/genesis/api/rest/tables/$CODE/download/ffcsv/de" \
     -H "Content-Type: application/json" -H "Origin: https://genesis.destatis.de" \
     -H "Referer: https://genesis.destatis.de/datenbank/online/table/$CODE" -H "User-Agent: Mozilla/5.0" \
     --data @$CODE.request.json -o $CODE.ffcsv.zip
unzip -p $CODE.ffcsv.zip > $CODE.csv
```

Each table below was fetched with exactly this command and its own `$CODE` (checked: re-running the curl for
23611-0005 gives a byte-identical CSV).

Quirks of this route:
- Without browser-like `Origin`/`Referer`/`User-Agent` headers the server answers **405** (a WAF). With body `{}` it answers 400.
- The default `initialState` often selects only the latest year or the latest 5 to 10 years. `build_body` widens it to all values.
  It was widened for 23611-0004/0005/0006, 23631-*, 23621-0002/0007, 61111-0003/0004, 81000-*, 23131-0001.
  Row counts were checked: they equal the product of the dimension sizes (e.g. 23611-0004: 33 × 9 × 25 × 18 = 133 650).
- `format=json` returns 500. `csv` (formatted table) and `xlsx` also work. The `batchDownload` endpoint needs a login, but no table needed it:
  the largest file (61111-0004, 52 MB CSV / 3.3 MB ZIP) came through the synchronous download.
- This is an internal API of the web interface, not a documented contract, so it may change without notice. The long-term
  path is a free GENESIS account plus a token for `genesisWS/rest/2020/data/tablefile`. The ffcsv format there is the same.
- `lastChange` in structure.json is about 2026-11-20 for every table, which looks like a global re-stamp, not a data update.

## Flat-CSV ("ffcsv") format, common to all files

- UTF-8 **with BOM**, `;` delimiter, header row, **unsorted rows** (sort yourself).
- Columns: `statistics_code; statistics_label; time_code; time_label; time;` then per classifying variable i
  `i_variable_code; i_variable_label; i_variable_attribute_code; i_variable_attribute_label;` then
  `value; value_unit; value_variable_code; value_variable_label; value_q`.
  `1_variable` is usually `DINSG`/`DG` = Deutschland. The 61111-0004 monthly table has `MONAT` as variable 1.
- **Totals ("Insgesamt") have an EMPTY `*_attribute_code`** (label "Insgesamt"). Filter `... is null` to get totals.
- **Hierarchies are flattened into rows**: the code lists contain the aggregates *and* their children (e.g. "Ambulante
  Einrichtungen" and "Arztpraxen"). Summing all codes double-counts. In hierarchical variables
  (FINAT2→FINAT3, KB10G3→G4→G5, CC13A2→A5, ICD10A→B→C) the `i_variable_code` column changes per row and tells the level.
- `time`: a year (`JAHR`) or a date (`STAG` Stichtag, e.g. `2023-12-31`; Pflegestatistik ambulant/stationär uses `-12-15`).
- `value`: **decimal comma** where decimals exist (e.g. `4386,940`, `72,0`). Integers have no thousands separator.
- Unit per row in `value_unit`: `Mill. EUR`, `Tsd. EUR`, `EUR`, `1000` (= thousands), `Anzahl`, `Prozent`, `2020=100`,
  `Tage`, and `jew. ME` (= "jeweilige Maßeinheit": the unit is in the attribute label, e.g. "in jeweiligen Preisen (Mrd. EUR)").
- Several tables carry more than one content variable (`value_variable_code`, e.g. 23111-0001 has 8). Always filter on it.
- Special values in `value` (GENESIS Zeichenerklärung): `-` = nichts vorhanden / genau null (treat as 0; value_q is empty),
  `.` = Zahlenwert unbekannt oder geheim, `...` = Angabe fällt später an (e.g. 2026 months not yet published),
  `x` = Tabellenfach gesperrt, weil Aussage nicht sinnvoll, `/` = keine Angabe (not sicher genug).
- `value_q` (quality): `e` = endgültig, `p` = vorläufig (VGR 2023+), `()` = Aussagewert eingeschränkt (CPI),
  empty for `-`/`...`. `r` (berichtigt) and `s` (geschätzt) are possible but do not appear in these files.

Reading with duckdb (verified on every file):

```sql
-- typed, markers -> NULL (remember '-' means 0):
select * from read_csv('23611-0004.csv', delim=';', decimal_separator=',',
                       nullstr=['-','.','...','x','/'], types={'value':'DOUBLE'});
-- or loss-free:
select *, try_cast(replace(value, ',', '.') as double) as v
from read_csv('81000-0001.csv', delim=';', all_varchar=true);
```

## Headline numbers

| | 2024 | source |
|---|---|---|
| Gesundheitsausgaben insgesamt | **538 207 Mio. EUR** (+7.6 % on 2023: 500 267) | 23611-0001, total row |
| laufende Gesundheitsausgaben (= Krankheitskosten) | 528 491 Mio. EUR (+ Investitionen 9 716) | 23611-0004 / 23631-0001 |
| je Einwohner | **6 444 EUR** (press release; 538 207 / avg. population 83 516 593 from 12411-0040 = 6 444) | PD26_115, 12411-0040 |
| Anteil am BIP | **12.4 %** in the press release (April 2026). With today's revised nominal GDP 4 386.94 Mrd. EUR (81000-0001, `p`), it is **12.27 %** | PD26_115, 81000-0001 |
| GKV share | 300 831 Mio. EUR = 55.9 % (PKV 44 810, SPV 64 656, private Haushalte 64 956, öffentl. Haushalte 26 186, Arbeitgeber 22 965, GUV 7 364, GRV 6 440) | 23611-0001 |
| Projection **2025** | **579.5 Mrd. EUR** (+41.3 Mrd. EUR, **+7.7 %** on 2024), "auf Basis vorhandener und fortgeschriebener Werte" | PD26_115 |

- Newest year in GENESIS for 23611: **2024 (final, `e`)**. The 2025 projection is **not** in any GENESIS table, only in the press release.
- Press release: Destatis Pressemitteilung Nr. 115 vom 2. April 2026, "Gesundheitsausgaben im Jahr 2024 auf 538 Milliarden Euro gestiegen",
  https://www.destatis.de/DE/Presse/Pressemitteilungen/2026/04/PD26_115_23611.html.
  It also says: 1994 175.3 Mrd. EUR (2 161 EUR per capita, 9.5 % of GDP); SPV 64.7 Mrd. (+11.3 %); private households 65 Mrd. (12.1 %);
  PKV 44.8 Mrd. (8.3 %); pflegerische Leistungen 135.9 Mrd. (25.3 %, +11.6 %); Arzneimittel 85.1 Mrd. (+9.3 %);
  ambulant 259.4 Mrd. (48.2 %), (teil-)stationär 197.7 Mrd. (36.7 %); Gesundheitsschutz 5.9 Mrd. (−18.5 %).
- PD Nr. 259 vom 21. Juli 2026 (https://www.destatis.de/DE/Presse/Pressemitteilungen/2026/07/PD26_259_23611.html): 2024 price-adjusted
  +3.9 %, health price deflator +3.5 %. 2023 price-adjusted −4.0 %, the first fall since 2004.
  The price-adjusted series (by payer, service, provider, 1992–2024) is not in GENESIS but in GBE-Bund: see `../gbe/NOTES.md`
  (`fetch_gbe.py`, `gar_real.parquet`).
- PD Nr. 359 vom 8. Oktober 2026 (https://www.destatis.de/DE/Presse/Pressemitteilungen/2026/10/PD26_359_236.html): Krankheitskosten 2024
  528.5 Mrd. EUR, 6 330 EUR per capita (women 6 960, men 5 680); top chapters: Kreislauf 69.4 Mrd. (13.1 %), psychische 68.7 Mrd. (13.0 %),
  Muskel-Skelett 54.3, Verdauung 53.7, Neubildungen 52.1 Mrd.; age 65+ 53.8 % (284.3 Mrd.), 85+ 30 150 EUR per capita.
- Context numbers, latest year: hospitals 2024: 1 841 hospitals, 472 851 beds, 17.55 m patients, average stay 7.1 days, occupancy 72.0 %;
  bereinigte Kosten 128.38 Mrd. EUR = 7 316 EUR per case (23111-0001, 23121-0001).
  Gesundheitspersonal 2024: 6.167 m people, 4.403 m full-time equivalents (23621-0001/0006).
  Pflegebedürftige 15.12.2023: 5.69 m, of which 3.10 m cared for at home by relatives only, 1.10 m with an ambulatory service, 0.80 m in full inpatient care (22421-0001).
  CPI Gesundheit (CC13-06, 2020=100): 2024 107.8, 2025 110.8 (+2.8 %), stationäre Gesundheitsdienstleistungen 2025 121.2 (+6.7 %); monthly through Oct 2026 (61111-0003/0004).

## Year coverage / what is newest

| table(s) | years | note |
|---|---|---|
| 23611-0001…0006 Gesundheitsausgaben | 1992–2024 | 2024 final; 2025 only as a press-release projection |
| 23631-0001…0005 Krankheitskosten | 2015, 2020, 2023, 2024 | 2024 newest (PD 8 Oct 2026) |
| 23621-0001 Personal | 2000–2024 | 0002/0006/0007: 2012–2024 |
| 23121-0001 Krankenhaus-Kosten | 1991–2024 | totals only (bereinigte Kosten, per hospital, per case) |
| 23121-0002 Orientierungswert | 2012–2020 | discontinued |
| 23111-0001/0002 Krankenhäuser/Personal | 1991–2024 | |
| 23131-0001 Patients by diagnosis | 2000–2024 | ICD-10 1-3-Steller |
| 22421-*, 22411-0002, 22412-0001 Pflegestatistik | biennial 1999–2023 | Pflegegrad tables 2017–2023; Pflegestatistik 2025 not yet in GENESIS |
| 12411-0001 Bevölkerung Stichtag | 1950–2025 (31.12.) | 12411-0040 average population 2000–2025 |
| 81000-* VGR | 1991–2025 | 2023–2025 `p` (vorläufig) |
| 61111-0003/0004 CPI | 1991–2025 yearly, monthly to Oct 2026 | Nov/Dec 2026 = `...` |
| 61111-0002 CPI all items, monthly | Jan 1991 – Oct 2026 | fetched 27.11.2026; Nov/Dec 2026 = `...` |
| 22621-0001/0002 GKV Kassen/Mitglieder | 1991–2025 | |

## Not obtained / gaps

- **Hospital cost breakdown (Personalkosten / Sachkosten / per cost type)**: not in GENESIS. 23121-0001 has only the total
  "bereinigte Kosten" (Tsd. EUR), per hospital and per case. The Kostennachweis detail (Personal-, Sach-, Ausbildungskosten …) is published
  only as a Destatis "Statistischer Bericht – Kostennachweis der Krankenhäuser" (xlsx) on destatis.de, not fetched here.
  (23141-* is not costs: it is Nebendiagnosen and OPS procedures, not fetched.)
- **2025 health expenditure** is not in GENESIS (press release only, see above).
- Not fetched (available if needed; 23611 and 23631 were fetched in full): 23621-0003/0004/0005/0008 (personnel by age/employment);
  22411-*/22412-* (other personnel and Länder tables); Länder variants (-0010+); 61111-0005/0006 (CPI incl. 10-digit items);
  61121-* HVPI; 12251-020x (Mikrozensus insurance status); 81000-0303 (Sozialbeiträge).

## Extra tables found via find/find (with 2025 data)

- 81000-0402 Einnahmen und Ausgaben der Sozialversicherung by branch (incl. GKV, SPV), Mrd. EUR, 1991–2025.
- 81000-0305 Sozialleistungen des Staates by type, Mrd. EUR, 1991–2025.
- 81000-0201 Konsumausgaben der privaten Haushalte by COICOP purpose (incl. Gesundheit), 1991–2025.
- 22621-0001/0002 Kassen and Mitglieder der GKV, 1991–2025.
- 61111-0003/0004 CPI incl. CC13-06 Gesundheit (061 medizinische Erzeugnisse, 062 ambulante, 063 stationäre Dienstleistungen), to Oct 2026.

## 61111-0002 — Verbraucherpreisindex: Deutschland, Monate (all items, 2020 = 100)

- Fetched 2026-11-27 with `python3 fetch_genesis.py 61111-0002` (the initialState selects 2 of 36 years; widened to all),
  files moved to `.cache/raw/destatis/61111-0002.{csv,ffcsv.zip,structure.json,request.json}` (205 kB CSV).
- Variables: `JAHR` (time, 1991–2026), `MONAT` = variable 1 (`MONAT01`…`MONAT12`), `DINSG` = variable 2 (`DG`).
  Two rows per month: `value_unit` `2020=100` (index) and `%` (change on the same month of the previous year); filter on the unit.
- Latest month: October 2026 = 126.5 (Nov/Dec 2026 `...`). 2025 monthly mean 121.93 (61111-0001 yearly: 121.9).
- Used by `pipeline/build_cpi_monthly.sql` → `cpi_monthly.parquet`, which continues the missing months with the CPI
  projection of the federal government (BMWE, Eckwerte der Herbstprojektion 2026, 08.10.2026: Verbraucherpreisindex
  +2.7 % 2026, +3.0 % 2027; rows `cpi_projection` in `pipeline/estimates.csv`).

## Tables (generated from structure.json + duckdb profiling)

For hierarchies with more than 40 values only the first 40 codes are listed. The full list (code → label) is in
`<code>.structure.json` (`variables.<VAR>.variableValues` gives the order, `variableValues.<code>.label.de` the label).

Hierarchy of **23611-0004** (checked against 2024 sums):
- GESU02 Leistungsarten: Insgesamt = `GESUNDHSTAT001` Investitionen + `GESUNDHSTAT002` Laufende. Laufende = 003 Prävention (004–007)
  + 008 Ärztliche (009–012) + 013 Pflegerische/therapeutische (014–016) + 017 Unterkunft/Verpflegung + 018 Waren (019–022)
  + 023 Transporte + `LSTVERWALT01` Verwaltung.
- GESU03 Einrichtungen: Insgesamt = 024 Gesundheitsschutz + 025 Ambulante (026–031) + 033 (teil-)stationäre (`EINRICHT01`
  Krankenhäuser, 034 Vorsorge/Reha, 035 stationäre Pflege) + 036 Rettungsdienste + `AFGA21` Verwaltung + `SEINPRHH01` Sonstige
  + 037 Ausland + `GESUNDHSTAT001` Investitionen. (`GESUNDHSTAT001` is also used as an "Einrichtung" code.)
- GESU01 Ausgabenträger: the 8 payers add up to Insgesamt.
- 23611-0005 `LSTBR1` (Investitionen, Ausbildung, Forschung, Ausgleich krankheitsbedingter Folgen, Einkommensleistungen) is the
  *erweiterter* Leistungsbereich. It has no total; only Investitionen is part of the 538 bn.
- 23611-0006 covers only *laufende* Ausgaben (content GES062). FINAT2 (5 groups) → FINAT3 (13 Finanzierungsarten).

### 23611-0001 — Gesundheitsausgaben: Deutschland, Jahre, Ausgabenträger

- Files: `23611-0001.csv` (0.06 MB, 297 rows), raw response `23611-0001.ffcsv.zip` (3 kB), `23611-0001.structure.json`, request body `23611-0001.request.json`
- Statistic: 23611 Gesundheitsausgabenrechnung; lastChange 2026-11-20T07:32:30.358Z
- Time variable `JAHR`: 1992 … 2024 (33 periods)
- Contents (value_variable_code → unit): `GES054` Gesundheitsausgaben [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `-`; decimal comma in 0 values
- Classifying variables:
  - `GESU01` Ausgabenträger (subject_classifying, 9 values): `HAUSHALTEOEFF01`=Öffentliche Haushalte; `VSIKRANKGES01`=Gesetzliche Krankenversicherung; `VSISOZPFLEGE01`=Soziale Pflegeversicherung; `VSIGESETZRENT01`=Gesetzliche Rentenversicherung; `VSIUNFALLGES01`=Gesetzliche Unfallversicherung; `KRKPRIVAT01`=Private Krankenversicherung; `ARBEITGEBER01`=Arbeitgeber; `HAUSHALTEPRIV01`=Private Haushalte/Priv.Organisat.oh.Erwerbszweck; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23611-0002 — Gesundheitsausgaben: Deutschland, Jahre, Leistungsarten

- Files: `23611-0002.csv` (0.16 MB, 825 rows), raw response `23611-0002.ffcsv.zip` (8 kB), `23611-0002.structure.json`, request body `23611-0002.request.json`
- Statistic: 23611 Gesundheitsausgabenrechnung; lastChange 2026-11-20T08:05:07.859Z
- Time variable `JAHR`: 1992 … 2024 (33 periods)
- Contents (value_variable_code → unit): `GES054` Gesundheitsausgaben [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `GESU02` Leistungsarten (subject_classifying, 25 values): `GESUNDHSTAT001`=Investitionen; `GESUNDHSTAT002`=Laufende Gesundheitsausgaben; `GESUNDHSTAT003`=Prävention / Gesundheitsschutz; `GESUNDHSTAT004`=Allgemeiner Gesundheitsschutz; `GESUNDHSTAT005`=Gesundheitsförderung; `GESUNDHSTAT006`=Früherkennung von Krankheiten; `GESUNDHSTAT007`=Gutachten und Koordination; `GESUNDHSTAT008`=Ärztliche Leistungen; `GESUNDHSTAT009`=Grundleistungen; `GESUNDHSTAT010`=Sonderleistungen; `GESUNDHSTAT011`=Laborleistungen; `GESUNDHSTAT012`=Strahlendiagnostische Leistungen; `GESUNDHSTAT013`=Pflegerische / therapeutische Leistungen; `GESUNDHSTAT014`=Pflegerische Leistungen; `GESUNDHSTAT015`=Therapeutische Leistungen; `GESUNDHSTAT016`=Mutterschaftsleistungen; `GESUNDHSTAT017`=Unterkunft und Verpflegung; `GESUNDHSTAT018`=Waren; `GESUNDHSTAT019`=Arzneimittel; `GESUNDHSTAT020`=Hilfsmittel; `GESUNDHSTAT021`=Zahnersatz (Material- und Laborkosten); `GESUNDHSTAT022`=Sonstiger medizinischer Bedarf; `GESUNDHSTAT023`=Transporte; `LSTVERWALT01`=Verwaltungsleistungen; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23611-0003 — Gesundheitsausgaben: Deutschland, Jahre, Einrichtungen

- Files: `23611-0003.csv` (0.12 MB, 594 rows), raw response `23611-0003.ffcsv.zip` (6 kB), `23611-0003.structure.json`, request body `23611-0003.request.json`
- Statistic: 23611 Gesundheitsausgabenrechnung; lastChange 2026-11-20T06:46:41.927Z
- Time variable `JAHR`: 1992 … 2024 (33 periods)
- Contents (value_variable_code → unit): `GES054` Gesundheitsausgaben [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `GESU03` Einrichtungen (subject_classifying, 18 values): `GESUNDHSTAT024`=Gesundheitsschutz; `GESUNDHSTAT025`=Ambulante Einrichtungen; `GESUNDHSTAT026`=Arztpraxen; `GESUNDHSTAT027`=Zahnarztpraxen; `GESUNDHSTAT028`=Praxen sonstiger medizinischer Berufe; `GESUNDHSTAT029`=Apotheken; `GESUNDHSTAT030`=Gesundheitshandwerk / -einzelhandel; `GESUNDHSTAT031`=Ambulante Pflege; `GESUNDHSTAT033`=Stationäre / teilstationäre Einrichtungen; `EINRICHT01`=Krankenhäuser; `GESUNDHSTAT034`=Vorsorge- / Rehabilitationseinrichtungen; `GESUNDHSTAT035`=Stationäre / teilstationäre Pflege; `GESUNDHSTAT036`=Rettungsdienste; `AFGA21`=Verwaltung; `SEINPRHH01`=Sonstige Einrichtungen und private Haushalte; `GESUNDHSTAT037`=Ausland (Importe); `GESUNDHSTAT001`=Investitionen; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23611-0004 — Gesundheitsausgaben: Deutschland, Jahre, Ausgabenträger, Leistungsarten, Einrichtungen

- Files: `23611-0004.csv` (41.87 MB, 133650 rows), raw response `23611-0004.ffcsv.zip` (1377 kB), `23611-0004.structure.json`, request body `23611-0004.request.json`
- Statistic: 23611 Gesundheitsausgabenrechnung; lastChange 2026-11-20T08:20:54.942Z
- Time variable `JAHR`: 1992 … 2024 (33 periods)
- Contents (value_variable_code → unit): `GES054` Gesundheitsausgaben [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `-`; decimal comma in 0 values
- Classifying variables:
  - `GESU03` Einrichtungen (subject_classifying, 18 values): `GESUNDHSTAT024`=Gesundheitsschutz; `GESUNDHSTAT025`=Ambulante Einrichtungen; `GESUNDHSTAT026`=Arztpraxen; `GESUNDHSTAT027`=Zahnarztpraxen; `GESUNDHSTAT028`=Praxen sonstiger medizinischer Berufe; `GESUNDHSTAT029`=Apotheken; `GESUNDHSTAT030`=Gesundheitshandwerk / -einzelhandel; `GESUNDHSTAT031`=Ambulante Pflege; `GESUNDHSTAT033`=Stationäre / teilstationäre Einrichtungen; `EINRICHT01`=Krankenhäuser; `GESUNDHSTAT034`=Vorsorge- / Rehabilitationseinrichtungen; `GESUNDHSTAT035`=Stationäre / teilstationäre Pflege; `GESUNDHSTAT036`=Rettungsdienste; `AFGA21`=Verwaltung; `SEINPRHH01`=Sonstige Einrichtungen und private Haushalte; `GESUNDHSTAT037`=Ausland (Importe); `GESUNDHSTAT001`=Investitionen; ``=Insgesamt (empty code in CSV)
  - `GESU02` Leistungsarten (subject_classifying, 25 values): `GESUNDHSTAT001`=Investitionen; `GESUNDHSTAT002`=Laufende Gesundheitsausgaben; `GESUNDHSTAT003`=Prävention / Gesundheitsschutz; `GESUNDHSTAT004`=Allgemeiner Gesundheitsschutz; `GESUNDHSTAT005`=Gesundheitsförderung; `GESUNDHSTAT006`=Früherkennung von Krankheiten; `GESUNDHSTAT007`=Gutachten und Koordination; `GESUNDHSTAT008`=Ärztliche Leistungen; `GESUNDHSTAT009`=Grundleistungen; `GESUNDHSTAT010`=Sonderleistungen; `GESUNDHSTAT011`=Laborleistungen; `GESUNDHSTAT012`=Strahlendiagnostische Leistungen; `GESUNDHSTAT013`=Pflegerische / therapeutische Leistungen; `GESUNDHSTAT014`=Pflegerische Leistungen; `GESUNDHSTAT015`=Therapeutische Leistungen; `GESUNDHSTAT016`=Mutterschaftsleistungen; `GESUNDHSTAT017`=Unterkunft und Verpflegung; `GESUNDHSTAT018`=Waren; `GESUNDHSTAT019`=Arzneimittel; `GESUNDHSTAT020`=Hilfsmittel; `GESUNDHSTAT021`=Zahnersatz (Material- und Laborkosten); `GESUNDHSTAT022`=Sonstiger medizinischer Bedarf; `GESUNDHSTAT023`=Transporte; `LSTVERWALT01`=Verwaltungsleistungen; ``=Insgesamt (empty code in CSV)
  - `GESU01` Ausgabenträger (subject_classifying, 9 values): `HAUSHALTEOEFF01`=Öffentliche Haushalte; `VSIKRANKGES01`=Gesetzliche Krankenversicherung; `VSISOZPFLEGE01`=Soziale Pflegeversicherung; `VSIGESETZRENT01`=Gesetzliche Rentenversicherung; `VSIUNFALLGES01`=Gesetzliche Unfallversicherung; `KRKPRIVAT01`=Private Krankenversicherung; `ARBEITGEBER01`=Arbeitgeber; `HAUSHALTEPRIV01`=Private Haushalte/Priv.Organisat.oh.Erwerbszweck; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23611-0005 — Gesundheitsausgaben: Deutschland, Jahre, Ausgabenträger, Erweiterter Leistungsbereich des Gesundheitswesens

- Files: `23611-0005.csv` (0.42 MB, 1485 rows), raw response `23611-0005.ffcsv.zip` (12 kB), `23611-0005.structure.json`, request body `23611-0005.request.json`
- Statistic: 23611 Gesundheitsausgabenrechnung; lastChange 2026-11-20T07:32:52.603Z
- Time variable `JAHR`: 1992 … 2024 (33 periods)
- Contents (value_variable_code → unit): `GES054` Gesundheitsausgaben [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `-`; decimal comma in 0 values
- Classifying variables:
  - `GESU01` Ausgabenträger (subject_classifying, 9 values): `HAUSHALTEOEFF01`=Öffentliche Haushalte; `VSIKRANKGES01`=Gesetzliche Krankenversicherung; `VSISOZPFLEGE01`=Soziale Pflegeversicherung; `VSIGESETZRENT01`=Gesetzliche Rentenversicherung; `VSIUNFALLGES01`=Gesetzliche Unfallversicherung; `KRKPRIVAT01`=Private Krankenversicherung; `ARBEITGEBER01`=Arbeitgeber; `HAUSHALTEPRIV01`=Private Haushalte/Priv.Organisat.oh.Erwerbszweck; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `LSTBR1` Erweiterter Leistungsbereich des Gesundheitswesens (subject_classifying, 5 values): `GESUNDHSTAT001`=Investitionen; `AUSBILD-01`=Ausbildung; `FORSCHUNG-01`=Forschung; `AUSGL-01`=Ausgleich krankheitsbedingter Folgen; `LST-EKM-01`=Einkommensleistungen

### 23611-0006 — Laufende Gesundheitsausgaben: Deutschland, Jahre, Ausgabenträger, Finanzierungsarten

- Files: `23611-0006.csv` (1.61 MB, 5643 rows), raw response `23611-0006.ffcsv.zip` (45 kB), `23611-0006.structure.json`, request body `23611-0006.request.json`
- Statistic: 23611 Gesundheitsausgabenrechnung; lastChange 2026-11-20T08:48:41.594Z
- Time variable `JAHR`: 1992 … 2024 (33 periods)
- Contents (value_variable_code → unit): `GES062` Laufende Gesundheitsausgaben [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `-`; decimal comma in 0 values
- Classifying variables:
  - `FINAT2` Finanzierungsarten (subject_classifying, 6 values): `TRF-STAAT-GES`=Transf.v.staatl.Inlandseinn. (f.Gesundheitszwecke); `BTR-SV-01`=Sozialversicherungsbeiträge; `PRM-PFL-01`=Pflichtprämien; `PRM-FW-01`=Freiwillige Prämien; `ENN-SONST-01`=Sonstige inländische Einnahmen, a.n.g.; ``=Insgesamt (empty code in CSV)
  - `FINAT3` Finanzierungsarten (subject_classifying, 13 values): `TRF-STAAT-01`=Innerstaatliche Transfers und Zuschüsse; `TRF-STAAT-02`=Staatliche Transfers zu Gunsten von best. Gruppen; `TRF-STAAT-03`=Sonst. Transfers von staatlichen Inlandseinnahmen; `BTR-SV-AN-01`=Sozialversicherungsbeiträge der Arbeitnehmer; `BTR-SV-AG-01`=Sozialversicherungsbeiträge der Arbeitgeber; `BTR-SV-SN-01`=Sonstige Sozialversicherungsbeiträge; `PRM-PFL-EPHH-01`=Pflichtprämien von Einzelpersonen/Haushalten; `PRM-PFL-AG-01`=Pflichtprämien der Arbeitgeber; `PRM-FW-EPHH-01`=Freiwillige Prämien von Einzelpersonen/Haushalten; `PRM-FW-AG-01`=Freiwillige Prämien der Arbeitgeber; `ENN-SONST-HH-01`=Sonst. inländische Einnahmen v. Haushalten, a.n.g.; `ENN-SONST-UN-01`=Sonst. inländische Einnahmen v. Unternehmen,a.n.g.; `ENN-SONST-OR-01`=Sonst.inl.Einnahmen.v.priv.Org.o.Erwerbszw.,a.n.g.
  - `GESU01` Ausgabenträger (subject_classifying, 9 values): `HAUSHALTEOEFF01`=Öffentliche Haushalte; `VSIKRANKGES01`=Gesetzliche Krankenversicherung; `VSISOZPFLEGE01`=Soziale Pflegeversicherung; `VSIGESETZRENT01`=Gesetzliche Rentenversicherung; `VSIUNFALLGES01`=Gesetzliche Unfallversicherung; `KRKPRIVAT01`=Private Krankenversicherung; `ARBEITGEBER01`=Arbeitgeber; `HAUSHALTEPRIV01`=Private Haushalte/Priv.Organisat.oh.Erwerbszweck; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 12411-0001 — Bevölkerung: Deutschland, Stichtag

- Files: `12411-0001.csv` (0.01 MB, 76 rows), raw response `12411-0001.ffcsv.zip` (1 kB), `12411-0001.structure.json`, request body `12411-0001.request.json`
- Statistic: 12411 Fortschreibung des Bevölkerungsstandes; lastChange 2026-11-20T06:24:21.202Z
- Time variable `STAG`: 1950-12-31 … 2025-12-31 (76 periods)
- Contents (value_variable_code → unit): `BEVSTD` Bevölkerungsstand [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 12411-0040 — Durchschnittliche Bevölkerung: Deutschland, Jahre, Nationalität, Geschlecht

- Files: `12411-0040.csv` (0.05 MB, 234 rows), raw response `12411-0040.ffcsv.zip` (3 kB), `12411-0040.structure.json`, request body `12411-0040.request.json`
- Statistic: 12411 Fortschreibung des Bevölkerungsstandes; lastChange 2026-11-20T06:28:59.177Z
- Time variable `JAHR`: 2000 … 2025 (26 periods)
- Contents (value_variable_code → unit): `BEV028` Durchschnittliche Bevölkerung [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `NAT` Nationalität (subject_classifying, 3 values): `NATD`=Deutsche; `NATA`=Ausländer; ``=Insgesamt (empty code in CSV)
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 22411-0002 — Pflegebedürftige (ambulant): Deutschland, Stichtag, Pflegestufe/Pflegegrad

- Files: `22411-0002.csv` (0.01 MB, 24 rows), raw response `22411-0002.ffcsv.zip` (1 kB), `22411-0002.structure.json`, request body `22411-0002.request.json`
- Statistic: 22411 Statistik über ambulante Pflegeeinrichtungen; lastChange 2026-11-20T11:16:12.599Z
- Time variable `STAG`: 2017-12-15, 2019-12-15, 2021-12-15, 2023-12-15
- Contents (value_variable_code → unit): `PFL001` Pflegebedürftige [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `PFLGR1` Pflegegrad (subject_classifying, 6 values): `PFLGR-1`=Pflegegrad 1; `PFLGR-2`=Pflegegrad 2; `PFLGR-3`=Pflegegrad 3; `PFLGR-4`=Pflegegrad 4; `PFLGR-5`=Pflegegrad 5; ``=Insgesamt (empty code in CSV)
  - `PFLST1` Pflegestufe (subject_classifying, 4 values): `PFLST-1`=Pflegestufe 1; `PFLST-2`=Pflegestufe 2; `PFLST-3`=Pflegestufe 3; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 22412-0001 — Pflegeheime, Verfügbare Plätze, Pflegebedürftige: Deutschland, Stichtag, Art der Pflegeleistung

- Files: `22412-0001.csv` (0.04 MB, 156 rows), raw response `22412-0001.ffcsv.zip` (2 kB), `22412-0001.structure.json`, request body `22412-0001.request.json`
- Statistic: 22412 Statistik über stationäre Pflegeeinrichtungen; lastChange 2026-11-20T07:51:32.339Z
- Time variable `STAG`: 1999-12-15 … 2023-12-15 (13 periods)
- Contents (value_variable_code → unit): `PFL001` Pflegebedürftige [Anzahl]; `PFL003` Verfügbare Plätze in Pflegeheimen [Anzahl]; `PFL009` Pflegeheime [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `PFLAT1` Art der Pflegeleistung (subject_classifying, 4 values): `PFL-VOLL-DAU`=Vollstationäre Dauerpflege; `PFL-VOLL-KZT`=Vollstätionäre Kurzzeitpflege; `PFL-TEIL`=Teilstationäre Pflege; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 22421-0001 — Pflegebedürftige: Deutschland, Stichtag, Geschlecht, Altersgruppen, Art der Versorgung von Pflegebedürftigen

- Files: `22421-0001.csv` (1.72 MB, 4914 rows), raw response `22421-0001.ffcsv.zip` (49 kB), `22421-0001.structure.json`, request body `22421-0001.request.json`
- Statistic: 22421 Statistik über d. Empfänger v.Pflegegeldleistungen; lastChange 2026-11-20T05:23:33.488Z
- Time variable `STAG`: 1999-12-31 … 2023-12-31 (13 periods)
- Contents (value_variable_code → unit): `PFL001` Pflegebedürftige [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `- x`; decimal comma in 0 values
- Classifying variables:
  - `ALT061` Altersgruppen (u5-95m) (subject_classifying, 21 values): `ALT000B05`=unter 5 Jahre; `ALT005B10`=5 bis unter 10 Jahre; `ALT010B15`=10 bis unter 15 Jahre; `ALT015B20`=15 bis unter 20 Jahre; `ALT020B25`=20 bis unter 25 Jahre; `ALT025B30`=25 bis unter 30 Jahre; `ALT030B35`=30 bis unter 35 Jahre; `ALT035B40`=35 bis unter 40 Jahre; `ALT040B45`=40 bis unter 45 Jahre; `ALT045B50`=45 bis unter 50 Jahre; `ALT050B55`=50 bis unter 55 Jahre; `ALT055B60`=55 bis unter 60 Jahre; `ALT060B65`=60 bis unter 65 Jahre; `ALT065B70`=65 bis unter 70 Jahre; `ALT070B75`=70 bis unter 75 Jahre; `ALT075B80`=75 bis unter 80 Jahre; `ALT080B85`=80 bis unter 85 Jahre; `ALT085B90`=85 bis unter 90 Jahre; `ALT090B95`=90 bis unter 95 Jahre; `ALT095UM`=95 Jahre und mehr; ``=Insgesamt (empty code in CSV)
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `PFLAT2` Art der Versorgung von Pflegebedürftigen (subject_classifying, 6 values): `PFL-HAUS-ANG`=Versorgung zu Hause allein durch Angehörige; `PFL-HAUS-PFD`=Versorgung zu Hause mit/durch ambul. Pflegedienste; `PFL-VOLL`=Vollstationäre Pflege; `PFL-GR1-TEIL`=Pflegegrad 1 und teilstationäre Pflege; `PFL-GR1-L`=Pflegegrad 1 u. nur landesrechtl. bzw. ohne Leist.; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 22421-0002 — Pflegebedürftige: Deutschland, Stichtag, Pflegestufe/Pflegegrad

- Files: `22421-0002.csv` (0.01 MB, 28 rows), raw response `22421-0002.ffcsv.zip` (1 kB), `22421-0002.structure.json`, request body `22421-0002.request.json`
- Statistic: 22421 Statistik über d. Empfänger v.Pflegegeldleistungen; lastChange 2026-11-20T09:55:53.809Z
- Time variable `STAG`: 2017-12-31, 2019-12-31, 2021-12-31, 2023-12-31
- Contents (value_variable_code → unit): `PFL001` Pflegebedürftige [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `PFLGR2` Pflegegrad (subject_classifying, 7 values): `PFLGR-1`=Pflegegrad 1; `PFLGR-2`=Pflegegrad 2; `PFLGR-3`=Pflegegrad 3; `PFLGR-4`=Pflegegrad 4; `PFLGR-5`=Pflegegrad 5; `PFLGR-X`=Bisher ohne Zuordnung; ``=Insgesamt (empty code in CSV)
  - `PFLST2` Pflegestufe (subject_classifying, 5 values): `PFLST-1`=Pflegestufe 1; `PFLST-2`=Pflegestufe 2; `PFLST-3`=Pflegestufe 3; `PFLST-X`=Bisher ohne Zuordnung; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 22421-0003 — Pflegequote: Deutschland, Stichtag, Geschlecht, Altersgruppen

- Files: `22421-0003.csv` (0.20 MB, 819 rows), raw response `22421-0003.ffcsv.zip` (7 kB), `22421-0003.structure.json`, request body `22421-0003.request.json`
- Statistic: 22421 Statistik über d. Empfänger v.Pflegegeldleistungen; lastChange 2026-11-20T07:32:50.331Z
- Time variable `STAG`: 1999-12-31 … 2023-12-31 (13 periods)
- Contents (value_variable_code → unit): `PFL002` Pflegequote [Prozent]
- Markers: value_q seen = `e`; non-numeric values = `.`; decimal comma in 441 values
- Classifying variables:
  - `ALT061` Altersgruppen (u5-95m) (subject_classifying, 21 values): `ALT000B05`=unter 5 Jahre; `ALT005B10`=5 bis unter 10 Jahre; `ALT010B15`=10 bis unter 15 Jahre; `ALT015B20`=15 bis unter 20 Jahre; `ALT020B25`=20 bis unter 25 Jahre; `ALT025B30`=25 bis unter 30 Jahre; `ALT030B35`=30 bis unter 35 Jahre; `ALT035B40`=35 bis unter 40 Jahre; `ALT040B45`=40 bis unter 45 Jahre; `ALT045B50`=45 bis unter 50 Jahre; `ALT050B55`=50 bis unter 55 Jahre; `ALT055B60`=55 bis unter 60 Jahre; `ALT060B65`=60 bis unter 65 Jahre; `ALT065B70`=65 bis unter 70 Jahre; `ALT070B75`=70 bis unter 75 Jahre; `ALT075B80`=75 bis unter 80 Jahre; `ALT080B85`=80 bis unter 85 Jahre; `ALT085B90`=85 bis unter 90 Jahre; `ALT090B95`=90 bis unter 95 Jahre; `ALT095UM`=95 Jahre und mehr; ``=Insgesamt (empty code in CSV)
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 22621-0001 — Kassen der gesetzlichen Krankenversicherung: Deutschland, Jahre, Kassenart

- Files: `22621-0001.csv` (0.07 MB, 385 rows), raw response `22621-0001.ffcsv.zip` (3 kB), `22621-0001.structure.json`, request body `22621-0001.request.json`
- Statistic: 22621 Statistik der gesetzlichen Krankenversicherung; lastChange 2026-11-20T12:35:27.324Z
- Time variable `JAHR`: 1991 … 2025 (35 periods)
- Contents (value_variable_code → unit): `VSG002` Kassen [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `-`; decimal comma in 0 values
- Classifying variables:
  - `KRKAT1` Kassenart (subject_classifying, 11 values): `KRKARTORT01`=Ortskrankenkassen (AOK); `KRKBETRIEB01`=Betriebskrankenkassen (BKK); `KRKINNUNG01`=Innungskrankenkassen (IKK); `KRKLANDW01`=Landwirtschaftliche Krankenkassen (LKK); `KRKKNAPP03`=Knappschaft-Bahn-See (KBS); `KRKSEE01`=See-Krankenkasse; `KRKKNAPP01`=Knappschaft; `KRKEK01`=Ersatzkassen (EK); `KRKEKARB01`=Ersatzkassen für Arbeiter; `KRKEKANG01`=Ersatzkassen für Angestellte; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 22621-0002 — Mitglieder der gesetzlichen Krankenversicherung: Deutschland, Jahre, Kassenart, Mitgliedsart, Geschlecht

- Files: `22621-0002.csv` (0.56 MB, 2100 rows), raw response `22621-0002.ffcsv.zip` (17 kB), `22621-0002.structure.json`, request body `22621-0002.request.json`
- Statistic: 22621 Statistik der gesetzlichen Krankenversicherung; lastChange 2026-11-20T16:09:55.274Z
- Time variable `JAHR`: 1991 … 2025 (35 periods)
- Contents (value_variable_code → unit): `MGL002` Mitglieder [1000]
- Markers: value_q seen = `e`; non-numeric values = `-`; decimal comma in 0 values
- Classifying variables:
  - `GES` Geschlecht (subject_classifying, 2 values): `GESM`=männlich; `GESW`=weiblich
  - `KRKAT1` Kassenart (subject_classifying, 10 values): `KRKARTORT01`=Ortskrankenkassen (AOK); `KRKBETRIEB01`=Betriebskrankenkassen (BKK); `KRKINNUNG01`=Innungskrankenkassen (IKK); `KRKLANDW01`=Landwirtschaftliche Krankenkassen (LKK); `KRKKNAPP03`=Knappschaft-Bahn-See (KBS); `KRKSEE01`=See-Krankenkasse; `KRKKNAPP01`=Knappschaft; `KRKEK01`=Ersatzkassen (EK); `KRKEKARB01`=Ersatzkassen für Arbeiter; `KRKEKANG01`=Ersatzkassen für Angestellte
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `MGLAT1` Mitgliedsart (subject_classifying, 3 values): `MGLART01`=Pflichtmitglieder; `MGLART02`=Freiwillige Mitglieder; `RENTNER`=Rentner

### 23111-0001 — Krankenhäuser, Betten, Patienten: Deutschland, Jahre

- Files: `23111-0001.csv` (0.04 MB, 272 rows), raw response `23111-0001.ffcsv.zip` (2 kB), `23111-0001.structure.json`, request body `23111-0001.request.json`
- Statistic: 23111 Grunddaten der Krankenhäuser; lastChange 2026-11-20T05:20:42.826Z
- Time variable `JAHR`: 1991 … 2024 (34 periods)
- Contents (value_variable_code → unit): `BTT001` Betten [Anzahl]; `BTT004` Durchschnittliche Bettenauslastung [Prozent]; `BTT010` Betten je 100.000 Einwohner [Anzahl]; `GES012` Durchschnittliche Verweildauer [Tage]; `GES020` Patienten [Anzahl]; `GES024` Krankenhäuser [Anzahl]; `GES052` Berechnungs-/Belegungstage [1000]; `GES053` Patienten je 100.000 Einwohner [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 68 values
- Classifying variables:
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23111-0002 — Personal in Krankenhäusern: Deutschland, Stichtag

- Files: `23111-0002.csv` (0.02 MB, 136 rows), raw response `23111-0002.ffcsv.zip` (2 kB), `23111-0002.structure.json`, request body `23111-0002.request.json`
- Statistic: 23111 Grunddaten der Krankenhäuser; lastChange 2026-11-20T06:58:59.939Z
- Time variable `STAG`: 1991-12-31 … 2024-12-31 (34 periods)
- Contents (value_variable_code → unit): `GES048` Hauptamtliche Ärzte [Anzahl]; `GES049` Nichtärztliches Personal [Anzahl]; `GES050` Nichtärztliches Personal im Pflegedienst [Anzahl]; `PER006` Personal [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23121-0001 — Kostennachweis der Krankenhäuser: Deutschland, Jahre

- Files: `23121-0001.csv` (0.02 MB, 102 rows), raw response `23121-0001.ffcsv.zip` (1 kB), `23121-0001.structure.json`, request body `23121-0001.request.json`
- Statistic: 23121 Kostennachweis der Krankenhäuser; lastChange 2026-11-20T05:19:06.433Z
- Time variable `JAHR`: 1991 … 2024 (34 periods)
- Contents (value_variable_code → unit): `KOS013` Bereinigte Kosten [Tsd. EUR]; `KOS014` Bereinigte Kosten je Krankenhaus [Tsd. EUR]; `KOS016` Bereinigte Kosten je Behandlungsfall [EUR]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23121-0002 — Orientierungswert für Krankenhäuser: Deutschland, Jahre

- Files: `23121-0002.csv` (0.00 MB, 27 rows), raw response `23121-0002.ffcsv.zip` (1 kB), `23121-0002.structure.json`, request body `23121-0002.request.json`
- Statistic: 23121 Kostennachweis der Krankenhäuser; lastChange 2026-11-20T07:56:15.295Z
- Time variable `JAHR`: 2012 … 2020 (9 periods)
- Contents (value_variable_code → unit): `KOS030` Orientierungswert für Krankenhäuser [Prozent]; `KOS031` Teilorientierungswert für Personalkosten [Prozent]; `KOS032` Teilorientierungswert für Sachkosten [Prozent]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 27 values
- Classifying variables:
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23131-0001 — Krankenhauspatienten: Deutschland, Jahre, Hauptdiagnose ICD-10 (1-3-Steller Hierarchie)

- Files: `23131-0001.csv` (11.39 MB, 49750 rows), raw response `23131-0001.ffcsv.zip` (1208 kB), `23131-0001.structure.json`, request body `23131-0001.request.json`
- Statistic: 23131 Diagnosen der Krankenhauspatienten; lastChange 2026-11-20T07:21:39.011Z
- Time variable `JAHR`: 2000 … 2024 (25 periods)
- Contents (value_variable_code → unit): `GES025` Entlassene Patienten [Anzahl]
- Markers: value_q seen = `e`; non-numeric values = `-`; decimal comma in 0 values
- Classifying variables:
  - `ICD10B` ICD-10 (2-Steller) Hauptdiagnose (subject_classifying, 232 values): first 40: `ICD10-A00-A09`=Infektiöse Darmkrankheiten; `ICD10-A15-A19`=Tuberkulose; `ICD10-A20-A28`=Bestimmte bakterielle Zoonosen; `ICD10-A30-A49`=Sonstige bakterielle Krankheiten; `ICD10-A50-A64`=Infektionen, vorw.d. Geschlechtsverkehr übertragen; `ICD10-A65-A69`=Sonstige Spirochätenkrankheiten; `ICD10-A70-A74`=Sonstige Krankheiten durch Chlamydien; `ICD10-A75-A79`=Rickettsiosen; `ICD10-A80-A89`=Virusinfektionen des Zentralnervensystems; `ICD10-A90-A99`=Athropoden-Virus-Kh. u. virales hämorrhag.Fieber; `ICD10-B00-B09`=Virusinfektionen,gekennz.d.Haut-/Schleimhautläsion; `ICD10-B15-B19`=Virushepatitis; `ICD10-B20-B24`=HIV-Krankheit; `ICD10-B25-B34`=Sonstige Viruskrankheiten; `ICD10-B35-B49`=Mykosen; `ICD10-B50-B64`=Protozoenkrankheiten; `ICD10-B65-B83`=Helminthosen; `ICD10-B85-B89`=Pedikulose/Akarinose/sonst.Parasitenbefall d. Haut; `ICD10-B90-B94`=Folgezustände von infektiösen und parasitären Kh.; `ICD10-B95-B98`=Bakterien, Viren, sonst.Erreger, klass.in and.Kap.; `ICD10-B99-B99`=Sonstige Infektionskrankheiten; `ICD10-C00-C14`=Bösartige Neubildung, Lippe, Mundhöhle, Pharynx; `ICD10-C15-C26`=Bösartige Neubildungen der Verdauungsorgane; `ICD10-C30-C39`=BN d. Atmungsorgane u. so. intrathorakaler Organe; `ICD10-C40-C41`=BN des Knochens und des Gelenkknorpels; `ICD10-C43-C44`=Melanom und sonstige BN der Haut; `ICD10-C45-C49`=BN d. mesothelialen Gewebes u.d. Weichteilgewebes; `ICD10-C50-C50`=Bösartige Neubildungen der Brustdrüse (Mamma); `ICD10-C51-C58`=BN der weiblichen Genitalorgane; `ICD10-C60-C63`=BN der männlichen Genitalorgane; `ICD10-C64-C68`=Bösartige Neubildungen der Harnorgane; `ICD10-C69-C72`=BN des Auges/Gehirns/Zentralnervensystems; `ICD10-C73-C75`=BN der Schilddrüse und sonstiger endokriner Drüsen; `ICD10-C76-C80`=BN ungenau bez., sekundärer u.n.n. bez. Lokalisat.; `ICD10-C81-C96`=BN des lymphat., blutbild. und verwandten Gewebes; `ICD10-C97-C97`=BN als Primärtumoren an mehreren Lokalisationen; `ICD10-D00-D09`=In-situ-Neubildungen; `ICD10-D10-D36`=Gutartige Neubildungen; `ICD10-D37-D48`=Neubildungen unsicheren o. unbekannten Verhaltens; `ICD10-D50-D53`=Alimentäre Anämien; … full list in `23131-0001.structure.json`
  - `ICD10A` ICD-10 (1-Steller) Hauptdiagnose (subject_classifying, 24 values): `ICD10-A00-B99`=Bestimmte infektiöse und parasitäre Krankheiten; `ICD10-C00-C97`=Bösartige Neubildungen; `ICD10-D00-D48`=Übrige Neubildungen; `ICD10-D50-D90`=Krankheiten des Blutes; `ICD10-E00-E90`=Endokrine, Ernährungs- und Stoffwechselkrankheiten; `ICD10-F00-F99`=Psychische und Verhaltensstörungen; `ICD10-G00-G99`=Krankheiten des Nervensystems; `ICD10-H00-H59`=Krankheiten des Auges und der Augenanhangsgebilde; `ICD10-H60-H95`=Krankheiten des Ohres und des Warzenfortsatzes; `ICD10-I00-I99`=Krankheiten des Kreislaufsystems; `ICD10-J00-J99`=Krankheiten des Atmungssystems; `ICD10-K00-K93`=Krankheiten des Verdauungssystems; `ICD10-L00-L99`=Krankheiten der Haut und der Unterhaut; `ICD10-M00-M99`=Krankh. d. Muskel-Skelett-Systems u.d.Bindegewebes; `ICD10-N00-N99`=Krankheiten des Urogenitalsystems; `ICD10-O00-O99`=Schwangerschaft, Geburt und Wochenbett; `ICD10-P00-P96`=Best. Zustände mit Ursprung i.d Perinatalperiode; `ICD10-Q00-Q99`=Angeb.Fehlbild.,Deformitäten,Chromosomenanomalien; `ICD10-R00-R99`=Symptome u.abnorme klin. u.Laborbefunde,ao.n.kl.; `ICD10-S00-T98`=Verletzungen und Vergiftungen; `ICD10-Z00-Z99`=Faktoren,die zur Inanspruchn.d.Gesundheitsw.führen; `ICD10-U00-U85`=Schlüsselnummern für besondere Zwecke; `UNBEKANNT§1`=unbekannt; ``=Insgesamt (empty code in CSV)
  - `ICD10C` ICD-10 (3-Steller) Hauptdiagnose (subject_classifying, 1734 values): first 40: `ICD10-A00`=Cholera; `ICD10-A01`=Typhus abdominalis und Paratyphus; `ICD10-A02`=Sonstige Salmonelleninfektionen; `ICD10-A03`=Shigellose (Bakterielle Ruhr); `ICD10-A04`=Sonstige bakterielle Darminfektionen; `ICD10-A05`=Sonstige bakteriell bed. Lebensmittelvergiftungen; `ICD10-A06`=Amöbiasis; `ICD10-A07`=Sonstige Darmkrankheiten durch Protozoen; `ICD10-A08`=Virusbed. u.sonst. näher bezeichn. Darminfektionen; `ICD10-A09`=Sonst. Gastroenteritis u.Kolitis infekt. Ursprungs; `ICD10-A15`=Tuberkulose der Atmungsorgane, gesichert; `ICD10-A16`=Tuberkulose der Atmungsorgane, nicht gesichert; `ICD10-A17`=Tuberkulose des Nervensystems; `ICD10-A18`=Tuberkulose sonstiger Organe; `ICD10-A19`=Miliartuberkulose; `ICD10-A20`=Pest; `ICD10-A21`=Tularämie; `ICD10-A22`=Anthrax (Milzbrand); `ICD10-A23`=Brucellose; `ICD10-A24`=Rotz (Malleus) und Melioidose (Pseudorotz); `ICD10-A25`=Rattenbisskrankheiten; `ICD10-A26`=Erysipeloid; `ICD10-A27`=Leptospirose; `ICD10-A28`=Sonstige bakterielle Zoonosen, ao.nicht klass.; `ICD10-A30`=Lepra (Aussatz); `ICD10-A31`=Infektion durch sonstige Mykobakterien; `ICD10-A32`=Listeriose; `ICD10-A33`=Tetanus neonatorum; `ICD10-A34`=Tetanus während Schwangerschaft,Geburt, Wochenbett; `ICD10-A35`=Sonstiger Tetanus; `ICD10-A36`=Diphtherie; `ICD10-A37`=Keuchhusten; `ICD10-A38`=Scharlach; `ICD10-A39`=Meningokokkeninfektion; `ICD10-A40`=Streptokokkensepsis; `ICD10-A41`=Sonstige Sepsis; `ICD10-A42`=Aktinomykose; `ICD10-A43`=Nokardiose; `ICD10-A44`=Bartonellose; `ICD10-A46`=Erysipel (Wundrose); … full list in `23131-0001.structure.json`
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23621-0001 — Gesundheitspersonal: Deutschland, Jahre, Einrichtungen, Geschlecht

- Files: `23621-0001.csv` (0.34 MB, 1575 rows), raw response `23621-0001.ffcsv.zip` (13 kB), `23621-0001.structure.json`, request body `23621-0001.request.json`
- Statistic: 23621 Gesundheitspersonalrechnung; lastChange 2026-11-20T09:31:40.894Z
- Time variable `JAHR`: 2000 … 2024 (25 periods)
- Contents (value_variable_code → unit): `BES021` Gesundheitspersonal [1000]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `EINGS1` Einrichtungen (subject_classifying, 21 values): `GESUNDHSTAT024`=Gesundheitsschutz; `GESUNDHSTAT025`=Ambulante Einrichtungen; `GESUNDHSTAT026`=Arztpraxen; `GESUNDHSTAT027`=Zahnarztpraxen; `GESUNDHSTAT028`=Praxen sonstiger medizinischer Berufe; `GESUNDHSTAT029`=Apotheken; `HANDEL-EINZEL`=Einzelhandel; `GESUNDHSTAT031`=Ambulante Pflege; `GESUNDHSTAT033`=Stationäre / teilstationäre Einrichtungen; `EINRICHT01`=Krankenhäuser; `GESUNDHSTAT034`=Vorsorge- / Rehabilitationseinrichtungen; `GESUNDHSTAT035`=Stationäre / teilstationäre Pflege; `GESUNDHSTAT036`=Rettungsdienste; `AFGA21`=Verwaltung; `AFGB468`=Sonstige Einrichtungen; `IND-VORL-01`=Vorleistungsindustrien des Gesundheitswesens; `IND-PHARMA-01`=Pharmazeutische Industrie; `IND-MED-01`=Medizintechnische / augenoptische Industrie; `HANDEL-GROSS-02`=Großhandel / Handelsvermittlung; `LAB-MED-01`=Medizinische / zahnmedizinische Laboratorien; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23621-0002 — Gesundheitspersonal: Deutschland, Jahre, Einrichtungen, Geschlecht, Berufe im Gesundheitswesen

- Files: `23621-0002.csv` (44.51 MB, 140049 rows), raw response `23621-0002.ffcsv.zip` (1513 kB), `23621-0002.structure.json`, request body `23621-0002.request.json`
- Statistic: 23621 Gesundheitspersonalrechnung; lastChange 2026-11-20T08:56:51.761Z
- Time variable `JAHR`: 2012 … 2024 (13 periods)
- Contents (value_variable_code → unit): `BES021` Gesundheitspersonal [1000]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `KB10G5` Berufe im Gesundheitswesen (KB2010), 5-Steller (subject_classifying, 102 values): first 40: `KB10-62412`=Verkauf drogerie-, apotheken. Waren - Fachkraft; `KB10-62422`=Verkauf Sanitäts-, Medizinbedarf - Fachkraft; `KB10-73222`=Verwaltung Sozial-, Gesundheitswesen - Fachkraft; `KB10-73223`=Verwaltung Sozial-, Gesundheitswesen - Spezialist; `KB10-73224`=Verwaltung Sozial-, Gesundheitswesen - Experte; `KB10-73342`=Medizinische Dokumentation - Fachkraft; `KB10-81102`=Medizinische Fachangestellte (oS) - Fachkraft; `KB10-81103`=Medizinische Fachangestellte (oS) - Spezialist; `KB10-81112`=Zahnmedizinische Fachangestellte - Fachkraft; `KB10-81113`=Zahnmedizinische Fachangestellte - Spezialist; `KB10-81132`=Orthoptisten - Fachkraft; `KB10-81182`=Medizinische Fachangestellte (ssT) - Fachkraft; `KB10-81183`=Medizinische Fachangestellte (ssT) - Spezialist; `KB10-81212`=Med.-tech. Berufe Laboratorium - Fachkraft; `KB10-81213`=Med.-tech. Berufe Laboratorium - Spezialist; `KB10-81222`=Med.-tech. Berufe Funktionsdiagnostik - Fachkraft; `KB10-81223`=Med.-tech. Berufe Funktionsdiagnostik - Spezialist; `KB10-81224`=Med.-tech. Berufe Funktionsdiagnostik - Experte; `KB10-81232`=Med.-tech. Berufe Radiologie - Fachkraft; `KB10-81233`=Med.-tech. Berufe Radiologie - Spezialist; `KB10-81301`=Gesundheits-, Krankenpflege (oS) - Helfer; `KB10-81302`=Gesundheits-, Krankenpflege (oS) - Fachkraft; `KB10-81313`=Fachkrankenpflege - Spezialist; `KB10-81323`=Fachkinderkrankenpflege - Spezialist; `KB10-81332`=Operationstechnische Assistenz - Fachkraft; `KB10-81333`=Operationstechnische Assistenz - Spezialist; `KB10-81341`=Rettungsdienst - Helfer; `KB10-81342`=Rettungsdienst - Fachkraft; `KB10-81343`=Rettungsdienst - Spezialist; `KB10-81352`=Geburtshilfe, Entbindungspflege - Fachkraft; `KB10-81353`=Geburtshilfe, Entbindungspflege - Spezialist; `KB10-81382`=Gesundheits-, Krankenpflege (ssT) - Fachkraft; `KB10-81383`=Gesundheits-, Krankenpflege (ssT) - Spezialist; `KB10-81393`=Aufsicht - Krankenpflege, Rettungsd., Geburtshilfe; `KB10-81394`=Führung - Krankenpflege, Rettungsd., Geburtshilfe; `KB10-81474`=Zahnärzte, Kieferorthopäden - Experte; `KB10-81490-01`=Humanmedizin - Experte; `KB10-81623`=Klinische Psychologie - Spezialist; `KB10-81690-01`=Psychologische Psychotherapeuten - Experte; `KB10-81712`=Physiotherapie - Fachkraft; … full list in `23621-0002.structure.json`
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `KB10G3` Berufe im Gesundheitswesen (KB2010), 3-Steller (subject_classifying, 16 values): `KB10-624`=Verkauf v. drogerie- u.apoth. Waren, Medizinbedarf; `KB10-732-01`=Verwaltung; `KB10-733-01`=Medien-, Dokumentations- und Informationsdienste; `KB10-811-01`=Arzt- und Praxishilfe; `KB10-812-01`=Medizinisches Laboratorium; `KB10-813`=Gesundheits-,Krankenpflege,Rettungsd.,Geburtshilfe; `KB10-814-01`=Human- und Zahnmedizin; `KB10-816-01`=Psychologie und nicht ärztliche Psychotherapie; `KB10-817`=Nicht ärztliche Therapie und Heilkunde; `KB10-818-01`=Pharmazie; `KB10-821`=Altenpflege; `KB10-822`=Ernährungs- und Gesundheitsberatung, Wellness; `KB10-825`=Medizin-, Orthopädie- und Rehatechnik; `KB10-831-01`=Erziehung, Sozialarbeit, Heilerziehungspflege; `KB10-999`=Andere Berufe; ``=Insgesamt (empty code in CSV)
  - `KB10G4` Berufe im Gesundheitswesen (KB2010), 4-Steller (subject_classifying, 53 values): first 40: `KB10-6241`=Berufe i. Verkauf v.drogerie- u.apothekenübl.Waren; `KB10-6242`=Berufe im Verkauf von Sanitäts- und Medizinbedarf; `KB10-7322`=Verwaltende Berufe im Sozial- und Gesundheitswesen; `KB10-7334`=Berufe in der medizinischen Dokumentation; `KB10-8110`=Medizinische Fachangestellte (oS); `KB10-8111`=Zahnmedizinische Fachangestellte; `KB10-8113`=Orthoptisten; `KB10-8118`=Medizinische Fachangestellte (ssT); `KB10-8121-01`=Medizinisch-technische Berufe im Laboratorium; `KB10-8122`=Med.-technische Berufe in der Funktionsdiagnostik; `KB10-8123-01`=Medizinisch-technische Berufe in der Radiologie; `KB10-8130`=Berufe in der Gesundheits- und Krankenpflege (oS); `KB10-8131`=Berufe in der Fachkrankenpflege; `KB10-8132`=Berufe in der Fachkinderkrankenpflege; `KB10-8133`=Berufe in der operations-/medizintechn. Assistenz; `KB10-8134`=Berufe im Rettungsdienst; `KB10-8135`=Berufe in der Geburtshilfe und Entbindungspflege; `KB10-8138`=Berufe in d. Gesundheits- /Krankenpflege (ssT); `KB10-8139`=Aufsicht, Führung-Krankenpfl.,Rettungsd.,Geburtsh.; `KB10-8147`=Zahnärzte und Kieferorthopäden; `KB10-8149-01`=Humanmedizin - Experte; `KB10-8162`=Berufe in der klinischen Psychologie; `KB10-8169-01`=Psychologische Psychotherapeuten - Experte; `KB10-8171`=Berufe in der Physiotherapie; `KB10-8172`=Berufe in der Ergotherapie; `KB10-8173`=Berufe in der Sprachtherapie; `KB10-8174`=Berufe in der Musik- und Kunsttherapie; `KB10-8175`=Berufe in der Heilkunde und Homöopathie; `KB10-8176`=Berufe in der Diät- und Ernährungstherapie; `KB10-8177`=Podologen; `KB10-8178`=B. in nicht ärztl. Therapie und Heilkunde (ssT); `KB10-8179`=Führungskräfte -Nichtärztl. Therapie u. Heilkunde; `KB10-8182`=Berufe in der pharmazeutisch-technischen Assistenz; `KB10-8188-01`=Berufe in der Pharmazie (ssT); `KB10-8180-01`=Apotheker, Pharmazeuten - Experte; `KB10-8210`=Berufe in der Altenpflege (oS); `KB10-8218`=Berufe in der Altenpflege (ssT); `KB10-8219`=Führungskräfte - Altenpflege; `KB10-8221`=Berufe in der Gesundheitsberatung; `KB10-8222`=Wellnessberufe; … full list in `23621-0002.structure.json`
  - `EINGS1` Einrichtungen (subject_classifying, 21 values): `GESUNDHSTAT024`=Gesundheitsschutz; `GESUNDHSTAT025`=Ambulante Einrichtungen; `GESUNDHSTAT026`=Arztpraxen; `GESUNDHSTAT027`=Zahnarztpraxen; `GESUNDHSTAT028`=Praxen sonstiger medizinischer Berufe; `GESUNDHSTAT029`=Apotheken; `HANDEL-EINZEL`=Einzelhandel; `GESUNDHSTAT031`=Ambulante Pflege; `GESUNDHSTAT033`=Stationäre / teilstationäre Einrichtungen; `EINRICHT01`=Krankenhäuser; `GESUNDHSTAT034`=Vorsorge- / Rehabilitationseinrichtungen; `GESUNDHSTAT035`=Stationäre / teilstationäre Pflege; `GESUNDHSTAT036`=Rettungsdienste; `AFGA21`=Verwaltung; `AFGB468`=Sonstige Einrichtungen; `IND-VORL-01`=Vorleistungsindustrien des Gesundheitswesens; `IND-PHARMA-01`=Pharmazeutische Industrie; `IND-MED-01`=Medizintechnische / augenoptische Industrie; `HANDEL-GROSS-02`=Großhandel / Handelsvermittlung; `LAB-MED-01`=Medizinische / zahnmedizinische Laboratorien; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23621-0006 — Gesundheitspersonal (Vollzeitäquivalente): Deutschland, Jahre, Einrichtungen, Geschlecht

- Files: `23621-0006.csv` (0.20 MB, 819 rows), raw response `23621-0006.ffcsv.zip` (7 kB), `23621-0006.structure.json`, request body `23621-0006.request.json`
- Statistic: 23621 Gesundheitspersonalrechnung; lastChange 2026-11-20T16:24:21.732Z
- Time variable `JAHR`: 2012 … 2024 (13 periods)
- Contents (value_variable_code → unit): `BES022` Gesundheitspersonal (Vollzeitäquivalente) [1000]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `EINGS1` Einrichtungen (subject_classifying, 21 values): `GESUNDHSTAT024`=Gesundheitsschutz; `GESUNDHSTAT025`=Ambulante Einrichtungen; `GESUNDHSTAT026`=Arztpraxen; `GESUNDHSTAT027`=Zahnarztpraxen; `GESUNDHSTAT028`=Praxen sonstiger medizinischer Berufe; `GESUNDHSTAT029`=Apotheken; `HANDEL-EINZEL`=Einzelhandel; `GESUNDHSTAT031`=Ambulante Pflege; `GESUNDHSTAT033`=Stationäre / teilstationäre Einrichtungen; `EINRICHT01`=Krankenhäuser; `GESUNDHSTAT034`=Vorsorge- / Rehabilitationseinrichtungen; `GESUNDHSTAT035`=Stationäre / teilstationäre Pflege; `GESUNDHSTAT036`=Rettungsdienste; `AFGA21`=Verwaltung; `AFGB468`=Sonstige Einrichtungen; `IND-VORL-01`=Vorleistungsindustrien des Gesundheitswesens; `IND-PHARMA-01`=Pharmazeutische Industrie; `IND-MED-01`=Medizintechnische / augenoptische Industrie; `HANDEL-GROSS-02`=Großhandel / Handelsvermittlung; `LAB-MED-01`=Medizinische / zahnmedizinische Laboratorien; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23621-0007 — Gesundheitspersonal (Vollzeitäquivalente): Deutschland, Jahre, Einrichtungen, Geschlecht, Berufe im Gesundheitswesen

- Files: `23621-0007.csv` (47.73 MB, 140049 rows), raw response `23621-0007.ffcsv.zip` (1558 kB), `23621-0007.structure.json`, request body `23621-0007.request.json`
- Statistic: 23621 Gesundheitspersonalrechnung; lastChange 2026-11-20T15:14:05.980Z
- Time variable `JAHR`: 2012 … 2024 (13 periods)
- Contents (value_variable_code → unit): `BES022` Gesundheitspersonal (Vollzeitäquivalente) [1000]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `KB10G5` Berufe im Gesundheitswesen (KB2010), 5-Steller (subject_classifying, 102 values): first 40: `KB10-62412`=Verkauf drogerie-, apotheken. Waren - Fachkraft; `KB10-62422`=Verkauf Sanitäts-, Medizinbedarf - Fachkraft; `KB10-73222`=Verwaltung Sozial-, Gesundheitswesen - Fachkraft; `KB10-73223`=Verwaltung Sozial-, Gesundheitswesen - Spezialist; `KB10-73224`=Verwaltung Sozial-, Gesundheitswesen - Experte; `KB10-73342`=Medizinische Dokumentation - Fachkraft; `KB10-81102`=Medizinische Fachangestellte (oS) - Fachkraft; `KB10-81103`=Medizinische Fachangestellte (oS) - Spezialist; `KB10-81112`=Zahnmedizinische Fachangestellte - Fachkraft; `KB10-81113`=Zahnmedizinische Fachangestellte - Spezialist; `KB10-81132`=Orthoptisten - Fachkraft; `KB10-81182`=Medizinische Fachangestellte (ssT) - Fachkraft; `KB10-81183`=Medizinische Fachangestellte (ssT) - Spezialist; `KB10-81212`=Med.-tech. Berufe Laboratorium - Fachkraft; `KB10-81213`=Med.-tech. Berufe Laboratorium - Spezialist; `KB10-81222`=Med.-tech. Berufe Funktionsdiagnostik - Fachkraft; `KB10-81223`=Med.-tech. Berufe Funktionsdiagnostik - Spezialist; `KB10-81224`=Med.-tech. Berufe Funktionsdiagnostik - Experte; `KB10-81232`=Med.-tech. Berufe Radiologie - Fachkraft; `KB10-81233`=Med.-tech. Berufe Radiologie - Spezialist; `KB10-81301`=Gesundheits-, Krankenpflege (oS) - Helfer; `KB10-81302`=Gesundheits-, Krankenpflege (oS) - Fachkraft; `KB10-81313`=Fachkrankenpflege - Spezialist; `KB10-81323`=Fachkinderkrankenpflege - Spezialist; `KB10-81332`=Operationstechnische Assistenz - Fachkraft; `KB10-81333`=Operationstechnische Assistenz - Spezialist; `KB10-81341`=Rettungsdienst - Helfer; `KB10-81342`=Rettungsdienst - Fachkraft; `KB10-81343`=Rettungsdienst - Spezialist; `KB10-81352`=Geburtshilfe, Entbindungspflege - Fachkraft; `KB10-81353`=Geburtshilfe, Entbindungspflege - Spezialist; `KB10-81382`=Gesundheits-, Krankenpflege (ssT) - Fachkraft; `KB10-81383`=Gesundheits-, Krankenpflege (ssT) - Spezialist; `KB10-81393`=Aufsicht - Krankenpflege, Rettungsd., Geburtshilfe; `KB10-81394`=Führung - Krankenpflege, Rettungsd., Geburtshilfe; `KB10-81474`=Zahnärzte, Kieferorthopäden - Experte; `KB10-81490-01`=Humanmedizin - Experte; `KB10-81623`=Klinische Psychologie - Spezialist; `KB10-81690-01`=Psychologische Psychotherapeuten - Experte; `KB10-81712`=Physiotherapie - Fachkraft; … full list in `23621-0007.structure.json`
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `KB10G3` Berufe im Gesundheitswesen (KB2010), 3-Steller (subject_classifying, 16 values): `KB10-624`=Verkauf v. drogerie- u.apoth. Waren, Medizinbedarf; `KB10-732-01`=Verwaltung; `KB10-733-01`=Medien-, Dokumentations- und Informationsdienste; `KB10-811-01`=Arzt- und Praxishilfe; `KB10-812-01`=Medizinisches Laboratorium; `KB10-813`=Gesundheits-,Krankenpflege,Rettungsd.,Geburtshilfe; `KB10-814-01`=Human- und Zahnmedizin; `KB10-816-01`=Psychologie und nicht ärztliche Psychotherapie; `KB10-817`=Nicht ärztliche Therapie und Heilkunde; `KB10-818-01`=Pharmazie; `KB10-821`=Altenpflege; `KB10-822`=Ernährungs- und Gesundheitsberatung, Wellness; `KB10-825`=Medizin-, Orthopädie- und Rehatechnik; `KB10-831-01`=Erziehung, Sozialarbeit, Heilerziehungspflege; `KB10-999`=Andere Berufe; ``=Insgesamt (empty code in CSV)
  - `KB10G4` Berufe im Gesundheitswesen (KB2010), 4-Steller (subject_classifying, 53 values): first 40: `KB10-6241`=Berufe i. Verkauf v.drogerie- u.apothekenübl.Waren; `KB10-6242`=Berufe im Verkauf von Sanitäts- und Medizinbedarf; `KB10-7322`=Verwaltende Berufe im Sozial- und Gesundheitswesen; `KB10-7334`=Berufe in der medizinischen Dokumentation; `KB10-8110`=Medizinische Fachangestellte (oS); `KB10-8111`=Zahnmedizinische Fachangestellte; `KB10-8113`=Orthoptisten; `KB10-8118`=Medizinische Fachangestellte (ssT); `KB10-8121-01`=Medizinisch-technische Berufe im Laboratorium; `KB10-8122`=Med.-technische Berufe in der Funktionsdiagnostik; `KB10-8123-01`=Medizinisch-technische Berufe in der Radiologie; `KB10-8130`=Berufe in der Gesundheits- und Krankenpflege (oS); `KB10-8131`=Berufe in der Fachkrankenpflege; `KB10-8132`=Berufe in der Fachkinderkrankenpflege; `KB10-8133`=Berufe in der operations-/medizintechn. Assistenz; `KB10-8134`=Berufe im Rettungsdienst; `KB10-8135`=Berufe in der Geburtshilfe und Entbindungspflege; `KB10-8138`=Berufe in d. Gesundheits- /Krankenpflege (ssT); `KB10-8139`=Aufsicht, Führung-Krankenpfl.,Rettungsd.,Geburtsh.; `KB10-8147`=Zahnärzte und Kieferorthopäden; `KB10-8149-01`=Humanmedizin - Experte; `KB10-8162`=Berufe in der klinischen Psychologie; `KB10-8169-01`=Psychologische Psychotherapeuten - Experte; `KB10-8171`=Berufe in der Physiotherapie; `KB10-8172`=Berufe in der Ergotherapie; `KB10-8173`=Berufe in der Sprachtherapie; `KB10-8174`=Berufe in der Musik- und Kunsttherapie; `KB10-8175`=Berufe in der Heilkunde und Homöopathie; `KB10-8176`=Berufe in der Diät- und Ernährungstherapie; `KB10-8177`=Podologen; `KB10-8178`=B. in nicht ärztl. Therapie und Heilkunde (ssT); `KB10-8179`=Führungskräfte -Nichtärztl. Therapie u. Heilkunde; `KB10-8182`=Berufe in der pharmazeutisch-technischen Assistenz; `KB10-8188-01`=Berufe in der Pharmazie (ssT); `KB10-8180-01`=Apotheker, Pharmazeuten - Experte; `KB10-8210`=Berufe in der Altenpflege (oS); `KB10-8218`=Berufe in der Altenpflege (ssT); `KB10-8219`=Führungskräfte - Altenpflege; `KB10-8221`=Berufe in der Gesundheitsberatung; `KB10-8222`=Wellnessberufe; … full list in `23621-0007.structure.json`
  - `EINGS1` Einrichtungen (subject_classifying, 21 values): `GESUNDHSTAT024`=Gesundheitsschutz; `GESUNDHSTAT025`=Ambulante Einrichtungen; `GESUNDHSTAT026`=Arztpraxen; `GESUNDHSTAT027`=Zahnarztpraxen; `GESUNDHSTAT028`=Praxen sonstiger medizinischer Berufe; `GESUNDHSTAT029`=Apotheken; `HANDEL-EINZEL`=Einzelhandel; `GESUNDHSTAT031`=Ambulante Pflege; `GESUNDHSTAT033`=Stationäre / teilstationäre Einrichtungen; `EINRICHT01`=Krankenhäuser; `GESUNDHSTAT034`=Vorsorge- / Rehabilitationseinrichtungen; `GESUNDHSTAT035`=Stationäre / teilstationäre Pflege; `GESUNDHSTAT036`=Rettungsdienste; `AFGA21`=Verwaltung; `AFGB468`=Sonstige Einrichtungen; `IND-VORL-01`=Vorleistungsindustrien des Gesundheitswesens; `IND-PHARMA-01`=Pharmazeutische Industrie; `IND-MED-01`=Medizintechnische / augenoptische Industrie; `HANDEL-GROSS-02`=Großhandel / Handelsvermittlung; `LAB-MED-01`=Medizinische / zahnmedizinische Laboratorien; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23631-0001 — Krankheitskosten, Krankheitskosten je Einwohner: Deutschland, Jahre, Krankheitsdiagnosen (ICD-10)

- Files: `23631-0001.csv` (0.24 MB, 1112 rows), raw response `23631-0001.ffcsv.zip` (14 kB), `23631-0001.structure.json`, request body `23631-0001.request.json`
- Statistic: 23631 Krankheitskostenrechnung; lastChange 2026-11-20T05:12:14.955Z
- Time variable `JAHR`: 2015, 2020, 2023, 2024
- Contents (value_variable_code → unit): `KOS025` Krankheitskosten [Mill. EUR]; `KOS029` Krankheitskosten je Einwohner [EUR]
- Markers: value_q seen = `e`; non-numeric values = `x`; decimal comma in 0 values
- Classifying variables:
  - `ICD10Y` Krankheitsdiagnosen (ICD-10) (subject_classifying, 139 values): first 40: `ICD10-A00-T98`=Alle Krankheiten und Folgen äußerer Ursachen; `ICD10-A00-B99`=Bestimmte infektiöse und parasitäre Krankheiten; `ICD10-A00-A09`=Infektiöse Darmkrankheiten; `ICD10-A15-A19`=Tuberkulose; `ICD10-A30-A49`=Sonstige bakterielle Krankheiten; `ICD10-A80-A89`=Virusinfektionen des Zentralnervensystems; `ICD10-B15-B19`=Virushepatitis; `ICD10-B16`=Akute Virushepatitis B; `ICD10-B18`=Chronische Virushepatitis; `ICD10-B20-B24`=HIV-Krankheit; `ICD10-B35-B49`=Mykosen; `ICD10-C00-D48`=Neubildungen; `ICD10-C00-C97`=Bösartige Neubildungen; `ICD10-C00-C14`=Bösartige Neubildung, Lippe, Mundhöhle, Pharynx; `ICD10-C15-C26`=Bösartige Neubildungen der Verdauungsorgane; `ICD10-C16`=Bösartige Neubildung des Magens; `ICD10-C18`=Bösartige Neubildung des Kolons; `ICD10-C20`=Bösartige Neubildung des Rektums; `ICD10-C25`=Bösartige Neubildung des Pankreas; `ICD10-C30-C39`=BN d. Atmungsorgane u. so. intrathorakaler Organe; `ICD10-C33-C34`=Bösartige Neubildung der Trachea, Bronchien, Lunge; `ICD10-C43-C44`=Melanom und sonstige BN der Haut; `ICD10-C50`=Bösartige Neubildung der Brustdrüse (Mamma); `ICD10-C51-C58`=BN der weiblichen Genitalorgane; `ICD10-C53`=Bösartige Neubildung der Cervix uteri; `ICD10-C60-C63`=BN der männlichen Genitalorgane; `ICD10-C61`=Bösartige Neubildung der Prostata; `ICD10-C64-C68`=Bösartige Neubildungen der Harnorgane; `ICD10-C67`=Bösartige Neubildung der Harnblase; `ICD10-C81-C96`=BN des lymphat., blutbild. und verwandten Gewebes; `ICD10-C91-C95`=Leukämie; `ICD10-D10-D36`=Gutartige Neubildungen; `ICD10-D50-D90`=Krankheiten des Blutes; `ICD10-E00-E90`=Endokrine, Ernährungs- und Stoffwechselkrankheiten; `ICD10-E00-E07`=Krankheiten der Schilddrüse; `ICD10-E10-E14`=Diabetes mellitus; `ICD10-E65-E68`=Adipositas und sonstige Überernährung; `ICD10-F00-F99`=Psychische und Verhaltensstörungen; `ICD10-F00-F09`=Organische, einschl. symptomat. psych. Störungen; `ICD10-F00-F03`=Demenz; … full list in `23631-0001.structure.json`
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23631-0002 — Krankheitskosten, Krankheitskosten je Einwohner: Deutschland, Jahre, Geschlecht, Altersgruppen

- Files: `23631-0002.csv` (0.04 MB, 168 rows), raw response `23631-0002.ffcsv.zip` (2 kB), `23631-0002.structure.json`, request body `23631-0002.request.json`
- Statistic: 23631 Krankheitskostenrechnung; lastChange 2026-11-20T06:17:21.351Z
- Time variable `JAHR`: 2015, 2020, 2023, 2024
- Contents (value_variable_code → unit): `KOS025` Krankheitskosten [Mill. EUR]; `KOS029` Krankheitskosten je Einwohner [EUR]
- Markers: value_q seen = `e`; non-numeric values = `(none)`; decimal comma in 0 values
- Classifying variables:
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `ALT037` Altersgruppen (u15-85m) (subject_classifying, 7 values): `ALT000B15`=unter 15 Jahre; `ALT015B30`=15 bis unter 30 Jahre; `ALT030B45`=30 bis unter 45 Jahre; `ALT045B65`=45 bis unter 65 Jahre; `ALT065B85`=65 bis unter 85 Jahre; `ALT085UM`=85 Jahre und mehr; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23631-0003 — Krankheitskosten: Deutschland, Jahre, Krankheitsdiagnosen (ICD-10), Geschlecht, Altersgruppen

- Files: `23631-0003.csv` (3.47 MB, 11676 rows), raw response `23631-0003.ffcsv.zip` (204 kB), `23631-0003.structure.json`, request body `23631-0003.request.json`
- Statistic: 23631 Krankheitskostenrechnung; lastChange 2026-11-20T08:47:28.403Z
- Time variable `JAHR`: 2015, 2020, 2023, 2024
- Contents (value_variable_code → unit): `KOS025` Krankheitskosten [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `x`; decimal comma in 0 values
- Classifying variables:
  - `ICD10Y` Krankheitsdiagnosen (ICD-10) (subject_classifying, 139 values): first 40: `ICD10-A00-T98`=Alle Krankheiten und Folgen äußerer Ursachen; `ICD10-A00-B99`=Bestimmte infektiöse und parasitäre Krankheiten; `ICD10-A00-A09`=Infektiöse Darmkrankheiten; `ICD10-A15-A19`=Tuberkulose; `ICD10-A30-A49`=Sonstige bakterielle Krankheiten; `ICD10-A80-A89`=Virusinfektionen des Zentralnervensystems; `ICD10-B15-B19`=Virushepatitis; `ICD10-B16`=Akute Virushepatitis B; `ICD10-B18`=Chronische Virushepatitis; `ICD10-B20-B24`=HIV-Krankheit; `ICD10-B35-B49`=Mykosen; `ICD10-C00-D48`=Neubildungen; `ICD10-C00-C97`=Bösartige Neubildungen; `ICD10-C00-C14`=Bösartige Neubildung, Lippe, Mundhöhle, Pharynx; `ICD10-C15-C26`=Bösartige Neubildungen der Verdauungsorgane; `ICD10-C16`=Bösartige Neubildung des Magens; `ICD10-C18`=Bösartige Neubildung des Kolons; `ICD10-C20`=Bösartige Neubildung des Rektums; `ICD10-C25`=Bösartige Neubildung des Pankreas; `ICD10-C30-C39`=BN d. Atmungsorgane u. so. intrathorakaler Organe; `ICD10-C33-C34`=Bösartige Neubildung der Trachea, Bronchien, Lunge; `ICD10-C43-C44`=Melanom und sonstige BN der Haut; `ICD10-C50`=Bösartige Neubildung der Brustdrüse (Mamma); `ICD10-C51-C58`=BN der weiblichen Genitalorgane; `ICD10-C53`=Bösartige Neubildung der Cervix uteri; `ICD10-C60-C63`=BN der männlichen Genitalorgane; `ICD10-C61`=Bösartige Neubildung der Prostata; `ICD10-C64-C68`=Bösartige Neubildungen der Harnorgane; `ICD10-C67`=Bösartige Neubildung der Harnblase; `ICD10-C81-C96`=BN des lymphat., blutbild. und verwandten Gewebes; `ICD10-C91-C95`=Leukämie; `ICD10-D10-D36`=Gutartige Neubildungen; `ICD10-D50-D90`=Krankheiten des Blutes; `ICD10-E00-E90`=Endokrine, Ernährungs- und Stoffwechselkrankheiten; `ICD10-E00-E07`=Krankheiten der Schilddrüse; `ICD10-E10-E14`=Diabetes mellitus; `ICD10-E65-E68`=Adipositas und sonstige Überernährung; `ICD10-F00-F99`=Psychische und Verhaltensstörungen; `ICD10-F00-F09`=Organische, einschl. symptomat. psych. Störungen; `ICD10-F00-F03`=Demenz; … full list in `23631-0003.structure.json`
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `ALT037` Altersgruppen (u15-85m) (subject_classifying, 7 values): `ALT000B15`=unter 15 Jahre; `ALT015B30`=15 bis unter 30 Jahre; `ALT030B45`=30 bis unter 45 Jahre; `ALT045B65`=45 bis unter 65 Jahre; `ALT065B85`=65 bis unter 85 Jahre; `ALT085UM`=85 Jahre und mehr; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23631-0004 — Krankheitskosten: Deutschland, Jahre, Krankheitsdiagnosen (ICD-10), Geschlecht, Einrichtungen

- Files: `23631-0004.csv` (7.78 MB, 26688 rows), raw response `23631-0004.ffcsv.zip` (470 kB), `23631-0004.structure.json`, request body `23631-0004.request.json`
- Statistic: 23631 Krankheitskostenrechnung; lastChange 2026-11-20T12:14:54.210Z
- Time variable `JAHR`: 2015, 2020, 2023, 2024
- Contents (value_variable_code → unit): `KOS025` Krankheitskosten [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `x`; decimal comma in 0 values
- Classifying variables:
  - `ICD10Y` Krankheitsdiagnosen (ICD-10) (subject_classifying, 139 values): first 40: `ICD10-A00-T98`=Alle Krankheiten und Folgen äußerer Ursachen; `ICD10-A00-B99`=Bestimmte infektiöse und parasitäre Krankheiten; `ICD10-A00-A09`=Infektiöse Darmkrankheiten; `ICD10-A15-A19`=Tuberkulose; `ICD10-A30-A49`=Sonstige bakterielle Krankheiten; `ICD10-A80-A89`=Virusinfektionen des Zentralnervensystems; `ICD10-B15-B19`=Virushepatitis; `ICD10-B16`=Akute Virushepatitis B; `ICD10-B18`=Chronische Virushepatitis; `ICD10-B20-B24`=HIV-Krankheit; `ICD10-B35-B49`=Mykosen; `ICD10-C00-D48`=Neubildungen; `ICD10-C00-C97`=Bösartige Neubildungen; `ICD10-C00-C14`=Bösartige Neubildung, Lippe, Mundhöhle, Pharynx; `ICD10-C15-C26`=Bösartige Neubildungen der Verdauungsorgane; `ICD10-C16`=Bösartige Neubildung des Magens; `ICD10-C18`=Bösartige Neubildung des Kolons; `ICD10-C20`=Bösartige Neubildung des Rektums; `ICD10-C25`=Bösartige Neubildung des Pankreas; `ICD10-C30-C39`=BN d. Atmungsorgane u. so. intrathorakaler Organe; `ICD10-C33-C34`=Bösartige Neubildung der Trachea, Bronchien, Lunge; `ICD10-C43-C44`=Melanom und sonstige BN der Haut; `ICD10-C50`=Bösartige Neubildung der Brustdrüse (Mamma); `ICD10-C51-C58`=BN der weiblichen Genitalorgane; `ICD10-C53`=Bösartige Neubildung der Cervix uteri; `ICD10-C60-C63`=BN der männlichen Genitalorgane; `ICD10-C61`=Bösartige Neubildung der Prostata; `ICD10-C64-C68`=Bösartige Neubildungen der Harnorgane; `ICD10-C67`=Bösartige Neubildung der Harnblase; `ICD10-C81-C96`=BN des lymphat., blutbild. und verwandten Gewebes; `ICD10-C91-C95`=Leukämie; `ICD10-D10-D36`=Gutartige Neubildungen; `ICD10-D50-D90`=Krankheiten des Blutes; `ICD10-E00-E90`=Endokrine, Ernährungs- und Stoffwechselkrankheiten; `ICD10-E00-E07`=Krankheiten der Schilddrüse; `ICD10-E10-E14`=Diabetes mellitus; `ICD10-E65-E68`=Adipositas und sonstige Überernährung; `ICD10-F00-F99`=Psychische und Verhaltensstörungen; `ICD10-F00-F09`=Organische, einschl. symptomat. psych. Störungen; `ICD10-F00-F03`=Demenz; … full list in `23631-0004.structure.json`
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `EINGS2` Einrichtungen (subject_classifying, 16 values): `GEINR-1`=Gesundheitsschutz; `GEINR-2`=Ambulante Einrichtungen; `GEINR-21`=Arztpraxen; `GEINR-22`=Zahnarztpraxen; `GEINR-23`=Praxen sonstiger medizinischer Berufe; `GEINR-24`=Apotheken; `GEINR-25`=Gesundheitshandwerk / -einzelhandel; `GEINR-26`=Ambulante Pflege; `GEINR-3`=Stationäre / teilstationäre Einrichtungen; `GEINR-31`=Krankenhäuser; `GEINR-32`=Vorsorge- / Rehabilitationseinrichtungen; `GEINR-33`=Stationäre / teilstationäre Pflege; `GEINR-4`=Rettungsdienste; `GEINR-5`=Private Haushalte; `GEINR-6`=Verwaltung und sonstige Einrichtungen; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland

### 23631-0005 — Krankheitskosten: Deutschland, Jahre, Krankheitsdiagnosen (ICD-10 Kapitel), Geschlecht, Altersgruppen

- Files: `23631-0005.csv` (1.73 MB, 5520 rows), raw response `23631-0005.ffcsv.zip` (57 kB), `23631-0005.structure.json`, request body `23631-0005.request.json`
- Statistic: 23631 Krankheitskostenrechnung; lastChange 2026-11-20T09:30:25.388Z
- Time variable `JAHR`: 2015, 2020, 2023, 2024
- Contents (value_variable_code → unit): `KOS025` Krankheitskosten [Mill. EUR]
- Markers: value_q seen = `e`; non-numeric values = `x`; decimal comma in 0 values
- Classifying variables:
  - `GES` Geschlecht (subject_classifying, 3 values): `GESM`=männlich; `GESW`=weiblich; ``=Insgesamt (empty code in CSV)
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `ALT116` Altersgruppen (u5-90m) (subject_classifying, 20 values): `ALT000B05`=unter 5 Jahre; `ALT005B10`=5 bis unter 10 Jahre; `ALT010B15`=10 bis unter 15 Jahre; `ALT015B20`=15 bis unter 20 Jahre; `ALT020B25`=20 bis unter 25 Jahre; `ALT025B30`=25 bis unter 30 Jahre; `ALT030B35`=30 bis unter 35 Jahre; `ALT035B40`=35 bis unter 40 Jahre; `ALT040B45`=40 bis unter 45 Jahre; `ALT045B50`=45 bis unter 50 Jahre; `ALT050B55`=50 bis unter 55 Jahre; `ALT055B60`=55 bis unter 60 Jahre; `ALT060B65`=60 bis unter 65 Jahre; `ALT065B70`=65 bis unter 70 Jahre; `ALT070B75`=70 bis unter 75 Jahre; `ALT075B80`=75 bis unter 80 Jahre; `ALT080B85`=80 bis unter 85 Jahre; `ALT085B90`=85 bis unter 90 Jahre; `ALT090UM`=90 Jahre und mehr; ``=Insgesamt (empty code in CSV)
  - `ICD10X` Krankheitsdiagnosen (ICD-10 Kapitel) (subject_classifying, 23 values): `ICD10-A00-T98`=Alle Krankheiten und Folgen äußerer Ursachen; `ICD10-A00-B99`=Bestimmte infektiöse und parasitäre Krankheiten; `ICD10-C00-D48`=Neubildungen; `ICD10-D50-D90`=Krankheiten des Blutes; `ICD10-E00-E90`=Endokrine, Ernährungs- und Stoffwechselkrankheiten; `ICD10-F00-F99`=Psychische und Verhaltensstörungen; `ICD10-G00-G99`=Krankheiten des Nervensystems; `ICD10-H00-H59`=Krankheiten des Auges und der Augenanhangsgebilde; `ICD10-H60-H95`=Krankheiten des Ohres und des Warzenfortsatzes; `ICD10-I00-I99`=Krankheiten des Kreislaufsystems; `ICD10-J00-J99`=Krankheiten des Atmungssystems; `ICD10-K00-K93`=Krankheiten des Verdauungssystems; `ICD10-L00-L99`=Krankheiten der Haut und der Unterhaut; `ICD10-M00-M99`=Krankh. d. Muskel-Skelett-Systems u.d.Bindegewebes; `ICD10-N00-N99`=Krankheiten des Urogenitalsystems; `ICD10-O00-O99`=Schwangerschaft, Geburt und Wochenbett; `ICD10-P00-P96`=Best. Zustände mit Ursprung i.d Perinatalperiode; `ICD10-Q00-Q99`=Angeb.Fehlbild.,Deformitäten,Chromosomenanomalien; `ICD10-R00-R99`=Symptome u.abnorme klin. u.Laborbefunde,ao.n.kl.; `ICD10-S00-T98`=Verletzungen und Vergiftungen; `ICD10-Z00-Z99`=Faktoren,die zur Inanspruchn.d.Gesundheitsw.führen; `ICD10-U00-U99`=Schlüsselnummern für besondere Zwecke; ``=Insgesamt (empty code in CSV)

### 61111-0003 — Verbraucherpreisindex: Deutschland, Jahre, Klassifikation der Verwendungszwecke des Individualkonsums (COICOP 2-5-Steller Hierarchie)

- Files: `61111-0003.csv` (3.83 MB, 15435 rows), raw response `61111-0003.ffcsv.zip` (233 kB), `61111-0003.structure.json`, request body `61111-0003.request.json`
- Statistic: 61111 Verbraucherpreisindex für Deutschland; lastChange 2026-11-20T06:06:17.243Z
- Time variable `JAHR`: 1991 … 2025 (35 periods)
- Contents (value_variable_code → unit): `PREIS1` Verbraucherpreisindex [2020=100]
- Markers: value_q seen = `() e`; non-numeric values = `- .`; decimal comma in 8463 values
- Classifying variables:
  - `CC13A2` Verwendungszwecke des Individualkonsums, 2-Steller (subject_classifying, 12 values): `CC13-01`=Nahrungsmittel und alkoholfreie Getränke; `CC13-02`=Alkoholische Getränke und Tabakwaren; `CC13-03`=Bekleidung und Schuhe; `CC13-04`=Wohnung, Wasser, Strom, Gas und andere Brennstoffe; `CC13-05`=Möbel, Leuchten, Geräte u.a. Haushaltszubehör; `CC13-06`=Gesundheit; `CC13-07`=Verkehr; `CC13-08`=Post und Telekommunikation; `CC13-09`=Freizeit, Unterhaltung und Kultur; `CC13-10`=Bildungswesen; `CC13-11`=Gaststätten- und Beherbergungsdienstleistungen; `CC13-12`=Andere Waren und Dienstleistungen
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `CC13A5` Verwendungszwecke des Individualkonsums, 5-Steller (subject_classifying, 275 values): first 40: `CC13-01111`=Reis, einschließlich Reiszubereitungen; `CC13-01112`=Mehl und andere Getreideerzeugnisse; `CC13-01113`=Brot und Brötchen; `CC13-01114`=Andere Backwaren; `CC13-01115`=Pizza, Quiches oder Ähnliches; `CC13-01116`=Teigwaren; `CC13-01117`=Frühstückszubereitungen; `CC13-01118`=Andere Getreideprodukte; `CC13-01121`=Rind- und Kalbfleisch; `CC13-01122`=Schweinefleisch; `CC13-01123`=Lamm- und Schaffleisch, Ziegenfleisch; `CC13-01124`=Geflügelfleisch; `CC13-01125`=Andere Fleischprodukte; `CC13-01126`=Leber oder andere Innereien; `CC13-01127`=Fleisch- und Wurstwaren; `CC13-01128`=Anderes Fleisch, verarbeitet und zubereitet; `CC13-01131`=Fische und Fischfilets, frisch oder gekühlt; `CC13-01132`=Fische und Fischfilets, tiefgefroren; `CC13-01133`=Meeresfrüchte, frisch oder gekühlt; `CC13-01134`=Tiefgefrorene Meeresfrüchte; `CC13-01135`=Fisch, getrocknet, geräuchert oder gesalzen; `CC13-01136`=Konserven und andere Zubereitungen von Fisch; `CC13-01141`=Vollmilch; `CC13-01142`=Teilentrahmte Milch; `CC13-01143`=Kondensierte Milch; `CC13-01144`=Joghurt; `CC13-01145`=Käse und Quark; `CC13-01146`=Andere Milchprodukte; `CC13-01147`=Eier; `CC13-01151`=Butter; `CC13-01152`=Margarine oder Pflanzenfett; `CC13-01153`=Olivenöl; `CC13-01154`=Sonnenblumenöl, Rapsöl oder Ähnliches; `CC13-01155`=Schmalz oder anderes tierisches Speisefett; `CC13-01161`=Obst, frisch oder gekühlt; `CC13-01162`=Tiefgefrorenes Obst; `CC13-01163`=Trockenobst, Nüsse und Ähnliches; `CC13-01164`=Obstkonserven; `CC13-01171`=Gemüse (ohne Kartoffeln), frisch oder gekühlt; `CC13-01172`=Gemüse (ohne Kartoffeln), tiefgefroren; … full list in `61111-0003.structure.json`
  - `CC13A4` Verwendungszwecke des Individualkonsums, 4-Steller (subject_classifying, 110 values): first 40: `CC13-0111`=Brot und Getreideerzeugnisse; `CC13-0112`=Fleisch und Fleischwaren; `CC13-0113`=Fisch, Fischwaren und Meeresfrüchte; `CC13-0114`=Molkereiprodukte und Eier; `CC13-0115`=Speisefette und Speiseöle; `CC13-0116`=Obst; `CC13-0117`=Gemüse; `CC13-0118`=Zucker, Marmelade, Honig und andere Süßwaren; `CC13-0119`=Nahrungsmittel, a.n.g.; `CC13-0121`=Kaffee, Tee und Kakao; `CC13-0122`=Mineralwasser, Limonaden und Säfte; `CC13-0211`=Spirituosen; `CC13-0212`=Wein; `CC13-0213`=Bier; `CC13-0220`=Tabakwaren; `CC13-0311`=Bekleidungsstoffe; `CC13-0312`=Bekleidungsartikel; `CC13-0313`=Andere Bekleidungsartikel und Bekleidungszubehör; `CC13-0314`=Chem. Reinigung u.a. Dienstl. für Bekleidung; `CC13-0321`=Schuhe und Schuhzubehör; `CC13-0322`=Reparatur von Schuhen; `CC13-0411`=Tatsächliche Nettokaltmiete; `CC13-0412`=Andere Mieten; `CC13-0421`=Unterstellte Nettokaltmiete; `CC13-0431`=Erzeugnisse für Instandhaltung u. Rep. der Wohnung; `CC13-0432`=Dienstl. für Instandhaltung u. Rep. der Wohnung; `CC13-0441`=Wasserversorgung; `CC13-0442`=Müllabfuhr; `CC13-0443`=Abwasserentsorgung; `CC13-0444`=Andere Dienstleistungen für die Wohnung, a.n.g.; `CC13-0451`=Strom; `CC13-0452`=Gas, einschließlich Betriebskosten; `CC13-0453`=Heizöl, einschließlich Betriebskosten; `CC13-0454`=Feste Brennstoffe; `CC13-0455`=Fernwärme u.A.; `CC13-0511`=Möbel und Leuchten; `CC13-0512`=Teppiche und andere elastische Bodenbeläge; `CC13-0513`=Reparatur v. Möbeln, Leuchten, elast. Bodenbelägen; `CC13-0520`=Heimtextilien; `CC13-0531`=Elektrische und andere Haushaltsgroßgeräte; … full list in `61111-0003.structure.json`
  - `CC13A3` Verwendungszwecke des Individualkonsums, 3-Steller (subject_classifying, 44 values): first 40: `CC13-011`=Nahrungsmittel; `CC13-012`=Alkoholfreie Getränke; `CC13-021`=Alkoholische Getränke; `CC13-022`=Tabakwaren; `CC13-031`=Bekleidung; `CC13-032`=Schuhe; `CC13-041`=Tatsächliche Wohnungsmiete; `CC13-042`=Unterstellte Nettokaltmiete; `CC13-043`=Instandhaltung und Reparatur von Wohnung/Wohnhaus; `CC13-044`=Wasserversorgung u.a. Dienstl. für die Wohnung; `CC13-045`=Strom, Gas und andere Brennstoffe; `CC13-051`=Möbel, Leuchten, Teppiche und andere Bodenbeläge; `CC13-052`=Heimtextilien; `CC13-053`=Haushaltsgeräte; `CC13-054`=Glaswaren, Tafelgeschirr und andere Gebrauchsgüter; `CC13-055`=Werkzeuge und Geräte für Haus und Garten; `CC13-056`=Waren u. Dienstleistungen für die Haushaltsführung; `CC13-061`=Medizinische Erzeugnisse, Geräte und Ausrüstungen; `CC13-062`=Ambulante Gesundheitsdienstleistungen; `CC13-063`=Stationäre Gesundheitsdienstleistungen; `CC13-071`=Kauf von Fahrzeugen; `CC13-072`=Waren und Dienstleistungen für Fahrzeuge; `CC13-073`=Personen- und Güterbeförderung; `CC13-081`=Brief- und Paketdienstleistungen; `CC13-082`=Telefone und andere Geräte für die Kommunikation; `CC13-083`=Telekommunikationsdienstleistungen; `CC13-091`=Audio-, Foto-, IT-Geräte und Zubehör; `CC13-092`=Andere Gebrauchsgüter für Freizeit und Kultur; `CC13-093`=Andere Güter für Freizeit und Garten, Haustiere; `CC13-094`=Freizeit- und Kulturdienstleistungen; `CC13-095`=Druckerzeugnisse, Schreib- und Zeichenwaren; `CC13-096`=Pauschalreisen; `CC13-101`=Bildungsdienstl. des Elementar- und Primarbereichs; `CC13-102`=Bildungsdienstleistungen des Sekundarbereichs; `CC13-104`=Bildungsdienstleistungen des Tertiärbereichs; `CC13-105`=Bildungsdienstl. nicht einstufbarer Einrichtungen; `CC13-111`=Gaststättendienstleistungen; `CC13-112`=Übernachtungen; `CC13-121`=Körperpflege; `CC13-123`=Persönliche Gebrauchsgegenstände, a.n.g.; … full list in `61111-0003.structure.json`

### 61111-0004 — Verbraucherpreisindex: Deutschland, Monate, Klassifikation der Verwendungszwecke des Individualkonsums (COICOP 2-5-Steller Hierarchie)

- Files: `61111-0004.csv` (52.64 MB, 190512 rows), raw response `61111-0004.ffcsv.zip` (3254 kB), `61111-0004.structure.json`, request body `61111-0004.request.json`
- Statistic: 61111 Verbraucherpreisindex für Deutschland; lastChange 2026-11-20T05:25:24.048Z
- Time variable `JAHR`: 1991 … 2026 (36 periods)
- Contents (value_variable_code → unit): `PREIS1` Verbraucherpreisindex [2020=100]
- Markers: value_q seen = `e ()`; non-numeric values = `- ... .`; decimal comma in 105946 values
- Classifying variables:
  - `CC13A2` Verwendungszwecke des Individualkonsums, 2-Steller (subject_classifying, 12 values): `CC13-01`=Nahrungsmittel und alkoholfreie Getränke; `CC13-02`=Alkoholische Getränke und Tabakwaren; `CC13-03`=Bekleidung und Schuhe; `CC13-04`=Wohnung, Wasser, Strom, Gas und andere Brennstoffe; `CC13-05`=Möbel, Leuchten, Geräte u.a. Haushaltszubehör; `CC13-06`=Gesundheit; `CC13-07`=Verkehr; `CC13-08`=Post und Telekommunikation; `CC13-09`=Freizeit, Unterhaltung und Kultur; `CC13-10`=Bildungswesen; `CC13-11`=Gaststätten- und Beherbergungsdienstleistungen; `CC13-12`=Andere Waren und Dienstleistungen
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `CC13A5` Verwendungszwecke des Individualkonsums, 5-Steller (subject_classifying, 275 values): first 40: `CC13-01111`=Reis, einschließlich Reiszubereitungen; `CC13-01112`=Mehl und andere Getreideerzeugnisse; `CC13-01113`=Brot und Brötchen; `CC13-01114`=Andere Backwaren; `CC13-01115`=Pizza, Quiches oder Ähnliches; `CC13-01116`=Teigwaren; `CC13-01117`=Frühstückszubereitungen; `CC13-01118`=Andere Getreideprodukte; `CC13-01121`=Rind- und Kalbfleisch; `CC13-01122`=Schweinefleisch; `CC13-01123`=Lamm- und Schaffleisch, Ziegenfleisch; `CC13-01124`=Geflügelfleisch; `CC13-01125`=Andere Fleischprodukte; `CC13-01126`=Leber oder andere Innereien; `CC13-01127`=Fleisch- und Wurstwaren; `CC13-01128`=Anderes Fleisch, verarbeitet und zubereitet; `CC13-01131`=Fische und Fischfilets, frisch oder gekühlt; `CC13-01132`=Fische und Fischfilets, tiefgefroren; `CC13-01133`=Meeresfrüchte, frisch oder gekühlt; `CC13-01134`=Tiefgefrorene Meeresfrüchte; `CC13-01135`=Fisch, getrocknet, geräuchert oder gesalzen; `CC13-01136`=Konserven und andere Zubereitungen von Fisch; `CC13-01141`=Vollmilch; `CC13-01142`=Teilentrahmte Milch; `CC13-01143`=Kondensierte Milch; `CC13-01144`=Joghurt; `CC13-01145`=Käse und Quark; `CC13-01146`=Andere Milchprodukte; `CC13-01147`=Eier; `CC13-01151`=Butter; `CC13-01152`=Margarine oder Pflanzenfett; `CC13-01153`=Olivenöl; `CC13-01154`=Sonnenblumenöl, Rapsöl oder Ähnliches; `CC13-01155`=Schmalz oder anderes tierisches Speisefett; `CC13-01161`=Obst, frisch oder gekühlt; `CC13-01162`=Tiefgefrorenes Obst; `CC13-01163`=Trockenobst, Nüsse und Ähnliches; `CC13-01164`=Obstkonserven; `CC13-01171`=Gemüse (ohne Kartoffeln), frisch oder gekühlt; `CC13-01172`=Gemüse (ohne Kartoffeln), tiefgefroren; … full list in `61111-0004.structure.json`
  - `CC13A4` Verwendungszwecke des Individualkonsums, 4-Steller (subject_classifying, 110 values): first 40: `CC13-0111`=Brot und Getreideerzeugnisse; `CC13-0112`=Fleisch und Fleischwaren; `CC13-0113`=Fisch, Fischwaren und Meeresfrüchte; `CC13-0114`=Molkereiprodukte und Eier; `CC13-0115`=Speisefette und Speiseöle; `CC13-0116`=Obst; `CC13-0117`=Gemüse; `CC13-0118`=Zucker, Marmelade, Honig und andere Süßwaren; `CC13-0119`=Nahrungsmittel, a.n.g.; `CC13-0121`=Kaffee, Tee und Kakao; `CC13-0122`=Mineralwasser, Limonaden und Säfte; `CC13-0211`=Spirituosen; `CC13-0212`=Wein; `CC13-0213`=Bier; `CC13-0220`=Tabakwaren; `CC13-0311`=Bekleidungsstoffe; `CC13-0312`=Bekleidungsartikel; `CC13-0313`=Andere Bekleidungsartikel und Bekleidungszubehör; `CC13-0314`=Chem. Reinigung u.a. Dienstl. für Bekleidung; `CC13-0321`=Schuhe und Schuhzubehör; `CC13-0322`=Reparatur von Schuhen; `CC13-0411`=Tatsächliche Nettokaltmiete; `CC13-0412`=Andere Mieten; `CC13-0421`=Unterstellte Nettokaltmiete; `CC13-0431`=Erzeugnisse für Instandhaltung u. Rep. der Wohnung; `CC13-0432`=Dienstl. für Instandhaltung u. Rep. der Wohnung; `CC13-0441`=Wasserversorgung; `CC13-0442`=Müllabfuhr; `CC13-0443`=Abwasserentsorgung; `CC13-0444`=Andere Dienstleistungen für die Wohnung, a.n.g.; `CC13-0451`=Strom; `CC13-0452`=Gas, einschließlich Betriebskosten; `CC13-0453`=Heizöl, einschließlich Betriebskosten; `CC13-0454`=Feste Brennstoffe; `CC13-0455`=Fernwärme u.A.; `CC13-0511`=Möbel und Leuchten; `CC13-0512`=Teppiche und andere elastische Bodenbeläge; `CC13-0513`=Reparatur v. Möbeln, Leuchten, elast. Bodenbelägen; `CC13-0520`=Heimtextilien; `CC13-0531`=Elektrische und andere Haushaltsgroßgeräte; … full list in `61111-0004.structure.json`
  - `CC13A3` Verwendungszwecke des Individualkonsums, 3-Steller (subject_classifying, 44 values): first 40: `CC13-011`=Nahrungsmittel; `CC13-012`=Alkoholfreie Getränke; `CC13-021`=Alkoholische Getränke; `CC13-022`=Tabakwaren; `CC13-031`=Bekleidung; `CC13-032`=Schuhe; `CC13-041`=Tatsächliche Wohnungsmiete; `CC13-042`=Unterstellte Nettokaltmiete; `CC13-043`=Instandhaltung und Reparatur von Wohnung/Wohnhaus; `CC13-044`=Wasserversorgung u.a. Dienstl. für die Wohnung; `CC13-045`=Strom, Gas und andere Brennstoffe; `CC13-051`=Möbel, Leuchten, Teppiche und andere Bodenbeläge; `CC13-052`=Heimtextilien; `CC13-053`=Haushaltsgeräte; `CC13-054`=Glaswaren, Tafelgeschirr und andere Gebrauchsgüter; `CC13-055`=Werkzeuge und Geräte für Haus und Garten; `CC13-056`=Waren u. Dienstleistungen für die Haushaltsführung; `CC13-061`=Medizinische Erzeugnisse, Geräte und Ausrüstungen; `CC13-062`=Ambulante Gesundheitsdienstleistungen; `CC13-063`=Stationäre Gesundheitsdienstleistungen; `CC13-071`=Kauf von Fahrzeugen; `CC13-072`=Waren und Dienstleistungen für Fahrzeuge; `CC13-073`=Personen- und Güterbeförderung; `CC13-081`=Brief- und Paketdienstleistungen; `CC13-082`=Telefone und andere Geräte für die Kommunikation; `CC13-083`=Telekommunikationsdienstleistungen; `CC13-091`=Audio-, Foto-, IT-Geräte und Zubehör; `CC13-092`=Andere Gebrauchsgüter für Freizeit und Kultur; `CC13-093`=Andere Güter für Freizeit und Garten, Haustiere; `CC13-094`=Freizeit- und Kulturdienstleistungen; `CC13-095`=Druckerzeugnisse, Schreib- und Zeichenwaren; `CC13-096`=Pauschalreisen; `CC13-101`=Bildungsdienstl. des Elementar- und Primarbereichs; `CC13-102`=Bildungsdienstleistungen des Sekundarbereichs; `CC13-104`=Bildungsdienstleistungen des Tertiärbereichs; `CC13-105`=Bildungsdienstl. nicht einstufbarer Einrichtungen; `CC13-111`=Gaststättendienstleistungen; `CC13-112`=Übernachtungen; `CC13-121`=Körperpflege; `CC13-123`=Persönliche Gebrauchsgegenstände, a.n.g.; … full list in `61111-0004.structure.json`

### 81000-0001 — VGR des Bundes - Bruttowertschöpfung, Bruttoinlandsprodukt (nominal/preisbereinigt): Deutschland, Jahre

- Files: `81000-0001.csv` (0.26 MB, 980 rows), raw response `81000-0001.ffcsv.zip` (8 kB), `81000-0001.structure.json`, request body `81000-0001.request.json`
- Statistic: 81000 Volkswirtschaftliche Gesamtrechnungen des Bundes; lastChange 2026-11-20T05:06:58.291Z
- Time variable `JAHR`: 1991 … 2025 (35 periods)
- Contents (value_variable_code → unit): `BIP004` Bruttoinlandsprodukt je Einwohner [jew. ME]; `BIP005` Bruttoinlandsprodukt (Veränderung in %) [Prozent]; `BWS001` Bruttowertschöpfung [jew. ME]; `STR006` Gütersteuern abzügl. Gütersubventionen [jew. ME]; `STR020` Gütersteuern [jew. ME]; `SUB003` Gütersubventionen [jew. ME]; `VGR014` Bruttoinlandsprodukt [jew. ME]
- Markers: value_q seen = `p e`; non-numeric values = `-`; decimal comma in 626 values
- Classifying variables:
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `VGRPB5` Preisbasis (jeweilige Preise / preisbereinigt) (subject_classifying, 4 values): `VGRJPM`=in jeweiligen Preisen (Mrd. EUR); `VGRPKM`=preisbereinigt, Kettenindex (2020=100); `VGRPVK`=preisbereinigt, verkettete Volumenang. (Mrd. EUR); `VGRPVU`=preisbereinigt, unverkettete Volumenang.(Mrd. EUR)

### 81000-0201 — VGR des Bundes - Konsumausgaben der privaten Haushalte (nominal/preisbereinigt): Deutschland, Jahre, Verwendungszwecke

- Files: `81000-0201.csv` (3.38 MB, 9520 rows), raw response `81000-0201.ffcsv.zip` (143 kB), `81000-0201.structure.json`, request body `81000-0201.request.json`
- Statistic: 81000 Volkswirtschaftliche Gesamtrechnungen des Bundes; lastChange 2026-11-20T06:27:14.493Z
- Time variable `JAHR`: 1991 … 2025 (35 periods)
- Contents (value_variable_code → unit): `VGR026` Konsumausgaben der privaten Haushalte [jew. ME]
- Markers: value_q seen = `p e`; non-numeric values = `-`; decimal comma in 9452 values
- Classifying variables:
  - `SE21V2` Verwendungszwecke der VGR (subject_classifying, 68 values): first 40: `SEA21-01`=Nahrungsmittel und alkoholfreie Getränke; `SEA21-011`=Nahrungsmittel; `SEA21-012`=Alkoholfreie Getränke; `SEA21-02`=Alkoholische Getränke, Tabakwaren und Drogen; `SEA21-021`=Alkoholische Getränke; `SEA21-023-024`=Tabakwaren und Drogen; `SEA21-03`=Bekleidung und Schuhe; `SEA21-031`=Bekleidung (einschließlich Reparatur); `SEA21-032`=Schuhe (einschließlich Reparatur); `SEA21-04`=Wohnung, Wasser, Strom, Gas und andere Brennstoffe; `SEA21-041`=Tatsächliche Mietzahlungen; `SEA21-042`=Unterstellte Mietzahlungen; `SEA21-043`=Instandhaltung, Reparatur u.Sicherheit d.Wohnungen; `SEA21-044`=Wasserversorgung u.a. Dienstl. für die Wohnung; `SEA21-045`=Strom, Gas und andere Brennstoffe; `SEA21-0451`=Strom; `SEA21-0452`=Gas; `SEA21-0453`=Flüssige Brennstoffe (ohne Kraftstoffe); `SEA21-05`=Einrichtungsgegenstände (Möbel), Hausrat,Instandh.; `SEA21-051`=Möbel, Einrichtungsgegenstände und lose Teppiche; `SEA21-052`=Heimtextilien; `SEA21-053`=Haushaltsgeräte; `SEA21-054`=Glaswaren,Geschirr u.a.Gebrauchsgüter f.d.Haushalt; `SEA21-055`=Werkzeuge und Geräte für Haus und Garten; `SEA21-056`=Waren und Dienstleistungen für den Haushalt; `SEA21-06`=Gesundheit; `SEA21-061`=Arzneimittel und Gesundheitsprodukte; `SEA21-062`=Ambulante Gesundheitsdienstleistungen; `SEA21-063`=Stationäre Gesundheitsdienstleistungen; `SEA21-064`=Andere Dienstleistungen für die Gesundheit; `SEA21-07`=Verkehr; `SEA21-071`=Kauf von Fahrzeugen; `SEA21-0711`=Personenkraftwagen; `SEA21-072`=Waren und Dienstleistungen für Fahrzeuge; `SEA21-0722`=Kraft- und Schmierstoffe für Privatfahrzeuge; `SEA21-073`=Personenbeförderungsdienstleistungen; `SEA21-074`=Transportdienstleistungen für Waren; `SEA21-08`=Information und Kommunikation; `SEA21-081`=Geräte der Informations- und Kommunikationstechnik; `SEA21-082`=Software (ohne Spiele); … full list in `81000-0201.structure.json`
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `VGRPB5` Preisbasis (jeweilige Preise / preisbereinigt) (subject_classifying, 4 values): `VGRJPM`=in jeweiligen Preisen (Mrd. EUR); `VGRPKM`=preisbereinigt, Kettenindex (2020=100); `VGRPVK`=preisbereinigt, verkettete Volumenang. (Mrd. EUR); `VGRPVU`=preisbereinigt, unverkettete Volumenang.(Mrd. EUR)

### 81000-0305 — VGR des Bundes - Sozialleistungen des Staates (Verbrauchskonzept): Deutschland, Jahre, Staatliche Sozialleistungsarten

- Files: `81000-0305.csv` (0.41 MB, 1645 rows), raw response `81000-0305.ffcsv.zip` (19 kB), `81000-0305.structure.json`, request body `81000-0305.request.json`
- Statistic: 81000 Volkswirtschaftliche Gesamtrechnungen des Bundes; lastChange 2026-11-21T00:17:28.916Z
- Time variable `JAHR`: 1991 … 2025 (35 periods)
- Contents (value_variable_code → unit): `LST007` Sozialleistungen des Staates [Mrd. EUR]
- Markers: value_q seen = `p e`; non-numeric values = `(none)`; decimal comma in 1645 values
- Classifying variables:
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland
  - `VGRSSA` Staatliche Sozialleistungsarten (subject_classifying, 47 values): first 40: `VGR-SSA-1`=Monetäre Sozialleistung.an inländ.priv.Haushalte; `VGR-SSA-11`=Geldleistung.d.Sozialversicherung(oh.Pension.u.a.); `VGR-SSA-111`=Geldleistungen der Deutschen Rentenversicherung; `VGR-SSA-114`=Geldleistungen d.landwirtschaftlichen Alterskassen; `VGR-SSA-115`=Geldleistungen d.gesetzlichen Krankenversicherung; `VGR-SSA-116`=Geldleistungen der gesetzlichen Pflegeversicherung; `VGR-SSA-117`=Geldleistungen der gesetzlichen Unfallversicherung; `VGR-SSA-118`=Geldleistungen der Arbeitslosenversicherung; `VGR-SSA-12`=Sonstige Sozialleistungen der Arbeitgeber; `VGR-SSA-121`=Pensionen (einschl.Beihilfen u.ä.für Pensionäre); `VGR-SSA-1211`=Gebietskörperschaften; `VGR-SSA-1212`=Sozialversicherung; `VGR-SSA-122`=Beihilfen u.ä.für Arbeitnehmer des Staates; `VGR-SSA-1221`=Gebietskörperschaften; `VGR-SSA-1222`=Sozialversicherung; `VGR-SSA-13`=Sonstige soziale Geldleistungen; `VGR-SSA-131`=Versorgung der Kriegsopfer; `VGR-SSA-132`=Geldleistungen der Arbeitslosenhilfe; `VGR-SSA-133`=Geldleistungen d.Sozialhilfe u.Kriegsopferfürsorge; `VGR-SSA-134`=Gesetzliches Kindergeld; `VGR-SSA-135`=Ausbildungsbeihilfen; `VGR-SSA-136`=Wohngeld; `VGR-SSA-137`=Übrige soziale Geldleistungen; `VGR-SSA-2`=Monetäre Sozialleistungen an die übrige Welt; `VGR-SSA-21`=Geldleistungen der Sozialversicherung; `VGR-SSA-22`=Sonstige Sozialleistungen der Arbeitgeber; `VGR-SSA-23`=Sonstige soziale Geldleistungen; `VGR-SSA-3`=Soziale Sachtransfers; `VGR-SSA-31`=Soziale Sachleistungen; `VGR-SSA-311`=Soziale Sachleistungen der Sozialversicherung; `VGR-SSA-3111`=Arztleistungen; `VGR-SSA-3112`=Zahnarztleistungen; `VGR-SSA-3113`=Medikamente; `VGR-SSA-3114`=Heil- und Hilfsmittel; `VGR-SSA-3115`=Krankenhausleistungen; `VGR-SSA-3116`=Unterbringung in Heimen u.ä.; `VGR-SSA-3117`=Kuren u.ä.; `VGR-SSA-3118`=Übrige soziale Sachleistungen d.Sozialversicherung; `VGR-SSA-312`=Soziale Sachleistungen der Gebietskörperschaften; `VGR-SSA-3121`=Sozialhilfe; … full list in `81000-0305.structure.json`

### 81000-0402 — VGR des Bundes - Einnahmen und Ausgaben der Sozialversicherung: Deutschland, Jahre, Sozialversicherungszweige, Einnahme- und Ausgabearten

- Files: `81000-0402.csv` (0.61 MB, 1960 rows), raw response `81000-0402.ffcsv.zip` (21 kB), `81000-0402.structure.json`, request body `81000-0402.request.json`
- Statistic: 81000 Volkswirtschaftliche Gesamtrechnungen des Bundes; lastChange 2026-11-20T05:25:52.998Z
- Time variable `JAHR`: 1991 … 2025 (35 periods)
- Contents (value_variable_code → unit): `VGR044` Staatliche Einnahmen und Ausgaben [Mrd. EUR]
- Markers: value_q seen = `p e`; non-numeric values = `(none)`; decimal comma in 1960 values
- Classifying variables:
  - `SOZVZ1` Sozialversicherungszweige (subject_classifying, 7 values): `VSISOZIAL01`=Sozialversicherung; `VSIRENTEARB01`=Deutsche Rentenversicherung; `VSILANDW01`=Landwirtschaftliche Alterskassen; `VSIKRANKGES01`=Gesetzliche Krankenversicherung; `VSIPFLEGEGES01`=Gesetzliche Pflegeversicherung; `VSIUNFALLGES01`=Gesetzliche Unfallversicherung; `VSIARBLOS01`=Arbeitslosenversicherung
  - `VGREA1` Einnahme- und Ausgabearten (subject_classifying, 8 values): `VGR-EA1`=Einnahmen; `VGR-EA11`=Tatsächliche Sozialbeiträge; `VGR-EA12`=Transfers vom Staat; `VGR-EA2`=Ausgaben; `VGR-EA21`=Monetäre Sozialleistungen; `VGR-EA22`=Transfers an den Staat; `VGR-EA23`=Soziale Sachleistungen; `VGR-EA3`=Finanzierungssaldo
  - `DINSG` Deutschland insgesamt (region_classifying, 1 values): `DG`=Deutschland



## Kostenstruktur der Arztpraxen (tab „Hausärzte“): Statistischer Bericht, not GENESIS

Fetched 2026-12-04. GENESIS 52571-0001 … -0008 („Kostenstrukturstatistik im medizinischen Bereich“) hold only the
years 2003 and 2007 (checked with `fetch_genesis.py`, files not kept). The current results are the annual XLSX reports
„Statistischer Bericht – Kostenstrukturstatistik im medizinischen Bereich“ (successor of Fachserie 2 Reihe 1.6.1, last
for 2019), page https://www.destatis.de/DE/Themen/Branchen-Unternehmen/Dienstleistungen/Publikationen/_publikationen-innen-kostenstruktur-medizinischer-Bereich.html

```sh
pipeline/fetch/destatis/fetch_kostenstruktur.sh      # -> .cache/raw/destatis/kostenstruktur/kostenstruktur-med-bereich-<year>.xlsx
                                                     #    + kostenstruktur_long.csv (kostenstruktur_to_csv.py)
```

* Berichtsjahre 2022, 2023, 2024 (Artikelnummer 2020161<yy>7005; report 2024 published 2026). Each report has layout
  sheets and machine-readable sheets `csv-52571-*`; the converter reads only the latter: the per-practice tables by
  Fachgebiet (rows „insgesamt“ / „insgesamt“) and the time comparison (Einnahmen, Aufwendungen, Reinertrag je Praxis
  in 1 000 €: 2015, 2019, 2021–2024). `/` (Zahlenwert nicht sicher genug) → empty. Sheet numbers differ between the
  reports (2022: Aufwendungen in csv-52571-08, 2024 in -09), so columns are found by name.
* Fachgebiet „Allgemeinmedizin“ (2022: „Praxen für Allgemeinmedizin“); the Fachgebiet tables cover practices without
  fachübergreifende Berufsausübungsgemeinschaften and MVZ; comparison row „Arztpraxen ohne fachübergreifende BAG und MVZ“.
* Published per practice: Einnahmen (1 000 €) and their shares (Kassenabrechnung, Privatabrechnung, sonstige
  selbstständige Tätigkeit: „/“ for Allgemeinmedizin); Aufwendungen by type and Reinertrag in % of Einnahmen; tätige
  Personen; hochgerechnete Praxen and Inhaber. `build_hausaerzte.sql` turns the shares into 1 000 € (share × Einnahmen,
  marked `derived`); „Sonstige (Rest)“ and „Übrige Aufwendungen“ are remainders. Checks: Einnahmen = Aufwendungen +
  Reinertrag (±2, rounding); Aufwandsarten + Reinertrag = 100 % (±0,5). 2024 Allgemeinmedizin: Einnahmen 583,
  Aufwendungen 310, Reinertrag 273 Tsd. € je Praxis; 25 242 Praxen, 34 178 Inhaber. (2023 shows the same number of
  Praxen as 2022, 23 467, as published.)
* Reinertrag = Einnahmen − Aufwendungen of the whole practice, before taxes, the owners' pension and health insurance;
  not the income of one doctor (1,35 owners per practice in 2024).
* **Licence:** Impressum of every report: „© Statistisches Bundesamt (Destatis), 2026. Vervielfältigung und Verbreitung,
  auch auszugsweise, mit Quellenangabe gestattet.“ Attribution: „Quelle: Statistisches Bundesamt (Destatis),
  Statistischer Bericht Kostenstrukturstatistik im medizinischen Bereich <Jahr>“.
