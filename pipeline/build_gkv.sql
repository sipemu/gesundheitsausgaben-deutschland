-- Statutory health insurance (GKV), long-term care insurance (SPV) and
-- private insurance (PKV) finances: the only sources that already cover 2026.
-- In:  <raw>/gkv/*.csv, tidied from the published files by the scripts in
--      .cache/raw/gkv/scripts (see .cache/raw/gkv/NOTES.md)
-- Out (into <out>):
--   gkv_quarterly.parquet  KV45 (provisional, cumulative: Q1, Q1–2, Q1–3, Q1–4) and KJ1 (final, year)
--                          per spending area: period, period_end, quarters, statistic, area, area_de,
--                          kind (benefit / admin / total / aggregate), mio, per_insured, chg_pct (per insured,
--                          as BMG publishes it), chg_vol_pct (volume, computed), single_q_mio
--   gkv_finance.parquet    revenue, spending and balance of the Krankenkassen (all and per Kassenart)
--                          and of the Gesundheitsfonds, members and insured, per period
--   gkv_fonds.parquet      the Gesundheitsfonds' own revenue and spending per period (BMG annex)
--   gkv_forecast.parquet   the Schätzerkreis of 14 Oct 2026: 2025 actual, 2026 and 2027 forecast
--   gkv_keyfigures.parquet hand-collected figures (Zusatzbeitrag, reserves, SPV deficit) with their quote
--   gkv_rates.parquet      the Zusatzbeitrag of every Krankenkasse at four dates
--   spv_years.parquet      long-term care insurance revenue and spending per year, 1995–2025
--   pkv_years.parquet      private insurers' benefits per area, 2015–2025
-- Licence: BMG figures may be quoted unchanged with the source (BMG Impressum); the Schätzerkreis
-- (BAS) figures are cited as facts with a link; GKV-Spitzenverband and PKV-Verband with attribution.

SET VARIABLE g = getvariable('raw') || '/gkv/';

-- ------------------------------------------------------------------ KV45 / KJ1 by area
CREATE OR REPLACE TEMP TABLE areas AS
SELECT * FROM (VALUES
  ('Krankenhausbehandlung', 'Hospital treatment', 'benefit', 1),
  ('Arzneimittel', 'Pharmaceuticals', 'benefit', 2),
  ('Ärztliche Behandlung', 'Doctors (outpatient)', 'benefit', 3),
  ('Krankengeld', 'Sick pay', 'benefit', 4),
  ('Zahnärztliche Behandlung (ohne Zahnersatz)', 'Dentists', 'benefit', 5),
  ('Heilmittel', 'Therapy (physio, speech …)', 'benefit', 6),
  ('Hilfsmittel', 'Medical aids', 'benefit', 7),
  ('Behandlungspflege und häusliche Krankenpflege (inkl. Intensivpflege)', 'Home nursing care', 'benefit', 8),
  ('Fahrkosten', 'Patient transport', 'benefit', 9),
  ('Vorsorge- und Rehabilitationsleistungen', 'Prevention and rehab', 'benefit', 10),
  ('Zahnersatz', 'Dentures', 'benefit', 11),
  ('Schwangerschaft und Mutterschaft', 'Pregnancy and maternity', 'benefit', 12),
  ('Netto-Verwaltungskosten', 'Administration (net)', 'admin', 20),
  ('Zahnärzte inkl. Zahnersatz', 'Dentists incl. dentures', 'aggregate', 30),
  ('Leistungsausgaben insgesamt', 'Benefits, total', 'total', 40),
  ('Ausgaben insgesamt', 'Spending, total', 'total', 41),
  ('Einnahmen insgesamt', 'Revenue, total', 'total', 42),
  ('Saldo Einnahmen minus Ausgaben', 'Balance', 'total', 43)
) t(area_de, area, kind, sort);

COPY (
SELECT k.year,
       CASE WHEN k.statistik LIKE 'KJ1%' THEN 'KJ1' ELSE 'KV45' END AS statistic,
       CASE WHEN k.statistik LIKE 'KJ1%' THEN 'year' ELSE k.quarters END AS quarters,
       k.year || CASE WHEN k.statistik LIKE 'KJ1%' THEN ' (endgültig)'
                      WHEN k.quarters = '1' THEN ' 1. Q.' WHEN k.quarters = '1-2' THEN ' 1. Hj.'
                      WHEN k.quarters = '1-3' THEN ' 1.–3. Q.' ELSE ' 1.–4. Q.' END AS period,
       k.period_end, a.area, k.leistungsbereich AS area_de, a.kind, a.sort,
       k.eur_mio AS mio, k.eur_je_versicherten AS per_insured,
       k.chg_je_vers_pct_published AS chg_pct, k.chg_volume_pct_computed AS chg_vol_pct,
       k.eur_mio_prev_year AS prev_mio, k.eur_mio_single_quarter AS single_q_mio, k.stand
FROM read_csv(getvariable('g') || 'kv45_leistungsbereiche.csv') k
JOIN areas a ON a.area_de = k.leistungsbereich
ORDER BY k.period_end, statistic, a.sort
) TO (getvariable('out') || '/gkv_quarterly.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ Kassen and Fonds totals
COPY (
SELECT year, quarters,
       year || CASE quarters WHEN 'KJ1' THEN ' (endgültig)' WHEN '1' THEN ' 1. Q.' WHEN '1-2' THEN ' 1. Hj.'
                             WHEN '1-3' THEN ' 1.–3. Q.' ELSE ' 1.–4. Q.' END AS period,
       CASE quarters WHEN 'KJ1' THEN make_date(year, 12, 31) WHEN '1' THEN make_date(year, 3, 31)
                     WHEN '1-2' THEN make_date(year, 6, 30) WHEN '1-3' THEN make_date(year, 9, 30)
                     ELSE make_date(year, 12, 31) END AS period_end,
       kassenart,
       CASE kassenart WHEN 'BAS' THEN 'Gesundheitsfonds' WHEN 'BUND' THEN 'All Krankenkassen'
                      WHEN 'VDEK' THEN 'Ersatzkassen (TK, Barmer, DAK …)' WHEN 'AOK' THEN 'AOK'
                      WHEN 'BKK' THEN 'Company funds (BKK)' WHEN 'IKK' THEN 'Guild funds (IKK)'
                      WHEN 'KBS' THEN 'Knappschaft' WHEN 'LKK' THEN 'Farmers (LKK)' ELSE kassenart END AS fund,
       einnahmen_mio AS revenue_mio, leistungsausgaben_mio AS benefits_mio,
       netto_verwaltungskosten_mio AS admin_mio, ausgaben_mio AS spending_mio,
       -- KV45 lässt das Fonds-Ergebnis für 2025 Q1 leer: dann das Ergebnis aus der Anlage der
       -- BMG-Pressemitteilung (dieselbe Größe; in allen anderen Perioden stimmen beide überein)
       coalesce(k.saldo_mio, CASE WHEN k.kassenart = 'BAS' THEN (
         SELECT max(a.value) FROM read_csv(getvariable('g') || 'bmg_finanzentwicklung_anlagen.csv') a
         WHERE a.tabelle = 'gesundheitsfonds' AND a.item = 'Überschuss/Defizit (-)' AND a.spalte = 'mio_eur'
           AND a.year = k.year AND a.quarters = k.quarters) END) AS balance_mio,
       CASE WHEN k.saldo_mio IS NULL AND k.kassenart = 'BAS' THEN 'BMG, Anlage zur Pressemitteilung' ELSE 'BMG, KV45' END AS balance_source,
       mitglieder AS members, versicherte AS insured, stand
FROM read_csv(getvariable('g') || 'kv45_eckdaten_kassenart.csv') k
ORDER BY period_end, quarters = 'KJ1', kassenart
) TO (getvariable('out') || '/gkv_finance.parquet') (FORMAT parquet);

COPY (
SELECT year, quarters,
       year || CASE quarters WHEN '1' THEN ' 1. Q.' WHEN '1-2' THEN ' 1. Hj.' WHEN '1-3' THEN ' 1.–3. Q.' ELSE ' 1.–4. Q.' END AS period,
       item AS item_de,
       CASE item WHEN 'Einnahmen insgesamt' THEN 'Revenue, total'
                 WHEN 'Beiträge (ohne Zusatzbeiträge)' THEN 'Contributions (general rate)'
                 WHEN 'Beiträge insgesamt' THEN 'Contributions, total'
                 WHEN 'Zusatzbeiträge nach § 242 SGB V' THEN 'Top-up contributions (Zusatzbeiträge)'
                 WHEN 'Bundeszuschüsse' THEN 'Federal grants'
                 WHEN 'Sonstige Einnahmen' THEN 'Other revenue'
                 WHEN 'Ausgaben insgesamt' THEN 'Spending, total'
                 WHEN 'Zuweisungen an die Krankenkassen' THEN 'Allocations to the Krankenkassen'
                 WHEN 'Zuweisungen inkl. Zahlungen aus dem Einkommensausgleich' THEN 'Allocations incl. income equalisation'
                 WHEN 'Überschuss/Defizit (-)' THEN 'Surplus / deficit'
                 ELSE item END AS item,
       max(value) FILTER (WHERE spalte = 'mio_eur') AS mio,
       max(value) FILTER (WHERE spalte = 'chg_pct') AS chg_pct
FROM read_csv(getvariable('g') || 'bmg_finanzentwicklung_anlagen.csv')
WHERE tabelle = 'gesundheitsfonds'
GROUP BY ALL ORDER BY year, quarters, item
) TO (getvariable('out') || '/gkv_fonds.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ Schätzerkreis
COPY (
SELECT stand, pos, item AS item_de,
       CASE WHEN item LIKE 'Bundeszuschüsse%' THEN 'Federal grants'
            WHEN item LIKE 'Einnahmen insgesamt%' THEN 'Fonds revenue'
            WHEN item LIKE 'Einnahmen inkl. Bundesdarlehen%' THEN 'Fonds revenue incl. federal loan'
            WHEN item LIKE 'Einnahmen inkl. Zuführungen%' THEN 'Fonds revenue incl. loan and reserve'
            WHEN item LIKE 'Beitragseinnahmen aus Pos. 1c%' THEN 'Contributions (general rate)'
            WHEN item LIKE 'Bundesdarlehen%' THEN 'Federal loan'
            WHEN item LIKE 'Berücksichtigungsfähige Leistungsausgaben%' THEN 'Benefits (risk-adjusted)'
            WHEN item LIKE 'Satzungs-%' THEN 'Optional benefits'
            WHEN item LIKE 'Nettoverwaltungsausgaben%' THEN 'Administration (net)'
            WHEN item LIKE 'Ausgaben insgesamt%' THEN 'GKV spending, total'
            WHEN item LIKE 'Ausgaben je Vers%' THEN 'Spending per insured'
            WHEN item LIKE 'Versicherte in Tsd%' THEN 'Insured (thousand)'
            WHEN item LIKE 'Zuweisungen aus dem Gesundheitsfonds%' THEN 'Allocations to the Krankenkassen'
            WHEN item LIKE 'Ergebnis Gesundheitsfonds%' THEN 'Result of the Gesundheitsfonds'
            WHEN item LIKE 'Liquiditätsreserve%' THEN 'Fonds liquidity reserve (mid-January after)'
            WHEN item LIKE 'Ergebnisse Krankenkassen%' THEN 'Gap to cover by top-up contributions'
            WHEN item LIKE 'Beitragspflichtige Einnahmen insgesamt%' THEN 'Contributory income, total'
       END AS item,
       year, measure, value, unit
FROM read_csv(getvariable('g') || 'schaetzerkreis_2026_tableau.csv')
ORDER BY pos, year, measure
) TO (getvariable('out') || '/gkv_forecast.parquet') (FORMAT parquet);

COPY (
SELECT stichtag AS day, kennzahl AS key, value, unit, source_quote_or_note AS note
FROM read_csv(getvariable('g') || 'gkv_eckwerte_manuell.csv') ORDER BY key, day
) TO (getvariable('out') || '/gkv_keyfigures.parquet') (FORMAT parquet);

COPY (
SELECT stand AS day, krankenkasse AS fund, zusatzbeitrag_pct AS rate_pct, geoeffnet_in AS open_in, bemerkung AS note
FROM read_csv(getvariable('g') || 'zusatzbeitrag_kassen.csv') ORDER BY day, fund
) TO (getvariable('out') || '/gkv_rates.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ SPV
COPY (
SELECT year, section, item AS item_de, is_davon AS is_part,
       CASE regexp_replace(item, ' \d\)$', '')
         WHEN 'Geldleistung' THEN 'Care allowance (Pflegegeld)'
         WHEN 'Vollstationäre Pflege' THEN 'Nursing homes'
         WHEN 'Vollstationäre Eigenanteilsbegrenzung' THEN 'Cap on nursing-home co-payments'
         WHEN 'Pflegesachleistung' THEN 'Home care services (Sachleistung)'
         WHEN 'Soziale Sicherung der Pflegepersonen' THEN 'Pension contributions for carers'
         WHEN 'Verhinderungspflege' THEN 'Respite care'
         WHEN 'Zusätzliche ambulante Betreuungs- und Entlastungsleistungen' THEN 'Relief services'
         WHEN 'Stationäre Vergütungszuschläge' THEN 'Nursing-home staff surcharges'
         WHEN 'Hilfsmittel/ Wohnumfeldverbesserung' THEN 'Aids and home adaptation'
         WHEN 'Tages-/Nachtpflege' THEN 'Day and night care'
         WHEN 'Kurzzeitpflege' THEN 'Short-term care'
         WHEN 'Vollstationäre Pflege in Behindertenheimen' THEN 'Care in homes for disabled people'
         WHEN 'Pflegeberatung' THEN 'Care counselling'
         WHEN 'Sonstige Leistungsausgaben' THEN 'Other benefits'
         WHEN 'Leistungsausgaben' THEN 'Benefits, total'
         WHEN 'Verwaltungsausgaben' THEN 'Administration'
         WHEN 'Hälfte der Kosten des Medizinischen Dienstes' THEN 'Medical service (half)'
         WHEN 'Zuführung zum Pflegevorsorgefonds' THEN 'Transfer to the care reserve fund'
         WHEN 'Ausgaben insgesamt' THEN 'Spending, total'
         WHEN 'Einnahmen insgesamt' THEN 'Revenue, total'
         WHEN 'Beitragseinnahmen' THEN 'Contributions'
         WHEN 'Überschuss der Ausgaben' THEN 'Deficit'
         WHEN 'Überschuss der Einnahmen' THEN 'Surplus'
         WHEN 'Mittelbestand am Jahresende' THEN 'Reserves at year end'
         WHEN 'Darlehen des Bundes' THEN 'Federal loan'
         ELSE item END AS item,
       value AS bn, unit
FROM read_csv(getvariable('g') || 'spv_finanzentwicklung_jahre.csv')
ORDER BY year, section, item
) TO (getvariable('out') || '/spv_years.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ PKV
COPY (
SELECT year, replace(replace(series, 'Versicherungsleistungen ', ''), 'Wahlleistungen ', 'Optional: ') AS series_de,
       CASE series
         WHEN 'Versicherungsleistungen insgesamt' THEN 'Total'
         WHEN 'Versicherungsleistungen Krankenversicherung' THEN 'Health insurance'
         WHEN 'Versicherungsleistungen Pflegeversicherung' THEN 'Long-term care insurance'
         WHEN 'Versicherungsleistungen im ambulanten Bereich' THEN 'Outpatient'
         WHEN 'Versicherungsleistungen im stationären Bereich' THEN 'Hospital'
         WHEN 'Versicherungsleistungen im Zahnbereich' THEN 'Dental'
         WHEN 'Versicherungsleistungen Arztbehandlung' THEN 'Doctors'
         WHEN 'Versicherungsleistungen Arzneien und Verbandmittel' THEN 'Drugs and dressings'
         WHEN 'Versicherungsleistungen Heilmittel' THEN 'Therapy'
         WHEN 'Versicherungsleistungen Hilfsmittel' THEN 'Medical aids'
         WHEN 'Versicherungsleistungen Heilpraktikerbehandlung' THEN 'Alternative practitioners'
         WHEN 'Versicherungsleistungen Allgemeine Krankenhausleistungen' THEN 'General hospital services'
         WHEN 'Versicherungsleistungen Wahlleistungen Chefarzt' THEN 'Chief physician (optional)'
         WHEN 'Versicherungsleistungen Wahlleistungen Unterkunft' THEN 'Single/double room (optional)'
         WHEN 'Versicherungsleistungen Zahnbehandlung' THEN 'Dental treatment'
         WHEN 'Versicherungsleistungen Zahnersatz' THEN 'Dentures'
         WHEN 'Versicherungsleistungen Kieferorthopädie' THEN 'Orthodontics'
         WHEN 'Versicherungsleistungen Krankentagegeldversicherung' THEN 'Sick-pay insurance'
         ELSE NULL END AS series,
       mio_eur AS mio, vorlaeufig AS provisional
FROM read_csv(getvariable('g') || 'pkv_versicherungsleistungen.csv')
ORDER BY year, series
) TO (getvariable('out') || '/pkv_years.parquet') (FORMAT parquet);
