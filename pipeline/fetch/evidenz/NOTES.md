# Evidence for the story „Hausärzte“: what could help (curated, cited figures)

Collected 2026-12-04. Each row of `pipeline/hausaerzte/evidenz.csv` (versioned copy of `.cache/raw/evidenz/evidenz.csv`,
plus `bertelsmann_reduktion_stunden`, split out of `bertelsmann_ausstieg`) is one fact we read in a source (PDF, HTML, or a
law text) and checked against that page. There are no estimates of our own; derived numbers are marked as such in the
statement.

Columns: `key, topic, statement_de, value, unit, year, source, source_url, page, accessed`.
`value` is the headline number of the statement (empty when the fact is a text, e.g. a law). `page` is the PDF page or
the printed page as noted (for the coalition agreement both are given); „Webseite“ means an HTML page.

Topics: Delegation (VERAH, NäPA, Physician Assistants), Landarztquote / Studium (Masterplan 2020, Destatis/SfH
Studienanfänger), Weiterbildungsförderung (§ 75a SGB V; details in `pipeline/fetch/baek/NOTES.md`), HzV (participants,
AOK-BW evaluation, DEGAM caveat), Primärarztsystem (Koalitionsvertrag 2025, status of the bill, Zi estimate of the
extra workload), Bürokratie, Arbeitszeit (Zi-Praxis-Panel, Bertelsmann/infas survey), Telemedizin (Zi), Entbudgetierung
(GVSG, § 87a Abs. 3c SGB V, cost estimate in the bill).

## Sources (local copies in `.cache/raw/evidenz/`, for checking only)

| file | source |
|---|---|
| `koalitionsvertrag_2025.pdf` | CDU/CSU/SPD, „Verantwortung für Deutschland“, https://www.koalitionsvertrag2025.de/sites/www.koalitionsvertrag2025.de/files/koav_2025.pdf. Primärarztsystem: lines 3379–3390, printed p. 106 (PDF p. 108). Jahrespauschalen, two residents per Weiterbilder: lines 3397–3403, p. 107. „Wir prüfen eine Entbudgetierung von Fachärztinnen und Fachärzten in unterversorgten Gebieten“: lines 3406–3407. Abolishing Regresse for psychosomatische Grundversorgung by Hausärzte: line 3556. |
| `btdrs_20_11853_gvsg.pdf` | GVSG Gesetzentwurf, BT-Drs. 20/11853 (17.06.2024), p. 6: Entbudgetierung → „unteren dreistelligen Millionenbetrag“ per year. **Not** „mittlerer“. |
| `sgb5_87a.html` | § 87a SGB V, current version (gesetze-im-internet.de), Abs. 3c. The BGBl PDF (2025 I Nr. 64) returned HTTP 403 to curl; date and number are from the BMG GVSG page. |
| `hzv_bw_evaluation_broschuere_2025.pdf` | Uni Frankfurt / Uni Heidelberg for AOK BW, „Evaluation der HZV – Zusammenfassung der Ergebnisse, Ausgabe 2025“ (file dated 2025-11-05). |
| `degam_einordnung_hzv_evaluation_2026.pdf` | DEGAM statement 15.09.2026: HZV evaluations are of limited use for policy; the TK/HCHE evaluation (May 2026) contrasts with AOK-BW. |
| `haev_factsheet_primaerarztsystem_2025-09-05.pdf` | Hausärztinnen- und Hausärzteverband factsheet (an interest group; „über 10 Mio.“ HZV participants). |
| `wido_pm_interprofessionelle_teams_2026-10.pdf` | WIdO press release 13.10.2026 (AOK billing data 2015–2024, NäPA/VERAH practices). |
| `dhpa_datenerhebung_2025.pdf` | Deutscher Hochschulverband Physician Assistant, Datenerhebung 2025 (3 087 = cumulative Bachelor graduates, Abb. 1 p. 4). |
| `masterplan_medizinstudium_2020.pdf` | Masterplan Medizinstudium 2020, Beschlusstext 31.03.2017 (KMK), Maßnahmen 16 (p. 7), 37 (p. 12). |
| `zi_praxis_panel_jahresbericht_2023.pdf` | Zi-Praxis-Panel Jahresbericht 2023 (Dec. 2024, data year 2022), Tabelle 10, p. 42. |
| `zi_paper_praxisuebergabe_2025.pdf` | Zi-Paper Praxisübergaben (Feb. 2025), p. 8. |
| `bertelsmann_pm_hausarztpraxen_2025-06-11.pdf` | Bertelsmann Stiftung / Uni Marburg, infas survey of ~3 700 Hausärzte, press release 11.06.2025. |
| `kbv_vorschlaege_entbuerokratisierung.pdf` | KBV, proposals for cutting bureaucracy (PDF 16.06.2026), p. 3: 61 working days, 400 Mio. €, 8 days, 5 000 vacant Hausarztsitze. |

HTML-only sources (URL in the CSV): Sächsischer Hausärzteverband (20 000 VERAH, 09.11.2026), hzv.de (HÄVG: 11 Mio. / 16 000),
MAGS NRW press release 13.08.2025 (Landarztquote), LfGA NRW (8.8 %), Destatis SfH table (Stand 13.08.2026) and press
release N013 (24.02.2026), Zi Grafik des Monats Mai 2025, Zi Medieninformation 07.07.2025 (video consultations), KBV
Gesundheitsdaten „Alter und Geschlecht“, KBV PraxisNachrichten 02.10.2025 (Entbudgetierung since Q4 2025), BMG GVSG page,
Deutsches Ärzteblatt 10.09.2026 and BMG/FAZ interview 11.09.2026 (Primärversorgung bill).

## Caveats

* Interest groups: HÄV/HÄVG (HZV figures without a reference date), KBV (bureaucracy) and the AOK-BW evaluation (paid
  by the contracting parties) are cited as what they are. The DEGAM statement is listed to balance the HZV claims.
* Two Studienanfänger figures for WS 2024/25 differ by definition. Destatis press release: 15 900 (1. Fachsemester
  Humanmedizin, all universities). SfH table: 10 337 (central allocation procedure, public universities only). Do not
  mix them.
* Landarztquote NRW: the „7,8 %“ from the brief was **not** found in an official source we fetched. The LfGA now states
  8.8 %. MAGS gives about 190 places per year.
* Primärarztsystem: as of 2026-12-04 no Referentenentwurf was found (announced for end of November 2026; target start
  1 January 2028).
* „61 Arbeitstage“ (KBV): the source document gives no reference year and covers all doctors and psychotherapists, not
  only Hausärzte. The older KBV Bürokratieindex (Ärzteblatt, 20.10.2017: 54.16 Mio. hours, about 60 days per practice)
  is not in the CSV.
* Not found / not taken: the number of NäPa qualifications nationally (the WIdO counts practices, not people); a GP-specific
  share of Videosprechstunden in all GP cases (the Zi gives 50.1 % of all video consultations; any ratio to the 188 Mio.
  GP cases would be our own calculation); a study with minutes saved per delegated task.

## Age profile of utilisation (`ha_alter.csv`)

Columns `age_from, age_to, sex, value, unit, year, source, source_url, page`.
1. BAS, GKV-Altersausgabenprofile 1996–2024 (xlsx dated 12.01.2026, `bas_gkv_altersausgabenprofile_1996-2024.xlsx`,
   https://www.bundesamtsozialesicherung.de/fileadmin/redaktion/Risikostrukturausgleich/Datenzusammenstellung_und_Auswertung/20260112_GKV_Altersausgabenprofile_1996-2024.xlsx),
   sheet 2024, HLB1 „Ärztliche Versorgung“ = **all physicians**, euros per insured day by single year of age and sex.
   We aggregated it to 5-year groups (weighted by insured days, both sexes) × 365. This is our aggregation of official
   values. Peak 80–84: 1 378 € per insured year; low 10–14: 424 €.
2. RKI, Journal of Health Monitoring 2021 6(3), GEDA 2019/2020-EHIS, Annex Tabelle 1 (PDF p. 21): % of adults with an
   allgemein-/hausärztliche visit in the last 12 months, by sex × 18–29/30–44/45–64/65+ (self-reported; e.g. women 65+
   88.2 %, men 30–44 72.0 %). `rki_johm_2021_3_geda_inanspruchnahme.pdf`.
No official GP-only intensity profile (GP Behandlungsfälle per insured person by age) was found as a file.

## Terms

These are **cited figures, not republished files**. Every number goes out with its source and page. The PDFs and HTML
in `.cache/raw/evidenz/` are local copies for checking and are not committed or redistributed. Licences, where stated:
RKI JoHM CC BY 4.0; laws and Bundestag papers are amtliche Werke (§ 5 UrhG); BAS and Destatis may be reused with source
attribution (Destatis: Datenlizenz Deutschland – Namensnennung 2.0). All others (associations, Zi, KBV, WIdO,
Bertelsmann, AOK-BW evaluation, coalition agreement) are quoted under the German right to quote (§ 51 UrhG) with source.

## How the build uses it

`pipeline/build_hausaerzte_story.sql` reads `pipeline/hausaerzte/evidenz.csv` (→ `hag_evidence`), the age weights
`pipeline/hausaerzte/alter.csv` (BAS rows; copy of `.cache/raw/evidenz/ha_alter.csv`), the lever steps `hebel.csv` and
the option texts `optionen.csv` (placeholders `{key}` are replaced by the values of this file, so no figure is typed
twice). The Bürokratie share of physician time is computed from `zipp_praxismanagement_ha / zipp_wochenstunden_ha`, and
the step „KBV-Vorschläge“ is checked against `kbv_buerokratie_entlastung / kbv_buerokratie_tage`.
Terms: these are single cited figures with source, page and access date; the documents are not republished.
