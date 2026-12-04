-- Snippet für dashboards/drivers.sql, Tab „Pflege“: Szenario „Trend 1999–2015 fortgesetzt“ (Trends vor dem Pflegestärkungsgesetz II von 2017; kein Ergebnis „ohne Reform“)
-- für die Leistungsausgaben der sozialen Pflegeversicherung. Einfügen nach pflege_vorher_nachher.sql (oder ans Ende des Tabs „Pflege“).
-- Braucht nur getvariable('root'); keine CREATE nötig, die Tabellen werden inline gelesen.
-- (Wer sie lieber oben bei den anderen Tabellen anlegt:
--   CREATE OR REPLACE TEMP TABLE ccf AS FROM read_parquet(getvariable('root') || '/care_cf.parquet');
--   CREATE OR REPLACE TEMP TABLE ccff AS FROM read_parquet(getvariable('root') || '/care_cf_fit.parquet');)
-- Daten: pipeline/care_break.sh (care_cf.sql); Methode: docs/methoden.md, Abschnitt 7.

-- tatsächliche Leistungsausgaben gegen das Szenario
SELECT 8::COL; SELECT 400::HEIGHT;
WITH c AS (FROM read_parquet(getvariable('root') || '/care_cf.parquet')),
l AS (
  SELECT year, 'Tatsächlich' AS s, bn AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi
  FROM read_parquet(getvariable('root') || '/spv_years.parquet') WHERE item_de = 'Leistungsausgaben' AND year >= 1999 AND year <= (SELECT max(year) FROM c)
  UNION ALL
  SELECT year, 'Trend 1999–2015 fortgesetzt (Median)', cf_bn, cf_q05, cf_q95 FROM c)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(lo, 1) ::BAND_LOWER, round(hi, 1) ::BAND_UPPER, 'top'::LEGEND,
       'Tatsächlich:#111827; Trend 1999–2015 fortgesetzt (Median):#9ca3af'::COLORS,
       CASE WHEN s = 'Tatsächlich' THEN 'solid' ELSE 'flow' END ::LINESTYLE,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       (SELECT 'Szenario „Trend 1999–2015 fortgesetzt“ · ' || year || ' etwa ' || round(cf_bn)::INT || ' statt ' || round(actual_bn)::INT || ' Mrd. € Leistungsausgaben'
        FROM c WHERE year = (SELECT max(year) FROM c)) ::TITLE,
       'Leistungsausgaben der sozialen Pflegeversicherung (Mrd. €, nominal). Grau: ein Rechenszenario, kein Ergebnis „ohne Reform“. Szenario = Pflegebedürftige × Ausgaben je Pflegebedürftigem × Preisniveau: die altersstandardisierte Pflegequote auf ihrem Trend 1999–2015 (' ||
         (SELECT replace(round(100 * (exp(mean) - 1), 2)::VARCHAR, '.', ',') FROM read_parquet(getvariable('root') || '/care_cf_fit.parquet') WHERE model = 'Pflegequote' AND term = 't') ||
         ' % je Jahr) mit der tatsächlichen Bevölkerung und Altersstruktur des Jahres; die realen Ausgaben je Pflegebedürftigem auf ihrem Trend 1999–2015 (' ||
         (SELECT replace(round(100 * (exp(mean) - 1), 2)::VARCHAR, '.', ',') FROM read_parquet(getvariable('root') || '/care_cf_fit.parquet') WHERE model = 'Ausgaben je Pflegebedürftigem' AND term = 't') ||
         ' % je Jahr, Preise 2015) mal Verbraucherpreise des Jahres. Band: 90-%-Bereich (zwei credentia-Modelle, als unabhängig kombiniert). Annahmen: keine Reaktionen von Verhalten und Angebot; die Reformen 2013 und 2015 stecken zum Teil im Trend, und 2015 lagen beide Größen schon darüber (2016 Abstand ' ||
         (SELECT replace(round(diff_bn, 1)::VARCHAR, '.', ',') FROM c WHERE year = 2016) ||
         ' Mrd. €); seit 2017 zählt auch Pflegegrad 1; nur soziale Pflegeversicherung, ohne Eigenanteile, Sozialhilfe und private Pflegeversicherung. Der Abstand fällt zeitlich mit der Reform zusammen und ist kein Nachweis ihrer Wirkung. Quelle: Destatis (Pflegestatistik, Bevölkerung, VPI), BMG; eigene Berechnung (credentia).'::INFO
FROM l ORDER BY s, year;

-- Differenz im letzten Jahr und kumuliert
SELECT 4::COL; SELECT 190::HEIGHT;
WITH c AS (SELECT * EXCLUDE (part_count, part_case, actual_eur, cf_eur) FROM read_parquet(getvariable('root') || '/care_cf.parquet') WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_cf.parquet'))),
-- die Aufteilung nach Zahl und Ausgaben je Fall gibt es nur in den Stichtagsjahren der Pflegestatistik
p AS (SELECT year AS py, part_count, part_case, actual_eur, cf_eur FROM read_parquet(getvariable('root') || '/care_cf.parquet')
      WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_cf.parquet') WHERE part_count IS NOT NULL))
SELECT round(diff_bn, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Mehr als im Szenario, ' || year ::LABEL,
       'Tatsächliche Leistungsausgaben ' || year || ' (' || replace(round(actual_bn, 1)::VARCHAR, '.', ',') || ' Mrd. €) minus Szenario „Trend 1999–2015 fortgesetzt“ (' ||
         replace(round(cf_bn, 1)::VARCHAR, '.', ',') || ' Mrd. €, 90 %: ' || replace(round(cf_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(cf_q95, 1)::VARCHAR, '.', ',') ||
         ') = ' || replace(round(diff_bn, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || replace(round(diff_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_q95, 1)::VARCHAR, '.', ',') ||
         '). ' || CASE WHEN py = year THEN 'Rechnerisch' ELSE 'Im letzten Jahr der Pflegestatistik (' || py || ') rechnerisch' END || ' aus der Zahl der Pflegebedürftigen ' || replace(round(part_count, 1)::VARCHAR, '.', ',') || ' Mrd. €, aus den Ausgaben je Pflegebedürftigem ' ||
         CASE WHEN round(part_case, 1) < 0 THEN '−' ELSE '' END || replace(abs(round(part_case, 1))::VARCHAR, '.', ',') || ' Mrd. € (' ||
         replace(format('{:,d}', round(actual_eur)::INT), ',', '.') || ' statt ' || replace(format('{:,d}', round(cf_eur)::INT), ',', '.') || ' € je Fall). Kumuliert 2017–' || year || ': ' ||
         replace(round(cum_diff)::INT::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || round(cum_q05)::INT || ' bis ' || round(cum_q95)::INT || '). Zeitliches Zusammentreffen, keine Kausalaussage.'::INFO
FROM c, p;
