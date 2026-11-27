-- Pflege vorher/nachher (Pflegestärkungsgesetz II, 1.1.2017), Schritt 3: Vergleich mit dem fortgeschriebenen Trend.
-- In:  <work>/care_std.csv, <work>/draws.csv (credentia predict: ln(quote_std) 2017 … je Draw, Trend 1999–2015),
--      <work>/fit.json (credentia fit 'log_q ~ 1 + t'), <out>/care_quote.parquet, <out>/spv_years.parquet,
--      <raw>/destatis/22421-0001.csv (Art der Versorgung, für die Kategorie „Pflegegrad 1 ohne Leistungen
--      ambulanter Pflegedienste/Heime“)
-- Out: <out>/care_std.parquet       year, quote_std (%), recipients, recipients_at_2015_rates, quote_std_x (% ohne
--                                   die Pflegegrad-1-Kategorie), expected_q (Median), expected_q_q05/_q95, expected
--                                   (Personen, Median), expected_q05/_q95, gap (= recipients − expected), gap_q05/_q95,
--                                   gr1_only (Pflegegrad 1 ohne Leistungen der Dienste/Heime), eur_per_recipient,
--                                   gap_bn (gap × Leistungsausgaben je Pflegebedürftigem, Mrd. €, grobe Rechnung)
--      <out>/care_break_age.parquet  age_from, age, q1999, q2015, q2023, chg_before, chg_after (% je Jahr),
--                                   pp_before, pp_after (Prozentpunkte je Jahr), expected_2023, gap_2023
--                                   (Trend je Altersgruppe: OLS von ln q auf das Jahr, 1999–2015)
--      <out>/care_break_fit.parquet  term, mean, q05, q50, q95, sd, converged, iterations, rows, formula
-- Erwartet (ohne Bruch) = Pflegebedürftige bei Quoten 2015 und tatsächlicher Bevölkerung × exp(Draw) / quote_std_2015.
SET VARIABLE w = getvariable('work') || '/';
CREATE OR REPLACE TEMP TABLE s AS FROM read_csv(getvariable('w') || 'care_std.csv');
SET VARIABLE q15 = (SELECT quote_std FROM s WHERE year = 2015);
CREATE OR REPLACE TEMP TABLE d AS
SELECT dr.year, exp(dr.value) AS eq, s.recipients_at_2015_rates * exp(dr.value) / getvariable('q15') AS e, s.recipients
FROM read_csv(getvariable('w') || 'draws.csv') dr JOIN s USING (year);
-- Pflegegrad 1 ohne Leistungen der Pflegedienste/Heime (nur landesrechtliche oder keine), je Altersgruppe
CREATE OR REPLACE TEMP TABLE g1 AS
SELECT year(time::DATE) AS year,
       least(5 * (try_cast(regexp_extract("4_variable_attribute_code", 'ALT(\d{3})', 1) AS INT) // 5), 85) AS age_from,
       coalesce(sum(try_cast(value AS BIGINT)), 0) AS n, count(try_cast(value AS BIGINT)) AS nn
FROM read_csv(getvariable('raw') || '/destatis/22421-0001.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'PFL001' AND "2_variable_attribute_code" = 'PFL-GR1-L' AND "3_variable_attribute_code" IS NULL
  AND "4_variable_attribute_code" IS NOT NULL
GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE q AS FROM read_parquet(getvariable('out') || '/care_quote.parquet');
CREATE OR REPLACE TEMP TABLE sx AS
-- 2017 ist die Kategorie gesperrt („x“): dann NULL statt 0
SELECT a.year,
       CASE WHEN a.year >= 2017 AND sum(g.nn) = 0 THEN NULL ELSE sum(100.0 * (a.recipients - coalesce(g.n, 0)) / a.pop * b.pop) / sum(b.pop) END AS quote_std_x,
       CASE WHEN a.year >= 2017 AND sum(g.nn) = 0 THEN NULL ELSE sum(coalesce(g.n, 0)) END AS gr1_only
FROM q a JOIN q b ON b.age_from = a.age_from AND b.year = 2015 LEFT JOIN g1 g ON g.year = a.year AND g.age_from = a.age_from
GROUP BY a.year;
COPY (
WITH e AS (
  SELECT year, quantile_cont(eq, 0.5) AS expected_q, quantile_cont(eq, 0.05) AS expected_q_q05, quantile_cont(eq, 0.95) AS expected_q_q95,
         quantile_cont(e, 0.5) AS expected, quantile_cont(e, 0.05) AS expected_q05, quantile_cont(e, 0.95) AS expected_q95,
         quantile_cont(recipients - e, 0.5) AS gap, quantile_cont(recipients - e, 0.05) AS gap_q05, quantile_cont(recipients - e, 0.95) AS gap_q95
  FROM d GROUP BY year),
sp AS (SELECT year, bn FROM read_parquet(getvariable('out') || '/spv_years.parquet') WHERE item_de = 'Leistungsausgaben')
SELECT s.year, s.quote_std, s.recipients, s.recipients_at_2015_rates, sx.quote_std_x, sx.gr1_only,
       e.* EXCLUDE (year), 1e9 * sp.bn / s.recipients AS eur_per_recipient, e.gap * sp.bn / s.recipients AS gap_bn,
       e.gap_q05 * sp.bn / s.recipients AS gap_bn_q05, e.gap_q95 * sp.bn / s.recipients AS gap_bn_q95
FROM s JOIN sx USING (year) LEFT JOIN e USING (year) LEFT JOIN sp USING (year) ORDER BY s.year
) TO (getvariable('out') || '/care_std.parquet') (FORMAT parquet);

COPY (
WITH tr AS (
  SELECT age_from, regr_slope(ln(quote), year) AS b, regr_intercept(ln(quote), year) AS a
  FROM q WHERE year <= 2015 GROUP BY age_from),
w AS (
  SELECT age_from, any_value(age) AS age,
         max(quote) FILTER (WHERE year = 1999) AS q1999, max(quote) FILTER (WHERE year = 2015) AS q2015,
         max(quote) FILTER (WHERE year = 2023) AS q2023, max(pop) FILTER (WHERE year = 2023) AS pop2023,
         max(recipients) FILTER (WHERE year = 2023) AS r2023
  FROM q GROUP BY age_from)
SELECT w.age_from, w.age, w.q1999, w.q2015, w.q2023,
       100 * (power(q2015 / q1999, 1 / 16) - 1) AS chg_before, 100 * (power(q2023 / q2015, 1 / 8) - 1) AS chg_after,
       (q2015 - q1999) / 16 AS pp_before, (q2023 - q2015) / 8 AS pp_after,
       pop2023 * exp(tr.a + tr.b * 2023) / 100 AS expected_2023, r2023 - pop2023 * exp(tr.a + tr.b * 2023) / 100 AS gap_2023
FROM w JOIN tr USING (age_from) ORDER BY age_from
) TO (getvariable('out') || '/care_break_age.parquet') (FORMAT parquet);

COPY (
SELECT u.term, u.mean, u.q05, u.q50, u.q95, u.sd, f.converged, f.iterations, f.rows, 'log_q ~ 1 + t (t = Jahr − 2015, 1999–2015)' AS formula
FROM read_json(getvariable('w') || 'fit.json') f, unnest(f.summary) AS x(u) WHERE u.kind <> 'share'
) TO (getvariable('out') || '/care_break_fit.parquet') (FORMAT parquet);
