-- Health spending per Land (Gesundheitsökonomische Gesamtrechnungen der
-- Länder, AG GGRdL, via the Regionaldatenbank Deutschland), 2008–2024.
-- In:  <raw>/regional/ggrdl_laender_tidy.csv (build_regional_tidy.sql)
-- Out: <out>/laender_total.parquet  year, iso, land, total_mio, per_head_eur, pct_gdp
--      <out>/laender_payer.parquet  year, iso, land, payer, mio, per_head_eur
--      <out>/laender_gkv.parquet    year, iso, land, level (group / item), grp, item,
--                                   mio, per_insured_eur (GKV only, by the insured's Land)
-- Land 'DE' is Germany. Source: Statistische Ämter des Bundes und der
-- Länder, AG GGRdL (reproduction with attribution).
CREATE OR REPLACE TEMP TABLE r AS
FROM read_csv(getvariable('raw') || '/regional/ggrdl_laender_tidy.csv', types = {'land_code': 'VARCHAR'});

COPY (
SELECT jahr AS year, iso_3166_2 AS iso, land,
       any_value(wert) FILTER (WHERE merkmal_code = 'GSAUS200') / 1000 AS total_mio,
       any_value(wert) FILTER (WHERE merkmal_code = 'GSAUS201') AS per_head_eur,
       any_value(wert) FILTER (WHERE merkmal_code = 'GSAUS203') AS pct_gdp
FROM r WHERE rdb_table = '88111-Z-01'
GROUP BY ALL ORDER BY year, iso
) TO (getvariable('out') || '/laender_total.parquet') (FORMAT parquet);

COPY (
SELECT jahr AS year, iso_3166_2 AS iso, land,
       CASE dim2_value
         WHEN 'Öffentliche Haushalte' THEN 'Public budgets'
         WHEN 'Gesetzliche Krankenversicherung' THEN 'Statutory health insurance (GKV)'
         WHEN 'Soziale Pflegeversicherung' THEN 'Long-term care insurance (SPV)'
         WHEN 'Gesetzliche Rentenversicherung' THEN 'Pension insurance'
         WHEN 'Gesetzliche Unfallversicherung' THEN 'Accident insurance'
         WHEN 'Private Krankenversicherung' THEN 'Private health insurance (PKV)'
         WHEN 'Arbeitgeber' THEN 'Employers'
         ELSE 'Households (out of pocket)' END AS payer,
       any_value(wert) FILTER (WHERE merkmal_code = 'GSAUS200') / 1000 AS mio,
       any_value(wert) FILTER (WHERE merkmal_code = 'GSAUS201') AS per_head_eur
FROM r WHERE rdb_table = '88111-Z-02' AND dim2_value_code IS NOT NULL
GROUP BY ALL ORDER BY year, iso, payer
) TO (getvariable('out') || '/laender_payer.parquet') (FORMAT parquet);

-- the 7 groups and 18 items of Leistungsarten; an item's group from the code
CREATE OR REPLACE TEMP TABLE names AS
SELECT * FROM (VALUES
 ('2201', 'Prevention'), ('2202', 'Physician services'), ('2203', 'Nursing and therapy'),
 ('2204', 'Board and lodging'), ('2205', 'Goods (drugs, aids, dentures)'), ('2206', 'Transport'), ('2207', 'Administration'),
 ('220101', 'General health protection'), ('220102', 'Health promotion'), ('220103', 'Early detection'), ('220104', 'Assessments and coordination'),
 ('220201', 'Basic physician services'), ('220202', 'Special physician services'), ('220203', 'Laboratory'), ('220204', 'Radiology'),
 ('220301', 'Nursing'), ('220302', 'Therapy'), ('220303', 'Maternity'), ('220400', 'Board and lodging'),
 ('220501', 'Pharmaceuticals'), ('220502', 'Medical aids'), ('220503', 'Dentures (material and lab)'), ('220504', 'Other medical supplies'),
 ('220600', 'Transport'), ('220700', 'Administration')) t(code, name);

COPY (
SELECT jahr AS year, iso_3166_2 AS iso, land,
       CASE dim2_code WHEN 'GSLSATR' THEN 'total' WHEN 'GSLST01' THEN 'group' ELSE 'item' END AS level,
       g.name AS grp, coalesce(i.name, g.name, 'Total') AS item,
       any_value(wert) FILTER (WHERE merkmal_code = 'GSAUS211') / 1000 AS mio,
       any_value(wert) FILTER (WHERE merkmal_code = 'GAUS201V') AS per_insured_eur
FROM r
LEFT JOIN names g ON g.code = substr(replace(r.dim2_value_code, 'GSLSTART', ''), 1, 4) AND r.dim2_code <> 'GSLSATR'
LEFT JOIN names i ON i.code = replace(r.dim2_value_code, 'GSLSTART', '') AND r.dim2_code = 'GSLST02'
WHERE rdb_table = '88112-Z-03'
GROUP BY ALL ORDER BY year, iso, level, grp, item
) TO (getvariable('out') || '/laender_gkv.parquet') (FORMAT parquet);
