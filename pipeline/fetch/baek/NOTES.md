# Bundesärztekammer (BÄK): Ärztestatistik and the Weiterbildung Allgemeinmedizin

Fetched 2026-12-04 with sequential `curl` (browser User-Agent, 1 s apart) into `.cache/raw/baek/`.
Parsers: `baek_anerkennungen.py` (Tabelle 9) and `baek_alter.py` (Tabellen 5–8). Both call `pdftotext -layout` (poppler)
on the raw PDFs; run them from this directory (`baek_alter.py` imports `baek_anerkennungen`).

```
cd pipeline/fetch/baek && python3 baek_anerkennungen.py && python3 baek_alter.py
```

## 1 Ärztestatistik zum 31. Dezember (2009–2025)

* Page: https://www.bundesaerztekammer.de/baek/ueber-uns/aerztestatistik (one sub-page per year, `/2015` … `/2025`,
  older years under `/ab-1996`). Saved as `page*.html`.
* Files (`aerztestatistik_<year>[_abb|_abbtab].pdf`): from 2019 the whole statistic is one PDF
  (`…/BAEK/Ueber_uns/Statistik/AErztestatistik_2025.pdf`, `AErztestatistik_2024.pdf`, `AErztestatistik_2023_Update_Juni_2024.pdf`,
  `AErztestatistik_2022_09062023.pdf`, `2021/2021_Statistik.pdf`, `_old-files/…/Statistik_2020/2020-Statistik.pdf`,
  `…/Statistik2019/WEBStatistik_2019_k.pdf`); 2013–2018 the combined figure+table PDF `Stat<yy>AbbTab.pdf`;
  2009–2012 `Stat<yy>Abbildungsteil.pdf` (which also contains the tables). The full URLs are in `FILES` in
  `baek_anerkennungen.py`.
* **Tabelle 9 „Anerkennung von Facharztbezeichnungen“** gives three years per report (insgesamt and darunter Ärztinnen), so
  2007–2025 are covered. Each year appears in up to three reports. They agree except for „Insgesamt“ 2022 (14 099 in the
  2022/2023 reports → 14 147 in 2024) and 2023 (14 869 → 15 004). We keep the latest report.
  - `anerkennungen.csv`: year, fach, value (insgesamt), aerztinnen, report, source_url, page (1-based PDF page).
  - `anerkennungen_all.csv`: every report × year, for the revision check.
  - Rows: „Allgemeinmedizin“, „Innere und Allgemeinmedizin (Hausarzt)“ (the old MWBO-2003 combined title, fading out:
    539 in 2011, 0 in 2025), „Innere Medizin“ (all internal-medicine specialists without a Schwerpunkt; it is **not**
    only hausärztliche Internisten), „Insgesamt“ (all specialties).
  - Allgemeinmedizin: 2010 753 · 2011 759 · 2012 930 · 2013 998 · 2014 1 134 · 2015 1 277 · 2016 1 290 · 2017 1 394 ·
    2018 1 556 · 2019 1 694 · 2020 1 662 · 2021 1 794 · 2022 1 871 · 2023 2 031 · 2024 2 140 · 2025 2 147
    (2007 1 472, 2008 898, 2009 805). Insgesamt 2025: 16 195. The KBV page „Weiterbildungsabschlüsse“ quotes the same
    2 140 → 2 147 and 16 195.
  - Number formats change over the years (`1.008`, `1 134`, `1134`). The parser accepts all three and needs exactly six
    numbers per row. Year headers are lines that contain only digits and spaces. A row such as
    „Innere Medizin 2088 1125 1970 …“ would otherwise be read as a header.
* **Tabellen 5–8 „… nach Gebietsbezeichnungen und Altersgruppen“** (5 berufstätig, 6 berufstätige Ärztinnen,
  7 stationär, 8 niedergelassen), Stand 31.12. of the report year, 2010–2025, age groups bis 34, 35–39, 40–49, 50–59,
  60–65, über 65. → `altersstruktur.csv` (year, tabelle, gebiet, altersgruppe, value, source_url, page); rows
  Allgemeinmedizin, Innere Medizin, Insgesamt. The parser asserts that the age groups add up to the total.
  2009 is missing because that report uses the combined field „Innere Medizin und Allgemeinmedizin“.
  - Berufstätige Allgemeinmedizin: 43 103 (2010) → 45 915 (2025); share aged 60+ 24.6 % → 40.6 % (our calculation from
    the table). Niedergelassene Allgemeinmedizin: 34 893 → 26 926; aged 60+ 26.9 % → 45.2 %.
  - These are BÄK *Gebiet* counts (Facharzt Allgemeinmedizin). They are not the KBV Hausarzt count, which includes
    hausärztliche Internisten and practitioners without a Facharzt title (see `pipeline/fetch/kbv/NOTES.md`, BAR).

## 2 Förderung der Weiterbildung Allgemeinmedizin (§ 75a SGB V)

* KBV page: https://www.kbv.de/infothek/zahlen-und-fakten/gesundheitsdaten/foerderung-allgemeinmedizin (updated
  09.12.2025, saved `kbv_foerderung_allgemeinmedizin.html`); BÄK page with agreements: `baek_wb_foerderung.html`.
* `wbfoerd_evaluationsbericht_2024.pdf` = KBV, „Weiterbildungsförderung gemäß § 75a SGB V – Evaluationsbericht 2024“,
  9 December 2025, 276 pages including appendices, from
  https://www.gkv-spitzenverband.de/media/dokumente/krankenversicherung_1/aerztliche_versorgung/richtlinien_und_vertraege/foerderung_weiterbildung/KBV_Evaluationsbericht-2024.pdf
  (the same report is on kbv.de and bundesaerztekammer.de).
* `wb_foerderung.csv` (year, series, value, unit, status, source_url, page, note): data labels of Abbildungen 1, 2, 12–14
  (p. 8, 12; read from the rendered page, not from a table) plus text figures (p. 11). Ambulant Allgemeinmedizin:
  geförderte ÄiW 5 867 (2016) → 10 752 (2024); VZÄ 3 348 → 6 130 (Tabelle 15, p. 44, „Gesamt“ = 6 130, checked);
  KV forecasts 6 625 (2025), 6 905 (2026). Stationär: VZÄ 1 328 (2016) … 1 279 (2024) (Tabelle 19, p. 47 = 1 279).
  Ambulant funding 398 Mio. € (2024), 375 Mio. € (2023).
* Not taken: 2010–2015. Those years are in older evaluation reports (DKG „Berichte“ page
  https://www.dkgev.de/themen/personal-weiterbildung/foerderung-allgemeinmedizin/berichte/), which we did not fetch.

## Terms

The BÄK pages and PDFs carry no licence or reuse statement (checked 2026-12-04). We therefore treat the figures as
**cited statistics**: we quote the numbers with the source („Bundesärztekammer, Ärztestatistik zum 31.12.<Jahr>,
Tabelle 9“) and do not republish the PDFs. The KBV evaluation report is cited the same way („KBV, Evaluationsbericht 2024
§ 75a SGB V“). The raw files stay in `.cache/` (not committed).
