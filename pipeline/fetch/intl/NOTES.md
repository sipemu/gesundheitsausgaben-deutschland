# International comparison – Eurostat SHA, OECD SHA, life expectancy

## 1. Eurostat – System of Health Accounts (SHA 2011)
- Publisher: Eurostat. Datasets `hlth_sha11_hf` (by financing scheme) and `hlth_sha11_hc` (by function), last update 2026‑11‑04;
  `demo_mlexpec` (life expectancy, last update 2026‑11‑13).
- API: SDMX 2.1 REST, `https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/<dataset>/<key>?format=SDMX-CSV&startPeriod=...&compressed=false`
- Licence: Eurostat copyright notice – free re-use (incl. commercial) with acknowledgement of the source
  (Commission Decision 2011/833/EU; Commission content under CC BY 4.0). Credit: "Source: Eurostat (hlth_sha11_hf, hlth_sha11_hc)".

Commands (sequential):
```sh
curl -sfL "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/hlth_sha11_hf/?format=SDMX-CSV&startPeriod=2010&compressed=false" -o eurostat_hlth_sha11_hf.csv
# unfiltered hc request gets queued (async SOAP answer) -> filter units:
curl -sfL "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/hlth_sha11_hc/A.PC_GDP+PC_CHE+PPS_HAB+EUR_HAB+MIO_EUR..?format=SDMX-CSV&startPeriod=2012&compressed=false" -o eurostat_hlth_sha11_hc.csv
curl -sfL "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/demo_mlexpec/A.YR.T+F+M.Y_LT1+Y65.?format=SDMX-CSV&startPeriod=2010&compressed=false" -o eurostat_demo_mlexpec.csv
for c in ICHA11_HF ICHA11_HC GEO UNIT; do
  curl -sfL "https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/codelist/ESTAT/$c/latest?format=TSV&lang=en" -o eurostat_codelist_$c.tsv; sleep 1; done
duckdb < build_eurostat_tidy.sql      # -> eurostat_sha_tidy.csv
```

| file | rows | content |
|---|---|---|
| `eurostat_hlth_sha11_hf.csv` | 88,304 | raw SDMX-CSV: `freq, unit, icha11_hf, geo, TIME_PERIOD, OBS_VALUE, OBS_FLAG, CONF_STATUS`; 2010–2025, all 14 units (MIO_EUR, PC_GDP, PC_CHE, EUR_HAB, PPS_HAB, MIO_PPS, MIO_NAC, NAC_HAB, KP10/KP15 constant-price variants) |
| `eurostat_hlth_sha11_hc.csv` | 91,920 | raw; units PC_GDP, PC_CHE, PPS_HAB, EUR_HAB, MIO_EUR; 2012–2025 |
| `eurostat_demo_mlexpec.csv` | 4,167 | life expectancy (years) at birth (`Y_LT1`) and 65 (`Y65`), sex T/F/M, 2010–2024/25 |
| `eurostat_codelist_*.tsv` | | code → English label (tab-separated, CRLF) |
| **`eurostat_sha_tidy.csv`** | 180,224 | both SHA datasets stacked + labels: `dataset, unit, unit_label, dim (financing_scheme|function), code, code_label, geo, geo_label, year, value, flag` |

Key codes: financing `TOT_HF` total, `HF1` government/compulsory (`HF11` government, `HF121` social health insurance, `HF122` compulsory private), `HF2` voluntary, `HF3` out-of-pocket.
Function `TOT_HC` CHE, `HC1_2` curative+rehab, `HC3` long-term care (health), `HC4` ancillary, `HC5`/`HC51` medical goods/pharma, `HC6` prevention, `HC7` governance & administration.

Quirks
- Only *current* health expenditure (CHE, excl. capital formation HK).
- Coverage of the latest year is uneven: 2025 values (PC_GDP, MIO_EUR, PC_CHE) exist for 17 countries (AT CH CZ DE DK EE FR HU IE IS IT LT LU NL PT SE SI); per-inhabitant units (PPS_HAB, EUR_HAB) end 2024; Norway only up to 2022; Belgium/EU27 aggregate end 2024. `OBS_FLAG` values present: `p` provisional, `b` break in series, `d` definition differs.
- `hlth_sha11_hc` unfiltered requests are answered asynchronously (queued SOAP message) – always filter the key.
- DuckDB: read the tidy CSV directly (labels force-quoted; otherwise the sniffer misdetects quoting because the first 20k rows have no quotes).

## 2. OECD Health Statistics – SHA (dataflow `OECD.ELS.HD,DSD_SHA@DF_SHA,1.1`)
- Publisher: OECD, Health expenditure and financing. Licence **CC BY 4.0** (OECD data since 2024). Credit: "OECD (2026), Health expenditure and financing, OECD Data Explorer".
- Key order (12 dims): `REF_AREA.FREQ.MEASURE.UNIT_MEASURE.FINANCING_SCHEME.FINANCING_SCHEME_REV.FUNCTION.MODE_PROVISION.PROVIDER.FACTOR_PROVISION.ASSET_TYPE.PRICE_BASE`.
```sh
C="DEU+USA+FRA+CHE+NLD+SWE+GBR+JPN+AUT+DNK"; B="https://sdmx.oecd.org/public/rest/data/OECD.ELS.HD,DSD_SHA@DF_SHA,1.1"
curl -sfL "$B/$C.A.EXP_HEALTH.PT_B1GQ+USD_PPP_PS+EUR_PPP_PS+PT_EXP_HLTH..._T._T._T...?startPeriod=2000&format=csvfilewithlabels" -o oecd_sha_peers.csv
curl -sfL "$B/$C.A.EXP_HEALTH.PT_B1GQ+USD_PPP_PS+PT_EXP_HLTH._T...._T....?startPeriod=2010&format=csvfilewithlabels" -o oecd_sha_peers_function.csv
curl -sfL "$B/.A.EXP_HEALTH.PT_B1GQ+USD_PPP_PS+EUR_PPP_PS._T.._T._T._T...?startPeriod=2000&format=csvfilewithlabels" -o oecd_sha_all_totals.csv
curl -sfL "https://sdmx.oecd.org/public/rest/data/OECD.ELS.HD,DSD_HEALTH_STAT@DF_LE,1.1/.A.LFEXP.Y.Y0+Y65.........?startPeriod=2000&format=csvfilewithlabels" -o oecd_life_expectancy.csv
```
| file | rows | content |
|---|---|---|
| `oecd_sha_peers.csv` | 17,028 | 10 peers, 2000–2025, by financing scheme (function = total), units % GDP, USD PPP per capita, EUR PPP per capita, % of CHE; current (`PRICE_BASE=V`) and constant (`Q`) prices |
| `oecd_sha_peers_function.csv` | 25,162 | 10 peers, 2010–2025, by function (41 codes incl. HC1–HC7, HCRI1 total pharma) and mode of provision (inpatient HBEDT, outpatient HBOUT, day, home) – financing = total |
| `oecd_sha_all_totals.csv` | 6,913 | all 60 reporting areas (OECD members, partners, aggregates), totals only, 2000–2025 |
| `oecd_life_expectancy.csv` | 5,927 | life expectancy at birth/65, total/female/male, 2000–2025 (most countries up to 2024) |

Columns: code + label pairs (`REF_AREA, Reference area, …, TIME_PERIOD, OBS_VALUE, OBS_STATUS, UNIT_MULT …`).
Quirks
- `OBS_STATUS`: `P` provisional (2025 for European countries – OECD's preliminary estimates), `E` estimated (USA, JPN 2025), `B` break.
- Filter `PRICE_BASE in ('V','_Z')` for current prices; `PT_B1GQ` and `PT_EXP_HLTH` have `PRICE_BASE=_Z`.
- Wrong number of key parts → HTTP 403 "Not enough key values"; impossible combinations → 404 `NoResultsFound`.

## Headline numbers
OECD, current health expenditure (provisional 2025 for European countries):

| | % GDP 2023 | % GDP 2024 | % GDP 2025P | USD PPP/cap 2024 | USD PPP/cap 2025P | LE at birth 2024 |
|---|---|---|---|---|---|---|
| USA | 16.9 | 17.2 | 17.6 (E) | 14,823 | 15,843 (E) | 79.0 |
| **DEU** | 11.6 | 12.2 | **12.7** | 9,584 | **10,116** | **81.2** |
| AUT | 11.2 | 11.7 | 11.9 | 8,851 | 9,082 | 82.1 |
| CHE | 11.2 | 11.4 | 11.6 | 9,927 | 10,634 | 84.2 |
| FRA | 11.3 | 11.3 | 11.5 | 7,433 | 7,593 | 83.0 |
| GBR | 10.8 | 11.1 | 11.4 | 7,008 | 7,328 | 81.3 |
| SWE | 11.2 | 11.2 | 10.9 | 7,906 | 7,819 | 83.8 |
| NLD | 10.0 | 10.1 | 10.2 | 8,696 | 8,966 | 81.9 |
| JPN | 10.8 | 10.4 | 10.3 (E) | 5,968 | 5,966 (E) | 84.1 |
| DNK | 9.6 | 9.6 | 9.6 | 7,401 | 7,580 | 82.0 |

Eurostat 2024: DE 12.21 % GDP, 5,791 PPS per inhabitant – highest in the EU (EU27 10.16 %, 4,075 PPS; CH 6,232 PPS). 2025: DE 12.73 % GDP.
Function mix 2023 (Eurostat, % of CHE), DE vs EU27: curative/rehab 46.8 vs 53.1; long-term care 21.3 vs 17.0; medical goods 18.1 vs 17.4 (pharma 13.8 vs 13.3); prevention 4.4 vs 3.6; administration 4.4 vs 3.6.

## 3. OECD Health Statistics – physicians by categories (general practitioners)
- Dataflow `OECD.ELS.HD,DSD_HEALTH_EMP_REAC@DF_PHYS_CAT,1.1` („Physicians by categories“), fetched 2026‑12‑04.
  Licence **CC BY 4.0**. Credit: "OECD (2026), Physicians by categories, OECD Data Explorer".
- Key order (9 dims): `REF_AREA.MEASURE.UNIT_MEASURE.AGE.SEX.HEALTH_PROF.WORKER_STATUS.HEALTH_PROF_ACTIVITY_STATUS.PRICE_BASE`
  (found with `curl ".../rest/dataflow/OECD.ELS.HD/DSD_HEALTH_EMP_REAC@DF_PHYS_CAT/latest?references=all"`; the content
  constraint lists MEASURE `HSE` only, AGE/SEX/WORKER_STATUS/ACTIVITY/PRICE_BASE `_Z`).
```sh
curl -sfL "https://sdmx.oecd.org/public/rest/data/OECD.ELS.HD,DSD_HEALTH_EMP_REAC@DF_PHYS_CAT,1.1/.HSE.PS+10P3HB+PT_WR_PRF_HLTH._Z._Z..._Z._Z?startPeriod=2010&format=csvfilewithlabels" -o oecd_gp.csv
```
| file | rows | content |
|---|---|---|
| `oecd_gp.csv` | 21,505 | 55 countries, 2010–2025, all 11 `HEALTH_PROF` categories × units `PS` (persons), `10P3HB` (per 1 000 inhabitants), `PT_WR_PRF_HLTH` (% of all physicians) |
| `oecd_hs2025_dsm_physicians_by_categories.pdf` | 61 p. | OECD Health Statistics 2025, Definitions, Sources and Methods, „Physicians by categories“ (https://stats.oecd.org/wbos/fileview2.aspx?IDFile=9381619e-e1a0-4700-9449-4f6c1f6d6e5d) |

Codes: `EMPLGENE` Generalist medical practitioners (ISCO 2211) = `EMPLGENP` General practitioners + `EMPLOTGP` Other
generalist (non-specialist) medical practitioners; `EMPLSPMP` specialists (2212; incl. `EMPLSPEC` medical group, `EMPLSURG`,
`EMPLPEDI`, `EMPLGYNE`, `EMPLPSYS`, `EMPLOTSP`); `EMPLOTPH` doctors n.f.d. (2210).

Quirks / caveats
- Rows with empty `OBS_VALUE` exist (series codes without data) – filter `OBS_VALUE is not null`.
- No OECD aggregate in this dataflow. Any „OECD average“ is our own unweighted mean over the 38 member countries with a value.
  2024: `EMPLGENE` per 1 000 – mean 1.09, median 1.08 (35 members; JPN, SVK, USA missing); `EMPLGENP` per 1 000 – mean 0.82,
  median 0.77 (33 members); `EMPLGENP` % of physicians – mean 22.5, median 20.2. (Own calculation, not an OECD figure.)
- `OBS_STATUS`: `B` break, `E` estimated, `P` provisional – many countries carry breaks; cross-country comparisons are rough.
- **Germany definition** (DSM PDF p. 21–22): source BÄK Ärztestatistik with a *special calculation by Destatis*;
  residents (Ärzte in Weiterbildung) are *estimated* per specialty from BÄK Tabelle 9 (Anerkennungen) and minimum training
  periods, series fully revised in 2018. „General practitioners“ = Fachärzte für Allgemeinmedizin + physicians *without
  specialty working in the ambulatory sector* + „Praktischer Arzt“, plus residents in general practice. „Other generalists“
  = physicians without specialty in hospitals. **Hausärztlich tätige Internisten are not GPs here** (they are in the
  medical group of specialists), so the OECD GP figure is neither the KBV Hausarzt count (BAR) nor BÄK „Allgemeinmedizin“.
  The person count is fractional (DEU 2024 `EMPLGENP` = 63 780.5) because of that estimation.
- Germany 2024: GP 0.76 per 1 000 (16.06 % of physicians; 63 780.5 persons); generalists 1.08 per 1 000 (22.78 %).
  2015: GP 57 721 persons. Peers 2024 GP per 1 000: BEL 1.22, FRA 0.95, NLD 0.94, ESP 0.93, NOR 0.93, DNK 0.88, GBR 0.82,
  AUT 0.73, ITA 0.63, SWE 0.60 (CHE only generalists).
