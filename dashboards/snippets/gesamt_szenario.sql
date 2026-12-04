-- Snippet für dashboards/drivers.sql, Tab „Pflege“ (oder „Warum sie wachsen“): das Szenario „Trend 1999–2015 fortgesetzt“
-- (Trends vor dem Pflegestärkungsgesetz II von 2017; kein Ergebnis „ohne Reform“), übertragen auf die gesamten Gesundheitsausgaben. Einfügen nach pflege_szenario.sql.
-- Braucht nur getvariable('root'); keine CREATE nötig, die Tabellen werden inline gelesen.
-- (Wer sie lieber oben anlegt:
--   CREATE OR REPLACE TEMP TABLE cct AS FROM read_parquet(getvariable('root') || '/care_cf_total.parquet');)
-- Daten: pipeline/care_break.sh (care_cf.sql); Methode: docs/methoden.md, Abschnitt 7.

-- Gesamtausgaben tatsächlich und im Szenario, zwei Annahmen zur Substitution
SELECT 8::COL; SELECT 400::HEIGHT;
WITH c AS (FROM read_parquet(getvariable('root') || '/care_cf_total.parquet')),
t AS (SELECT year, mio / 1e3 AS bn FROM read_parquet(getvariable('root') || '/gar_cube.parquet')
      WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL' AND year >= 2008
      UNION ALL SELECT year, actual_bn FROM c WHERE year NOT IN (SELECT year FROM read_parquet(getvariable('root') || '/gar_cube.parquet'))),
l AS (
  SELECT year, 'Tatsächlich' AS s, bn AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi FROM t
  UNION ALL SELECT 2016, 'Szenario ohne Substitution', bn, bn, bn FROM t WHERE year = 2016
  UNION ALL SELECT year, 'Szenario ohne Substitution', cf_bn_s1, cf_q05_s1, cf_q95_s1 FROM c
  UNION ALL SELECT 2016, 'Szenario mit halber Substitution', bn, bn, bn FROM t WHERE year = 2016
  UNION ALL SELECT year, 'Szenario mit halber Substitution', cf_bn_s05, cf_q05_s05, cf_q95_s05 FROM c)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(lo, 1) ::BAND_LOWER, round(hi, 1) ::BAND_UPPER, 'top'::LEGEND,
       'Tatsächlich:#111827; Szenario ohne Substitution:#9ca3af; Szenario mit halber Substitution:#6aa9d8'::COLORS,
       CASE WHEN s = 'Tatsächlich' THEN 'solid' ELSE 'flow' END ::LINESTYLE,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       (SELECT 'Szenario „Trend 1999–2015 fortgesetzt“ · Gesundheitsausgaben ' || year || ' um ' || round(diff_bn_s05)::INT || ' bis ' || round(diff_bn_s1)::INT ||
               ' Mrd. € niedriger (' || replace(round(diff_pct_s05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_pct_s1, 1)::VARCHAR, '.', ',') || ' %)'
        FROM c WHERE year = (SELECT max(year) FROM c WHERE year IN (SELECT year FROM read_parquet(getvariable('root') || '/gar_cube.parquet')))) ::TITLE,
       'Gesundheitsausgaben aller Ausgabenträger (Mrd. €, nominal; ' || (SELECT max(year) FROM c) || ' Projektion von Destatis). Szenario = tatsächlich − s × Differenz der Leistungsausgaben der sozialen Pflegeversicherung zum Szenario „Trend 1999–2015 fortgesetzt“ (Grafik oben). s = Anteil des Abstands, der bei fortgesetzten Trends wirklich weggefallen wäre; den Rest hätten private Haushalte, Sozialhilfe oder andere getragen. Grau: s = 1 (keine Substitution, Obergrenze); hellblau: s = 0,5 (Annahme, kein geschätzter Wert). Bänder: 90 % der Modellunsicherheit, nicht der Unsicherheit über s. Nur der Weg über SPV-Leistungen ist gerechnet; Wirkungen auf andere Ausgabenträger und Leistungen sind nicht modelliert. Seit 2017 zählt auch Pflegegrad 1; die Reformen 2013 und 2015 stecken teils im Abstand. Ein Rechenszenario: der Abstand fällt zeitlich mit der Reform zusammen und ist kein Nachweis ihrer Wirkung. Quelle: Destatis (Gesundheitsausgaben, Pflegestatistik, Bevölkerung, VPI), BMG; eigene Berechnung (credentia).'::INFO
FROM l ORDER BY s, year;

-- Differenz im letzten Jahr mit GAR-Daten
SELECT 4::COL; SELECT 190::HEIGHT;
WITH c AS (SELECT * FROM read_parquet(getvariable('root') || '/care_cf_total.parquet')
           WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/gar_cube.parquet')))
SELECT replace(round(diff_pp_gdp_s05, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_pp_gdp_s1, 2)::VARCHAR, '.', ',') || ' Pp.' ::TEXT_LARGE,
       'Abstand zum Szenario ' || year || ' in Prozentpunkten des BIP' ::LABEL,
       'Gesundheitsausgaben ' || year || ': ' || round(actual_bn)::INT || ' Mrd. € (' || replace(round(pct_gdp_actual, 1)::VARCHAR, '.', ',') || ' % des BIP). Im Szenario ohne Substitution ' ||
         round(cf_bn_s1)::INT || ' Mrd. € (' || replace(round(pct_gdp_cf_s1, 1)::VARCHAR, '.', ',') || ' %), Abstand ' || replace(round(diff_bn_s1, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' ||
         replace(round(diff_q05_s1, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_q95_s1, 1)::VARCHAR, '.', ',') || '), ' || replace(round(diff_pp_gdp_s1, 2)::VARCHAR, '.', ',') || ' Pp. des BIP (' ||
         replace(round(diff_pp_gdp_q05_s1, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_pp_gdp_q95_s1, 2)::VARCHAR, '.', ',') || '). Mit halber Substitution ' ||
         replace(round(diff_bn_s05, 1)::VARCHAR, '.', ',') || ' Mrd. € (' || replace(round(diff_q05_s05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_q95_s05, 1)::VARCHAR, '.', ',') || '), ' ||
         replace(round(diff_pp_gdp_s05, 2)::VARCHAR, '.', ',') || ' Pp. (' || replace(round(diff_pp_gdp_q05_s05, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_pp_gdp_q95_s05, 2)::VARCHAR, '.', ',') ||
         '). Wachstum 2016–' || year || ': tatsächlich ' || replace(round(growth_actual, 1)::VARCHAR, '.', ',') || ' % je Jahr, im Szenario ' || replace(round(growth_cf_s1, 1)::VARCHAR, '.', ',') ||
         ' bis ' || replace(round(growth_cf_s05, 1)::VARCHAR, '.', ',') || ' %. Spanne = Annahme zur Substitution; keine Kausalaussage.'::INFO
FROM c;
