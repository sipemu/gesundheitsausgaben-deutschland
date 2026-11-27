-- Pflege: Anstieg der Pflegebedürftigen und der Leistungsausgaben der sozialen Pflegeversicherung,
-- zerlegt in Bevölkerungszahl, Alterung, Pflegequote je Altersgruppe und Ausgaben je Pflegebedürftigem.
-- In:  <raw>/destatis/22421-0001.csv (Pflegebedürftige nach Altersgruppen, alle zwei Jahre, Dezember),
--      <raw>/destatis/12411-0005.csv (Bevölkerung nach Altersjahren, 31.12.),
--      <out>/spv_years.parquet (Leistungsausgaben SPV), <out>/cpi.parquet
-- Out: <out>/care_quote.parquet   year, age_from, age, recipients, pop, quote (%)  (85+ zusammengefasst,
--                                 weil die Fortschreibung bei 85+ endet; Quote = Pflegebedürftige / Bevölkerung)
--      <out>/care_decomp.parquet  y0, y1, i, step, bn: Leistungsausgaben y0 → y1 in Schritten
-- Eigene Berechnung. Die Ausgaben je Pflegebedürftigem schließen alle Leistungsarten der SPV ein
-- (Pflegegeld, Sachleistung, Heim, Eigenanteilsbegrenzung …).
SET VARIABLE d = getvariable('raw') || '/destatis/';
CREATE OR REPLACE TEMP TABLE rec AS
SELECT year(time::DATE) AS year,
       least(5 * (try_cast(regexp_extract("4_variable_attribute_code", 'ALT(\d{3})', 1) AS INT) // 5), 85) AS age_from,
       sum(try_cast(value AS BIGINT)) AS recipients
FROM read_csv(getvariable('d') || '22421-0001.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'PFL001' AND "2_variable_attribute_code" IS NULL AND "3_variable_attribute_code" IS NULL
  AND "4_variable_attribute_code" IS NOT NULL
GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE pop AS
SELECT year(time::DATE) AS year,
       least(5 * (coalesce(try_cast(regexp_extract("2_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), 85) // 5), 85) AS age_from,
       sum(try_cast(value AS BIGINT)) AS pop
FROM read_csv(getvariable('d') || '12411-0005.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'BEVSTD' AND "2_variable_attribute_code" IS NOT NULL
GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE q AS
SELECT r.year, r.age_from, CASE WHEN r.age_from = 85 THEN '85+' ELSE r.age_from || '–' || (r.age_from + 4) END AS age,
       r.recipients, p.pop, 100.0 * r.recipients / p.pop AS quote
FROM rec r JOIN pop p USING (year, age_from);
COPY (FROM q ORDER BY year, age_from) TO (getvariable('out') || '/care_quote.parquet') (FORMAT parquet);

SET VARIABLE y0 = 2015;
SET VARIABLE y1 = (SELECT max(year) FROM q);
COPY (
WITH s AS (SELECT year, bn FROM read_parquet(getvariable('out') || '/spv_years.parquet') WHERE item_de = 'Leistungsausgaben'),
c AS (SELECT year, index_2020 AS p FROM read_parquet(getvariable('out') || '/cpi.parquet') WHERE coicop = 'ALL'),
z AS (
  SELECT (SELECT bn FROM s WHERE year = getvariable('y0')) AS s0, (SELECT bn FROM s WHERE year = getvariable('y1')) AS s1,
         (SELECT sum(pop) FROM q WHERE year = getvariable('y1')) / (SELECT sum(pop) FROM q WHERE year = getvariable('y0')) AS fn,
         (SELECT sum(recipients) FROM q WHERE year = getvariable('y0')) AS r0,
         (SELECT sum(recipients) FROM q WHERE year = getvariable('y1')) AS r1,
         (SELECT sum(b.pop * a.quote / 100) FROM q a JOIN q b ON b.age_from = a.age_from AND b.year = getvariable('y1') WHERE a.year = getvariable('y0')) AS r_demo,
         (SELECT p FROM c WHERE year = getvariable('y1')) / (SELECT p FROM c WHERE year = getvariable('y0')) AS fp)
SELECT getvariable('y0') AS y0, getvariable('y1') AS y1, i, step, bn FROM z,
LATERAL (VALUES
  (1, getvariable('y0')::VARCHAR, s0),
  (2, 'Bevölkerungszahl', s0 * (fn - 1)),
  (3, 'Alterung', s0 * r_demo / r0 - s0 * fn),
  (4, 'Pflegequote je Alter', s0 * r1 / r0 - s0 * r_demo / r0),
  (5, 'Preise', s0 * r1 / r0 * (fp - 1)),
  (6, 'Real je Pflegebedürftigem', s1 - s0 * r1 / r0 * fp),
  (7, getvariable('y1')::VARCHAR, s1)) t(i, step, bn)
ORDER BY i
) TO (getvariable('out') || '/care_decomp.parquet') (FORMAT parquet);
