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
