# GKV / SPV / PKV finance raw data: notes

Fetched 2026-11-27 with sequential `curl` requests (about 1 s apart). This folder holds the raw files
(subfolders), the tidy CSVs at the top level and the scripts in `scripts/` that turn the raw files into the CSVs.
Every CSV loads in `duckdb` with no options (`select * from 'x.csv'`); the `konto` column is inferred as VARCHAR,
so leading zeros are kept.

Rebuild order (run from this folder):

```
python3 scripts/kv45_xlsx_to_long.py                       # -> kv45_konten_long_xlsx.csv
python3 scripts/kv45_pdf_to_long.py kv45_konten_long_pdf.csv kv45/KV45_1_Quartal_2023_bf.pdf kv45/KV45_1_2_Quartal_2023.pdf \
        kv45/1.-3_Quartal_2023_HP.pdf kv45/KV45_1.-4._Quartal_2023.pdf kv45/KV45_1_Quartal_2024.pdf \
        kv45/KV45_1_2_Quartal_2024_Internet.pdf kv45/KV45_1_3_Quartal_2024_Internet.pdf
python3 scripts/kv45_pdf_to_long.py kj1_konten_long.csv kj1/KJ1_2023_Internet.pdf kj1/KJ1_2024_Internetauftritt.pdf kj1/KJ1_2025_bf.pdf
duckdb -c ".read scripts/build_kv45.sql"                   # -> kv45_konten_long.csv, kv45_leistungsbereiche.csv, kv45_eckdaten_kassenart.csv
python3 scripts/bmg_anlage_to_long.py                      # -> bmg_finanzentwicklung_anlagen.csv
python3 scripts/schaetztableau_to_csv.py schaetzerkreis/20261015_Schaetztableau_2026_2027.pdf schaetzerkreis_2026_tableau.csv
python3 scripts/krankenkassenliste_to_csv.py <pdf> <csv>   # once per snapshot, then union (see zusatzbeitrag_kassen.csv)
python3 scripts/km1_to_long.py                             # -> km1_mitglieder_versicherte_long.csv
python3 scripts/spv_finanzen_to_long.py                    # -> spv_finanzentwicklung_jahre.csv
python3 scripts/spv_empfaenger_to_long.py                  # -> spv_empfaenger_*.csv, spv_antraege.csv (section 5a)
python3 scripts/pkv_export_to_long.py                      # -> pkv_versicherungsleistungen.csv
python3 scripts/gamsi_to_csv.py gamsi/Bundesbericht_GAmSi_202608.pdf gamsi_bund_2026-01_bis_08.csv
```

Python dependencies: `openpyxl` and `pdfplumber` (installed with `pip install --user`), plus `pdftotext` (poppler).

---

## Licences and terms of use (checked 2026-11-27)

* **BMG (bundesgesundheitsministerium.de)**: KV45, KJ1, KM1/KM6, SPV finance and the press releases with
  their annexes. No open-data licence (no dl-de/CC). The Impressum ("Veröffentlichungsregeln") says:
  > "Es ist grundsätzlich möglich, kostenlos aus Publikationen und Veröffentlichungen des Ministeriums unverändert
  > und im Sachzusammenhang zu zitieren, soweit eine korrekte Zitierweise und Quellenangabe sichergestellt ist. Die
  > Abdruckgenehmigung enthält nicht etwaige zusätzlich erforderliche Genehmigung auf Grund von Nutzungsrechten Dritter."

  Images are excluded. In practice you may reuse the numbers with attribution ("Quelle: Bundesministerium für
  Gesundheit, Statistik KV45 / KJ1 / KM1, Stand …"). Do not alter the published values; show derived figures as
  derived.
* **BAS (bundesamtsozialesicherung.de)**: the Schätzerkreis files. The Impressum is restrictive:
  > "Texte, Informationen usw. einschließlich der zur Verfügung gestellten Downloads unterliegen dem Urheberrecht. …
  > Das Herunterladen und Ausdrucken dieser Dokumente ist nur für den persönlichen Gebrauch gestattet. Alle darüber
  > hinaus gehenden Verwendungen, insbesondere die kommerzielle Nutzung und Verbreitung, sind grundsätzlich nicht
  > gestattet und bedürfen der vorherigen schriftlichen Genehmigung durch das Bundesamt für Soziale Sicherung."

  Individual figures (facts) cited with attribution are normally fine. Do not republish the PDFs themselves.
  For a public dashboard, either cite the numbers with a source link or ask BAS (presse@bas.bund.de).
* **GKV-Spitzenverband**: the Kassenliste, the GAmSi reports, the Kennzahlen booklet and the press releases. I found
  no explicit licence; the Impressum URL I tried did not return content. The Kassenliste is published because the law
  requires it (§ 242 Abs. 5 SGB V: "laufend aktualisierte Übersicht"). Treat it as attribution-only and avoid
  republishing the PDFs.
* **PKV-Verband**: the Zahlenportal and the Rechenschaftsbericht. The Zahlenportal says it "stellt … der breiten
  Öffentlichkeit umfangreiches … Datenmaterial … zur Verfügung" and offers XLSX/CSV export for "Weiterverarbeitung".
  The only "Nutzungsbedingungen" are a data-protection consent for registered accounts; no reuse licence is stated.
  Treat it as attribution-only ("Quelle: PKV-Verband, PKV-Zahlenportal").
* **Wayback Machine**: the older Kassenliste PDFs are archive.org copies of the GKV-SV PDF. The content belongs to
  GKV-SV.

---

## 1. KV45: quarterly provisional results of the GKV (BMG)

Source page: https://www.bundesgesundheitsministerium.de/themen/krankenversicherung/zahlen-und-fakten-zur-krankenversicherung/finanzergebnisse
Files: `https://www.bundesgesundheitsministerium.de/fileadmin/Dateien/3_Downloads/Statistiken/GKV/Finanzergebnisse/<file>`

| file (kv45/) | period (cumulative) | format | Stand |
|---|---|---|---|
| KV45_1_Quartal_2023_bf.pdf | 1. Q 2023 | PDF | 24.07.2023 |
| KV45_1_2_Quartal_2023.pdf | 1.–2. Q 2023 | PDF | 19.09.2023 |
| 1.-3_Quartal_2023_HP.pdf | 1.–3. Q 2023 | PDF | 22.02.2024 |
| KV45_1.-4._Quartal_2023.pdf | 1.–4. Q 2023 | PDF | 14.03.2024 |
| KV45_1_Quartal_2024.pdf | 1. Q 2024 | PDF | 25.06.2024 |
| KV45_1_2_Quartal_2024_Internet.pdf | 1.–2. Q 2024 | PDF | 16.09.2024 |
| KV45_1_3_Quartal_2024_Internet.pdf | 1.–3. Q 2024 | PDF | 06.12.2024 |
| KV45_1-4._Quartal_2024.xlsx (+ _Internet.pdf) | 1.–4. Q 2024 | xlsx + PDF | 25.03.2025 |
| KV45_1._Quartal_2025_Internet.xlsx (+pdf) | 1. Q 2025 | xlsx + PDF | 08.07.2025 |
| KV45_1.-2._Quartal_2025_Internet.xlsx (+pdf) | 1.–2. Q 2025 | xlsx + PDF | 12.09.2025 |
| KV45_1.-3._Quartal_2025_Internet.xlsx (+pdf) | 1.–3. Q 2025 | xlsx + PDF | 20.01.2026 |
| KV45_1.-4._Quartal_2025_Internet.xlsx (+pdf) | 1.–4. Q 2025 | xlsx + PDF | 26.03.2026 |
| KV45_1._Quartal_2026_Internet.xlsx (+pdf) | 1. Q 2026 | xlsx + PDF | 20.07.2026 |
| KV45_1.-2.Quartal_2026_Internet.xlsx (+pdf) | 1.–2. Q 2026 | xlsx + PDF | 28.09.2026 |

**Not yet published:** 1.–3. Quartal 2026. The H1-2026 press release says "Die Finanzergebnisse für das 1.-3.
Quartal 2026 werden Ende November vorliegen". I re-checked on 2026-11-27 and it was not out yet. The 2025
equivalent came out on 05.12.2025.

**Structure** (xlsx and PDF are the same tables):

* Sheet 1 "Gliederung": cover page with the Stand date.
* Sheet 2 "Volumen": one row per account (Kontenart, 5-digit `konto` such as 04000) plus "Summe …" rows that have no
  konto (Leistungsbereich totals "nach Abgrenzung § 305b SGB V"). Unit column `Z€` = EUR (exact, 2 decimals);
  `I` = persons (Mitglieder/Versicherte). Columns: `BAS` (= Gesundheitsfonds, administered by the Bundesamt für
  Soziale Sicherung), `BUND` (= all Krankenkassen together), `AOK`, `BKK`, `IKK`, `LKK`, `KBS` (Knappschaft), `VDEK`
  (Ersatzkassen). The balance sheet comes first (00xxx–01xxx), then revenue (02xxx–03xxx), spending (04xxx–07xxx)
  and memo items (09xxx: Saldo 09980, Mitglieder 09981, Versicherte 09983, Pflegepersonalkosten 09630,
  Krankenhaus-Rechnungszuschläge 09989 …).
* Sheet 3: EUR je Versicherten (no BAS column).
* Sheet 4: Veränderungsrate je Versicherten zum Vorjahreszeitraum, in %.

**Quirks**

* All periods are **cumulative** (1, 1–2, 1–3, 1–4). The figures are provisional, and each later release revises
  the earlier quarters.
* The label wording of the "Summe" rows changes from year to year ("Summe Krankenhausbehandlung", "Ausgaben
  Krankenhaus insgesamt", "Leistungsausgaben im Krankenhaus", typos such as "zahnärtzliche"). `scripts/bereich_map.sql`
  harmonises them.
* 2025 Q1 has no Fahrkosten Summe row. It is derived as the sum of the 049xx accounts, which matches the published
  sum exactly in other periods.
* In 2024 Q1 and 2023 Q1–3 the PDF prints the "Ausgaben insgesamt" volume row empty. It is derived as
  05999 + 06999 + 07999 (Kontenklasse 4/5 + Kontenklasse 6 + Netto-Verwaltungskosten). This identity holds exactly
  in the other periods, e.g. H1 2026: 178,356.5 + 1,325.9 + 6,598.0 = 186,280.4 Mio.
* "Leistungsausgaben" = konto 05999 "Kontenklasse 4/5 insgesamt". Up to 2023 Q1–2 it was labelled
  "Leistungsausgaben insgesamt".
* BMG's published growth rates are **per insured** (je Versicherten). The `chg_volume_pct_computed` column compares
  the volume with the same period of the previous year *as published at that time* (an older vintage), so it can
  differ slightly from BMG's volume growth in the press-release annex (e.g. 2025 Vorsorge/Reha: 10.3 vs 10.0).
* Behandlungspflege is not a Summe row in KV45. It is derived from konten 05630, 05637, 05670–05677 and
  05681–05686 (Behandlungspflege § 37 (2), häusliche Krankenpflege, außerklinische Intensivpflege). This reproduces
  BMG's "Medizinische Behandlungspflege" exactly (H1 2026 6,414.5 vs annex 6,415 Mio; 2025 11,952 vs 11,952).
* PDF extraction (2023 and 2024 Q1–Q3) uses pdfplumber word x-positions. I validated it against the periods that have
  both PDF and xlsx: 2025 Q1 matched 6,469 of 6,469 values with 0 mismatches; 2024 Q1–4 had 6,534 matched, 1
  per-insured mismatch and a few unmatched rows whose labels differ. Two PDF artefacts are handled: account numbers
  glued to the label ("-06392", "…KVLG 198905420") and labels that wrap over several lines.

### Tidy CSVs

* `kv45_konten_long.csv` (92k rows): year, quarters ('1','1-2','1-3','1-4'), measure
  (`volumen_eur` | `eur_je_versicherten` | `veraenderung_je_vers_pct`), row_no (order within the sheet), konto,
  label, unit, kassenart (BAS/BUND/AOK/BKK/IKK/LKK/KBS/VDEK), value, stand, extraction (xlsx|pdf), source_file.
  Values are in EUR, not millions. `kv45_konten_long_xlsx.csv` and `kv45_konten_long_pdf.csv` are the
  intermediate inputs.
* `kv45_leistungsbereiche.csv`: the dashboard table, Kassen total only (BUND), KV45 2023–H1 2026 plus KJ1
  2023–2025 (`statistik` column). Columns: period_end, leistungsbereich, eur_mio, eur_je_versicherten,
  chg_je_vers_pct_published, eur_mio_prev_year, chg_volume_pct_computed, eur_mio_single_quarter (cumulative minus
  the previous cumulative of the same year; the two figures come from different vintages), derivation, stand,
  source_file. The Leistungsbereiche are Ärztliche Behandlung, Zahnärztliche Behandlung (ohne ZE), Zahnersatz,
  Zahnärzte inkl. ZE, Arzneimittel, Hilfsmittel, Heilmittel, Krankenhausbehandlung, Krankengeld, Fahrkosten, Vorsorge-
  und Reha, Schwangerschaft/Mutterschaft, Behandlungspflege (derived), Leistungsausgaben insgesamt,
  Netto-Verwaltungskosten, Ausgaben/Einnahmen insgesamt and Saldo.
* `kv45_eckdaten_kassenart.csv`: per period and Kassenart (incl. BAS = Gesundheitsfonds): einnahmen, leistungsausgaben,
  netto_verwaltungskosten, ausgaben, saldo (Mio EUR), mitglieder, versicherte. The BAS rows show the Fonds result
  (e.g. 2025: −622 Mio; H1 2026: −5,889 Mio).

## 2. KJ1: final annual results (BMG)

Files: `kj1/KJ1_2023_Internet.pdf` (Stand "1. Juli 2024 / Korrektur 10. November 2025"),
`kj1/KJ1_2024_Internetauftritt.pdf` (Stand printed as "24. Juli 2024", which is evidently a typo for 2025; the PDF
was created on 24.07.2025), and `kj1/KJ1_2025_bf.pdf` (Stand 29.07.2026). **KJ1 2025 is already final.** All are
PDF only (no xlsx). The layout is identical to KV45 ("Jahresrechnung 20xx, Volumen / je Versicherten /
Veränderungsrate"), with about 5,600 volume rows. This is the finest breakdown by Kontenart, including the full
balance sheet.
I deleted `kj1-10-Jahre.xls`, which was linked on the page: it is a 2009/2010 file and outdated.

* `kj1_konten_long.csv`: same layout as kv45_konten_long, with quarters = 'KJ1'. KJ1 rows also appear in
  `kv45_leistungsbereiche.csv` and `kv45_eckdaten_kassenart.csv`.
* KJ1 vs KV45 1–4 for 2025: Ausgaben 352,662 vs 352,432 Mio; Saldo +3,177 vs +3,503 Mio.

## 3. Gesundheitsfonds and Schätzerkreis

* `press/`: BMG press releases (HTML and the extracted .txt) for 2024 Q1–3, 2024, 2025 Q1, H1, Q1–3, Q1–4 and
  2026 Q1 and H1, the Schätzerkreis release (14.10.2026) and the Zusatzbeitrag 2027 release (30.10.2026), plus the
  **annex PDFs** `Anlage_Finanzentwicklung_der_GKV_im_*.pdf`
  (https://www.bundesgesundheitsministerium.de/fileadmin/Dateien/3_Downloads/G/GKV/…).
  * Anlage 1, table 1: change on the previous year in % per Leistungsbereich, GKV absolute, GKV je Vers. and per
    Kassenart (AOK, BKK, IKK, KBS, EK, LKV).
  * Anlage 1, table 2: Kassen revenue and spending in Mio EUR by Kassenart.
  * Anlage 1, table 3: **Gesundheitsfonds** revenue and spending in Mio EUR with % change, including
    **Bundeszuschüsse**, Beiträge, Zusatzbeiträge, Zuweisungen and the Überschuss/Defizit.
  * Anlage 2: Leistungsbereiche in Mio EUR, previous year vs current year, plus the difference. It also contains
    Schutzimpfungen, Früherkennung and "Sonstige Leistungsausgaben" (not in my KV45 table).
  * Quirks: Anlage 2 has rotated pie-chart labels that pdftotext interleaves as garbage letters; the parser drops
    them. In some files a value is printed one line above its label; the parser handles this. Row labels changed
    in 2025 ("Behandlungspflege/Häusliche Krankenpflege" became "Medizinische Behandlungspflege").
  * `bmg_finanzentwicklung_anlagen.csv`: year, quarters, tabelle (`veraenderung_pct` | `kassen_mio_eur` |
    `gesundheitsfonds` | `anlage2_mio_eur`), row_no, item, spalte, value, unit, source_file. Periods covered:
    2024 Q1–3 and Q1–4, all 2025 periods, 2026 Q1 and H1. 2024 Q1 and H1 annexes were not fetched.
* `schaetzerkreis/` (BAS, https://www.bundesamtsozialesicherung.de/de/themen/risikostrukturausgleich/schaetzerkreis/):
  * `20261015_Schaetztableau_2026_2027.pdf`: Stand 14.10.2026, base year 2025 (Ist), estimates for 2026 and 2027.
    Columns per year: € in Mio, Δ abs, VR %.
  * `20261123_SK_2026_Abschlussbericht.pdf`: final report of 23.11.2026 (text). It states the rechnerischer ZB
    2026 = 2.93 %.
  * `2026_10_14_PM_GKV-Schaetzerkreis.pdf`: BAS press release.
  * Previous round (Oct 2025): `20251015_Schaetztableau_2025_2026_BMG_BAS.pdf`, `…_GKVSV.pdf` (in 2025 BMG/BAS and
    GKV-SV did not agree, hence two tableaus) and `20251105_SK_2025_Abschlussbericht.pdf`. These are not parsed;
    they have more columns.
  * `schaetzerkreis_2026_tableau.csv`: stand, pos (1a…7), item, year (2025/2026/2027), measure
    (`value` | `delta_abs` | `change_pct`), value, unit (mio_eur, eur, tsd, pct, pct_points), source_file.
* `gkv_eckwerte_manuell.csv`: hand-collected scalar figures from the releases, each with its source file and a
  quote. It covers the durchschnittlicher Zusatzbeitrag (festgelegt / rechnerisch / tatsächlich erhoben), the
  Finanzreserven der Krankenkassen, the Gesundheitsfonds Liquiditätsreserve (actual and forecast) and the SPV
  deficit.

## 4. Zusatzbeitrag per Krankenkasse and insured persons

* `zusatzbeitrag/gkvsv_krankenkassenliste_2026-11-27.pdf`: https://www.gkv-spitzenverband.de/krankenkassenliste.pdf
  (the GKV-SV list of rates valid on the download day; the HTML list loads via JS, so I used the PDF). Older states
  come from the Wayback Machine: `…_wayback_20250206192147.pdf`, `…_20250707092330.pdf` and `…_20260114175422.pdf`.
* `zusatzbeitrag_kassen.csv`: stand (date printed on the PDF), krankenkasse, homepage, zusatzbeitrag_pct,
  geoeffnet_in, bemerkung, source_file. There are 92–94 Kassen per snapshot. SVLFG/LKK has
  zusatzbeitrag_pct = NULL with bemerkung "wird nicht erhoben".
  * Quirk: the unweighted average across Kassen (2026: 3.37–3.38 %) is **not** the BMG member-weighted average
    (3.13 % for 2026, 2.92–2.94 % for 2025). Members per individual Kasse are not open data, so a weighted average
    cannot be computed here.
  * Snapshot dates: 2025-02-06 and 2025-07-07 stand for the 2025 rates; 2026-01-14 and 2026-11-27 for the 2026 rates.
    Some Kassen change their rate during the year.
* `km/` (BMG, …/Statistiken/GKV/Mitglieder_Versicherte/):
  * KM1 monthly files: `KM1_Januar_bis_Dezember_2025.xlsx` and `KM1_Januar_bis_Oktober_2026.xlsx` (Stand
    30.10.2026). One sheet per month, Stichtag the 1st of the month. Rows are Schlüsselnummern (10010 … 12099
    Versicherte gesamt, 15030 Krankenstand, 25xxx Pflegeversicherte), each × Mä/Fr/Zu. Columns: Insgesamt, AOK,
    BKK, IKK, LKK, KBS, vdek. The PDF versions were not downloaded.
  * KM1 annual averages: `KM1_JD_2024.xlsx` and `KM1_JD_2025.xlsx`. Not parsed.
  * KM6 (insured at 1 July by status, age, KV-Bezirk and Kassenart): `KM6_2024.xlsx`, `KM6_2025.xlsx` and
    `KM6_2026.xlsx`, with one sheet per Kassenart plus "Kassenarten und KV-Bezirk" and "Kassenarten und Alter".
    Raw only; not parsed.
  * `km1_mitglieder_versicherte_long.csv`: stichtag, konto (Schl.-Nr., VARCHAR; '10599A' exists), label,
    geschlecht (Mä/Fr/Zu), kassenart (GKV/AOK/BKK/IKK/LKK/KBS/VDEK), value (persons, or % for 15030 Krankenstand),
    source_file. It covers 22 monthly Stichtage, 2025-01 to 2026-10. Versicherte gesamt is konto 12099 with
    geschlecht 'Zu'.

## 5. Soziale Pflegeversicherung

* `spv/03-Finanzentwicklung-der-sozialen-Pflegeversicherung__2025.xlsx` (+pdf) (BMG, …/Statistiken/Pflegeversicherung/Finanzentwicklung/):
  **annual** Ist-Ergebnisse 1995–2025 in Mrd EUR, in three sheets (1995–2006, 2007–2021, 2022–2025). Leistungsarten:
  Geldleistung (Pflegegeld), Pflegesachleistung, Verhinderungspflege, Tages-/Nachtpflege, Entlastungsleistungen,
  Kurzzeitpflege, Soziale Sicherung der Pflegepersonen (Rentenversicherungsbeiträge), Hilfsmittel/Wohnumfeld,
  Vollstationäre Pflege, Eigenanteilsbegrenzung (§ 43c), Vergütungszuschläge, MD, Verwaltung, Pflegevorsorgefonds,
  Mittelbestand.
  * `spv_finanzentwicklung_jahre.csv`: year, section, item, is_davon (a sub-item of the preceding total), value,
    unit (mrd_eur | monatsausgaben), source_file. "---" (not applicable) is dropped.
* `spv/06-Leistungsempfaenger-der-sozialen-PV-nach-Leistungsarten-bis-2025.xlsx`: benefit recipients by type
  (raw only). `spv/Zahlen-Fakten_Pflegeversicherung.pdf`: BMG fact sheet.
* **Gap:** there are **no quarterly SPV results (PV45) for 2025/2026** by Leistungsart in open form. BMG publishes
  SPV finance only annually, and PV45 quarterly results are not posted. The only 2026 figures are headline numbers
  in the GKV-SV press release of 31.08.2026 (`spv/gkvsv_pm_2302400_alarmstufe_rot.html/.txt`): H1-2026 deficit
  770 Mio, spending +11 %, contribution revenue +3.9 %, expected 2026 deficit 4.4 Mrd despite a 3.2 Mrd federal
  loan, and about 7.5 Mrd expected for 2027. These are in `gkv_eckwerte_manuell.csv`.

## 5a. Soziale Pflegeversicherung: Leistungsempfänger, Anträge, Pflegereform 2017

Fetched 2026-11-28 with sequential `curl -sSL -A "Mozilla/5.0"` (1 s apart) into `spv/reform/`. Source page:
https://www.bundesgesundheitsministerium.de/themen/pflege/pflegeversicherung-zahlen-und-fakten.html
Files: `https://www.bundesgesundheitsministerium.de/fileadmin/Dateien/3_Downloads/Statistiken/Pflegeversicherung/<dir>/<file>`.
Licence: BMG, as above (cite unchanged with source; derived figures marked as own calculation). Statistik: Geschäftsstatistik der Pflegekassen.

| file (spv/reform/) | dir | content |
|---|---|---|
| 04-Leistungsempfaenger-der-sozialen-PV-nach-Pflegestufen-und-Pflegegraden-bis-2025.xlsx | Leistungsempfaenger | Jahresende: Stufe I–III ambulant/stationär 1995–2016; Grad 1–5 ambulant/stationär/Behinderteneinrichtungen 2017–2025, plus "darunter Überleitungsfälle" |
| 05-Leistungsempfaenger-der-sozialen-PV-nach-Altersgruppen-bis-2025.xlsx | Leistungsempfaenger | Jahresende nach 8 Altersgruppen, 1995–2025 |
| Leistungsarten_2016.pdf | Leistungsempfaenger | Jahresdurchschnitt 2016, Leistungsart × Stufe 0 / I / I erhöhter Betrag / II / II erhöht / III / Härtefälle |
| Leistungsarten-und-Pflegegraden_2017.pdf | Leistungsempfaenger | Jahresdurchschnitt 2017, Leistungsart × Pflegegrad |
| Leistungsempfaenger-nach-Leistungsarten-und-Pflegegraden.pdf / .xlsx | Leistungsempfaenger | **PDF = Jahresdurchschnitt 2018, xlsx = 2019** (same file name, different years) |
| Leistungsarten_2015.pdf, 2015.pdf, 2016.pdf, insgesamt_2017.pdf, Leistungsempfaenger-nach-Altersgruppen-und-Pflegegraden-insgesamt_2018.pdf | Leistungsempfaenger | raw only (age × Stufe/Grad at year end; not parsed) |
| 01-Erledigung-der-Antraege-auf-Feststellung-der-Pflegebeduerftigkeit-SPV-2025.xlsx | Antragsstatistik | Anträge gestellt/erledigt/bewilligt/abgelehnt, Bewilligungsquote 1995–2025; bewilligte nach Stufe (–2016) / Grad (2017–) |
| Zahlen-Fakten_Pflegeversicherung.pdf | Zahlen_und_Fakten | fact sheet (same as spv/) |
| Evaluationsbericht_18c_SGB_XI.pdf | https://www.bundesgesundheitsministerium.de/fileadmin/Dateien/3_Downloads/P/Pflegebeduerftigkeitsbegriff_Evaluierung/Evaluationsbericht_18c_SGB_XI.pdf | Evaluation nach § 18c Abs. 2 SGB XI, Zusammenfassung (Jan. 2020): only cited for plausibility (S. 17 f., 50–52, 56, 60) |

Tidy CSVs (`python3 scripts/spv_empfaenger_to_long.py`, needs `pdftotext` and `openpyxl`; checks that the Stufen/Grade
add up to the published "Insgesamt"):
* `spv_empfaenger_leistungsart.csv`: year (2016–2018), leistungsart, klasse ('0','I','I+','II','II+','III','H' | 'PG1'…'PG5'), recipients.
* `spv_empfaenger_jahresende.csv`: year, setting (ambulant | stationaer | behinderteneinrichtung), klasse, recipients, ueberleitung.
* `spv_empfaenger_alter.csv`: year, age_group, age_from, age_to, recipients.
* `spv_antraege.csv`: year, gestellt, erledigt, bewilligt, abgelehnt, sonstig, bewilligungsquote.

Quirks:
* Recipient counts are "errechnet aufgrund der Leistungstagestatistik" (Jahresdurchschnitt) and include multiple counts
  (Tagespflege, Verhinderungspflege, Behindertenheime are drawn alongside Pflegegeld). From 2017 ambulant rows exclude
  Pflegegrad 1 (no entitlement to those Leistungsarten). 2017 adds a row "Stundenweise Verhinderungspflege".
* The 2016 table shows eA ("erhöhter Betrag") only where the amount differed: ambulant Stufe 0/I/II for Pflegegeld,
  Sachleistung, Kombination, Verhinderungspflege; not for Stufe III, Tagespflege, Kurzzeitpflege or Heime.
* Year-end tables by Stufe exclude "Stufe 0"; Behinderteneinrichtungen only from 2019 separately.
* Not fetched: Medizinischer Dienst Bund, Begutachtungsstatistik (the BMG Antragsstatistik covers approvals by grade);
  Destatis Sozialhilfe 22111/22121 (Hilfe zur Pflege is cited from the evaluation instead).
* Legal amounts per Stufe/Grad are hand-entered with their § in `pipeline/spv_leistungsbetraege.csv` (SGB XI in the
  versions of PSG I, valid 2015–2016, and PSG II, valid from 2017).

## 6. PKV

* `pkv/pkv_zahlenportal_versicherungsleistungen_2015-2025_export.csv/.xlsx`: exported from https://www.pkv-zahlenportal.de
  through its basket API (`/api/v2/json/basket/additem`, then `/export/csv`, session cookie, no login). It holds 29
  series of Versicherungsleistungen in Mio EUR for 2015–2025: total, KV, PPV, ambulant (Arzt, Heilpraktiker,
  Arznei, Heil- and Hilfsmittel), stationär (allgemeine KH-Leistungen, Chefarzt, Unterkunft …), Zahn (Behandlung,
  ZE, KFO), Krankentagegeld, Pflegezusatz and others.
  * Quirk: for 2025 only the totals exist (KV 38,251.5; PPV 2,998.6; insgesamt 42,153 Mio). They are marked
    "Vorläufig / hochgerechnet auf 100 % Marktanteil", and the 2025 values use German number format while the
    other years use a decimal point; the tidy script handles both. The breakdown by area ends in 2024.
  * `pkv_versicherungsleistungen.csv`: year, series, mio_eur, vorlaeufig, source_file.
* `pkv/PKV-Rechenschaftsbericht_2026.pdf`: the PKV-Verband annual report of June 2026, with the provisional
  Branchenzahlen 2025: Beitragseinnahmen 54.9 Mrd (+8.2 %), Leistungen 42.1 Mrd (+7.2 %), 8.8 Mio Vollversicherte,
  Alterungsrückstellungen 356.5 Mrd. The values are only in charts and text, so nothing was extracted. The old
  "Zahlenbericht" has been replaced by the Zahlenportal.

## 7. Other domain sources

* **Arzneimittel, GKV-GAmSi** (GKV-SV / ITSG, https://www.gkv-gamsi.de): `gamsi/Bundesbericht_GAmSi_202608.pdf`
  (monthly Schnellinformation, Jan–Aug 2026, Datenstand 02.11.2026) and
  `gamsi/Bundesbericht_GAmSi_202606_konsolidiert.pdf` (quarterly report, consolidated Q2 2026). PDF only, with a
  roughly 2-month lag. Regional KV reports exist; the Arztberichte are not online.
  `gamsi_bund_2026-01_bis_08.csv` holds Tables 1 and 2: Brutto-/Nettoumsatz, Zuzahlungen, Abschläge,
  Verordnungen, DDD, with % change, absolute and per insured.
  Jan–Aug 2026 Bruttoumsatz 43,703 Mio (+1.7 %), Nettoumsatz 39,975 Mio (+1.8 %). These are pharmacy sales
  before discount contracts, so they are not comparable with KV45 Arzneimittel (+5.2 % in H1, which includes
  rebates, hospital pharmacy drugs, ASV and others).
* **GKV-SV "Kennzahlen der GKV"** booklet Q2 2026: `press/gkvsv_kennzahlen_booklet_Q2-2026.pdf`. It is a chart booklet built on KV45 and is redundant with the KV45 files.
* **Not fetched / not open as machine-readable data for 2025/2026:**
  * Krankenhaus: InEK (DRG-Browser and Begleitforschung are registration or application-based), Destatis
    Kostennachweis der Krankenhäuser (annual, latest 2024 → destatis scope). KV45 already gives GKV hospital
    spending quarterly, including Pflegepersonalkosten (konto 09630) and the Soforttransformations-Rechnungszuschläge
    (09989: 1,636 Mio in H1 2026).
  * Zi-Praxis-Panel: annual PDF report, cost-structure years t−3. It is not open data and was not fetched.
  * ABDA/DAV Arzneimittelausgaben: press releases and "Die Apotheke – Zahlen, Daten, Fakten" PDF only.

---

## Headline numbers (from the files above)

* **GKV Kassen, KV45 1.–4. Q 2025:** Ausgaben 352.43 Mrd (+7.8 % je Vers.), Einnahmen 355.93 Mrd, **Überschuss
  +3.50 Mrd** (KJ1 final: Ausgaben 352.66 Mrd, Saldo +3.18 Mrd). Gesundheitsfonds 2025: −0.62 Mrd; Bundeszuschüsse
  15.89 Mrd (+9.6 %).
* **2025 by Leistungsbereich (KV45 1–4, % change je Vers.):** Krankenhaus 111.4 Mrd (+9.6), Arzneimittel 58.5 (+5.8),
  Ärzte 53.9 (+7.6), Krankengeld 21.6 (+5.3), Zahnärzte ohne ZE 14.8 (+5.2), Heilmittel 14.7 (+10.4), Netto-Vwk 13.3
  (+4.7), Hilfsmittel 12.3 (+4.9), Behandlungspflege 12.0 (+12.6 volume), Fahrkosten 10.4 (+8.9), Vorsorge/Reha 5.1
  (+10.0), Zahnersatz 4.3 (+2.6).
* **H1 2026 (KV45 1–2):** Ausgaben 186.28 Mrd (+7.1 % je Vers.), Leistungsausgaben 178.36 Mrd (+7.4 %), Einnahmen
  188.87 Mrd, Kassen **+2.59 Mrd**, Gesundheitsfonds **−5.89 Mrd** (seasonal), Fonds Bundeszuschüsse 9.68 Mrd
  (+34.4 %, because of the extra 4 Mrd hospital Soforttransformation subsidy). Krankenhaus 59.6 Mrd (+9.4; BMG
  says 6.3 % after adjusting for the Rechnungszuschlag), Arzneimittel 30.3 (+5.2), Ärzte 28.6 (+6.1), Krankengeld
  11.6 (+7.4), Heilmittel 7.9 (+9.9), Behandlungspflege 6.4 (+10.5), Fahrkosten 5.6 (+8.1), Netto-Vwk 6.6 (+0.6).
  Q1 2026: Ausgaben 93.08 Mrd, Kassen +1.31 Mrd, Fonds −2.98 Mrd.
* **Schätzerkreis 14.10.2026:** GKV spending 2026 **370.1 Mrd (+6.8 %)**, 2027 **378.1 Mrd (+2.2 %)**. Fonds revenue
  incl. loan and reserve 312.2 / 320.7 Mrd; Bundeszuschüsse 16.9 / 13.1 Mrd. Fixierte Zuweisungen 312.3 / 318.3 Mrd.
  Liquiditätsreserve: 7.18 Mrd on 15.1.2026, forecast 5.21 Mrd on 15.1.2027.
* **Zusatzbeitrag:** durchschnittlich (BMG) 2.5 % (2025), 2.9 % (2026), 2.9 % (2027; rechnerisch 2026 2.93 %).
  Actually charged (member-weighted, BMG): 2.92–2.94 % in 2025 and 3.13 % in 2026. Per Kasse on 27.11.2026:
  2.18–4.39 %, e.g. TK 2.69, Barmer 3.29, DAK 3.20.
* **SPV 2025 (annual):** Einnahmen 73.33 Mrd, Ausgaben 73.82 Mrd, Defizit −0.49 Mrd, Leistungsausgaben 70.42 Mrd.
  Largest items: Pflegegeld 21.0, vollstationär 13.4, Eigenanteilsbegrenzung 7.1, Sachleistung 6.9, Rentenbeiträge
  for carers 4.8, Verhinderungspflege 4.5 Mrd. H1 2026 (GKV-SV): −0.77 Mrd.
* **PKV:** Versicherungsleistungen 2024 39.26 Mrd (ambulant 17.3, stationär 10.5, Zahn 5.7, PPV 2.7); 2025
  provisional 42.15 Mrd.
