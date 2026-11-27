-- Demografie, Schritt 3: die Dateien für das Dashboard „Demografie und Ausblick“.
-- In:  <work>/pop.parquet, index.parquet, profile_rel.parquet, profile.csv,
--      <work>/fc/report_forecast.csv, <work>/report.json (credentia forecast report --json),
--      <out>/gar_cube.parquet
-- Out (into <out>):
--   demo_profile.parquet   age_from, age, r (Kosten je Kopf relativ zum Bevölkerungsmittel des Bezugsjahres,
--                          Posterior-Mittel), r_lo, r_hi (90 %), und die beobachteten Profile je Jahr
--                          (kind = 'Modell' | 'beobachtet', year)
--   demo_index.parquet     year, variant, n (Einwohner), d (Altersstruktur-Index, Bezugsjahr = 1),
--                          d_lo, d_hi (90 %), share65 (Anteil 65+, %)
--   demo_history.parquet   year, spend_bn, n, d, per_head (€ je Einwohner), std_per_head (€ je
--                          bedarfsgewichtetem Einwohner), spend_std_bn (Ausgaben bei Altersstruktur
--                          des Bezugsjahres; base_year, Standard 2017), Wachstum in % und seine Zerlegung (Bevölkerung, Alterung, Rest)
--   demo_forecast.parquet  year, variant, model, bn (Median), bn_lo80, bn_hi80, bn_lo95, bn_hi95,
--                          bn_demo (nur Demografie: Ausgaben je bedarfsgewichtetem Einwohner auf dem
--                          Stand 2024), per_head
--   demo_facts.parquet     series, key, label, value, severity: die Fakten von credentia forecast
--   demo_pop.parquet       year, age_from, pop: Bevölkerung (Ist) nach 5-Jahres-Altersgruppen, 85+ zusammengefasst

CREATE OR REPLACE TEMP TABLE ix AS
SELECT year, variant, avg(n) AS n, avg(d) AS d, quantile_cont(d, 0.05) AS d_lo, quantile_cont(d, 0.95) AS d_hi, avg(w) AS w
FROM read_parquet(getvariable('work') || '/index.parquet') GROUP BY ALL;

-- Profil: Modell (credentia, Posterior) und die beobachteten Jahre
COPY (
WITH m AS (
  SELECT age_from, avg(r) AS r, quantile_cont(r, 0.05) AS r_lo, quantile_cont(r, 0.95) AS r_hi
  FROM read_parquet(getvariable('work') || '/profile_rel.parquet') GROUP BY age_from),
o AS (
  SELECT try_cast(year AS INT) AS year, try_cast(substr(age, 2) AS INT) AS age_from, cost_per_head AS c
  FROM read_csv(getvariable('work') || '/profile.csv')),
ob AS (
  SELECT o.year, o.age_from, o.c / (sum(o.c * p.pop) OVER (PARTITION BY o.year) / sum(p.pop) OVER (PARTITION BY o.year)) AS r
  FROM o JOIN read_parquet(getvariable('work') || '/pop.parquet') p ON p.year = o.year AND p.age_from = o.age_from AND p.variant = 'Ist')
SELECT 'Modell (credentia)' AS kind, NULL::INT AS year, age_from,
       CASE WHEN age_from = 85 THEN '85+' ELSE age_from || '–' || (age_from + 4) END AS age, r, r_lo, r_hi FROM m
UNION ALL
SELECT 'beobachtet ' || year, year, age_from,
       CASE WHEN age_from = 85 THEN '85+' ELSE age_from || '–' || (age_from + 4) END, r, NULL, NULL FROM ob
ORDER BY kind, age_from
) TO (getvariable('out') || '/demo_profile.parquet') (FORMAT parquet);

COPY (
SELECT i.year, i.variant, i.n, i.d, i.d_lo, i.d_hi,
       100 * sum(p.pop) FILTER (WHERE p.age_from >= 65) / sum(p.pop) AS share65
FROM ix i JOIN read_parquet(getvariable('work') || '/pop.parquet') p USING (year, variant)
GROUP BY ALL ORDER BY variant, year
) TO (getvariable('out') || '/demo_index.parquet') (FORMAT parquet);

-- Bevölkerung nach 5-Jahres-Altersgruppen (Ist, Jahresmittel): für die Gewichte des Bezugsjahres in den
-- Dashboards (Mehr Versorgung), auch in Jahren ohne Krankheitskostenrechnung
COPY (
SELECT year::INT AS year, age_from, pop FROM read_parquet(getvariable('work') || '/pop.parquet')
WHERE variant = 'Ist' ORDER BY year, age_from
) TO (getvariable('out') || '/demo_pop.parquet') (FORMAT parquet);

-- Historie: Ausgaben, altersbereinigt, und die Zerlegung des Wachstums (log-Beiträge in %)
COPY (
WITH s AS (
  SELECT c.year, c.mio / 1000 AS bn, i.n, i.d, i.w
  FROM read_parquet(getvariable('out') || '/gar_cube.parquet') c JOIN ix i ON i.year = c.year AND i.variant = 'Ist'
  WHERE c.payer = 'TOTAL' AND c.service = 'TOTAL' AND c.provider = 'TOTAL')
SELECT year, bn AS spend_bn, n, d,
       1e9 * bn / n AS per_head, 1e9 * bn / w AS std_per_head, bn / d AS spend_std_bn,
       100 * (bn / lag(bn) OVER w1 - 1) AS g_total,
       100 * ln(n / lag(n) OVER w1) AS g_pop,
       100 * ln(d / lag(d) OVER w1) AS g_age,
       100 * (ln(bn / lag(bn) OVER w1) - ln(n / lag(n) OVER w1) - ln(d / lag(d) OVER w1)) AS g_rest
FROM s WINDOW w1 AS (ORDER BY year) ORDER BY year
) TO (getvariable('out') || '/demo_history.parquet') (FORMAT parquet);

-- Prognose: credentia (log der Ausgaben je Kopf) × Bevölkerung der Variante; 2025 = Fortschreibung
COPY (
WITH f AS (
  SELECT series_id, 2024 + h AS year, median, lo_80, hi_80, lo_95, hi_95
  FROM read_csv(getvariable('work') || '/fc/report_forecast.csv') WHERE kind = 'forecast'),
v AS (SELECT DISTINCT variant FROM ix WHERE variant <> 'Ist'),
pv AS (
  -- je Variante: 2025 aus der Fortschreibung, ab 2026 die Vorausberechnung
  SELECT v.variant, i.year, i.n, i.w FROM v JOIN ix i ON i.variant = v.variant
  UNION ALL
  SELECT v.variant, i.year, i.n, i.w FROM v, ix i WHERE i.variant = 'Ist' AND i.year IN (2024, 2025)),
base AS (SELECT c.mio / 1000 AS bn FROM read_parquet(getvariable('out') || '/gar_cube.parquet') c
         WHERE c.year = 2024 AND c.payer = 'TOTAL' AND c.service = 'TOTAL' AND c.provider = 'TOTAL')
SELECT f.year, pv.variant,
       CASE f.series_id WHEN 'altersbereinigt' THEN 'Mit Demografie-Korrektur' ELSE 'Ohne Korrektur (je Einwohner)' END AS model,
       exp(f.median) * k.m / 1e9 AS bn, exp(f.lo_80) * k.m / 1e9 AS bn_lo80, exp(f.hi_80) * k.m / 1e9 AS bn_hi80,
       exp(f.lo_95) * k.m / 1e9 AS bn_lo95, exp(f.hi_95) * k.m / 1e9 AS bn_hi95,
       (SELECT bn FROM base) * pv.w / (SELECT w FROM ix WHERE variant = 'Ist' AND year = 2024) AS bn_demo,
       exp(f.median) * k.m / pv.n AS per_head
FROM f JOIN pv ON pv.year = f.year,
     LATERAL (SELECT CASE f.series_id WHEN 'altersbereinigt' THEN pv.w ELSE pv.n END AS m) k
ORDER BY model, variant, year
) TO (getvariable('out') || '/demo_forecast.parquet') (FORMAT parquet);

-- die Fakten der credentia-Prognose (Modellwahl, Güte im Backtest, Kalibrierung, Hinweise)
COPY (
WITH r AS (SELECT unnest(struct_extract(summary, 'series')) AS s FROM read_json(getvariable('work') || '/report.json', maximum_object_size = 100000000)),
f AS (SELECT s.series_id AS series, unnest(s.facts) AS f FROM r)
SELECT series, f.key, f.label, try_cast(f.value AS DOUBLE) AS value, f.severity FROM f
) TO (getvariable('out') || '/demo_facts.parquet') (FORMAT parquet);
