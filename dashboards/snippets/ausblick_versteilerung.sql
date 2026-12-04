-- Snippet für dashboards/drivers.sql, Tab „Ausblick bis 2035“: die Versteilerung des Altersprofils.
-- Einfügen nach der Zerlegung („Woher die … Mrd. € mehr kommen“), vor „alle Szenarien“.
-- Braucht die Variablen des Tabs: getvariable('var'), getvariable('infl'), getvariable('yh'),
-- getvariable('dy1'), getvariable('root'). Keine CREATE nötig; die Tabellen werden inline gelesen.
-- (Wer sie lieber oben bei den anderen Tabellen anlegt:
--   CREATE OR REPLACE TEMP TABLE stp AS FROM read_parquet(getvariable('root') || '/steep_profile.parquet');
--   CREATE OR REPLACE TEMP TABLE ste AS FROM read_parquet(getvariable('root') || '/sim_steep_effect.parquet');
--   CREATE OR REPLACE TEMP TABLE sds AS FROM read_parquet(getvariable('root') || '/sim_decomp_steep.parquet');
--   CREATE OR REPLACE TEMP TABLE sps AS FROM read_parquet(getvariable('root') || '/sim_paths_steep.parquet');)
-- Daten: pipeline/demography/steep.sql.

-- relative Steigung je Altersgruppe (β_a - β̄) mit 90-%-Bereich
SELECT 6::COL; SELECT 380::HEIGHT;
SELECT age ::DUMBBELL, round(q05, 2) AS "5 %" ::XMIN, round(q95, 2) AS "95 %" ::XMAX, ' %'::YFORMAT,
       replace(round(slope, 2)::VARCHAR, '.', ',') ::LABEL,
       (SELECT 'Kosten der Älteren wachsen schneller · ab 70 Jahren ' || replace(round(avg(slope), 1)::VARCHAR, '.', ',') ||
               ' Prozentpunkte je Jahr über dem Mittel (90-%-Bereich bei ' || count(*) FILTER (WHERE q05 > 0) || ' von ' || count(*) || ' Gruppen über null)'
        FROM read_parquet(getvariable('root') || '/steep_profile.parquet') WHERE age_from >= 70) ::TITLE,
       'Wachstum der Krankheitskosten je Kopf einer Altersgruppe 2015–2024 gegenüber dem Bevölkerungsmittel (Prozentpunkte je Jahr; Punkte = 90-%-Bereich, Zahl = Median). Modell (credentia): log(Kosten je Kopf) = Altersgruppe + gemeinsamer Trend + Trend je Altersgruppe + Jahreseffekt; die Trends je Gruppe sind zum gemeinsamen Trend hin geschrumpft. Nominal wuchsen die Kosten je Kopf im Mittel der Gruppen um ' ||
         (SELECT replace(round(avg(nom), 1)::VARCHAR, '.', ',') FROM read_parquet(getvariable('root') || '/steep_profile.parquet')) ||
         ' % je Jahr. Nur vier Jahre (2015, 2020, 2023, 2024): die Bereiche der mittleren Altersgruppen schließen null ein.'::INFO
FROM read_parquet(getvariable('root') || '/steep_profile.parquet')
ORDER BY age_from;

-- Mehrausgaben durch die Versteilerung je Jahr (Median und 90 % der Pfade)
SELECT 6::COL; SELECT 380::HEIGHT;
WITH e AS (
  SELECT year, d_bn, d_q05, d_q95 FROM read_parquet(getvariable('root') || '/sim_steep_effect.parquet')
  WHERE variant = getvariable('var') AND inflation = getvariable('infl')),
a AS (
  SELECT s.bn AS bn1, p.bn AS bn0 FROM read_parquet(getvariable('root') || '/sim_paths_steep.parquet') s
  JOIN read_parquet(getvariable('root') || '/sim_paths.parquet') p USING (variant, inflation, year)
  WHERE s.variant = getvariable('var') AND s.inflation = getvariable('infl') AND s.year = getvariable('yh'))
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, 'Mehrausgaben (Median)' ::CATEGORY, round(d_bn, 2) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(d_q05, 2) ::BAND_LOWER, round(d_q95, 2) ::BAND_UPPER, 'Mehrausgaben (Median):#c2410c'::COLORS, 'none'::LEGEND,
       'Mit Versteilerung ' || (SELECT round(bn1)::INT FROM a) || ' statt ' || (SELECT round(bn0)::INT FROM a) || ' Mrd. € im Jahr ' || getvariable('yh') ||
         ' · +' || (SELECT replace(round(d_bn, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || replace(round(d_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(d_q95, 1)::VARCHAR, '.', ',') || ')'
                    FROM e WHERE year = getvariable('yh')) ::TITLE,
       'Wie viel mehr die Pfade kosten, wenn die Kosten je Kopf der Altersgruppen weiter so auseinanderlaufen wie 2015–2024 (Mrd. €, nominal; Linie = Median, Band = 90 % der 2000 Pfade). Je Pfad: Ausgaben × d*/d, d* = Altersstruktur-Index mit dem fortgeschriebenen relativen Trend je Altersgruppe, d = mit festem Profil. Den gemeinsamen Trend enthält schon „Mehr Versorgung“; nur der Unterschied zwischen den Gruppen ist neu.'::INFO
FROM e ORDER BY year;

-- Zerlegung mit der Versteilerung
SELECT 12::COL; SELECT 360::HEIGHT;
WITH d AS (
  SELECT i, step, bn FROM read_parquet(getvariable('root') || '/sim_decomp_steep.parquet')
  WHERE variant = getvariable('var') AND inflation = getvariable('infl'))
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::WATERFALL, CASE WHEN i IN (1, 8) THEN 'total' END ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       'Die Versteilerung legt ' || (SELECT replace(round(max(bn) FILTER (WHERE step = 'Versteilerung'), 1)::VARCHAR, '.', ',') FROM d) ||
         ' Mrd. € auf die Alterung von ' || (SELECT round(max(bn) FILTER (WHERE step = 'Alterung'))::INT FROM d) || ' Mrd. € (+' ||
         (SELECT round(100 * max(bn) FILTER (WHERE step = 'Versteilerung') / max(bn) FILTER (WHERE step = 'Alterung'))::INT FROM d) || ' %)' ::TITLE,
       'Zerlegung ' || getvariable('dy1') || ' → ' || getvariable('yh') || ' wie im Wasserfall oben, mit dem zusätzlichen Schritt „Versteilerung“: die mittleren Mehrausgaben im Jahr ' || getvariable('yh') ||
         ', wenn die Kosten der Älteren weiter schneller wachsen als die der Jüngeren. Die übrigen Schritte bleiben unverändert; der Endwert ist das Mittel der Pfade mit Versteilerung.'::INFO
FROM d ORDER BY i;
