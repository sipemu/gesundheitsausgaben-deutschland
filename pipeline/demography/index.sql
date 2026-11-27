-- Demografie, Schritt 2: Altersstruktur-Index und altersbereinigte Ausgaben.
-- In:  <work>/pop.parquet, <work>/profile_draws.csv (credentia predict: log-Kosten je Kopf
--      je Altersgruppe in einem neuen Jahr, 2000 Draws), <out>/gar_cube.parquet, <out>/estimates.parquet
-- Out: <work>/index.parquet   year, variant, draw, n (Einwohner), d (Index: Bedarf je Einwohner,
--                             Bezugsjahr = 1, base_year aus run.sh, Standard 2017), w = n * d
--                             (bedarfsgewichtete Bevölkerung, in Einwohnern mit der Altersstruktur des Bezugsjahres)
--      <work>/actuals.csv     series_id, date, y, 1992–2024: die Reihen, die credentia forecast fortschreibt:
--                             altersbereinigt = ln(Ausgaben je bedarfsgewichtetem Einwohner, €),
--                             je_einwohner = ln(Ausgaben je Einwohner, €) zum Vergleich (ohne Bereinigung)
--
-- Das Profil r_a ist relativ: Kosten je Kopf der Altersgruppe a geteilt durch die Kosten je
-- Kopf im Mittel der Bevölkerung des Bezugsjahres (base_year). Der Index d_t = Σ pop_a,t r_a / Σ pop_a,t
-- sagt, wie viel Versorgung ein Einwohner im Jahr t bei gleichen Kosten je Altersgruppe braucht, gemessen
-- am Bezugsjahr. Die Normierung ist ein fester Faktor: Wachstumsraten und Verhältnisse (Alterung,
-- Simulation) hängen nicht von ihr ab, nur die Niveaus (€ je bedarfsgewichtetem Einwohner).

CREATE OR REPLACE TEMP TABLE pr AS
SELECT draw, try_cast(substr(age, 2) AS INT) AS age_from, exp(value) AS c
FROM read_csv(getvariable('work') || '/profile_draws.csv');

CREATE OR REPLACE TEMP TABLE pop AS FROM read_parquet(getvariable('work') || '/pop.parquet');

-- relatives Profil je Draw (= 1 im Bevölkerungsmittel des Bezugsjahres)
CREATE OR REPLACE TEMP TABLE rel AS
SELECT pr.draw, pr.age_from, pr.c / sum(pr.c * p.pop) OVER (PARTITION BY pr.draw) * sum(p.pop) OVER (PARTITION BY pr.draw) AS r
FROM pr JOIN pop p ON p.age_from = pr.age_from AND p.year = getvariable('base_year') AND p.variant = 'Ist';

COPY (
SELECT p.year, p.variant, r.draw, sum(p.pop) AS n, sum(p.pop * r.r) / sum(p.pop) AS d, sum(p.pop * r.r) AS w
FROM pop p JOIN rel r USING (age_from)
WHERE p.year >= 1991
GROUP BY ALL ORDER BY variant, year, draw
) TO (getvariable('work') || '/index.parquet') (FORMAT parquet);

COPY (
SELECT r.draw, r.age_from, r.r FROM rel r ORDER BY draw, age_from
) TO (getvariable('work') || '/profile_rel.parquet') (FORMAT parquet);

-- die Reihe für credentia forecast: Mittel über die Draws
COPY (
WITH ix AS (SELECT year, avg(w) AS w FROM read_parquet(getvariable('work') || '/index.parquet') WHERE variant = 'Ist' GROUP BY year),
s AS (SELECT year, mio * 1e6 AS spend FROM read_parquet(getvariable('out') || '/gar_cube.parquet')
      WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL')
SELECT 'altersbereinigt' AS series_id, s.year::VARCHAR AS date, ln(s.spend / ix.w) AS y
FROM s JOIN ix USING (year)
UNION ALL
-- zum Vergleich: je Einwohner, ohne Altersbereinigung
SELECT 'je_einwohner', s.year::VARCHAR, ln(s.spend / ix.n)
FROM s JOIN (SELECT year, avg(n) AS n FROM read_parquet(getvariable('work') || '/index.parquet') WHERE variant = 'Ist' GROUP BY year) ix USING (year)
ORDER BY 1, 2
) TO (getvariable('work') || '/actuals.csv') (HEADER);
