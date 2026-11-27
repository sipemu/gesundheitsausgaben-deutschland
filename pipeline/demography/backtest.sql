-- Demografie, Schritt 5b: Rückblick-Test des Treibermodells. Dasselbe Modell 'ga ~ 1 + pi' (Prior der
-- Durchreichung Normal(1; 0,3)) nur mit den Jahren 1994–2014 geschätzt, dann 2015–2024 simuliert wie
-- in simulate.sql (2000 Pfade, Parameter je Pfad aus dem Posterior, Zufall je Jahr), verankert an den
-- Ausgaben 2014, mit der tatsächlichen Bevölkerung, Alterung und Inflation (die Simulation kennt also
-- die Preise; ein echter Ausblick müsste sie annehmen). Der Altersstruktur-Index nutzt das Altersprofil
-- 2015–2024 (wie überall); das ist ein kleiner Vorgriff auf Daten nach 2014.
-- In:  <work>/bt_sims.parquet (row, year, draw, value = ga in %), bt_fit.json, model.csv, index.parquet,
--      <out>/gar_cube.parquet
-- Out: <out>/sim_backtest.parquet  year (2014–2024), actual (Mrd. €), bn (Median), q05, q25, q75, q95,
--      inside (actual im 90-%-Bereich), a_mean, a_q05, a_q95 (Achsenabschnitt bis 2014, % je Jahr),
--      b_mean (Durchreichung bis 2014), ga_actual (mittleres ga 2015–2024 tatsächlich, % je Jahr)

CREATE OR REPLACE TEMP TABLE act AS
SELECT year, mio / 1000 AS bn FROM read_parquet(getvariable('out') || '/gar_cube.parquet')
WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL' AND year BETWEEN 2014 AND 2024;
CREATE OR REPLACE TEMP TABLE ist AS
SELECT year, avg(n) AS n FROM read_parquet(getvariable('work') || '/index.parquet') WHERE variant = 'Ist' GROUP BY year;
CREATE OR REPLACE TEMP TABLE mdl AS FROM read_csv(getvariable('work') || '/model.csv');
CREATE OR REPLACE TEMP TABLE coef AS
SELECT r.term, r.mean, r.q05, r.q95 FROM (SELECT unnest(summary) AS r FROM read_json(getvariable('work') || '/bt_fit.json'));

CREATE OR REPLACE TEMP TABLE bp AS
SELECT s.year::INT AS year, s.draw,
       (SELECT bn FROM act WHERE year = 2014) * i.n / (SELECT n FROM ist WHERE year = 2014)
         * exp(sum((s.value + m.age) / 100) OVER (PARTITION BY s.draw ORDER BY s.year)) AS bn
FROM read_parquet(getvariable('work') || '/bt_sims.parquet') s
JOIN mdl m ON m.year = s.year JOIN ist i ON i.year = s.year;

COPY (
WITH q AS (
  SELECT year, median(bn) AS bn, quantile_cont(bn, 0.05) AS q05, quantile_cont(bn, 0.25) AS q25,
         quantile_cont(bn, 0.75) AS q75, quantile_cont(bn, 0.95) AS q95
  FROM bp GROUP BY year
  UNION ALL SELECT 2014, bn, bn, bn, bn, bn FROM act WHERE year = 2014)
SELECT q.year, a.bn AS actual, q.bn, q.q05, q.q25, q.q75, q.q95, a.bn BETWEEN q.q05 AND q.q95 AS inside,
       (SELECT mean FROM coef WHERE term = 'Intercept') AS a_mean,
       (SELECT q05 FROM coef WHERE term = 'Intercept') AS a_q05,
       (SELECT q95 FROM coef WHERE term = 'Intercept') AS a_q95,
       (SELECT mean FROM coef WHERE term = 'pi') AS b_mean,
       (SELECT avg(ga) FROM mdl WHERE year BETWEEN 2015 AND 2024) AS ga_actual
FROM q JOIN act a USING (year) ORDER BY q.year
) TO (getvariable('out') || '/sim_backtest.parquet') (FORMAT parquet);
