-- Demografie, Schritt 4: Daten für das Treibermodell und die Simulationsszenarien.
-- In:  <work>/index.parquet, <out>/gar_cube.parquet, <out>/cpi.parquet,
--      <raw>/destatis/81000-0001.csv (BIP, preisbereinigt, Kettenindex 2020 = 100)
-- Out: <work>/model.csv      year, g (Wachstum der Ausgaben je Einwohner, log, %), age (Wachstum des
--                            Altersstruktur-Index, %), infl (Verbraucherpreise, %), ga = g - age,
--                            pi = (infl + infl Vorjahr) / 2; 1994–2024: die Zeilen für credentia fit
--      <work>/scen.csv       scen_id, year, ga (leer), pi: je Szenario und Jahr 2025–2035 die Zeilen,
--                            für die credentia predict Pfade zieht
--      <work>/scen_meta.parquet  scen_id, variant, inflation, year, n, age, infl
--      <work>/bt_fit.csv, bt_pred.csv  Rückblick-Test (backtest.sql): die Zeilen von model.csv bis 2014
--                            (für credentia fit) und 2015–2024 mit leerem ga (für credentia predict,
--                            mit der tatsächlichen Inflation)
-- Szenarien: Bevölkerungsvariante (V1–V5) × Inflation (niedrig 1,5 %, Basis 2,0 %, hoch 3,0 %);
-- 2025 mit der beobachteten Inflation. (Das reale BIP je Einwohner war ohne Zusammenhang mit dem
-- Ausgabenwachstum, Koeffizient -0,1 [-0,4; 0,2], und ist nicht im Modell.)

CREATE OR REPLACE TEMP TABLE ixm AS
SELECT year, variant, avg(n) AS n, avg(d) AS d FROM read_parquet(getvariable('work') || '/index.parquet') GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE cpi AS
SELECT year, index_2020 AS p FROM read_parquet(getvariable('out') || '/cpi.parquet') WHERE coicop = 'ALL';
CREATE OR REPLACE TEMP TABLE gdp AS
SELECT time::INT AS year, try_cast(replace(value, ',', '.') AS DOUBLE) AS q
FROM read_csv(getvariable('raw') || '/destatis/81000-0001.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'VGR014' AND "2_variable_attribute_code" = 'VGRPKM';

CREATE OR REPLACE TEMP TABLE hy AS
SELECT s.year, s.mio, i.n, i.d, c.p, g.q / i.n AS qh
FROM (SELECT year, mio FROM read_parquet(getvariable('out') || '/gar_cube.parquet') WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL') s
JOIN ixm i ON i.year = s.year AND i.variant = 'Ist' JOIN cpi c ON c.year = s.year JOIN gdp g ON g.year = s.year;

CREATE OR REPLACE TEMP TABLE gr AS
SELECT year,
       100 * ln((mio / n) / lag(mio / n) OVER w) AS g,
       100 * ln(d / lag(d) OVER w) AS age,
       100 * ln(p / lag(p) OVER w) AS infl,
       100 * ln(qh / lag(qh) OVER w) AS gdp
FROM hy WINDOW w AS (ORDER BY year);
-- das Modell: ga = g - age (altersbereinigtes Wachstum je Einwohner) gegen den Preisdruck
-- pi = Mittel der Inflation dieses und des Vorjahres (verhandelte Preise folgen verzögert)
COPY (
SELECT year, g, age, infl, g - age AS ga, (infl + lag(infl) OVER (ORDER BY year)) / 2 AS pi
FROM gr QUALIFY g IS NOT NULL AND lag(infl) OVER (ORDER BY year) IS NOT NULL ORDER BY year
) TO (getvariable('work') || '/model.csv') (HEADER);

-- Szenarien
CREATE OR REPLACE TEMP TABLE sc AS
WITH v AS (SELECT DISTINCT variant FROM ixm WHERE variant <> 'Ist'),
i AS (SELECT * FROM (VALUES ('Inflation niedrig (1,5 %)', 1.5), ('Inflation 2 % (Basis)', 2.0), ('Inflation hoch (3 %)', 3.0)) t(inflation, rate)),
yrs AS (SELECT range AS year FROM range(2025, 2036)),
-- je Variante: 2024 und 2025 aus der Fortschreibung, ab 2026 die Vorausberechnung
pv AS (SELECT v.variant, x.year, x.n, x.d FROM v JOIN ixm x ON x.variant = v.variant
       UNION ALL SELECT v.variant, x.year, x.n, x.d FROM v, ixm x WHERE x.variant = 'Ist' AND x.year IN (2024, 2025))
SELECT dense_rank() OVER (ORDER BY v.variant, i.rate) AS scen_id, v.variant, i.inflation, y.year,
       a.n, 100 * ln(a.d / b.d) AS age,
       CASE WHEN y.year = 2025 THEN (SELECT 100 * ln(c1.p / c0.p) FROM cpi c1, cpi c0 WHERE c1.year = 2025 AND c0.year = 2024) ELSE i.rate END AS infl,
       0.8 AS gdp
FROM v, i, yrs y
JOIN pv a ON a.variant = v.variant AND a.year = y.year
JOIN pv b ON b.variant = v.variant AND b.year = y.year - 1;

COPY (SELECT scen_id, year, NULL::DOUBLE AS ga,
             (infl + coalesce(lag(infl) OVER (PARTITION BY scen_id ORDER BY year), (SELECT 100 * ln(c1.p / c0.p) FROM cpi c1, cpi c0 WHERE c1.year = 2024 AND c0.year = 2023))) / 2 AS pi
      FROM sc ORDER BY scen_id, year)
TO (getvariable('work') || '/scen.csv') (HEADER);
COPY (SELECT scen_id, variant, inflation, year, n, age, infl FROM sc ORDER BY scen_id, year)
TO (getvariable('work') || '/scen_meta.parquet') (FORMAT parquet);

-- Rückblick-Test: dasselbe Modell nur mit den Jahren bis 2014, dann 2015–2024 simuliert
COPY (SELECT year, ga, pi FROM read_csv(getvariable('work') || '/model.csv') WHERE year <= 2014 ORDER BY year)
TO (getvariable('work') || '/bt_fit.csv') (HEADER);
COPY (SELECT year, NULL::DOUBLE AS ga, pi FROM read_csv(getvariable('work') || '/model.csv') WHERE year BETWEEN 2015 AND 2024 ORDER BY year)
TO (getvariable('work') || '/bt_pred.csv') (HEADER);
