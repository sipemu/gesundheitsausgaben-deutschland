# GBE-Bund: Gesundheitsausgaben, preisbereinigt (Destatis)

Fetched 2026-11-27. `fetch_gbe.py` re-fetches: `python3 fetch_gbe.py [OUTDIR]` (no login).

**What.** Destatis has computed price-adjusted health spending for the first time (Pressemitteilung Nr. 259 vom
21. Juli 2026, https://www.destatis.de/DE/Presse/Pressemitteilungen/2026/07/PD26_259_23611.html: 2024 preisbereinigt
+3,9 %, Preise +3,5 %; 2023 −4,0 %). The numbers are **not in GENESIS-Online** (`find/find` for 23611 lists only
23611-0001…0006, all nominal; "preisbereinigt", "Preisindex", "Deflator" find no 23611 table). The press release points to
the GBE-Bund table:

- „Gesundheitsausgaben, preisbereinigt“, GBE indicator `p_indnr=1037`, view `p_ansnr=41018670`, Datenhalter Statistisches
  Bundesamt (Quelle: „GAR, Statistisches Bundesamt“).
  https://www.gbe-bund.de/gbe/isgbe.information?p_uid=gast&p_sprache=D&p_thema_id=32686&p_thema_id2=19200&p_thema_id3=19300&p_thema_id4=19310
- Rows: Gesundheitsausgaben nach Ausgabenträger (8), nach Art der Leistung (laufende, 22 incl. subgroups), nach Art der
  Einrichtung (laufende, 16 incl. groups). Measures (Sachverhalt): in jeweiligen Preisen (Mio. €), preisbereinigt (Mio. €),
  Index in jeweiligen Preisen und preisbereinigt (2020 = 100), Veränderung zum Vorjahr in %. Years 1992–2024 (33).
  SPV only from 1995. Footnote: „Preisbereinigt auf Basis der Ursprungswerte der Gesundheitsausgabenrechnung.“
- Real values are chain-linked with reference year 2020 (2020 real = nominal), so parts do not add up to totals exactly.
  Implied deflator = nominal / real · 100. It differs little between providers and services (2024: providers 110.0–111.7,
  services 109.0–112.1; 2015: 90.3–94.7); method details: Destatis Qualitätsbericht Gesundheitsausgabenrechnung.
- Nominal values equal 23611-0004 (checked for every row 2024 against gar_cube).

**Also.** The press-release chart CSV (year-on-year % change, health spending real vs. GDP real, 2015–2024):
https://www.destatis.de/DE/Presse/Pressemitteilungen/Grafiken/Gesundheit/2026/_Interaktiv/_Daten/20260721-gesundheitsausgaben-bip.csv?__blob=value&v=3
(not used; the GBE table has the same rates).

**How (quirks).** GBE tables are server-side OLAP views. The default view (and its CSV) has only the three top rows and
13 of 33 years. The script opens a guest session (`isgbe.startseite` → `p_aid`), loads the value selection
(`pkg_olap_tables.prc_generate_selection`), posts it back with every checkbox ticked (`!isgbe.indikatoren_set_dim_values`,
`_aktion=1`), then downloads `pkg_olap_to_csv.prc_download_csv` with `p_ansnr=41018670&p_version=2` (with an empty
`p_ansnr` or `p_version=1` it returns the default view). Not a documented API; may change.

**Files.** `gbe-1037.csv` as served (ISO-8859-1, `;`, CRLF, header block of 6 lines, one label row followed by 5 rows of
the other measures, years unsorted, numbers with `.` thousands separator and `,` decimal comma, `-` = none, footnotes at the
end). `gbe-1037.tidy.csv`: the same values flat, UTF-8 (`line, depth, label, measure, year, value`), read by
`pipeline/build_gbe.sql` → `gar_real.parquet`.

**Licence (checked 2026-11-27).** GBE-Bund has its own terms in its Impressum
(https://www.gbe-bund.de/gbe/isgbe.impressum?p_uid=gast&p_sprache=D, section "Copyright"), not dl-de/by-2-0:
"© Statistisches Bundesamt (Destatis), 2026. Vervielfältigung und Verbreitung, auch auszugsweise, mit Quellenangabe
gestattet." Reuse is allowed for non-commercial and commercial purposes, in any form, without asking; a source
note is required (citation recommendation: isgbe.zitationsempfehlungen). Changes, cuts or new presentations must
be marked, or the source note must say the data were changed, used only as a basis for calculation, or shown in
altered form. We rebase the index (2020 → 2017 = 100) and derive deflators, so we say so.
**Attribution:** "Statistisches Bundesamt (2026). Gesundheitsausgaben, preisbereinigt. Gesundheitsberichterstattung
des Bundes (GBE). Verfügbar unter: https://www.gbe-bund.de (Abgerufen: 27.11.2026); als Berechnungsgrundlage
verwendet (Preisindex umbasiert)".
