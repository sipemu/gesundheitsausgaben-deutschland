-- Demografie, Schritt 6b: die Versteilerung des Altersprofils in der Simulation.
-- In:  <work>/steep_draws.csv (credentia predict aus 'log_c ~ 1 + age + t + (0 + t | age) + (1 | year)':
--      log-Kosten je Kopf je Altersgruppe bei t = 0 und t = 1 ohne Jahreseffekt, 2000 gemeinsame
--      Draws; die Differenz je Draw ist die Steigung β_a), <work>/profile_rel.parquet (r_a je Draw,
--      index.sql), pop.parquet, paths.parquet (simulate.sql), scen_meta.parquet, <out>/gar_cube.parquet,
--      <out>/cpi.parquet, <out>/sim_decomp.parquet (simulate.sql)
-- Out (into <out>):
--   steep_profile.parquet     age_from, age ('0–4' … '85+'), slope, q05, q95 (β_a - β̄ in % je Jahr),
--                             p_pos (Anteil der Draws mit β_a > β̄), nom, nom_q05, nom_q95 (β_a, nominal),
--                             real, real_q05, real_q95 (β_a minus Verbraucherpreise 2015–2024, % je Jahr)
--   sim_paths_steep.parquet   wie sim_paths.parquet, die Pfade mal dem Faktor der Versteilerung
--   sim_decomp_steep.parquet  wie sim_decomp.parquet, mit dem Schritt 'Versteilerung' nach 'Alterung'
--   sim_steep_effect.parquet  variant, inflation, versorgung, year, d_bn, d_q05, d_q95 (Mehrausgaben durch die
--                             Versteilerung je Pfad, Mrd. €), pct, pct_q05, pct_q95 (f - 1 in %)
-- Out (into <work>): steep_factor.parquet  variant, year, draw, f (auch 'Ist' ab 2015, zur Kontrolle)
--
-- Nur die relative Steigung δ_a = β_a - β̄ ist neu (β̄ = Mittel der β_a mit den Anteilen der
-- Bevölkerung 2024): den gemeinsamen Trend enthält schon der Achsenabschnitt des Treibermodells.
-- Profil im Jahr t:  r*_a,t = r_a · exp(δ_a (t - 2024)), so normiert, dass die Bevölkerung 2024
-- in jedem Jahr denselben Index ergibt wie mit r_a (dann ist auch die Wahl von β̄ ohne Einfluss). Index d*_t = Σ s_a,t r*_a,t
-- (s = Anteile der Variante), Faktor f_t = d*_t / d_t mit d_t = Σ s_a,t r_a wie in index.sql.
-- Je Draw (Steigung, Profil und Treiberpfad mit derselben Draw-Nummer, die Draws der Modelle sind
-- unabhängig): S*_t = S_t · f_t.

CREATE OR REPLACE TEMP TABLE pop AS FROM read_parquet(getvariable('work') || '/pop.parquet');
CREATE OR REPLACE TEMP TABLE s24 AS
SELECT age_from, pop / sum(pop) OVER () AS s FROM pop WHERE variant = 'Ist' AND year = 2024;

-- Steigungen je Draw (log je Jahr) und relativ zum Bevölkerungsmittel 2024
CREATE OR REPLACE TEMP TABLE sl AS
WITH b AS (
  SELECT try_cast(substr(age, 2) AS INT) AS age_from, draw,
         max(value) FILTER (WHERE t = 1) - max(value) FILTER (WHERE t = 0) AS b
  FROM read_csv(getvariable('work') || '/steep_draws.csv') GROUP BY ALL)
SELECT b.age_from, b.draw, b.b, b.b - sum(b.b * s.s) OVER (PARTITION BY b.draw) AS delta
FROM b JOIN s24 s USING (age_from);

-- Profil je Draw und Jahresabstand τ = t - 2024, normiert auf die Bevölkerung 2024
CREATE OR REPLACE TEMP TABLE rstar AS
WITH tau AS (SELECT range AS tau FROM range(-9, 12)),
x AS (
  SELECT r.draw, r.age_from, tau.tau, r.r, r.r * exp(sl.delta * tau.tau) AS u
  FROM read_parquet(getvariable('work') || '/profile_rel.parquet') r
  JOIN sl USING (draw, age_from) , tau)
-- (× das Mittel von r 2024, damit f nicht vom Bezugsjahr der Normierung von r in index.sql abhängt)
SELECT x.draw, x.age_from, x.tau, x.r,
       x.u / sum(x.u * s.s) OVER (PARTITION BY x.draw, x.tau) * sum(x.r * s.s) OVER (PARTITION BY x.draw, x.tau) AS rs
FROM x JOIN s24 s USING (age_from);

-- Bevölkerung je Variante wie in model.sql: 2024 und 2025 aus der Fortschreibung, ab 2026 die
-- Vorausberechnung; dazu 'Ist' 2015–2024 (wie viel Versteilerung die Vergangenheit schon hatte)
CREATE OR REPLACE TEMP TABLE pv AS
WITH v AS (SELECT DISTINCT variant FROM pop WHERE variant <> 'Ist')
SELECT p.variant, p.year, p.age_from, p.pop FROM pop p WHERE p.variant <> 'Ist' AND p.year BETWEEN 2026 AND 2035
UNION ALL SELECT v.variant, p.year, p.age_from, p.pop FROM v, pop p WHERE p.variant = 'Ist' AND p.year IN (2024, 2025)
UNION ALL SELECT 'Ist', p.year, p.age_from, p.pop FROM pop p WHERE p.variant = 'Ist' AND p.year BETWEEN 2015 AND 2024;

COPY (
SELECT p.variant, p.year::INT AS year, r.draw, sum(p.pop * r.rs) / sum(p.pop * r.r) AS f
FROM pv p JOIN rstar r ON r.age_from = p.age_from AND r.tau = p.year - 2024
GROUP BY ALL ORDER BY variant, year, draw
) TO (getvariable('work') || '/steep_factor.parquet') (FORMAT parquet);

-- die Pfade aus simulate.sql (je Szenario der Versorgung), mal f
CREATE OR REPLACE TEMP TABLE meta AS FROM read_parquet(getvariable('work') || '/scen_meta.parquet');
CREATE OR REPLACE TEMP TABLE paths AS
SELECT p.*, p.bn * f.f AS bn_s
FROM read_parquet(getvariable('work') || '/paths.parquet') p
JOIN read_parquet(getvariable('work') || '/steep_factor.parquet') f USING (variant, year, draw);

COPY (
SELECT variant, inflation, versorgung, year, median(bn_s) AS bn, avg(bn_s) AS bn_mean,
       quantile_cont(bn_s, 0.05) AS q05, quantile_cont(bn_s, 0.25) AS q25,
       quantile_cont(bn_s, 0.75) AS q75, quantile_cont(bn_s, 0.95) AS q95
FROM paths GROUP BY ALL ORDER BY variant, inflation, versorgung, year
) TO (getvariable('out') || '/sim_paths_steep.parquet') (FORMAT parquet);

COPY (
SELECT variant, inflation, versorgung, year,
       median(bn_s - bn) AS d_bn, quantile_cont(bn_s - bn, 0.05) AS d_q05, quantile_cont(bn_s - bn, 0.95) AS d_q95,
       100 * median(bn_s / bn - 1) AS pct, 100 * quantile_cont(bn_s / bn - 1, 0.05) AS pct_q05,
       100 * quantile_cont(bn_s / bn - 1, 0.95) AS pct_q95
FROM paths GROUP BY ALL ORDER BY variant, inflation, versorgung, year
) TO (getvariable('out') || '/sim_steep_effect.parquet') (FORMAT parquet);

-- Zerlegung: die Schritte von sim_decomp.parquet unverändert; 'Versteilerung' ist der Unterschied
-- der mittleren Ausgaben im letzten Jahr mit und ohne Versteilerung (mit den Wechselwirkungen mit
-- Preisen, Versorgung und Zufall, weil f den ganzen Pfad skaliert); das Endjahr ist das Mittel mit.
COPY (
WITH last AS (SELECT max(year) AS y FROM meta),
e AS (SELECT variant, inflation, versorgung, avg(bn) AS bn0, avg(bn_s) AS bn1 FROM paths WHERE year = (SELECT y FROM last) GROUP BY ALL),
d AS (FROM read_parquet(getvariable('out') || '/sim_decomp.parquet'))
SELECT d.variant, d.inflation, d.versorgung, CASE WHEN d.i <= 3 THEN d.i ELSE d.i + 1 END AS i, d.step,
       CASE WHEN d.i = 7 THEN e.bn1 ELSE d.bn END AS bn
FROM d JOIN e USING (variant, inflation, versorgung)
UNION ALL
SELECT variant, inflation, versorgung, 4, 'Versteilerung', bn1 - bn0 FROM e
ORDER BY variant, inflation, versorgung, i
) TO (getvariable('out') || '/sim_decomp_steep.parquet') (FORMAT parquet);

-- die Steigungen für die Grafik (nominal; real: minus die mittlere Inflation 2015–2024)
COPY (
WITH cpi AS (
  SELECT 100 * ln(max(index_2020) FILTER (WHERE year = 2024) / max(index_2020) FILTER (WHERE year = 2015)) / 9 AS p
  FROM read_parquet(getvariable('out') || '/cpi.parquet') WHERE coicop = 'ALL')
SELECT age_from,
       CASE WHEN age_from = 85 THEN '85+' ELSE age_from::VARCHAR || '–' || (age_from + 4)::VARCHAR END AS age,
       100 * median(delta) AS slope, 100 * quantile_cont(delta, 0.05) AS q05, 100 * quantile_cont(delta, 0.95) AS q95,
       avg((delta > 0)::INT) AS p_pos,
       100 * median(b) AS nom, 100 * quantile_cont(b, 0.05) AS nom_q05, 100 * quantile_cont(b, 0.95) AS nom_q95,
       100 * median(b) - (SELECT p FROM cpi) AS real,
       100 * quantile_cont(b, 0.05) - (SELECT p FROM cpi) AS real_q05,
       100 * quantile_cont(b, 0.95) - (SELECT p FROM cpi) AS real_q95
FROM sl GROUP BY age_from ORDER BY age_from
) TO (getvariable('out') || '/steep_profile.parquet') (FORMAT parquet);
