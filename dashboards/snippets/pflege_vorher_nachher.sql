-- Snippet für dashboards/drivers.sql, Tab „Pflege“: die Pflegequote vor und nach dem Pflegestärkungsgesetz II
-- (1.1.2017, Pflegegrade 1–5 statt Pflegestufen 0–3, neue Begutachtung einschließlich kognitiver Einschränkungen).
-- Einfügen am Ende des Tabs „Pflege“ (nach der Tabelle „Art der Versorgung“), vor dem Tab „Personal“.
-- Braucht nur getvariable('root'); keine CREATE nötig, die Tabellen werden inline gelesen.
-- (Wer sie lieber oben bei den anderen Tabellen anlegt:
--   CREATE OR REPLACE TEMP TABLE cstd AS FROM read_parquet(getvariable('root') || '/care_std.parquet');
--   CREATE OR REPLACE TEMP TABLE cbage AS FROM read_parquet(getvariable('root') || '/care_break_age.parquet');
--   CREATE OR REPLACE TEMP TABLE cbfit AS FROM read_parquet(getvariable('root') || '/care_break_fit.parquet');)
-- Daten: pipeline/care_break.sh (care_break_prep.sql, credentia, care_break.sql); Methode: docs/methoden.md, Abschnitt 7.

-- (a) altersstandardisierte Pflegequote mit dem fortgeschriebenen Trend 1999–2015
SELECT 12::COL; SELECT 400::HEIGHT;
WITH s AS (FROM read_parquet(getvariable('root') || '/care_std.parquet')),
f AS (SELECT max(mean) FILTER (WHERE term = 'Intercept') AS a, max(mean) FILTER (WHERE term = 't') AS b
      FROM read_parquet(getvariable('root') || '/care_break_fit.parquet')),
l AS (
  SELECT year, 'Altersstandardisiert' AS s, quote_std AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi FROM s
  UNION ALL
  SELECT year, 'Ohne Pflegegrad 1 ohne Leistungen', quote_std_x, NULL, NULL FROM s WHERE year >= 2015 AND quote_std_x IS NOT NULL
  UNION ALL
  SELECT year, 'Trend 1999–2015 fortgeschrieben', exp(f.a + f.b * (year - 2015)), exp(f.a + f.b * (year - 2015)), exp(f.a + f.b * (year - 2015)) FROM s, f WHERE year <= 2015
  UNION ALL
  SELECT year, 'Trend 1999–2015 fortgeschrieben', expected_q, expected_q_q05, expected_q_q95 FROM s WHERE year > 2015)
SELECT make_date(year, 12, 31) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 2) ::LINECHART, ' %'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(lo, 2) ::BAND_LOWER, round(hi, 2) ::BAND_UPPER, 'top'::LEGEND,
       'Altersstandardisiert:#111827; Ohne Pflegegrad 1 ohne Leistungen:#6aa9d8; Trend 1999–2015 fortgeschrieben:#9ca3af'::COLORS,
       CASE WHEN s = 'Trend 1999–2015 fortgeschrieben' AND year > 2015 THEN 'flow' ELSE 'solid' END ::LINESTYLE,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       (SELECT 'Altersstandardisierte Pflegequote ' || replace(round(max(quote_std) FILTER (WHERE year = 2015), 1)::VARCHAR, '.', ',') || ' % (2015) → ' ||
               replace(round(max(quote_std) FILTER (WHERE year = (SELECT max(year) FROM s)), 1)::VARCHAR, '.', ',') || ' % (' || max(year) || '); mit dem Trend davor wären es etwa ' ||
               replace(round(max(expected_q) FILTER (WHERE year = (SELECT max(year) FROM s)), 1)::VARCHAR, '.', ',') || ' %'
        FROM s) ::TITLE,
       'Anteil der Pflegebedürftigen an der Bevölkerung (Dezember, alle zwei Jahre), direkt altersstandardisiert mit der Bevölkerung vom 31.12.2015: als hätte die Bevölkerung in jedem Jahr die Altersstruktur von 2015. So zeigt die Linie nur Veränderungen der Quote je Altersgruppe, nicht die Alterung. Grau: der Trend 1999–2015 (credentia, ln(Quote) = a + b · Jahr, ' ||
         (SELECT replace(round(100 * (exp(mean) - 1), 1)::VARCHAR, '.', ',') || ' % je Jahr' FROM read_parquet(getvariable('root') || '/care_break_fit.parquet') WHERE term = 't') ||
         '), fortgeschrieben mit 90-%-Bereich. Hellblau: ohne die Kategorie „Pflegegrad 1 mit ausschließlich landesrechtlichen oder ohne Leistungen der Pflegedienste und -heime“ (2017 nicht ausgewiesen, ab 2019). Der Abstand zum Trend fällt zeitlich mit der Reform 2017 zusammen; die Reform hat aber auch geändert, wer gezählt wird (neuer Pflegegrad 1). Ob dahinter mehr Bedarf oder eine breitere Anerkennung steht, lässt sich mit diesen Daten nicht trennen. Schon 2013–2015 (Pflege-Neuausrichtungsgesetz, Pflegestärkungsgesetz I) lag die Quote über dem Trend. Quelle: Destatis, Pflegestatistik 22421-0001, Bevölkerungsfortschreibung 12411-0005 (ab 2011 auf Basis des Zensus 2011); eigene Berechnung.'::INFO
FROM l ORDER BY s, year;

-- (b) Veränderung der Pflegequote je Altersgruppe, vorher und nachher
SELECT 7::COL; SELECT 460::HEIGHT;
WITH a AS (FROM read_parquet(getvariable('root') || '/care_break_age.parquet'))
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, p ::CATEGORY, round(v, 1) ::BARCHART, ' %'::YFORMAT, 1::FLIP, 0::REFLINE, 'top'::LEGEND,
       '1999–2015:#9ca3af; 2015–2023:#1f6fb2'::COLORS,
       (SELECT 'Vor 2015 kaum Veränderung je Altersgruppe · seither ' || replace(round(min(chg_after), 1)::VARCHAR, '.', ',') || ' bis ' ||
               replace(round(max(chg_after), 1)::VARCHAR, '.', ',') || ' % mehr je Jahr' FROM a) ::TITLE,
       'Durchschnittliche jährliche Veränderung der Pflegequote je Altersgruppe (% je Jahr, geometrisch): 1999–2015 (vor der Reform) und 2015–2023 (zwei Stichtage vor bis sechs Jahre nach der Reform). In Prozentpunkten wuchs die Quote bei den 85-Jährigen und Älteren nachher um ' ||
         (SELECT replace(round(pp_after, 1)::VARCHAR, '.', ',') || ' Punkte je Jahr (vorher ' || replace(round(pp_before, 2)::VARCHAR, '.', ',') || ')' FROM a WHERE age_from = 85) ||
         '. Bei Kindern und Jüngeren ist der relative Anstieg am größten, die Zahl der Betroffenen aber klein. Zeitliches Zusammentreffen mit der Reform, kein Nachweis einer Ursache. Quelle: Destatis, Pflegestatistik, Bevölkerungsfortschreibung; eigene Berechnung.'::INFO
FROM a, LATERAL (VALUES ('1999–2015', chg_before), ('2015–2023', chg_after)) t(p, v)
ORDER BY age_from, p;

-- (c) Abstand zum Trend im letzten Jahr: Personen und grobe Ausgaben
SELECT 5::COL; SELECT 140::HEIGHT;
WITH s AS (SELECT * FROM read_parquet(getvariable('root') || '/care_std.parquet') WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_std.parquet')))
SELECT round(gap / 1e6, 2) ::METRIC, ' Mio.'::YFORMAT,
       'Mehr Pflegebedürftige als mit dem Trend 1999–2015, ' || year ::LABEL,
       'Pflegebedürftige im Dezember ' || year || ': ' || replace(round(recipients / 1e6, 2)::VARCHAR, '.', ',') || ' Mio.; mit den Pflegequoten je Altersgruppe auf dem Trend 1999–2015 und der tatsächlichen Bevölkerung wären es etwa ' ||
         replace(round(expected / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. (90 %: ' || replace(round(expected_q05 / 1e6, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(expected_q95 / 1e6, 2)::VARCHAR, '.', ',') ||
         '). Abstand ' || replace(round(gap / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. (90 %: ' || replace(round(gap_q05 / 1e6, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(gap_q95 / 1e6, 2)::VARCHAR, '.', ',') ||
         '). Davon ' || replace(round(gr1_only / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. in der Kategorie „Pflegegrad 1 ohne Leistungen der Pflegedienste und -heime“. Bei Quoten von 2015 (nur Demografie) wären es ' ||
         replace(round(recipients_at_2015_rates / 1e6, 2)::VARCHAR, '.', ',') || ' Mio.'::INFO
FROM s;
SELECT 5::COL; SELECT 140::HEIGHT;
WITH s AS (SELECT * FROM read_parquet(getvariable('root') || '/care_std.parquet') WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_std.parquet')))
SELECT round(gap_bn, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Grob gerechnet: Leistungsausgaben für den Abstand, ' || year ::LABEL,
       'Überschlag, keine Schätzung der Reformkosten: Abstand (Personen) × Leistungsausgaben der sozialen Pflegeversicherung je Pflegebedürftigem ' || year || ' (' ||
         round(eur_per_recipient)::INT || ' €) = ' || replace(round(gap_bn, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || replace(round(gap_bn_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(gap_bn_q95, 1)::VARCHAR, '.', ',') ||
         '). Eher zu hoch: viele der zusätzlichen Pflegebedürftigen haben niedrige Pflegegrade und erhalten weniger als der Durchschnitt. Ohne Eigenanteile, Sozialhilfe und private Pflegeversicherung.'::INFO
FROM s;
