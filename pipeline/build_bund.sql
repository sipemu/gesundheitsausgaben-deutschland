-- Federal budget (Bundeshaushalt): Einzelplan 15 (Federal Ministry of Health),
-- every Titel, plus the health Titel of the Sondervermögen Infrastruktur
-- (Kap. 6093: the federal share of the Krankenhaus-Transformationsfonds).
-- In:  <raw>/bund/ep15_titel.csv, sv_gesundheit_titel.csv (extract_ep15.py)
-- Out: <out>/bund_titel.parquet — one row per year, status, Kapitel, Titel:
--   amount_mio (Mio. €, spending only), kind: what the money is
--   (grant to the Gesundheitsfonds, loan, staff, …: from the Titel's group
--   number, Gruppierungsplan), area: a short English name of the Kapitel.
-- Source: Bundesministerium der Finanzen, bundeshaushalt.de (public data,
-- free reuse).
CREATE OR REPLACE TEMP TABLE t AS
SELECT * FROM read_csv(getvariable('raw') || '/bund/ep15_titel.csv',
  types = {'kapitel': 'VARCHAR', 'titel': 'VARCHAR', 'funktion': 'VARCHAR', 'titelgruppe': 'VARCHAR'})
UNION ALL BY NAME
SELECT * FROM read_csv(getvariable('raw') || '/bund/sv_gesundheit_titel.csv',
  types = {'kapitel': 'VARCHAR', 'titel': 'VARCHAR', 'funktion': 'VARCHAR', 'titelgruppe': 'VARCHAR'});

COPY (
SELECT jahr AS year,
       CASE stand WHEN 'soll' THEN 'Budget' WHEN 'ist' THEN 'Actual' ELSE 'Draft' END AS status,
       kapitel, kapitel_name, titel, titel_name, titelgruppe_name, funktion,
       CASE kapitel
         WHEN '1501' THEN 'Statutory health insurance'
         WHEN '1502' THEN 'Long-term care and social security'
         WHEN '1503' THEN 'Prevention and health associations'
         WHEN '1504' THEN 'Research'
         WHEN '1505' THEN 'International health'
         WHEN '1511' THEN 'Central administration'
         WHEN '1512' THEN 'Ministry'
         WHEN '1513' THEN 'Health education (BZgA/BIÖG)'
         WHEN '1515' THEN 'Paul-Ehrlich-Institut'
         WHEN '1516' THEN 'BfArM (drugs and devices agency)'
         WHEN '1517' THEN 'Robert Koch-Institut'
         WHEN '6093' THEN 'Hospital transformation (special fund)'
         ELSE kapitel_name END AS area,
       CASE
         WHEN titel = '63606' THEN 'Grant to the Gesundheitsfonds'
         WHEN titel LIKE '85%' THEN 'Loans'
         WHEN titel LIKE '4%' THEN 'Staff'
         WHEN titel LIKE '5%' THEN 'Running costs'
         WHEN titel LIKE '6%' THEN 'Other grants and transfers'
         WHEN titel LIKE '7%' OR titel LIKE '8%' THEN 'Investment'
         ELSE 'Other' END AS kind,
       betrag_tsd_eur / 1000 AS amount_mio
FROM t
WHERE einnahmen_ausgaben = 'A' AND betrag_tsd_eur IS NOT NULL
ORDER BY year, status, kapitel, titel
) TO (getvariable('out') || '/bund_titel.parquet') (FORMAT parquet);
