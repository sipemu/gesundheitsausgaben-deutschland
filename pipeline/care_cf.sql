-- Pflege: Szenario „Trends von 1999–2015 fortgesetzt“ (ohne Pflegestärkungsgesetz II), Leistungsausgaben der SPV.
-- In:  <work>/cf_years.csv, <work>/cfq_draws.csv (ln Quote je Jahr und Draw, Trend 1999–2015), <work>/cfe_draws.csv
--      (ln reale Ausgaben je Pflegebedürftigem, Preise 2015, Trend 1999–2015), <work>/care_std.csv, <work>/cfe_fit.json
-- Ausgaben_cf,t,d = rec15_t · exp(qdraw_t,d) / Q_2015 · exp(edraw_t,d) · VPI_t/VPI_2015 / 1e9 (Mrd. €).
-- Die beiden Modelle sind getrennt geschätzt; ihre Draws werden je Draw-Nummer gepaart, also als unabhängig behandelt.
-- Out: <out>/care_cf.parquet  year, actual_bn, cf_bn, cf_q05, cf_q95, diff_bn, diff_q05, diff_q95, cum_diff, cum_q05, cum_q95
--                             (kumuliert ab 2017), cf_recipients (+ _q05/_q95), cf_eur (nominal je Pflegebedürftigem, + _q05/_q95),
--                             und in Stichtagsjahren: recipients, actual_eur, part_count (Mrd. €: (tatsächlich − Szenario-
--                             Pflegebedürftige) × Szenario-Ausgaben je Fall), part_case (tatsächliche Pflegebedürftige ×
--                             (tatsächliche − Szenario-Ausgaben je Fall)); part_count + part_case = diff (je Draw)
--      <out>/care_cf_fit.parquet  model, term, mean, q05, q50, q95, sd, converged, iterations, rows, formula
SET VARIABLE w = getvariable('work') || '/';
CREATE OR REPLACE TEMP TABLE y AS FROM read_csv(getvariable('w') || 'cf_years.csv');
CREATE OR REPLACE TEMP TABLE s AS FROM read_csv(getvariable('w') || 'care_std.csv');
SET VARIABLE q15 = (SELECT quote_std FROM s WHERE year = 2015);
CREATE OR REPLACE TEMP TABLE dd AS
SELECT y.year, qd.draw, y.actual_bn, s.recipients,
       y.rec15 * exp(qd.value) / getvariable('q15') AS r, exp(ed.value) * y.cpi_f AS e
FROM y JOIN read_csv(getvariable('w') || 'cfq_draws.csv') qd USING (year)
JOIN read_csv(getvariable('w') || 'cfe_draws.csv') ed ON ed.year = y.year AND ed.draw = qd.draw
LEFT JOIN s ON s.year = y.year;
CREATE OR REPLACE TEMP TABLE dd2 AS
SELECT *, r * e / 1e9 AS cf, actual_bn - r * e / 1e9 AS diff,
       sum(CASE WHEN year >= 2017 THEN actual_bn - r * e / 1e9 ELSE 0 END) OVER (PARTITION BY draw ORDER BY year) AS cum,
       (recipients - r) * e / 1e9 AS pc, recipients * (1e9 * actual_bn / recipients - e) / 1e9 AS pe
FROM dd;
COPY (
SELECT year, any_value(actual_bn) AS actual_bn,
       quantile_cont(cf, 0.5) AS cf_bn, quantile_cont(cf, 0.05) AS cf_q05, quantile_cont(cf, 0.95) AS cf_q95,
       quantile_cont(diff, 0.5) AS diff_bn, quantile_cont(diff, 0.05) AS diff_q05, quantile_cont(diff, 0.95) AS diff_q95,
       CASE WHEN year >= 2017 THEN quantile_cont(cum, 0.5) END AS cum_diff, CASE WHEN year >= 2017 THEN quantile_cont(cum, 0.05) END AS cum_q05,
       CASE WHEN year >= 2017 THEN quantile_cont(cum, 0.95) END AS cum_q95,
       quantile_cont(r, 0.5) AS cf_recipients, quantile_cont(r, 0.05) AS cf_recipients_q05, quantile_cont(r, 0.95) AS cf_recipients_q95,
       quantile_cont(e, 0.5) AS cf_eur, quantile_cont(e, 0.05) AS cf_eur_q05, quantile_cont(e, 0.95) AS cf_eur_q95,
       any_value(recipients) AS recipients, 1e9 * any_value(actual_bn) / any_value(recipients) AS actual_eur,
       quantile_cont(pc, 0.5) AS part_count, quantile_cont(pc, 0.05) AS part_count_q05, quantile_cont(pc, 0.95) AS part_count_q95,
       quantile_cont(pe, 0.5) AS part_case, quantile_cont(pe, 0.05) AS part_case_q05, quantile_cont(pe, 0.95) AS part_case_q95
FROM dd2 GROUP BY year ORDER BY year
) TO (getvariable('out') || '/care_cf.parquet') (FORMAT parquet);
COPY (
SELECT 'Pflegequote' AS model, u.term, u.mean, u.q05, u.q50, u.q95, u.sd, f.converged, f.iterations, f.rows,
       'log_q ~ 1 + t (altersstandardisierte Quote, t = Jahr − 2015, 1999–2015)' AS formula
FROM read_json(getvariable('w') || 'fit.json') f, unnest(f.summary) AS x(u) WHERE u.kind <> 'share'
UNION ALL
SELECT 'Ausgaben je Pflegebedürftigem', u.term, u.mean, u.q05, u.q50, u.q95, u.sd, f.converged, f.iterations, f.rows,
       'log_e ~ 1 + t (real, Preise 2015, t = Jahr − 2015, 1999–2015)'
FROM read_json(getvariable('w') || 'cfe_fit.json') f, unnest(f.summary) AS x(u) WHERE u.kind <> 'share'
) TO (getvariable('out') || '/care_cf_fit.parquet') (FORMAT parquet);

-- Übertragung auf die gesamten Gesundheitsausgaben (Destatis 23611, alle Ausgabenträger; 2025 Projektion aus estimates).
-- Gesamt_cf,t,d = Gesamt_t − s · Δ_SPV,t,d (t ≥ 2017), s = Anteil der SPV-Differenz, der ohne Reform tatsächlich weggefallen wäre
-- (der Rest wäre von Haushalten, Sozialhilfe usw. getragen worden). s = 1: keine Substitution (Obergrenze des Effekts);
-- s = 0,5: Annahme für die Untergrenze (siehe docs/methoden.md, Abschnitt 7: die GAR-Daten um 2017 geben keinen belastbaren Wert).
-- Out: <out>/care_cf_total.parquet  year, actual_bn, gdp_bn, pct_gdp_actual, je s ∈ {1; 0,5} (Suffix _s1 / _s05):
--      cf_bn, cf_q05, cf_q95, diff_bn, diff_q05, diff_q95 (Mrd. €), diff_pct (% der tatsächlichen Gesamtausgaben, + _q05/_q95),
--      diff_pp_gdp (Prozentpunkte des BIP, + _q05/_q95), pct_gdp_cf; nur im letzten Jahr mit GAR-Daten (2024): growth_actual,
--      growth_cf (mittleres jährliches Wachstum seit 2016, %, Median und 90 %)
CREATE OR REPLACE TEMP TABLE tot AS
SELECT year, mio / 1e3 AS bn FROM read_parquet(getvariable('out') || '/gar_cube.parquet')
WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL'
UNION ALL
SELECT year, value / 1e3 FROM read_parquet(getvariable('out') || '/estimates.parquet')
WHERE key = 'health_spending_total' AND year NOT IN (SELECT year FROM read_parquet(getvariable('out') || '/gar_cube.parquet'));
SET VARIABLE gy = (SELECT max(year) FROM read_parquet(getvariable('out') || '/gar_cube.parquet'));
SET VARIABLE t16 = (SELECT bn FROM tot WHERE year = 2016);
CREATE OR REPLACE TEMP TABLE td AS
SELECT d.year, d.draw, t.bn AS actual, m.gdp_bn, sv.s, t.bn - sv.s * d.diff AS cf, sv.s * d.diff AS dlt
FROM dd2 d JOIN tot t USING (year) JOIN read_parquet(getvariable('out') || '/macro.parquet') m USING (year),
     (VALUES (1.0), (0.5)) sv(s)
WHERE d.year >= 2017;
COPY (
WITH a AS (
  SELECT year, s, any_value(actual) AS actual_bn, any_value(gdp_bn) AS gdp_bn,
         quantile_cont(cf, 0.5) AS cf_bn, quantile_cont(cf, 0.05) AS cf_q05, quantile_cont(cf, 0.95) AS cf_q95,
         quantile_cont(dlt, 0.5) AS diff_bn, quantile_cont(dlt, 0.05) AS diff_q05, quantile_cont(dlt, 0.95) AS diff_q95,
         CASE WHEN year = getvariable('gy') THEN 100 * (power(any_value(actual) / getvariable('t16'), 1 / (year - 2016)) - 1) END AS growth_actual,
         CASE WHEN year = getvariable('gy') THEN quantile_cont(100 * (power(cf / getvariable('t16'), 1 / (year - 2016)) - 1), 0.5) END AS growth_cf,
         CASE WHEN year = getvariable('gy') THEN quantile_cont(100 * (power(cf / getvariable('t16'), 1 / (year - 2016)) - 1), 0.05) END AS growth_cf_q05,
         CASE WHEN year = getvariable('gy') THEN quantile_cont(100 * (power(cf / getvariable('t16'), 1 / (year - 2016)) - 1), 0.95) END AS growth_cf_q95
  FROM td GROUP BY year, s)
SELECT year, any_value(actual_bn) AS actual_bn, any_value(gdp_bn) AS gdp_bn, 100 * any_value(actual_bn) / any_value(gdp_bn) AS pct_gdp_actual,
       any_value(growth_actual) AS growth_actual,
       max(cf_bn) FILTER (WHERE s = 1) AS cf_bn_s1, max(cf_q05) FILTER (WHERE s = 1) AS cf_q05_s1, max(cf_q95) FILTER (WHERE s = 1) AS cf_q95_s1,
       max(diff_bn) FILTER (WHERE s = 1) AS diff_bn_s1, max(diff_q05) FILTER (WHERE s = 1) AS diff_q05_s1, max(diff_q95) FILTER (WHERE s = 1) AS diff_q95_s1,
       max(cf_bn) FILTER (WHERE s = 0.5) AS cf_bn_s05, max(cf_q05) FILTER (WHERE s = 0.5) AS cf_q05_s05, max(cf_q95) FILTER (WHERE s = 0.5) AS cf_q95_s05,
       max(diff_bn) FILTER (WHERE s = 0.5) AS diff_bn_s05, max(diff_q05) FILTER (WHERE s = 0.5) AS diff_q05_s05, max(diff_q95) FILTER (WHERE s = 0.5) AS diff_q95_s05,
       100 * max(diff_bn) FILTER (WHERE s = 1) / any_value(actual_bn) AS diff_pct_s1, 100 * max(diff_q05) FILTER (WHERE s = 1) / any_value(actual_bn) AS diff_pct_q05_s1,
       100 * max(diff_q95) FILTER (WHERE s = 1) / any_value(actual_bn) AS diff_pct_q95_s1,
       100 * max(diff_bn) FILTER (WHERE s = 0.5) / any_value(actual_bn) AS diff_pct_s05, 100 * max(diff_q05) FILTER (WHERE s = 0.5) / any_value(actual_bn) AS diff_pct_q05_s05,
       100 * max(diff_q95) FILTER (WHERE s = 0.5) / any_value(actual_bn) AS diff_pct_q95_s05,
       100 * max(diff_bn) FILTER (WHERE s = 1) / any_value(gdp_bn) AS diff_pp_gdp_s1, 100 * max(diff_q05) FILTER (WHERE s = 1) / any_value(gdp_bn) AS diff_pp_gdp_q05_s1,
       100 * max(diff_q95) FILTER (WHERE s = 1) / any_value(gdp_bn) AS diff_pp_gdp_q95_s1,
       100 * max(diff_bn) FILTER (WHERE s = 0.5) / any_value(gdp_bn) AS diff_pp_gdp_s05, 100 * max(diff_q05) FILTER (WHERE s = 0.5) / any_value(gdp_bn) AS diff_pp_gdp_q05_s05,
       100 * max(diff_q95) FILTER (WHERE s = 0.5) / any_value(gdp_bn) AS diff_pp_gdp_q95_s05,
       100 * max(cf_bn) FILTER (WHERE s = 1) / any_value(gdp_bn) AS pct_gdp_cf_s1, 100 * max(cf_bn) FILTER (WHERE s = 0.5) / any_value(gdp_bn) AS pct_gdp_cf_s05,
       max(growth_cf) FILTER (WHERE s = 1) AS growth_cf_s1, max(growth_cf_q05) FILTER (WHERE s = 1) AS growth_cf_q05_s1, max(growth_cf_q95) FILTER (WHERE s = 1) AS growth_cf_q95_s1,
       max(growth_cf) FILTER (WHERE s = 0.5) AS growth_cf_s05, max(growth_cf_q05) FILTER (WHERE s = 0.5) AS growth_cf_q05_s05, max(growth_cf_q95) FILTER (WHERE s = 0.5) AS growth_cf_q95_s05
FROM a GROUP BY year ORDER BY year
) TO (getvariable('out') || '/care_cf_total.parquet') (FORMAT parquet);
