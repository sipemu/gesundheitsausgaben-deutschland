# Regional (Bundesland) health expenditure – Gesundheitsökonomische Gesamtrechnungen der Länder (AG GGRdL)

## Source
- Publisher: Arbeitsgruppe Gesundheitsökonomische Gesamtrechnungen der Länder (AG GGRdL) of the statistical offices of the
  Länder (lead: Statistisches Landesamt Baden-Württemberg); results page
  https://www.statistikportal.de/de/ggrdl/ergebnisse/gesundheitsausgabenrechnung (the old statistik-bw.de/GGRdL URL now
  redirects to the StaLa BW homepage).
- Time series: Regionaldatenbank Deutschland, https://www.regionalstatistik.de, Statistik 881xx (tables `88111-Z-*`, `88112-Z-*`).
  Berechnungsstand April 2026; latest reference year **2024** (2025 expected spring 2027).
- Concept: Gesundheitsausgabenrechnung (GAR) der Länder, consistent with the Destatis GAR (SHA-compatible but national
  definition: incl. investment, excl. Einkommensleistungen, which are shown "nachrichtlich"). Per-capita values use
  average population based on Zensus 2022.
- Licence: statistikportal.de Impressum: "Die Vervielfältigung und Verbreitung, auch auszugsweise, ist mit Quellenangabe gestattet."
  The statistical offices generally publish under Datenlizenz Deutschland – Namensnennung 2.0 (dl-de/by-2-0) – not
  explicitly verified for the Regionaldatenbank page. Credit: "© Statistische Ämter des Bundes und der Länder, AG GGRdL, Regionaldatenbank Deutschland, 2026".

## Files
| file | content |
|---|---|
| `GAR_Eckzahlen_2026_BJ2024.xlsx` | Eckzahlen 2024 per Land: total (Mio. €), change vs. previous year, € per inhabitant, % of GDP |
| `GAR_Karte_2024.pdf` | map of per-capita spending 2024 |
| `rdb_88111-Z-01.csv` | GAR der Länder 2008–2024: total (T€), per inhabitant (€), Länder share, % GDP, Einkommensleistungen |
| `rdb_88111-Z-02.csv` | same by **Ausgabenträger** (8 + total: Öffentliche Haushalte, GKV, SPV, GRV, GUV, PKV, Arbeitgeber, private Haushalte/POoE) – total, per inhabitant, share |
| `rdb_88112-Z-01.csv` | GKV insured persons per Land 2013–2024 (absolute, per 100 inhabitants) |
| `rdb_88112-Z-02.csv` | **GKV** spending per Land by Leistungsart (7 Hauptgruppen) 2013–2024: total, **€ per insured**, share |
| `rdb_88112-Z-03.csv` | same with 18 Untergruppen (Arzneimittel, Hilfsmittel, ärztl. Grundleistungen, …); also repeats the Hauptgruppen |
| `rdb_*.utf8.csv` | UTF-8 copies (iconv) used by the SQL |
| `fetch_regionalstatistik.sh`, `build_regional_tidy.sql` | fetch + tidy scripts |
| **`ggrdl_laender_tidy.csv`** | all five Regionaldatenbank tables stacked (30,464 rows) |

Commands (sequential):
```sh
curl -sfL -A "Mozilla/5.0" "https://www.statistikportal.de/sites/default/files/2026-11/GAR_Eckzahlen_2026_BJ2024.xlsx" -o GAR_Eckzahlen_2026_BJ2024.xlsx
curl -sfL -A "Mozilla/5.0" "https://www.statistikportal.de/sites/default/files/2026-11/GAR_Karte_2024.pdf" -o GAR_Karte_2024.pdf
for c in 88111-Z-01 88111-Z-02 88112-Z-01 88112-Z-02 88112-Z-03; do
  for t in 1 2 3; do ./fetch_regionalstatistik.sh $c rdb_$c.csv && [ -s rdb_$c.csv ] && break; sleep 2; done; done
for f in rdb_*.csv; do iconv -f latin1 -t utf8 $f > ${f%.csv}.utf8.csv; done
duckdb < build_regional_tidy.sql
```

## `ggrdl_laender_tidy.csv`
`rdb_table, statistics_code, jahr, land_code (GENESIS 01–16, DG), land, iso_3166_2 (DE-SH … DE-TH, DE), merkmal_code, merkmal, dim2_code, dim2_value_code, dim2_value, einheit (Tsd. EUR | EUR | Prozent | Anzahl), value_raw, wert`

Quirks
- The GENESIS REST webservice (`/genesisws/rest/2020/...`) requires a registered account (GAST is rejected), so
  `fetch_regionalstatistik.sh` replays the anonymous web UI (table list → table → "Werteabruf" → download `option=ffcsv`).
  The server randomly answers the table-list URL with the start page (sticky per session) – the script retries with a fresh session.
- Raw ffcsv: `;`-separated, **ISO-8859-1**, decimal comma; `-` = "nichts vorhanden" → `wert = 0`.
- `88112-Z-03` contains the Hauptgruppen (dim2_code `GSLST01`) and the GKV total (`GSLSATR`) in addition to the Untergruppen (`GSLST02`) –
  filter by `dim2_code` to avoid double counting. `88112-Z-02` is a subset of `88112-Z-03`.
- 88112 refers to the Land of residence of the insured (GKV only); 88111 to the Land as a whole (all Ausgabenträger).
- Öffentliche Haushalte per head roughly halves 2022 → 2023 (end of pandemic spending): DE 609 → 318 €.

## Headline 2024
- Health expenditure per inhabitant: Germany 6,444 € (538.2 bn €, 12.4 % of GDP). **Highest: Brandenburg 7,000 €**, then
  Mecklenburg-Vorpommern 6,830 €, Sachsen-Anhalt 6,819 €, Berlin 6,654 €; lowest Bremen 5,415 €, Baden-Württemberg 6,120 €.
  % of GDP highest in Sachsen-Anhalt (18.4 %), lowest Hamburg (7.2 %).
- GKV spending per insured: Brandenburg 4,465 €, Sachsen-Anhalt 4,432 €, MV 4,411 € (top three).
- Öffentliche Haushalte per inhabitant 2024: DE 314 €, highest Hamburg 439 €, Berlin 389 €.

## Not obtained
- BAS Risikostrukturausgleich data by Land: BAS publishes RSA results only at national/Kassen level (no open per-Land
  spending file); the GKV-per-insured series above (GGRdL 88112) covers that need.
- Kreis level: GGRdL publishes Länder only.
