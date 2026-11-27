-- Demografie, Schritt 5: aus den simulierten Wachstumsraten (credentia predict, 2000 Pfade je
-- Szenario: Parameterunsicherheit gemeinsam je Pfad, Zufallsschwankung je Jahr) die Ausgabenpfade.
-- In:  <work>/sims.parquet (credentia predict --terms all: row, scen_id, year, draw, term, value; term
--      'Intercept', 'pi', 'residual' und 'predicted' = ihre Summe = ga in %), scen_meta.parquet,
--      drv_fit.json (credentia fit), <out>/gar_cube.parquet
-- Out (into <out>):
--   sim_paths.parquet   variant, inflation, versorgung, year, bn (Median), bn_mean, q05, q25, q75, q95 (Mrd. €)
--   sim_sample.parquet  variant, inflation, versorgung, year, draw, bn: 40 Pfade je Szenario (Spaghetti)
--   sim_decomp.parquet  variant, inflation, versorgung, i, step, bn: 2024 → 2035 im Mittel der Pfade, zerlegt
--                       in Bevölkerungszahl, Alterung, Preise (Durchreichung × Preisdruck), mehr Versorgung
--                       je Person (Achsenabschnitt oder fester Wert), Zufall (Rest)
--   sim_coef.parquet    term, mean, q05, q95: das Treibermodell (Posterior)
-- Out (into <work>): paths.parquet  variant, inflation, versorgung, year, draw, bn (für steep.sql)
-- S_t = S_2024 · n_t / n_2024 · exp(Σ (ga + age) / 100): ga simuliert, age und n aus der Variante.
--
-- Szenarien „Mehr Versorgung je Person“ (versorgung): je Pfad und Jahr ist ga = a + b · pi + e (a, b je
-- Pfad aus dem Posterior, e die Zufallsschwankung des Jahres). 'Trend 1994–2024 fortgesetzt' nimmt a, wie
-- credentia es zieht (Mittel 2,0 % je Jahr, 90 % 1,1 bis 2,9). Die festen Szenarien ersetzen nur a durch
-- den festen Wert c (0, 1 oder 2 % je Jahr): ga = c + b · pi + e mit denselben Draws von b und e. Sie
-- behalten also die Unsicherheit der Durchreichung und die Zufallsschwankung, nicht die des
-- Achsenabschnitts (und nicht seine Korrelation mit b im Posterior).

CREATE OR REPLACE TEMP TABLE vs AS
SELECT * FROM (VALUES ('0 % je Jahr', 0.0), ('1 % je Jahr', 1.0), ('2 % je Jahr', 2.0), ('Trend 1994–2024 fortgesetzt', NULL)) t(versorgung, rate);
CREATE OR REPLACE TEMP TABLE sims AS
SELECT scen_id, year, draw, max(value) FILTER (WHERE term = 'predicted') AS pred, max(value) FILTER (WHERE term = 'Intercept') AS a
FROM read_parquet(getvariable('work') || '/sims.parquet') GROUP BY ALL;

CREATE OR REPLACE TEMP TABLE base AS
SELECT mio / 1000 AS bn FROM read_parquet(getvariable('out') || '/gar_cube.parquet')
WHERE year = 2024 AND payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL';
CREATE OR REPLACE TEMP TABLE meta AS FROM read_parquet(getvariable('work') || '/scen_meta.parquet');
CREATE OR REPLACE TEMP TABLE n24 AS
SELECT avg(n) AS n FROM read_parquet(getvariable('work') || '/index.parquet') WHERE variant = 'Ist' AND year = 2024;

CREATE OR REPLACE TEMP TABLE paths AS
SELECT m.variant, m.inflation, v.versorgung, s.year::INT AS year, s.draw,
       (SELECT bn FROM base) * m.n / (SELECT n FROM n24)
         * exp(sum((s.pred - CASE WHEN v.rate IS NULL THEN 0 ELSE s.a - v.rate END + m.age) / 100)
               OVER (PARTITION BY s.scen_id, v.versorgung, s.draw ORDER BY s.year)) AS bn
FROM sims s JOIN meta m ON m.scen_id = s.scen_id AND m.year = s.year, vs v;
COPY paths TO (getvariable('work') || '/paths.parquet') (FORMAT parquet);

COPY (
SELECT variant, inflation, versorgung, year, median(bn) AS bn, avg(bn) AS bn_mean,
       quantile_cont(bn, 0.05) AS q05, quantile_cont(bn, 0.25) AS q25,
       quantile_cont(bn, 0.75) AS q75, quantile_cont(bn, 0.95) AS q95
FROM paths GROUP BY ALL ORDER BY variant, inflation, versorgung, year
) TO (getvariable('out') || '/sim_paths.parquet') (FORMAT parquet);

COPY (SELECT * FROM paths WHERE draw < 40 ORDER BY variant, inflation, versorgung, draw, year)
TO (getvariable('out') || '/sim_sample.parquet') (FORMAT parquet);

-- das Modell
CREATE OR REPLACE TEMP TABLE coef AS
SELECT r.term, r.kind, r.mean, r.q05, r.q95
FROM (SELECT unnest(summary) AS r FROM read_json(getvariable('work') || '/drv_fit.json'));
COPY (SELECT term, kind, mean, q05, q95 FROM coef WHERE kind IN ('fixed', 'sigma'))
TO (getvariable('out') || '/sim_coef.parquet') (FORMAT parquet);

-- Zerlegung 2024 → letztes Jahr, mit den Posterior-Mitteln (log-additiv, in Mrd. € umgerechnet in der
-- Reihenfolge Bevölkerung, Alterung, Preise, Versorgung, Zufall)
COPY (
WITH last AS (SELECT max(year) AS y FROM meta),
a AS (
  SELECT m.variant, m.inflation,
         ln(max(m.n) FILTER (WHERE m.year = (SELECT y FROM last)) / (SELECT n FROM n24)) AS l_pop,
         sum(m.age) / 100 AS l_age,
         (SELECT mean FROM coef WHERE term = 'pi') * sum(sc.pi) / 100 AS l_price,
         count(*) / 100 AS l_years
  FROM meta m JOIN read_csv(getvariable('work') || '/scen.csv') sc ON sc.scen_id = m.scen_id AND sc.year = m.year
  GROUP BY ALL),
av AS (SELECT a.*, v.versorgung, coalesce(v.rate, (SELECT mean FROM coef WHERE term = 'Intercept')) * a.l_years AS l_real FROM a, vs v),
p AS (SELECT variant, inflation, versorgung, avg(bn) AS bn_end FROM paths WHERE year = (SELECT y FROM last) GROUP BY ALL),
z AS (
  SELECT av.*, p.bn_end, (SELECT bn FROM base) AS b0 FROM av JOIN p USING (variant, inflation, versorgung))
SELECT variant, inflation, versorgung, i, step, bn FROM z,
LATERAL (VALUES
  (1, '2024', b0),
  (2, 'Bevölkerungszahl', b0 * (exp(l_pop) - 1)),
  (3, 'Alterung', b0 * exp(l_pop) * (exp(l_age) - 1)),
  (4, 'Preise', b0 * exp(l_pop + l_age) * (exp(l_price) - 1)),
  (5, 'Mehr Versorgung', b0 * exp(l_pop + l_age + l_price) * (exp(l_real) - 1)),
  (6, 'Zufall', bn_end - b0 * exp(l_pop + l_age + l_price + l_real)),
  (7, (SELECT y FROM last)::VARCHAR, bn_end)) t(i, step, bn)
ORDER BY variant, inflation, versorgung, i
) TO (getvariable('out') || '/sim_decomp.parquet') (FORMAT parquet);
