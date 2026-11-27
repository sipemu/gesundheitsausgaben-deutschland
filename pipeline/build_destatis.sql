-- Destatis (Statistisches Bundesamt) tables, GENESIS-Online flat CSV (ffcsv),
-- fetched by .cache/raw/destatis/fetch_genesis.py.
-- Licence: Datenlizenz Deutschland – Namensnennung – Version 2.0;
-- "Statistisches Bundesamt (Destatis), Genesis-Online".
--
-- ffcsv quirks handled here: totals ("Insgesamt") have an EMPTY attribute
-- code (-> 'TOTAL'); code lists mix aggregates and children (gar_dims keeps
-- the tree, so a dashboard sums one level only); '-' = exactly zero, while
-- '.', '...', 'x', '/' = unknown (NULL); decimal comma.
--
-- Out (all into <out>):
--   gar_cube.parquet     health spending (Gesundheitsausgabenrechnung, 23611-0004),
--                        year x payer x service x provider, Mio. EUR, 1992–2024, every
--                        level of each tree (so filter each dimension to one level)
--   gar_dims.parquet     the three trees: dim (payer/service/provider), code, parent, level,
--                        name (English), name_de, sort, color
--   dis_costs.parquet    disease costs (Krankheitskosten, 23631-0001) by ICD-10 group:
--                        year, code, parent, chapter, level, name, name_de, mio, eur_per_head
--   dis_age.parquet      disease costs by ICD chapter x sex x 5-year age group (23631-0005)
--   icd_chapters.parquet short English names of the ICD-10 chapters, for chart labels
--   dis_age_head.parquet disease costs and costs per inhabitant by sex and broad age group (23631-0002)
--   dis_provider.parquet disease costs by ICD chapter x provider (23631-0004), both sexes
--   hospitals.parquet    hospitals, beds, cases, stay, occupancy, adjusted costs (23111-0001, 23121-0001)
--   care.parquet         people in need of long-term care by kind of care (22421-0001), every 2 years
--   staff.parquet        health staff, full-time equivalents by provider (23621-0006)
--   macro.parquet        year, population (annual average, 12411-0040), gdp_bn (81000-0001, current prices)
--   estimates.parquet    figures from press releases not yet in a table (pipeline/estimates.csv)
--   cpi.parquet          consumer prices, health (COICOP 06) and its parts (61111-0003) and all items (61111-0001), yearly

SET VARIABLE d = getvariable('raw') || '/destatis/';

-- ------------------------------------------------------------------ health spending
CREATE OR REPLACE TEMP TABLE g AS
SELECT time::INT AS year,
       coalesce("3_variable_attribute_code", 'TOTAL') AS payer,
       coalesce("4_variable_attribute_code", 'TOTAL') AS service,
       coalesce("2_variable_attribute_code", 'TOTAL') AS provider,
       CASE WHEN value = '-' THEN 0 ELSE try_cast(replace(value, ',', '.') AS DOUBLE) END AS mio
FROM read_csv(getvariable('d') || '23611-0004.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'GES054';

COPY (FROM g ORDER BY year, payer, service, provider)
TO (getvariable('out') || '/gar_cube.parquet') (FORMAT parquet);

-- The trees. Codes without the GESUNDHSTAT prefix are kept as GENESIS has them.
COPY (
SELECT * FROM (VALUES
  -- payers (Ausgabenträger)
  ('payer', 'TOTAL', NULL, 0, 'All payers', 'Insgesamt', 0, NULL),
  ('payer', 'VSIKRANKGES01', 'TOTAL', 1, 'Statutory health (GKV)', 'Gesetzliche Krankenversicherung', 1, '#1f6fb2'),
  ('payer', 'VSISOZPFLEGE01', 'TOTAL', 1, 'Long-term care (SPV)', 'Soziale Pflegeversicherung', 2, '#6aa9d8'),
  ('payer', 'HAUSHALTEPRIV01', 'TOTAL', 1, 'Households', 'Private Haushalte/Priv. Organisationen o. E.', 3, '#e8833a'),
  ('payer', 'KRKPRIVAT01', 'TOTAL', 1, 'Private insurance (PKV)', 'Private Krankenversicherung', 4, '#9467bd'),
  ('payer', 'HAUSHALTEOEFF01', 'TOTAL', 1, 'Public budgets', 'Öffentliche Haushalte', 5, '#2ca02c'),
  ('payer', 'ARBEITGEBER01', 'TOTAL', 1, 'Employers', 'Arbeitgeber', 6, '#8c564b'),
  ('payer', 'VSIGESETZRENT01', 'TOTAL', 1, 'Pension (GRV)', 'Gesetzliche Rentenversicherung', 7, '#bcbd22'),
  ('payer', 'VSIUNFALLGES01', 'TOTAL', 1, 'Accident (GUV)', 'Gesetzliche Unfallversicherung', 8, '#7f7f7f'),
  -- services (Leistungsarten)
  ('service', 'TOTAL', NULL, 0, 'All services', 'Insgesamt', 0, NULL),
  ('service', 'GESUNDHSTAT002', 'TOTAL', 1, 'Current spending', 'Laufende Gesundheitsausgaben', 1, NULL),
  ('service', 'GESUNDHSTAT001', 'TOTAL', 1, 'Investment', 'Investitionen', 99, '#7f7f7f'),
  ('service', 'GESUNDHSTAT013', 'GESUNDHSTAT002', 2, 'Nursing and therapy', 'Pflegerische/therapeutische Leistungen', 10, '#1f6fb2'),
  ('service', 'GESUNDHSTAT008', 'GESUNDHSTAT002', 2, 'Physician services', 'Ärztliche Leistungen', 20, '#d62728'),
  ('service', 'GESUNDHSTAT018', 'GESUNDHSTAT002', 2, 'Medical goods', 'Waren', 30, '#2ca02c'),
  ('service', 'GESUNDHSTAT017', 'GESUNDHSTAT002', 2, 'Board and lodging', 'Unterkunft und Verpflegung', 40, '#e8833a'),
  ('service', 'GESUNDHSTAT003', 'GESUNDHSTAT002', 2, 'Prevention', 'Prävention/Gesundheitsschutz', 50, '#17becf'),
  ('service', 'LSTVERWALT01', 'GESUNDHSTAT002', 2, 'Administration', 'Verwaltungsleistungen', 60, '#9467bd'),
  ('service', 'GESUNDHSTAT023', 'GESUNDHSTAT002', 2, 'Transport', 'Transporte', 70, '#bcbd22'),
  ('service', 'GESUNDHSTAT004', 'GESUNDHSTAT003', 3, 'General health protection', 'Allgemeiner Gesundheitsschutz', 51, NULL),
  ('service', 'GESUNDHSTAT005', 'GESUNDHSTAT003', 3, 'Health promotion', 'Gesundheitsförderung', 52, NULL),
  ('service', 'GESUNDHSTAT006', 'GESUNDHSTAT003', 3, 'Early detection (screening)', 'Früherkennung von Krankheiten', 53, NULL),
  ('service', 'GESUNDHSTAT007', 'GESUNDHSTAT003', 3, 'Assessments and coordination', 'Gutachten und Koordination', 54, NULL),
  ('service', 'GESUNDHSTAT009', 'GESUNDHSTAT008', 3, 'Basic physician services', 'Grundleistungen', 21, NULL),
  ('service', 'GESUNDHSTAT010', 'GESUNDHSTAT008', 3, 'Special physician services (procedures)', 'Sonderleistungen', 22, NULL),
  ('service', 'GESUNDHSTAT011', 'GESUNDHSTAT008', 3, 'Laboratory', 'Laborleistungen', 23, NULL),
  ('service', 'GESUNDHSTAT012', 'GESUNDHSTAT008', 3, 'Radiology', 'Strahlendiagnostische Leistungen', 24, NULL),
  ('service', 'GESUNDHSTAT014', 'GESUNDHSTAT013', 3, 'Nursing', 'Pflegerische Leistungen', 11, NULL),
  ('service', 'GESUNDHSTAT015', 'GESUNDHSTAT013', 3, 'Therapy', 'Therapeutische Leistungen', 12, NULL),
  ('service', 'GESUNDHSTAT016', 'GESUNDHSTAT013', 3, 'Maternity', 'Mutterschaftsleistungen', 13, NULL),
  ('service', 'GESUNDHSTAT019', 'GESUNDHSTAT018', 3, 'Pharmaceuticals', 'Arzneimittel', 31, NULL),
  ('service', 'GESUNDHSTAT020', 'GESUNDHSTAT018', 3, 'Medical aids', 'Hilfsmittel', 32, NULL),
  ('service', 'GESUNDHSTAT021', 'GESUNDHSTAT018', 3, 'Dentures (material and lab)', 'Zahnersatz (Material- und Laborkosten)', 33, NULL),
  ('service', 'GESUNDHSTAT022', 'GESUNDHSTAT018', 3, 'Other medical supplies', 'Sonstiger medizinischer Bedarf', 34, NULL),
  -- providers (Einrichtungen)
  ('provider', 'TOTAL', NULL, 0, 'All providers', 'Insgesamt', 0, NULL),
  ('provider', 'GESUNDHSTAT025', 'TOTAL', 1, 'Outpatient providers', 'Ambulante Einrichtungen', 10, '#1f6fb2'),
  ('provider', 'GESUNDHSTAT033', 'TOTAL', 1, 'Inpatient and day care', '(Teil-)stationäre Einrichtungen', 20, '#d62728'),
  ('provider', 'AFGA21', 'TOTAL', 1, 'Administration', 'Verwaltung', 30, '#9467bd'),
  ('provider', 'GESUNDHSTAT024', 'TOTAL', 1, 'Public health service', 'Gesundheitsschutz', 40, '#17becf'),
  ('provider', 'GESUNDHSTAT036', 'TOTAL', 1, 'Ambulance and rescue', 'Rettungsdienste', 50, '#bcbd22'),
  ('provider', 'SEINPRHH01', 'TOTAL', 1, 'Other and private households', 'Sonstige Einrichtungen und private Haushalte', 60, '#8c564b'),
  ('provider', 'GESUNDHSTAT037', 'TOTAL', 1, 'Abroad', 'Ausland (Importe)', 70, '#c7c7c7'),
  ('provider', 'GESUNDHSTAT001', 'TOTAL', 1, 'Investment', 'Investitionen', 99, '#7f7f7f'),
  ('provider', 'GESUNDHSTAT026', 'GESUNDHSTAT025', 2, 'Doctors'' practices', 'Arztpraxen', 11, NULL),
  ('provider', 'GESUNDHSTAT029', 'GESUNDHSTAT025', 2, 'Pharmacies', 'Apotheken', 12, NULL),
  ('provider', 'GESUNDHSTAT031', 'GESUNDHSTAT025', 2, 'Outpatient nursing care', 'Ambulante Pflege', 13, NULL),
  ('provider', 'GESUNDHSTAT027', 'GESUNDHSTAT025', 2, 'Dental practices', 'Zahnarztpraxen', 14, NULL),
  ('provider', 'GESUNDHSTAT030', 'GESUNDHSTAT025', 2, 'Medical retail and crafts (opticians, hearing aids …)', 'Gesundheitshandwerk / -einzelhandel', 15, NULL),
  ('provider', 'GESUNDHSTAT028', 'GESUNDHSTAT025', 2, 'Other therapists'' practices (physio …)', 'Praxen sonstiger medizinischer Berufe', 16, NULL),
  ('provider', 'EINRICHT01', 'GESUNDHSTAT033', 2, 'Hospitals', 'Krankenhäuser', 21, NULL),
  ('provider', 'GESUNDHSTAT035', 'GESUNDHSTAT033', 2, 'Nursing homes (inpatient care)', '(Teil-)stationäre Pflege', 22, NULL),
  ('provider', 'GESUNDHSTAT034', 'GESUNDHSTAT033', 2, 'Prevention and rehab clinics', 'Vorsorge- / Rehabilitationseinrichtungen', 23, NULL)
) t(dim, code, parent, level, name, name_de, sort, color)
) TO (getvariable('out') || '/gar_dims.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ disease costs
CREATE OR REPLACE TEMP TABLE icd_names AS
FROM read_csv(getvariable('icd_csv'), header = true, delim = ',', quote = '"', columns = {'code': 'VARCHAR', 'name': 'VARCHAR'});

CREATE OR REPLACE TEMP TABLE kk AS
SELECT time::INT AS year, coalesce(replace("2_variable_attribute_code", 'ICD10-', ''), 'TOTAL') AS code,
       "2_variable_attribute_label" AS name_de,
       max(CASE WHEN value = '-' THEN 0 ELSE try_cast(replace(value, ',', '.') AS DOUBLE) END) FILTER (WHERE value_variable_code = 'KOS025') AS mio,
       max(CASE WHEN value = '-' THEN 0 ELSE try_cast(replace(value, ',', '.') AS DOUBLE) END) FILTER (WHERE value_variable_code = 'KOS029') AS eur_per_head
FROM read_csv(getvariable('d') || '23631-0001.csv', delim = ';', all_varchar = true)
GROUP BY ALL;

-- the ICD tree from the code ranges: a code's parent is the narrowest other
-- code whose range contains it ('A00-T98', all diseases without U and Z, is
-- an aggregate beside the tree); the chapters hang under TOTAL
CREATE OR REPLACE TEMP TABLE codes AS
SELECT DISTINCT code, substr(code, 1, 3) AS lo,
       CASE WHEN regexp_matches(code, '^[A-Z][0-9]{2}-[A-Z][0-9]{2}$') THEN substr(code, 5, 3) ELSE substr(code, 1, 3) END AS hi
FROM kk WHERE code NOT IN ('TOTAL', 'A00-T98');
CREATE OR REPLACE TEMP TABLE tree AS
SELECT c.code,
       coalesce((SELECT p.code FROM codes p
                 WHERE p.code <> c.code AND p.lo <= c.lo AND c.hi <= p.hi AND (p.lo, p.hi) <> (c.lo, c.hi)
                 ORDER BY p.lo DESC, p.hi ASC LIMIT 1),
                -- K03-6 / K08-1 (sub-codes of K03, K08): the narrowest range around their 3-character code
                (SELECT p.code FROM codes p WHERE p.code <> c.code AND p.lo <= c.lo AND c.hi <= p.hi
                 ORDER BY p.lo DESC, p.hi ASC LIMIT 1),
                'TOTAL') AS parent
FROM codes c;
-- the chapter of each code: walk up to the code under TOTAL
CREATE OR REPLACE TEMP TABLE chap AS
WITH RECURSIVE w(code, cur, depth) AS (
  SELECT code, code, 1 FROM tree
  UNION ALL
  SELECT w.code, t.parent, w.depth + 1 FROM w JOIN tree t ON t.code = w.cur WHERE t.parent <> 'TOTAL')
SELECT code, arg_max(cur, depth) AS chapter, max(depth) AS level FROM w GROUP BY code;

COPY (
SELECT k.year, k.code, coalesce(t.parent, CASE k.code WHEN 'TOTAL' THEN NULL ELSE 'TOTAL' END) AS parent,
       coalesce(c.chapter, k.code) AS chapter,
       CASE k.code WHEN 'TOTAL' THEN 0 WHEN 'A00-T98' THEN -1 ELSE c.level END AS level,
       coalesce(n.name, CASE k.code WHEN 'TOTAL' THEN 'Alle Krankheiten und sonstigen Anlässe' ELSE k.name_de END) AS name,
       k.name_de, k.mio, k.eur_per_head
FROM kk k LEFT JOIN tree t USING (code) LEFT JOIN chap c USING (code) LEFT JOIN icd_names n USING (code)
ORDER BY k.year, k.code
) TO (getvariable('out') || '/dis_costs.parquet') (FORMAT parquet);

-- by chapter, sex and age (5-year groups)
COPY (
SELECT time::INT AS year,
       CASE "2_variable_attribute_code" WHEN 'GESM' THEN 'Men' WHEN 'GESW' THEN 'Women' ELSE 'All' END AS sex,
       coalesce("3_variable_attribute_label", 'All ages') AS age_de,
       coalesce(try_cast(regexp_extract("3_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), -1) AS age_from,
       coalesce(replace("4_variable_attribute_code", 'ICD10-', ''), 'TOTAL') AS chapter,
       CASE WHEN value = '-' THEN 0 ELSE try_cast(replace(value, ',', '.') AS DOUBLE) END AS mio
FROM read_csv(getvariable('d') || '23631-0005.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'KOS025'
ORDER BY year, sex, age_from, chapter
) TO (getvariable('out') || '/dis_age.parquet') (FORMAT parquet);

-- by chapter and provider (both sexes), chapters and the total only
COPY (
SELECT time::INT AS year,
       coalesce("3_variable_attribute_code", 'TOTAL') AS provider_code,
       coalesce("3_variable_attribute_label", 'Insgesamt') AS provider_de,
       CASE "3_variable_attribute_code"
         WHEN 'GEINR-1' THEN 'Public health service' WHEN 'GEINR-2' THEN 'Outpatient providers'
         WHEN 'GEINR-21' THEN 'Doctors'' practices' WHEN 'GEINR-22' THEN 'Dental practices'
         WHEN 'GEINR-23' THEN 'Other therapists'' practices' WHEN 'GEINR-24' THEN 'Pharmacies'
         WHEN 'GEINR-25' THEN 'Medical retail and crafts' WHEN 'GEINR-26' THEN 'Outpatient nursing care'
         WHEN 'GEINR-3' THEN 'Inpatient and day care' WHEN 'GEINR-31' THEN 'Hospitals'
         WHEN 'GEINR-32' THEN 'Prevention and rehab clinics' WHEN 'GEINR-33' THEN 'Nursing homes (inpatient care)'
         WHEN 'GEINR-4' THEN 'Ambulance and rescue' WHEN 'GEINR-5' THEN 'Private households'
         WHEN 'GEINR-6' THEN 'Administration and other' ELSE 'All providers' END AS provider,
       CASE WHEN "3_variable_attribute_code" IN ('GEINR-1', 'GEINR-2', 'GEINR-3', 'GEINR-4', 'GEINR-5', 'GEINR-6') THEN 1
            WHEN "3_variable_attribute_code" IS NULL THEN 0 ELSE 2 END AS level,
       coalesce(replace("4_variable_attribute_code", 'ICD10-', ''), 'TOTAL') AS code,
       CASE WHEN value = '-' THEN 0 ELSE try_cast(replace(value, ',', '.') AS DOUBLE) END AS mio
FROM read_csv(getvariable('d') || '23631-0004.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'KOS025' AND "2_variable_attribute_code" IS NULL
  AND (coalesce(replace("4_variable_attribute_code", 'ICD10-', ''), 'TOTAL') IN (SELECT code FROM tree WHERE parent = 'TOTAL')
       OR "4_variable_attribute_code" IS NULL)
ORDER BY year, provider_code, code
) TO (getvariable('out') || '/dis_provider.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ hospitals
COPY (
WITH a AS (
  SELECT time::INT AS year, value_variable_code AS v, try_cast(replace(value, ',', '.') AS DOUBLE) AS x
  FROM read_csv(getvariable('d') || '23111-0001.csv', delim = ';', all_varchar = true)
  UNION ALL
  SELECT time::INT, value_variable_code, try_cast(replace(value, ',', '.') AS DOUBLE)
  FROM read_csv(getvariable('d') || '23121-0001.csv', delim = ';', all_varchar = true))
SELECT year,
       any_value(x) FILTER (WHERE v = 'GES024') AS hospitals,
       any_value(x) FILTER (WHERE v = 'BTT001') AS beds,
       any_value(x) FILTER (WHERE v = 'BTT010') AS beds_per_100k,
       any_value(x) FILTER (WHERE v = 'GES020') AS cases,
       any_value(x) FILTER (WHERE v = 'GES053') AS cases_per_100k,
       any_value(x) FILTER (WHERE v = 'GES012') AS avg_stay_days,
       any_value(x) FILTER (WHERE v = 'BTT004') AS occupancy_pct,
       any_value(x) FILTER (WHERE v = 'KOS013') / 1000 AS costs_mio,
       any_value(x) FILTER (WHERE v = 'KOS016') AS cost_per_case_eur
FROM a GROUP BY year ORDER BY year
) TO (getvariable('out') || '/hospitals.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ long-term care
COPY (
SELECT year(time::DATE) AS year,
       CASE "2_variable_attribute_code"
         WHEN 'PFL-HAUS-ANG' THEN 'Home care by relatives'
         WHEN 'PFL-HAUS-PFD' THEN 'Home care with a nursing service'
         WHEN 'PFL-VOLL' THEN 'Nursing home'
         WHEN 'PFL-GR1-L' THEN 'Care level 1 (other or none)'
         WHEN 'PFL-GR1-TEIL' THEN 'Care level 1 (day care)'
         ELSE 'All' END AS care_kind,
       try_cast(value AS BIGINT) AS people
FROM read_csv(getvariable('d') || '22421-0001.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'PFL001' AND "3_variable_attribute_code" IS NULL
  AND "4_variable_attribute_code" IS NULL
ORDER BY year, care_kind
) TO (getvariable('out') || '/care.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ staff (FTE)
COPY (
SELECT time::INT AS year, coalesce("2_variable_attribute_code", 'TOTAL') AS code,
       coalesce("2_variable_attribute_label", 'Insgesamt') AS provider_de,
       try_cast(replace(value, ',', '.') AS DOUBLE) AS fte_thousand
FROM read_csv(getvariable('d') || '23621-0006.csv', delim = ';', all_varchar = true)
WHERE "3_variable_attribute_code" IS NULL
ORDER BY year, code
) TO (getvariable('out') || '/staff.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ population, GDP
COPY (
WITH p AS (
  SELECT time::INT AS year, try_cast(value AS BIGINT) AS population
  FROM read_csv(getvariable('d') || '12411-0040.csv', delim = ';', all_varchar = true)
  WHERE "2_variable_attribute_code" IS NULL AND "3_variable_attribute_code" IS NULL),
y AS (
  SELECT time::INT AS year, try_cast(replace(value, ',', '.') AS DOUBLE) AS gdp_bn
  FROM read_csv(getvariable('d') || '81000-0001.csv', delim = ';', all_varchar = true)
  WHERE value_variable_code = 'VGR014' AND "2_variable_attribute_code" = 'VGRJPM')
SELECT year, p.population, y.gdp_bn FROM y FULL JOIN p USING (year) ORDER BY year
) TO (getvariable('out') || '/macro.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ consumer prices
COPY (
SELECT time::INT AS year, coalesce("2_variable_attribute_code", 'ALL') AS coicop,
       CASE coalesce("2_variable_attribute_code", 'ALL')
         WHEN 'ALL' THEN 'All items' WHEN 'CC13-06' THEN 'Health'
         WHEN 'CC13-0611' THEN 'Pharmaceuticals' WHEN 'CC13-0612' THEN 'Other medical products'
         WHEN 'CC13-0613' THEN 'Therapeutic appliances (glasses, hearing aids)'
         WHEN 'CC13-0621' THEN 'Doctors'' services' WHEN 'CC13-0622' THEN 'Dental services'
         WHEN 'CC13-0623' THEN 'Other health professionals (physio …)' WHEN 'CC13-063' THEN 'Hospital services' END AS name,
       try_cast(replace(value, ',', '.') AS DOUBLE) AS index_2020
FROM read_csv(getvariable('d') || '61111-0003.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'PREIS1'
  AND coalesce("2_variable_attribute_code", 'ALL') IN ('CC13-06', 'CC13-0611', 'CC13-0612', 'CC13-0613', 'CC13-0621', 'CC13-0622', 'CC13-0623', 'CC13-063')
UNION ALL
-- all items (61111-0001): the rows in index points, not the % change rows
SELECT time::INT, 'ALL', 'All items', try_cast(replace(value, ',', '.') AS DOUBLE)
FROM read_csv(getvariable('d') || '61111-0001.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'PREIS1' AND value_unit = '2020=100'
ORDER BY year, coicop
) TO (getvariable('out') || '/cpi.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ estimates from press releases
-- figures not (yet) in any table, typed in from the release named in each row (pipeline/estimates.csv)
COPY (FROM read_csv(getvariable('estimates_csv'), header = true, quote = '"'))
TO (getvariable('out') || '/estimates.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ disease costs per head by age and sex
COPY (
SELECT time::INT AS year,
       CASE "2_variable_attribute_code" WHEN 'GESM' THEN 'Men' WHEN 'GESW' THEN 'Women' ELSE 'All' END AS sex,
       coalesce(try_cast(regexp_extract("3_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), -1) AS age_from,
       CASE coalesce("3_variable_attribute_code", 'ALL')
         WHEN 'ALL' THEN 'All ages' WHEN 'ALT000B15' THEN 'Under 15' WHEN 'ALT015B30' THEN '15–29'
         WHEN 'ALT030B45' THEN '30–44' WHEN 'ALT045B65' THEN '45–64' WHEN 'ALT065B85' THEN '65–84'
         WHEN 'ALT085UM' THEN '85 and over' END AS age,
       max(try_cast(replace(value, ',', '.') AS DOUBLE)) FILTER (WHERE value_variable_code = 'KOS025') AS mio,
       max(try_cast(replace(value, ',', '.') AS DOUBLE)) FILTER (WHERE value_variable_code = 'KOS029') AS eur_per_head
FROM read_csv(getvariable('d') || '23631-0002.csv', delim = ';', all_varchar = true)
GROUP BY ALL ORDER BY year, sex, age_from
) TO (getvariable('out') || '/dis_age_head.parquet') (FORMAT parquet);

-- ------------------------------------------------------------------ short names of the ICD-10 chapters (chart labels)
COPY (
SELECT * FROM (VALUES
  ('A00-B99', 'Infections'), ('C00-D48', 'Cancer and tumours'), ('D50-D90', 'Blood and immune'),
  ('E00-E90', 'Metabolic (incl. diabetes)'), ('F00-F99', 'Mental disorders'), ('G00-G99', 'Nervous system'),
  ('H00-H59', 'Eye'), ('H60-H95', 'Ear'), ('I00-I99', 'Heart and circulation'), ('J00-J99', 'Respiratory'),
  ('K00-K93', 'Digestive (incl. teeth)'), ('L00-L99', 'Skin'), ('M00-M99', 'Musculoskeletal'),
  ('N00-N99', 'Kidney and genital'), ('O00-O99', 'Pregnancy and birth'), ('P00-P96', 'Newborn conditions'),
  ('Q00-Q99', 'Congenital'), ('R00-R99', 'Symptoms, unclassified'), ('S00-T98', 'Injuries and poisoning'),
  ('U00-U99', 'Special codes (COVID-19)'), ('Z00-Z99', 'Check-ups and other contacts')) t(chapter, short)
) TO (getvariable('out') || '/icd_chapters.parquet') (FORMAT parquet);
