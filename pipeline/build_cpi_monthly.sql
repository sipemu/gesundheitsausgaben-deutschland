-- Monthly consumer price index, all items (Destatis GENESIS 61111-0002, 2020 = 100), continued
-- with the inflation projection of the federal government for the months not yet published.
--
--   duckdb -cmd "SET VARIABLE raw = '.cache/raw'; SET VARIABLE out = 'data/v1'; SET VARIABLE estimates_csv = 'pipeline/estimates.csv';" -f pipeline/build_cpi_monthly.sql
--
-- Writes <out>/cpi_monthly.parquet: year, month, index_2020, projected, rate_pct, source.
--   * published months: the Destatis value (projected = false, rate_pct NULL)
--   * a month not yet published (GENESIS "..."), up to December of the last projected year:
--     the same month of the previous year times (1 + rate / 100), rate = the projected annual
--     change of the Verbraucherpreisindex (key cpi_projection in pipeline/estimates.csv,
--     BMWE Herbstprojektion). Applied month by month, so a fully projected year averages
--     exactly the previous year times (1 + rate / 100).
-- Used by dashboards/insurance.sql (Preise 2017 for the 2026 quarters, the 2026 budget and the 2027 forecast).

SET VARIABLE d = getvariable('raw') || '/destatis/';

CREATE OR REPLACE TEMP TABLE vm AS
SELECT time::INT AS year,
       regexp_extract("1_variable_attribute_code", 'MONAT(\d\d)', 1)::INT AS month,
       try_cast(replace(value, ',', '.') AS DOUBLE) AS index_2020
FROM read_csv(getvariable('d') || '61111-0002.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'PREIS1' AND value_unit = '2020=100';

CREATE OR REPLACE TEMP TABLE rate AS
SELECT year::INT AS year, value::DOUBLE AS rate_pct, source || ', ' || url AS source
FROM read_csv(getvariable('estimates_csv'), header = true, quote = '"', all_varchar = true)
WHERE key = 'cpi_projection';

-- every month from the first published one to December of the last projected year
CREATE OR REPLACE TEMP TABLE grid AS
SELECT y AS year, m AS month
FROM range((SELECT min(year) FROM vm), greatest((SELECT max(year) FROM vm), (SELECT max(year) FROM rate)) + 1) t(y),
     range(1, 13) s(m);

COPY (
WITH RECURSIVE r(year, month, index_2020, projected, rate_pct, source) AS (
  -- published values
  SELECT g.year, g.month, v.index_2020, false, NULL::DOUBLE,
         'Destatis, GENESIS-Online 61111-0002'
  FROM grid g JOIN vm v USING (year, month) WHERE v.index_2020 IS NOT NULL
  UNION ALL
  -- next year's same month where it is not published: carried forward with the projected rate
  SELECT r.year + 1, r.month, r.index_2020 * (1 + p.rate_pct / 100), true, p.rate_pct, p.source
  FROM r JOIN rate p ON p.year = r.year + 1
  WHERE NOT EXISTS (SELECT 1 FROM vm v WHERE v.year = r.year + 1 AND v.month = r.month AND v.index_2020 IS NOT NULL)
)
SELECT year, month, make_date(year, month, 1) AS month_start, round(index_2020, 3) AS index_2020, projected, rate_pct, source
FROM r ORDER BY year, month
) TO (getvariable('out') || '/cpi_monthly.parquet') (FORMAT parquet);
