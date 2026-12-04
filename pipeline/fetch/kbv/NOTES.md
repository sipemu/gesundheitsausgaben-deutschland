# KBV (Kassenärztliche Bundesvereinigung): raw downloads for the tab „Hausärzte“

Fetched 2026-12-04 with `fetch_kbv.sh` (sequential `curl`, 1 s apart) into `.cache/raw/kbv/`, then
`kbv_to_csv.py` writes the tidy CSVs there. The build step is `pipeline/build_hausaerzte.sql` (→ `ha_honorar`,
`ha_aerzte`; with Destatis and KJ1 also `ha_kosten`, `ha_hzv`).

```
pipeline/fetch/kbv/fetch_kbv.sh            # downloads + kbv_to_csv.py
python3 pipeline/fetch/kbv/kbv_to_csv.py   # only the CSVs, from the files already in .cache/raw/kbv
```

## 1 Honorarbericht nach § 87c SGB V

* Page: https://www.kbv.de/infothek/zahlen-und-fakten/studien-und-berichte/honorarbericht
* `honorar/honorarbericht-tabellen.xlsx` = „Kennzahlen der Abrechnungsgruppen 1. Quartal 2013 bis 3. Quartal 2024
  (Zugelassene und angestellte Ärzte und Psychotherapeuten)“, page date 2026-10-15, file „© KBV; September 2026“.
  https://www.kbv.de/documents/infothek/zahlen-und-fakten/honorarbericht/honorarbericht-tabellen.xlsx
  One sheet, 26 383 rows: Abrechnungsgruppe (51 groups and sums) × Kennzahl (11) × Quartal (20131 … 20243), one
  column per KV plus „Summe alte / neue / alle Bundesländer“. `kbv_to_csv.py` keeps „Summe alle Bundesländer“
  (→ `honorar_bund.csv`: gruppe, kennzahl, quartal, year, q, value; values unchanged, euros with all decimals).
* **Regional (added 2026-12-04):** the same XLSX has one column per KV (17: Schleswig-Holstein … Sachsen, KV Nordrhein and
  Westfalen-Lippe separate, „Bayern“ without the „s“ of the Gesundheitsdaten label) for every group and Kennzahl, incl.
  „Anzahl Ärzte (nach Teilnahmeumfang)“ and „Anzahl Behandlungsfälle je Arzt“. `kbv_to_csv.py` writes `honorar_kv.csv`
  (gruppe, kennzahl, quartal, year, q, kv, value; kv = 'Bund' for „Summe alle Bundesländer“) for the three hausärztliche
  groups and five count Kennzahlen; build step → `ha_honorar_kv`. Checked: the KVs add up exactly to the Bund for
  Fälle and Ärzte nach Teilnahmeumfang; heads add up to 0.1–0.34 % more (doctors billing in two KVs count once in the
  Bund). Patienten je volle Stelle 2023 (Mittel der Quartale): 693 BW … 1 072 Sachsen-Anhalt, Bund 905. BW and Bayern
  are low because HzV patients billed only through § 73b contracts are not in the KV figures. Same terms as below:
  single values cited with the KBV source line; the file is not republished. No separate download was needed: the XLSX already
  has all KV columns; the PDF report shows per KV only Honorarumsatz and Honorarumsatz je Behandlungsfall for the
  current quarter and the year before (pp. 12 ff.), no Fälle je Arzt.
* `honorar/kbv-honorarbericht-q3-2024.pdf` (the latest report, page date 2026-09-30) and `honorar/faq-honorarbericht.pdf`
  (definitions) are kept for reference; numbers are taken only from the XLSX. Check in the build: Q3 2024 of
  „Allgemeinmediziner/hausärztliche Internisten“ equals the PDF (Bund: 54 817 Ärzte, 3 426 944 112 € Honorarumsatz,
  62 516 € je Arzt, 72,78 € je Behandlungsfall, PDF p. 16).
* **Latest data: 3. Quartal 2024.** The KBV publishes about two years late (Q1/Q2 2024 in January 2026, Q3 2024 in
  September 2026). 2025 quarters exist only in the reports of single KVs (KV Berlin, KV Niedersachsen, …), which
  group and count differently; they are not used. Older reports (before Q3 2023) only by e-mail.
* Definitions (FAQ, September 2022; report Q3 2024 p. 10):
  - *Honorarumsatz*: the fee paid out at practice level for treating GKV patients (incl. Nachvergütungen, payments
    without a link to single services; patients' co-payments for e.g. physiotherapy services), distributed
    arithmetically on the doctors of the practice. **Not** the doctors' income (practice costs are paid from it), and
    **without** selective contracts (§ 73b hausarztzentrierte Versorgung, § 140a) and ASV. In Baden-Württemberg and
    Bayern many Hausärzte bill through HzV contracts, so their KV fee is lower (the Gesamtvergütung is „bereinigt“).
  - Only *zugelassene und angestellte* doctors; no ermächtigte doctors or institutions.
  - Groups by actual billing (EBM chapters), not by the licence: „Allgemeinmediziner/hausärztliche Internisten“;
    „Summe Hausärztlicher Versorgungsbereich“ adds Kinder- und Jugendmedizin and fachgruppenübergreifende hausärztliche
    doctors; „Summe Fachärztlicher Versorgungsbereich“ includes the psychotherapists. Hausärztlich + fachärztlich +
    sonstig = „Summe alle Ärzte/Psychotherapeuten“ (checked in the build, exact).
  - *Anzahl Ärzte*: heads; *nach Teilnahmeumfang*: full mandate / > 30 h = 1, ¾ = 0,75, ½ = 0,5, ¼ = 0,25.
    *Honorarumsatz je Arzt* = Honorarumsatz / Köpfe (checked).
  - *Behandlungsfall*: the same insured person, same practice, one quarter, same Krankenkasse.
  - *Auszahlungsquote*: fee paid for single services / requested Leistungsbedarf (published as a share, ×100 in the build).
* Annual values in the dashboard: sum of four quarters (Honorar; je Arzt = sum of the quarterly values; Fälle);
  je Fall = annual Honorar / Fälle. These are our aggregations, not KBV figures.

## 2 Statistische Informationen aus dem Bundesarztregister

* Page: https://www.kbv.de/infothek/zahlen-und-fakten/bundesarztregister
* `bar/bar_<year>.xlsx`, Stand 31.12., 2013–2025:
  `https://www.kbv.de/documents/infothek/zahlen-und-fakten/Bundesarztregister/Tabellen%20Statistische%20Informationen%20<year>.xlsx`
  (2013–2024) and `.../tabellen-statistische-informationen-bar-2025.xlsx` (page date 2025-12-31, Stand 31.12.2025).
  Methodology: `bar/Erlaeuterungen_BAR-Statistik.pdf`.
* `kbv_to_csv.py` finds the sheets by their title cell („Tabelle 1.0“, „Tabelle 3“, „Tabelle 8“; sheet names differ:
  2014 has „Gesamt (n)“) and reads three rows: „Hausärzte (ohne Kinderärzte)“ (to 2019) / „davon: hausärztliche
  Versorgung (ohne Kinder- u. Jugendmed.)“ (from 2020), Kinder- und Jugendmedizin („Kinderärzte“ 2013–2018) and the sum of
  all doctors. → `bar_bund.csv` (year, gruppe, tabelle, measure, value).
  - Tabelle 1.0 (Teilnahmestatus, Personen): insgesamt, Zulassung, Jobsharing-Juniorpartner, Anstellung in
    Einrichtungen (MVZ u. a.), Anstellung in freier Praxis, Ermächtigung. Check: the parts add up to insgesamt.
  - Tabelle 3 (Altersstruktur): bis 34, 35–39, 40–49, 50–59, 60–65, über 65. Check: = insgesamt.
  - Tabelle 8 (Umfang der Teilnahme): Zulassung hälftig (2025 footnote: incl. ¼ mandate), dreiviertel (own column from 2024), voll;
    Anstellung bis 10 h, 10–20 h, 20–30 h, über 30 h. It excludes Jobsharing partners and ermächtigte doctors, so its
    sum is a little smaller than Tabelle 1.0.
* „Hausärzte“ follows the Bedarfsplanungs-Richtlinie (footnote of the tables: for Hausärzte nach § 73 Abs. 1a SGB V the
  Kinder- und Jugendmedizin has to be added). 31.12.2025: 55 778 (Zulassung 38 695, angestellt 17 067), 60+ = 37,1 %.

## Terms of use (checked 2026-12-04)

* **Honorarbericht tables**: the XLSX itself states:
  > „Nachdruck, Vervielfältigung und Verbreitung - auch auszugsweise - nur mit Quellenangabe in der folgenden Form
  > gestattet: Quelle: Abrechnungsstatistik der Kassenärztlichen Bundesvereinigung; Honorarbericht nach § 87c SGB V
  > 1. Quartal 2013 bis 3. Quartal 2024; Stand September 2026. Die Informationen dürfen im Übrigen nicht verändert
  > oder verfälscht werden.“

  So republishing the Bund values is allowed with exactly this source line (the dashboard shows it in every INFO
  of a KBV chart); `ha_honorar` keeps the published values unchanged; annual sums and indices are marked as derived.
* **Bundesarztregister**: the XLSX carries no reuse notice. The KBV Impressum (https://www.kbv.de/impressum,
  „Urheberrechtshinweis“) allows quoting documents with attribution („solange kenntlich gemacht wird, dass es sich um
  Inhalte der Website der Kassenärztlichen Bundesvereinigung handelt“). We use only a few published counts per year
  (one row of three tables) with the source „KBV, Statistische Informationen aus dem Bundesarztregister“, i.e. as a
  quotation of statistical facts, not the tables themselves. The XLSX/PDF files are not republished.
* PDFs (Honorarbericht, FAQ, Erläuterungen) are not republished.

## 3 Versichertenbefragung der KBV (Forschungsgruppe Wahlen) and Terminservicestellen

Fetched 2026-12-04 into `.cache/raw/kbv/versichertenbefragung/`; the tidy files come from
`python3 pipeline/fetch/kbv/vb_bp_to_csv.py` (survey values are transcribed in the script, one line per
chart, with the PDF page; the PDF page is the page of the file, not the printed page number).

* The KBV no longer hosts the reports. The old landing page `https://www.kbv.de/html/versichertenbefragung.php`
  (last archived 2025-03-22, saved as `versichertenbefragung.php_wayback_20250322.html`) lists 2006–2021; the new
  kbv.de (`/infothek/zahlen-und-fakten/...`) has no survey page. All PDFs were taken from the Internet Archive
  (`https://web.archive.org/web/<ts>id_/<original kbv.de/media/sp URL>`; exact URLs in `source_url` of
  `vb_long.csv` and in `vb_bp_to_csv.py`). FGW has short press texts per year at
  https://www.forschungsgruppe.de/Umfragen/Archiv__weitere_Umfragen/ (2008–2021, images only).
* Reports kept (Berichtband unless noted): 2006 `Versichertenbefragung_2006-08-15_1_.pdf`, 2008
  `080820_befragung_berichtband.pdf`, 2009 `Versichertenbefragung_2009_Berichtsband.pdf`, 2010
  `V.befragung_2010_Ergebnisbericht.pdf`, 2011 `KBV_Versichertenbefragung_2011_Ergebnisbericht.pdf`, 2013
  `KBV_2013_Berichtband.pdf`, **2014 `MHH-Studie-2014_Bericht_24072014.pdf`** (despite the name this is the FGW
  „Versichertenbefragung der KBV 2014“, April/May 2014, n = 6 087; `MHH-Studie-2014_Tabellen_gesamt.pdf` = its
  Tabellenband), 2015 `Versichertenbefragung_2015_Berichtband_Bund.pdf` (+ `..._Tabellenband_Bund.pdf`, used for the
  question wording, and the press slides), 2016 `2016_Berichtband.pdf`, 2017–2021 `Berichtband_...`. 2014 also has
  the press slides `2014_07_30_PK_Versichertenbefragung_Praesentation_Jung.pdf`.
* **Years**: 2006, 2008, 2009, 2010, 2011, 2013, 2014, 2015, 2016, 2017, 2018, 2019, 2020, 2021. **Missing**: 2007
  and 2012 (no survey), **none after 2021** – the series ended with the 2021 survey (the 2025 archived page still
  shows 2021 as latest). 2009 was a special survey (Hausarztmodell, March 2009) without the waiting-time questions.
  2020 is small (16.–25. März 2020, n = 2 036, start of Covid), 2021 is in the Covid peak (29.3.–26.4.2021, n = 6 193).
* Method: telephone (CATI, RDD), German-speaking population. 2006–2011 sampled 18- to 79-year-olds only
  (report p. 3 each); later surveys also interviewed 80+, but the Berichtbände show the 18–79 results for
  comparability. So all values here are 18–79 unless the `base` column says otherwise; the Tabellenbände include 80+
  and are not used for values.
* `vb_long.csv` (year, measure, measure_de, value, unit = pct, base, question, source_url, page), 204 rows:
  - `hat_hausarzt` 2006 93, 2008 95, 2009 94, 2011 94, 2015 96 (series chart 2015 p. 34). Question (Tabellenband
    2015, Frage 19): „Haben Sie einen Hausarzt, zu dem Sie gewöhnlich gehen, wenn Sie krank sind oder einen ärztlichen
    Rat benötigen?“ – FGW note: whoever had visited a Hausarzt in the last 12 months was coded „ja“. Not asked
    (or not reported) after 2015.
  - `genug_hausaerzte_wohnort` / `zu_wenig_hausaerzte_wohnort` 2013 76/19, 2015 76/20, 2017 73/22, 2019 68/27
    („Wie ist das dort, wo Sie wohnen, gibt es da genügend Hausärzte oder zu wenig Hausärzte?“, Frage 41; rest w.n.).
  - `probleme_hausarzt_finden` 2013 22, 2015 26, 2017 32, 2019 30 % – **base: only those who say there are too few
    Hausärzte** („Und hatten Sie persönlich deshalb schon einmal Probleme, einen geeigneten Hausarzt zu finden?“,
    Frage 42; series chart 2019 p. 26). As share of all 18–79 (report text): 2013 4 %, 2017 7 %, 2019 8 % (2015 not
    stated). This is the only „finding a Hausarzt“ question; there is no question on being turned away /
    Aufnahmestopp. (2014 only: 3 % had „sonstige Schwierigkeiten bei der Terminvereinbarung“; of these 17 % named
    „Ablehnung eines Terminwunsches bzw. grundsätzliche Nicht-Annahme“ – 2014 p. 21–22, not in the CSV.)
  - Waiting time for the appointment of the last visit („Wie lange hat es gedauert, bis Sie für Ihren letzten
    Praxisbesuch einen Termin bekommen haben?“, Frage 9): all doctors in three groups 2008–2021 (series chart 2021
    p. 11: `alle_termin_*`); Hausarzt in eight categories 2006–2021 except 2009/2015 (`ha_termin_keine_wartezeit`,
    `_1_tag`, `_2_3_tage`, `_bis_1_woche`, `_bis_3_wochen`, `_ueber_3_wochen`, `ha_ohne_termin`,
    `ha_praxis_ohne_termine`; base: last practice visit was at a Hausarzt); Hausarzt in three groups as printed
    2013–2019 (`ha_termin_sofort_oder_ohne`, `ha_termin_bis_3_tage`, `ha_termin_ueber_3_tage`) and for acute problems
    2014–2017 (`ha_akut_*`). The 8 categories add up to 98–100 (rounding, k.A.). No median in days is published.
    Hausarzt „keine Wartezeit“ 2008 39 % → 2021 33 %; „über 3 Wochen“ 3 % → 4 %; over 3 days 17 % (2013) → 21–23 %
    (2014–2019).
  - „Zu lange gedauert“ („Und hat es Ihnen zu lange gedauert, bis Sie einen Termin bekommen haben?“, Frage 10), base:
    waited at least one day: all doctors 2006–2021 (chart 2021 p. 13, 17–22 %), Hausarzt `ha_zu_lange` 2010 12,
    2011 13, 2017 13, 2018 13, 2019 14, 2021 12 (report text; 2021 chart).
* Quirks: 2006 Hausarzt split is „war ausschließlich beim Hausarzt“ (12 months) instead of „letzter Praxisbesuch beim
  Hausarzt“, and 2006 „keine Wartezeit“ is not comparable (KBV's own series in 2021 starts in 2008 for the
  three-group chart). 2015 shows the Hausarzt categories only by GKV/PKV (not transcribed). „Keine Wartezeit“ =
  answer „sofort Termin“. The question refers to the last visit, so it measures access of people who *got* an
  appointment, not of people who did not find a practice.
* Not obtainable: any KBV survey after 2021; GKV-Spitzenverband's own Versichertenbefragung 2024 (Hausarzt median
  1 day, 12 % „(viel) zu lang“) is only quoted in BT-Drs. 21/1315 p. 5 and not used.
* **Terminservicestellen** (`tss/`): KBV Gesundheitsdaten
  https://www.kbv.de/infothek/zahlen-und-fakten/gesundheitsdaten/statistik-terminservicestellen, XLS export
  `I.1.5.1.xls` („Anzahl berechtigte Vermittlungswünsche; 2016–2025“, „Berechtigte Vermittlungswünsche,
  Terminbuchungen“, updated 14.07.2026; obtained by POST `reportId=I.1.5.1` to `/health-data/download-excel`).
  → `tss/tss_bund.csv`: Hausärzte 2019 2 752, 2020 23 457, 2021 27 744, 2022 19 737, 2023 61 364, 2024 79 402,
  2025 114 410 (0 before 2019: Hausärzte were added by the TSVG 2019); all groups 2016 106 838 … 2025 1 937 494.
  Evaluationsberichte 2022–2025 kept as PDFs (`bericht-116117-terminservicestellen-<year>.pdf`); 2025 report p. 17:
  average Vermittlungsdauer hausärztliche Versorgung 3 days (all groups 10), 91 % within a week.

## 4 Bedarfsplanung / freie Hausarztzulassungen (Niederlassungsmöglichkeiten)

Fetched 2026-12-04 into `.cache/raw/kbv/bedarfsplanung/`, CSVs from `vb_bp_to_csv.py`.

* Definitions (Bedarfsplanungs-Richtlinie G-BA): Hausärzte are planned in **Mittelbereichen** (BBSR, with regional
  deviations; 985 Planungsbereiche). *Versorgungsgrad* = Ist-Einwohner-Arzt-Relation against the Soll
  (Verhältniszahl, adjusted by the Morbiditätsfaktor), in %; shown **without ermächtigte Ärzte**. ≥ 110 %:
  Überversorgung, the area is closed (Zulassungsbeschränkung). *Unterversorgung* (Hausärzte) when the
  Versorgungsgrad is below 75 %, *drohende Unterversorgung* when it is expected – but both are **decisions of the
  Landesausschuss** (§ 100 SGB V), not automatic: 27 Mittelbereiche were < 75 % at 31.12.2025, only 12 had a
  decision. *Niederlassungsmöglichkeiten* (shown as „freie Hausarztzulassungen“; earlier „offene Sitze“, misleading) = number of doctors (in mandates, 0.25 steps) that can
  still be admitted until the area reaches 110 %; they are not „vacant practices“ and rise when planning rules change
  (the 2019 reform alone added about 900 hausärztliche Sitze rechnerisch, BT-Drs. 21/1315 p. 8).
* KBV Gesundheitsdaten (Quelle „BPL-Umfrage der KVen, 31.12.2025, KBV“), page
  https://www.kbv.de/infothek/zahlen-und-fakten/gesundheitsdaten/bedarfsplanung-versorgungsgrade-niederlassungsmoeglichkeiten
  and .../bedarfsplanung-landesbeschluesse-ueber-unterversorgung (HTML saved). Only the latest year (2025) is
  offered; the old gesundheitsdaten.kbv.de pages loaded data by AJAX, which the Internet Archive did not keep.
  - `I.1.2.5.xls` Niederlassungsmöglichkeiten nach KV-Region 2025 (all groups; updated 09.07.2026). Hausärzte:
    Bund 4 605.75; e.g. BW 1 088, WL 519.5, NI 447, NO 418.5, Hamburg 5.
  - `I.1.2.4.xls` Versorgungsgrad nach Planungsregion 2025 (Hausärzte: 985 Mittelbereiche, median 102.3 %, min
    61.6 %; updated 29.05.2026) and `I.1.2.6.xls` Landesausschuss decisions (flags per Planungsbereich).
    The files carry no KV column for Mittelbereiche. The JSON endpoint is `/health-data/json/<reportId>?&far=<filter
    values>&cr=1` (e.g. I.1.2.5 `far=1,1,<kv 0..17>,1`).
  - `wfs_vg_ha_25_mittelbereiche(.json|_geom.json)` and `wfs_kv_regionen.json`: WFS layers of the KBV map
    (`https://gis.kbv.de/webgis/data/geoserver.php`, layers `upload_6a185d7c682a4` = Hausärzte Mittelbereiche,
    `upload_6a184efe544a5` = KV regions); fields `vg_ha_25` (Versorgungsgrad), `uv/duv/lvb_ha_25` (Unterversorgung /
    drohende / zusätzlicher lokaler Bedarf, 0/1), `ak_ha_25` (Versorgungsgrad > 140 %, 0/1), `ewa_ha_25` (probably
    Einwohner je Arzt, not documented – not used). **Derived**: each Mittelbereich is assigned to the KV region that
    contains its `ST_PointOnSurface` (DuckDB spatial) → `mb_hausaerzte_2025.csv`; all 985 assigned, sums equal the
    national flag counts (12 / 107 / 6).
* BT-Drs. 21/1315 (19.08.2025, Antwort auf Kleine Anfrage „Hausärztliche Strukturen …“, `2101315.pdf`), p. 7:
  table „Niederlassungsmöglichkeiten Hausärzte“ by KV 2020–2024 (Quelle: Auswertung der KBV zu den Meldungen der
  KVen zum Ende des 4. Quartals); Bund 3 861 / 4 101 / 4 863 / 5 082 / 5 181. **Quirk**: the printed KV rows add up
  to 3–6 more than the printed total in each year (checked against the page image); both kept as printed. p. 8
  (31.12.2024): 985 Mittelbereiche, 15 Unterversorgung, 87 drohende Unterversorgung, 200 Planungsbereiche > 110 %,
  485 Hausärzte rechnerisch über der Sperrgrenze.
* KBV-Dossier Sicherstellung (https://www.kbv.de/positionen/dossiers/sicherstellung, saved): „Schon heute sind rund
  5.000 Hausarztsitze bundesweit nicht besetzt.“ – no date (in `bp_bund.csv` with empty `stand`).
* `bp_kv.csv` (stand, kv, land_code, measure, value, source_url, page): `offene_sitze` 2020–2024 (BT-Drs.) and
  2025 (KBV XLS); `*_derived` 2025 per KV: planungsbereiche, unterversorgt, drohend_unterversorgt,
  zusaetzlicher_lokaler_bedarf, mb_vg_unter_75, mb_vg_unter_100, versorgungsgrad_median_pct, versorgungsgrad_min_pct.
  `kv` keeps the KBV label (KV „Bayerns“). `land_code` ISO 3166-2; **KV Nordrhein and KV Westfalen-Lippe are both
  DE-NW** – sum them for a Land view. No published Versorgungsgrad per KV exists for Hausärzte (they are not planned
  at KV level); use the derived medians only with this caveat.
* `bp_bund.csv` (stand, measure, value, source_url, note): offene Sitze 2020–2025, 2024 and 2025 counts of
  (drohender) Unterversorgung, Planungsbereiche, VG thresholds. 2025 (4 605.75) is lower than 2024 (5 181); the
  2025 value comes from a different publication (KBV XLS with quarter mandates vs KBV analysis in the Drucksache) –
  do not read the drop as a trend without checking.
* Not obtained: a KBV series before 2020 (older Gesundheitsdaten years are gone), Versorgungsgrad per KV for
  Hausärzte as a published figure.

## 5 Regional: map of the Planungsbereiche, age of the Hausärzte per Kreis

Fetched 2026-12-04 with `fetch_regional.sh`, tidied by `regional_to_csv.py` (needs DuckDB with the spatial extension).

* **Versorgungsgrad per Planungsbereich**: the WFS layer of section 4 (`wfs_vg_ha_25_mittelbereiche(_geom).json`,
  KBV Kartenmodul I.1.2.4, 31.12.2025). `ewa_ha_25` checked: Versorgungsgrad × ewa / 100 = 1 608.6 in the median, i.e. the
  Verhältniszahl 1 609 → ewa = Ist-Einwohner je Hausarzt. Used for the estimate of freie Zulassungen per Planungsbereich
  (methoden.md, section 10); the KBV publishes them only per KV (`I.1.2.5.xls`).
* **Geometry terms.** gis.kbv.de (WebGIS, GeoServer `https://gis.kbv.de/webgis/data/geoserver.php`) states no licence
  (GetCapabilities: Fees/AccessConstraints „NONE“; the Gesundheitsdaten page only „Quelle: BPL-Umfrage der KVen“); the KBV
  Impressum protects all contents (section „Terms of use“ below). Verdict: **KBV geometry not republished**; it is only used
  to assign each Gemeinde to a Planungsbereich (`ST_PointOnSurface` of the Gemeinde inside the KBV polygon). A BBSR
  Mittelbereich geometry is not offered for download (BBSR Geo-Dienste: WMS only), and the 985 KBV Planungsbereiche differ
  from the BBSR Mittelbereiche (regional deviations, e.g. KV Niedersachsen „Bremerhaven“ = Umland in Kreis Cuxhaven; Berlin
  split into three areas), so the map is built from Gemeinden:
  - **BKG VG250**, Verwaltungsgebiete 1:250 000, Ebenen, Stand 31.12.2025, GeoPackage UTM32s
    (https://daten.gdz.bkg.bund.de/produkte/vg/vg250_ebenen_1231/aktuell/vg250_12-31.utm32s.gpkg.ebenen.zip, 70.6 MB,
    last-modified 08.06.2026). Terms (`dokumentation/nutzungsbedingungen_vg250.pdf`): Datenlizenz Deutschland –
    Namensnennung 2.0; Quellenvermerk „© BKG (Jahr des letzten Datenbezugs) dl-de/by-2-0, Datenquellen:
    https://sgx.geodatenzentrum.de/web_public/gdz/datenquellen/datenquellen_vg_nuts.pdf“, on a web page link BKG and the
    licence, and a **Veränderungshinweis** (here: „Geometrie verändert (zusammengefasst, vereinfacht)“). Layer `vg250_gem`,
    GF = 4 (land areas without water); 10 949 Gemeinden.
  - **Berlin**: Geoportal Berlin, WFS `https://gdi.berlin.de/services/wfs/alkis_bezirke` (layer `bezirksgrenzen`,
    EPSG:25832), 12 Bezirke; GetCapabilities Fees: „Datenlizenz Deutschland – Zero – Version 2.0“. KBV Berlin areas:
    PB I = Spandau, Steglitz-Zehlendorf, Charlottenburg-Wilmersdorf, Reinickendorf, Pankow, Mitte, Friedrichshain-Kreuzberg,
    Tempelhof-Schöneberg, Neukölln; PB II = Marzahn-Hellersdorf, Lichtenberg; PB III = Treptow-Köpenick (all assigned).
  - Result `bedarfsplanung/pb_geometrie_2025.csv`: 985 of 985 areas, all with Gemeinden (one uninhabited island, Lütje
    Hörn, lies outside every KBV polygon). Dissolved, simplified 600 m (UTM32), rounded to 0.001°, valid: 0.64 MB WKT,
    0.24 MB as `hag_pb.parquet` (zstd).
* **Einwohner and Kreis per Gemeinde**: BBSR, Raumgliederungen-Referenzen 2025 (Gebietsstand 31.12.2025, „Stand
  11.09.2026“), https://www.bbsr.bund.de/BBSR/DE/forschung/raumbeobachtung/Raumabgrenzungen/downloads/raumgliederungen-referenzen-2025.xlsx
  (sheet „Gemeindereferenz (inkl. Kreise)“: GEM2025, bev25, KRS2025, GMB2025). Terms in the file and on
  https://www.bbsr.bund.de/BBSR/DE/service/nutzungshinweise/_node.html: dl-de/by-2-0, Quellenvermerk „BBSR Bonn [Jahr]“,
  on a website link „Bundesinstitut für Bau-, Stadt- und Raumforschung“ to www.bbsr.bund.de, mark changes.
* **Age of the Hausärzte, regional**: KBV-Gesundheitsdaten „Regionale Verteilung der Ärzte“
  (https://www.kbv.de/infothek/zahlen-und-fakten/gesundheitsdaten/aerzte-regionale-verteilung, report I.1.1.8; XLS via
  POST `https://www.kbv.de/health-data/download-excel` with `reportId=I.1.1.8`, 6.5 MB, last saved 03.03.2026; „Quelle:
  Statistische Informationen aus dem Bundesarztregister, KBV“). Levels: Kreise (400), Raumordnungsregionen, KV-Regionen;
  2014–2025; for „Hausärztliche Fachgruppen“: Anteil weiblich, **Anteil Ärzte > 65 Jahre**, Durchschnittsalter, Anteil
  Vertragsärzte / Angestellte, Teilnahmeumfang je Kopf, Arztdichte je 100 000 EW. Assigned by the Gemeinde of the main
  practice. This is the finest published level, and there is **no 60+ share** regionally (nationally I.1.1.3 / BAR: 37.1 %
  60+ in 2025). Same KBV terms as section 4: figures quoted with source, the XLS is not republished. Kreis keys = AGS
  (5 digits) → drawn with the built-in BKG VG2500 Kreis layer (`de-districts`).
  `kbv/regional/kreis_hausaerzte.csv`: 2019–2025 (the 2014–2018 sheet has another layout, not used), Kreise and KV, + BBSR
  Einwohner per Kreis (2025).
* Checked and not used: **BBSR INKAR** (https://www.inkar.de/, „Uebersicht der Indikatoren.xlsx“, Ausgabe 07/2025,
  dl-de/by-2-0, citation „Laufende Raumbeobachtung des BBSR – INKAR, Ausgabe 07/2025“): Hausärzte / Allgemeinärzte je
  10 000 Einwohner (Kreise 2015–2022, basis KBV, missing values estimated, „nur zum Vergleich von Größenordnungen“) and
  walking distance to the next practice, but **no age**. **Zi Versorgungsatlas** (versorgungsatlas.de): not checked in
  depth, since KBV I.1.1.8 already reaches Kreise. KBV WFS layers `i118ckreis_<year>` are the map layers of I.1.1.8 (same values, 65+), not needed.
* Kreis ↔ Planungsbereich: not 1:1. A Planungsbereich gets the Kreis values only if ≥ 90 % of its population lives in that
  Kreis (`krs_share`; 881 of 985, 872 entirely); nothing is spread over Kreise.

## Terms of use for sections 3, 4 and 5 (KBV parts) (checked 2026-12-04)

* KBV Impressum (https://www.kbv.de/impressum, „Urheberrechtshinweis“): contents are protected; quoting documents
  and linking is expressly allowed „solange kenntlich gemacht wird, dass es sich um Inhalte der Website der
  Kassenärztlichen Bundesvereinigung handelt“ and not combined with third-party content against the KBV's
  interests. The FGW survey reports, the Gesundheitsdaten XLS and the TSS reports carry no own reuse notice.
  Verdict: **zitiert, nicht als Datei weitergegeben** – the dashboard may show the single figures with the source
  („KBV-Versichertenbefragung <Jahr>, Forschungsgruppe Wahlen Telefonfeld; Berichtband S. x“ / „KBV Gesundheitsdaten,
  BPL-Umfrage der KVen 31.12.2025“ / „KBV, Evaluationsbericht Terminservicestellen“); the PDFs, XLS and WFS files are
  not republished, and derived KV aggregates are marked as our own calculation.
* Bundestag Drucksachen are amtliche Werke (§ 5 UrhG): free to reuse; cite „BT-Drs. 21/1315, S. 7/8“ (the numbers
  inside are KBV figures, so also name the KBV as originator).
* Wayback copies are used only as the place where the original KBV files were read; cite the original KBV document
  and give the archive URL as access path.
