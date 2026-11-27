# Länder – Krankenhausinvestitionsförderung (KHG-Fördermittel)

## Source
- Publisher: Deutsche Krankenhausgesellschaft (DKG), "Bestandsaufnahme zur Krankenhausplanung und
  Investitionsfinanzierung in den Bundesländern 2025" (published 2026‑01‑09, PDF, 5.2 MB, ~190 pages).
  Underlying data: survey of the Arbeitsgruppe für Krankenhauswesen der AOLG (Länder health ministries),
  i.e. the Länder **Haushaltsansätze** (budget appropriations, not Ist) for § 9 KHG funding.
- URL: https://www.dkgev.de/fileadmin/Mediapool/1_DKG/1.7_Presse/1.7.1_Pressemitteilungen/2026/DKG_Bestandsaufnahme_2025.pdf
  (landing page: https://www.dkgev.de/themen/finanzierung-leistungskataloge/investitionsfinanzierung/investitionsfoerderung-der-krankenhaeuser/)
- **Licence: not open.** DKG Impressum: copyright with DKG; reproduction/use in other publications only with prior
  permission. The numbers themselves are Länder budget figures (AOLG survey); for a public dashboard either ask DKG
  for permission or cite as "Quelle: DKG Bestandsaufnahme 2025 auf Basis AOLG-Umfrage" and check with DKG.

Fetch / extract:
```sh
curl -sfL -A "Mozilla/5.0" "https://www.dkgev.de/fileadmin/Mediapool/1_DKG/1.7_Presse/1.7.1_Pressemitteilungen/2026/DKG_Bestandsaufnahme_2025.pdf" -o DKG_Bestandsaufnahme_2025.pdf
python3 extract_dkg.py     # needs pdftotext (poppler) -> dkg_khg_foerdermittel_laender.csv
```

## `dkg_khg_foerdermittel_laender.csv` (425 rows)
`measure, land, iso_3166_2, period, unit, value, note, source`
- `measure`: `khg_foerdermittel_gesamt` (Tabelle 14), `khg_einzelfoerderung` (Tabelle 16, § 9 Abs. 1/2 KHG),
  `khg_pauschalfoerderung` (Tabelle 17, § 9 Abs. 3 KHG).
- `period`: `2019`…`2024`, plus averages `avg_1991_2024`, `avg_2012_2024` (Tab. 14) / `avg_1994_2024`, `avg_2010_2024` (Tab. 16/17),
  and `real_change_vs_1991_pct` (Tab. 14, unit `pct`). Values in **Mio. € nominal**.
- 16 Länder + `Deutschland` (`DE`); ISO 3166-2 codes DE-BW … DE-TH.
- `value` empty with note "'-' in source": Land does not report Einzel/Pauschal separately
  (Berlin since 2015, Brandenburg since 2013, Hessen since 2016 use an Investitionspauschale; their totals are only in Tab. 14).

## Quirks
- Columns are assigned by character position calibrated on the Deutschland row (pdftotext -layout); Land names that wrap
  over two lines ("Baden-Württem-/berg") are re-joined. Sums of the Länder equal the Deutschland row for every year and
  measure except **Tab. 14, 2022** (Länder sum 3,477.5 vs. Deutschland 3,426.4): Saarland 2022 is printed as 98.60 while its
  Einzel+Pauschal = 47.50 – a source inconsistency (likely a one-off), kept as published.
- From 2023 Berlin/Brandenburg/Hessen show amounts under Einzelförderung (Tab. 16) equal to their totals, Hessen 390 M€ under
  Pauschal – as printed.
- The long series 1991–2024 per Land (Tab. 18–20, appendix pp. 118–123) and the per-bed / per-inhabitant charts (Abb. 33, 36)
  are embedded as images – not extracted. Per-capita values can be computed with population (e.g. from GGRdL or Destatis 12411).
- No 2025/2026 values yet: the next Bestandsaufnahme (with 2025 appropriations) is expected around Jan 2027.
  DKG estimates a "bestandserhaltender Investitionsbedarf" of 6.91 bn € for 2025 (6.52 bn € for 2023, vs. 3.89 bn € KHG funding 2023 → gap ≈ 41 %).
- Not covered: university hospitals, Strukturfonds/Transformationsfonds Länder co-financing, Krankenhauszukunftsfonds (Tab. 1/2 in the PDF give KHZF/Strukturfonds Länder shares, not extracted).

## Headline (Mio. €, Fördermittel gesamt)
| Land | 2023 | 2024 |
|---|---|---|
| Nordrhein-Westfalen (DE-NW) | 782.4 | 872.4 |
| Bayern (DE-BY) | 643.4 | 800.0 |
| Baden-Württemberg (DE-BW) | 452.1 | 452.1 |
| Hessen (DE-HE) | 438.8 | 448.8 |
| Niedersachsen (DE-NI) | 362.6 | 382.2 |
| Deutschland | 3,882.1 | 4,242.1 |

KHG funding in 2024 was 0.09 % of GDP, down from 0.23 % in 1991 (DKG); in real terms −39.5 % vs. 1991.

## Not obtained: Länder budgets by function "Gesundheit"
Destatis' Jahresrechnungsstatistik (Ausgaben der Länder nach Aufgabenbereichen, GENESIS 71xxx) needs a registered GENESIS
account for API/CSV access, and the Regionaldatenbank has no Länder-by-function table. As a substitute, the GGRdL table
`88111-Z-02` (see `../regional/`) gives health expenditure of **"Öffentliche Haushalte"** per Land (2008–2024).
