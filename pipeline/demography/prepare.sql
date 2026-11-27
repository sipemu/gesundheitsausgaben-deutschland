-- Demografie, Schritt 1: Bevölkerung nach 5-Jahres-Altersgruppen und Kosten
-- je Kopf, als Eingabe für credentia (pipeline/demography/run.sh).
-- In:  <raw>/destatis/12411-0005.csv  Bevölkerung nach Altersjahren, 31.12., 1970–2025
--      <raw>/destatis/12421-0002.csv  16. koordinierte Bevölkerungsvorausberechnung
--                                     (Basis 2024), Varianten, Altersjahre, 2025–2070
--      <out>/dis_age.parquet          Krankheitskosten nach 5-Jahres-Altersgruppen
--                                     (2015, 2020, 2023, 2024)
-- Out: <work>/pop.parquet       year, variant, age_from (0, 5, …, 85 = 85+), pop
--                               (Jahresmittel aus zwei Stichtagen; variant 'Ist' bis 2025)
--      <work>/profile.csv       year, age, cost_per_head, log_c  (für credentia fit)
--      <work>/profile_pred.csv  age, year (leer: neue Ebene) – die Zeilen zum Vorhersagen
-- Altersgruppen enden bei 85+, weil die Fortschreibung (12411-0005) dort endet.

SET VARIABLE d = getvariable('raw') || '/destatis/';

-- Fortschreibung: Stichtag 31.12., Altersjahre 0 … 84, 85+ (ALT085UM)
CREATE OR REPLACE TEMP TABLE hist_end AS
SELECT year(time::DATE) AS year,
       least(5 * (coalesce(try_cast(regexp_extract("2_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), 85) // 5), 85) AS age_from,
       sum(try_cast(value AS BIGINT)) AS pop
FROM read_csv(getvariable('d') || '12411-0005.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'BEVSTD' AND "2_variable_attribute_code" IS NOT NULL
GROUP BY ALL;

-- Vorausberechnung: Tausend Personen, beide Geschlechter, Altersjahre 0 … 99, 100+
CREATE OR REPLACE TEMP TABLE proj_end AS
SELECT year(time::DATE) AS year, "2_variable_attribute_code" AS vcode, "2_variable_attribute_label" AS vlabel,
       least(5 * (coalesce(try_cast(regexp_extract("4_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), 100) // 5), 85) AS age_from,
       sum(try_cast(replace(value, ',', '.') AS DOUBLE) * 1000) AS pop
FROM read_csv(getvariable('d') || '12421-0002.csv', delim = ';', all_varchar = true)
WHERE "3_variable_attribute_code" IS NULL AND "4_variable_attribute_code" IS NOT NULL
  AND "4_variable_attribute_code" NOT LIKE '%INSG%'
  AND "2_variable_attribute_code" IN ('BEV-VARIANTE-01', 'BEV-VARIANTE-02', 'BEV-VARIANTE-03', 'BEV-VARIANTE-04', 'BEV-VARIANTE-05')
GROUP BY ALL;

-- Jahresmittel = Mittel aus dem Stichtag des Vorjahres und des Jahres
COPY (
WITH h AS (
  SELECT a.year, 'Ist' AS variant, a.age_from, (a.pop + b.pop) / 2.0 AS pop
  FROM hist_end a JOIN hist_end b ON b.year = a.year - 1 AND b.age_from = a.age_from),
p AS (
  -- 2026 ff.: der Vorausberechnungs-Stichtag des Vorjahres (2025: die Fortschreibung)
  SELECT a.year,
         CASE a.vcode WHEN 'BEV-VARIANTE-02' THEN 'Mittel (V2)'
                      WHEN 'BEV-VARIANTE-01' THEN 'Wenig Zuwanderung (V1)'
                      WHEN 'BEV-VARIANTE-03' THEN 'Viel Zuwanderung (V3)'
                      WHEN 'BEV-VARIANTE-04' THEN 'Älter (V4)'
                      WHEN 'BEV-VARIANTE-05' THEN 'Jünger (V5)' END AS variant,
         a.age_from,
         (a.pop + coalesce(b.pop, (SELECT h2.pop FROM hist_end h2 WHERE h2.year = a.year - 1 AND h2.age_from = a.age_from))) / 2.0 AS pop
  FROM proj_end a LEFT JOIN proj_end b ON b.vcode = a.vcode AND b.year = a.year - 1 AND b.age_from = a.age_from
  WHERE a.year >= 2026)
SELECT * FROM h UNION ALL SELECT * FROM p ORDER BY variant, year, age_from
) TO (getvariable('work') || '/pop.parquet') (FORMAT parquet);

-- Kosten je Kopf nach Altersgruppe (85–89 und 90+ zu 85+ zusammengefasst)
COPY (
WITH c AS (
  SELECT year, least(age_from, 85) AS age_from, sum(mio) * 1e6 AS cost
  FROM read_parquet(getvariable('out') || '/dis_age.parquet')
  WHERE chapter = 'TOTAL' AND age_from >= 0 AND sex IN ('All', 'Insgesamt')
  GROUP BY ALL)
SELECT c.year::VARCHAR AS year, 'a' || lpad(c.age_from::VARCHAR, 2, '0') AS age,
       c.cost / p.pop AS cost_per_head, ln(c.cost / p.pop) AS log_c
FROM c JOIN read_parquet(getvariable('work') || '/pop.parquet') p
  ON p.year = c.year AND p.age_from = c.age_from AND p.variant = 'Ist'
ORDER BY c.year, c.age_from
) TO (getvariable('work') || '/profile.csv') (HEADER);

-- die Zeilen zum Vorhersagen: jede Altersgruppe in einem neuen Jahr (Ebene 'neu')
COPY (
SELECT DISTINCT 'neu' AS year, 'a' || lpad(least(age_from, 85)::VARCHAR, 2, '0') AS age, NULL::DOUBLE AS log_c
FROM read_parquet(getvariable('out') || '/dis_age.parquet') WHERE age_from >= 0 ORDER BY age
) TO (getvariable('work') || '/profile_pred.csv') (HEADER);
