-- @title Wie viel wird 2025 und 2026 für Gesundheit ausgegeben, und wo wächst es?
-- @nav Übersicht
-- @order 1
-- @group Gesundheitsausgaben Deutschland
-- @inputs auto
-- @tags Gesundheit, Gesundheitsausgaben, Deutschland, 2025, 2026, GKV, Krankenversicherung
-- @description Gesundheitsausgaben 2025 und 2026: die Eckzahlen, wo die GKV-Ausgaben wachsen und die Finanzergebnisse von Krankenkassen und Gesundheitsfonds.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Reads <anofox_data>/gkv_quarterly.parquet, gkv_finance.parquet, gkv_forecast.parquet,
-- gkv_keyfigures.parquet (BMG KV45/KJ1, Schätzerkreis), gar_cube.parquet, estimates.parquet,
-- macro.parquet (Destatis), bund_titel.parquet (federal budget). Definitions:
--   * Health spending (all payers) is Destatis' Gesundheitsausgabenrechnung:
--     final up to 2024, a Destatis projection for 2025.
--   * 2026 so far is the statutory health insurance (GKV): the Krankenkassen's
--     provisional quarterly results (KV45), cumulative (H1 = Jan–Jun), and
--     the official forecast of the Schätzerkreis (14 Oct 2026). GKV pays
--     about 56% of all health spending.
--   * Growth rates of GKV areas are per insured person, as BMG publishes them
--     (the number of insured grows by about 0.2% a year).

SELECT 'de-DE'::LOCALE;   -- Deutsch mit EUR
SELECT 'Übersicht: Gesundheitsausgaben 2025 und 2026'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');
-- @materialize
CREATE OR REPLACE TEMP TABLE q AS FROM read_parquet(getvariable('root') || '/gkv_quarterly.parquet');
CREATE OR REPLACE TEMP VIEW fin AS FROM read_parquet(getvariable('root') || '/gkv_finance.parquet');
CREATE OR REPLACE TEMP VIEW fc AS FROM read_parquet(getvariable('root') || '/gkv_forecast.parquet');
CREATE OR REPLACE TEMP VIEW kf AS FROM read_parquet(getvariable('root') || '/gkv_keyfigures.parquet');
CREATE OR REPLACE TEMP VIEW est AS FROM read_parquet(getvariable('root') || '/estimates.parquet');
CREATE OR REPLACE TEMP VIEW macro AS FROM read_parquet(getvariable('root') || '/macro.parquet');
CREATE OR REPLACE TEMP VIEW bund AS FROM read_parquet(getvariable('root') || '/bund_titel.parquet');
CREATE OR REPLACE TEMP VIEW gar AS
SELECT year, mio FROM read_parquet(getvariable('root') || '/gar_cube.parquet')
WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL';

-- the latest KV45 period (e.g. 2026 H1) and the full year before it
SET VARIABLE last_end = (SELECT max(period_end) FROM q WHERE statistic = 'KV45');
SET VARIABLE last_period = (SELECT any_value(period) FROM q WHERE statistic = 'KV45' AND period_end = getvariable('last_end'));
SET VARIABLE cur_year = year(getvariable('last_end'));
SET VARIABLE prev_year = getvariable('cur_year') - 1;
SET VARIABLE prev_period = getvariable('prev_year') || ' 1.–4. Q.';


SELECT 'Gesundheitsausgaben ' || getvariable('prev_year') || ' und ' || getvariable('cur_year') ::GROUP;
-- 1 all payers: the Destatis projection for last year
SELECT round(e.value / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       round(g.mio / 1000, 1) ::DELTA_LOWER_GOOD, 'ggü. ' || g.year || ' (endgültig)' ::DELTA_LABEL,
       'Gesundheitsausgaben insgesamt ' || e.year || ', Mrd. € (Prognose)' ::LABEL,
       'Alles, was in Deutschland von allen Ausgabenträgern für Gesundheit ausgegeben wird (gesetzliche und private Versicherung, öffentliche Haushalte, private Haushalte, Arbeitgeber): ' ||
       round(1e6 * e.value / m.population)::INT || ' € je Einwohner, ' || replace(round(100 * e.value / 1000 / m.gdp_bn, 1)::VARCHAR, '.', ',') || ' % des BIP. Prognose von Destatis (Pressemitteilung vom 2. April 2026); das endgültige Ergebnis folgt im Frühjahr 2027.'::INFO
FROM est e JOIN gar g ON g.year = e.year - 1 JOIN macro m ON m.year = e.year
WHERE e.key = 'health_spending_total';
-- 2 GKV so far this year
SELECT round(mio / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       round(prev_mio / 1000, 1) ::DELTA_LOWER_GOOD, 'ggü. Vorjahreszeitraum ' || getvariable('prev_year')::DELTA_LABEL,
       'Gesetzliche Krankenversicherung (GKV) ' || period || ', Mrd. €' ::LABEL,
       'Ausgaben aller Krankenkassen, ' || period || ' (vorläufige KV45-Ergebnisse, BMG). Je Versicherten +' || replace(round(chg_pct, 1)::VARCHAR, '.', ',') || ' %; das Volumen stieg um ' || replace(round(chg_vol_pct, 1)::VARCHAR, '.', ',') || ' %.'::INFO
FROM q WHERE statistic = 'KV45' AND period_end = getvariable('last_end') AND area = 'Ausgaben insgesamt';
-- 3 GKV full-year forecast
SELECT round(c.value / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       round(p.value / 1000, 1) ::DELTA_LOWER_GOOD, 'ggü. ' || p.year ::DELTA_LABEL,
       'GKV ' || c.year || ', Prognose, Mrd. €' ::LABEL,
       'Die offizielle Prognose des Schätzerkreises (Bundesamt für Soziale Sicherung, BMG, GKV-Spitzenverband) vom 14. Oktober 2026 für alle GKV-Ausgaben ' || c.year || '; ' || (c.year + 1) || ': ' || replace(round(n.value / 1000, 1)::VARCHAR, '.', ',') || ' Mrd. €.'::INFO
FROM fc c JOIN fc p ON p.item = c.item AND p.year = c.year - 1 AND p.measure = 'value'
JOIN fc n ON n.item = c.item AND n.year = c.year + 1 AND n.measure = 'value'
WHERE c.item = 'GKV-Ausgaben insgesamt' AND c.measure = 'value' AND c.year = getvariable('cur_year');
-- 4 top-up contribution actually charged
-- (a ::METRIC, not ::PERCENT: the renderer writes 'pp' for the absolute delta of a ::PERCENT)
SELECT round(arg_max(value, day) FILTER (WHERE year(day) = getvariable('cur_year')), 2) ::METRIC,
       round(arg_max(value, day) FILTER (WHERE year(day) = getvariable('prev_year')), 2) ::DELTA_LOWER_GOOD, 'abs'::DELTA_FORMAT,
       'Pp. ggü. ' || getvariable('prev_year') ::DELTA_LABEL,
       'Zusatzbeitrag ' || getvariable('cur_year') || ', %' ::LABEL,
       'Der durchschnittliche Zusatzbeitrag, den die Krankenkassen tatsächlich erheben, gewichtet nach Mitgliedern (BMG), zusätzlich zum allgemeinen Beitragssatz von 14,6 % des Bruttolohns. Der amtliche durchschnittliche Zusatzbeitrag für ' || getvariable('cur_year') || ' lag bei 2,9 %; viele Kassen erheben mehr, um ihre Rücklagen wieder aufzufüllen.'::INFO
FROM kf WHERE key = 'zusatzbeitrag_durchschnitt_erhoben';
-- 5 federal health budget
SELECT round(sum(amount_mio) FILTER (WHERE year = getvariable('cur_year') AND status = 'Soll') / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       round(sum(amount_mio) FILTER (WHERE year = getvariable('prev_year') AND status = 'Ist') / 1000, 1) ::DELTA, 'ggü. Ist ' || getvariable('prev_year')::DELTA_LABEL,
       'Bundesgesundheitshaushalt ' || getvariable('cur_year') || ', Mrd. €' ::LABEL,
       'Einzelplan 15 (Bundesministerium für Gesundheit), Ausgaben laut Soll, verglichen mit dem Ist ' || getvariable('prev_year') || '. Vor allem der Bundeszuschuss an den Gesundheitsfonds (14,5 Mrd. €) und Darlehen an Kranken- und Pflegeversicherung. Der Krankenhaus-Transformationsfonds wird aus einem Sondervermögen bezahlt und ist nicht enthalten.'::INFO
FROM bund WHERE kapitel <> '6093';
-- 6 the Gesundheitsfonds result so far
SELECT round(balance_mio / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Saldo Gesundheitsfonds, ' || period || ', Mrd. €' ::LABEL,
       '<0:bad; good'::THRESHOLDS,
       'Einnahmen minus Ausgaben des Gesundheitsfonds, der die Beiträge und den Bundeszuschuss einnimmt und den Krankenkassen feste Zuweisungen zahlt. Ein Defizit im ersten Halbjahr ist teilweise saisonal (Einmalzahlungen gehen erst spät im Jahr ein); 2025 schloss mit ' ||
       (SELECT replace(replace(round(balance_mio / 1000, 1)::VARCHAR, '.', ','), '-', '−') FROM fin WHERE kassenart = 'BAS' AND period = getvariable('prev_period')) || ' Mrd. € ab.'::INFO
FROM fin WHERE kassenart = 'BAS' AND period = getvariable('last_period');
SELECT 1::ENDGROUP;


-- Growth per area: last year against the latest period this year
SELECT 6::COL; SELECT 380::HEIGHT;
WITH g AS (
  SELECT area, period, coalesce(chg_pct, chg_vol_pct) AS chg, chg_pct IS NULL AS vol, mio, sort
  FROM q WHERE statistic = 'KV45' AND kind IN ('benefit', 'admin')
    AND period IN (getvariable('prev_period'), getvariable('last_period')))
SELECT area ::XAXIS, 'none'::HOVER_FOCUS, period ::CATEGORY, round(chg, 1) ::BARCHART, 1::FLIP, 'percent'::YFORMAT,
       getvariable('prev_period') || ':#9ca3af; ' || getvariable('last_period') || ':#127a72' ::COLORS,
       round(mio / 1000, 1) AS "Mrd. €" ::TOOLTIP, CASE WHEN vol THEN 'Volumen' ELSE 'je Versicherten' END AS "Maß" ::TOOLTIP,
       '{series}: {y} % {Maß} ({Mrd. €} Mrd. €)'::TOOLTIP_FORMAT,
       'top'::LEGEND,
       (SELECT 'Größter Bereich ' || CASE b.area WHEN 'Krankenhausbehandlung' THEN 'Krankenhäuser' ELSE b.area END || ' +' || replace(round(b.chg, 1)::VARCHAR, '.', ',') || ' %' ||
                (SELECT CASE count(*) WHEN 0 THEN ', vor allen anderen' WHEN 1 THEN '; ein kleinerer wächst schneller' ELSE '; ' || count(*) || ' kleinere wachsen schneller' END
                 FROM g o WHERE o.period = b.period AND o.chg > b.chg)
        FROM g b WHERE b.period = getvariable('last_period') ORDER BY b.mio DESC LIMIT 1) ::TITLE,
       'Veränderung der GKV-Ausgaben je Versicherten gegenüber dem Vorjahreszeitraum, nach Leistungsbereichen' ||
         coalesce('; im Zeitraum ' || getvariable('last_period') || ' schneller als der größte Bereich: ' ||
                  (SELECT string_agg(split_part(o.area, ' (', 1) || CASE WHEN o.vol THEN ' (Volumen)' ELSE '' END || ' +' || replace(round(o.chg, 1)::VARCHAR, '.', ',') || ' %', ', ' ORDER BY o.chg DESC)
                   FROM g o WHERE o.period = getvariable('last_period')
                     AND o.chg > (SELECT arg_max(chg, mio) FROM g WHERE period = getvariable('last_period'))), '') || '. Behandlungspflege: Veränderung des Volumens (das BMG weist keine Rate je Versicherten aus). Die Krankenhausausgaben ' || getvariable('cur_year') || ' enthalten den befristeten Rechnungszuschlag (Soforttransformationskosten); ohne ihn beziffert das BMG das Wachstum auf etwa 6,3 %. Quelle: BMG, KV45.'::INFO,
       '/gesundheitsausgaben-deutschland/d/insurance?v.in_area={x}'::LINK
FROM g
ORDER BY (SELECT max(chg) FROM g g2 WHERE g2.area = g.area AND g2.period = getvariable('last_period')) DESC, area, period;

-- Where last year's extra money went: a bridge from the year before
SELECT 6::COL; SELECT 380::HEIGHT;
WITH a AS (
  SELECT area, sort, mio - prev_mio AS d
  FROM q WHERE statistic = 'KV45' AND period = getvariable('prev_period') AND kind IN ('benefit', 'admin')),
t AS (SELECT * FROM q WHERE statistic = 'KV45' AND period = getvariable('prev_period') AND area = 'Ausgaben insgesamt'),
steps AS (
  SELECT row_number() OVER (ORDER BY d DESC) AS i, area AS step, d / 1000 AS v, NULL AS kind FROM a WHERE abs(d) >= 1000
  UNION ALL
  SELECT 50, 'Sonstige', (SELECT mio - prev_mio FROM t) / 1000 - (SELECT sum(d) FROM a WHERE abs(d) >= 1000) / 1000, NULL
  UNION ALL
  SELECT 99, 'Anstieg', (SELECT mio - prev_mio FROM t) / 1000, 'total')
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(v, 1) ::WATERFALL, kind ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       '+' || replace(round((SELECT mio - prev_mio FROM t) / 1000, 1)::VARCHAR, '.', ',') || ' Mrd. € mehr GKV-Ausgaben ' || getvariable('prev_year') || ': davon ' ||
         round(100 * (SELECT d FROM a WHERE area = 'Krankenhausbehandlung') / (SELECT mio - prev_mio FROM t))::INT || ' % Krankenhäuser' ::TITLE,
       'Wie viel jeder Leistungsbereich von ' || (getvariable('prev_year') - 1) || ' bis ' || getvariable('prev_year') || ' zu den GKV-Ausgaben beitrug (Mrd. €), in der Summe der gesamte Anstieg. Bereiche, die um weniger als 1 Mrd. € wuchsen, stehen unter Sonstige. Vorläufige KV45-Ergebnisse für das Gesamtjahr (das endgültige KJ1 weicht um 0,2 Mrd. € ab). Quelle: BMG.'::INFO
FROM steps ORDER BY i;

-- GKV spending quarter by quarter
SELECT 12::COL; SELECT 300::HEIGHT;
WITH sq AS (
  SELECT period_end, quarters,
         CASE WHEN area IN ('Krankenhausbehandlung', 'Arzneimittel', 'Ärzte (ambulant)', 'Krankengeld') THEN area
              WHEN area IN ('Zahnärzte', 'Zahnersatz') THEN 'Zahnärzte und Zahnersatz'
              WHEN area = 'Verwaltungskosten (netto)' THEN 'Verwaltung'
              ELSE 'Sonstige Leistungen' END AS grp,
         sum(single_q_mio) AS mio
  FROM q WHERE statistic = 'KV45' AND kind IN ('benefit', 'admin')
  GROUP BY ALL),
other AS (
  -- benefits that KV45 has in no named area (vaccinations, screening, …)
  SELECT b.period_end, b.quarters, 'Sonstige Leistungen' AS grp, b.single_q_mio - sum(s.single_q_mio) AS mio
  FROM q b JOIN q s ON s.period_end = b.period_end AND s.statistic = 'KV45' AND s.kind = 'benefit'
  WHERE b.statistic = 'KV45' AND b.area = 'Leistungsausgaben insgesamt'
  GROUP BY b.period_end, b.quarters, b.single_q_mio)
SELECT strftime(period_end, '%Y') || ' Q' || quarter(period_end) ::XAXIS, 'none'::HOVER_FOCUS, grp ::CATEGORY, round(sum(mio) / 1000, 1) ::BARCHART_STACKED,
       ' Mrd.'::YFORMAT, 'Mrd. € je Quartal'::YTITLE,
       'Krankenhausbehandlung:#c03a62; Arzneimittel:#2ca02c; Ärzte (ambulant):#127a72; Krankengeld:#c27a1a; Zahnärzte und Zahnersatz:#5a6fc0; Sonstige Leistungen:#bcbd22; Verwaltung:#7f7f7f'::COLORS,
       'bottom'::LEGEND,
       'GKV-Ausgaben je Quartal seit 2023: ' || (SELECT replace(round(sum(single_q_mio) / 1000, 1)::VARCHAR, '.', ',') FROM q WHERE statistic = 'KV45' AND period_end = getvariable('last_end') AND area = 'Ausgaben insgesamt') ||
         ' Mrd. € im jüngsten Quartal' ::TITLE,
       'Ausgaben aller Krankenkassen in jedem einzelnen Quartal, berechnet aus den kumulierten KV45-Veröffentlichungen (Quartal = kumuliertes Ergebnis minus das vorherige; beide sind vorläufig und werden später revidiert). Das vierte Quartal ist jedes Jahr das höchste. Quelle: BMG, KV45.'::INFO
FROM (FROM sq UNION ALL FROM other)
GROUP BY ALL ORDER BY 1, 3;

-- All health spending since 1992 and the 2025 projection
SELECT 6::COL; SELECT 300::HEIGHT;
WITH s AS (
  SELECT g.year, g.mio / 1000 AS bn, 100 * g.mio / 1000 / m.gdp_bn AS pct_gdp, 1e6 * g.mio / m.population AS head, 'Endgültig (Destatis)' AS kind
  FROM gar g JOIN macro m USING (year)
  UNION ALL
  SELECT e.year, e.value / 1000, 100 * e.value / 1000 / m.gdp_bn, 1e6 * e.value / m.population, 'Prognose'
  FROM est e JOIN macro m USING (year) WHERE e.key = 'health_spending_total')
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::BARCHART, CASE kind WHEN 'Prognose' THEN 'Ausgaben (Prognose)' ELSE 'Ausgaben' END ::CATEGORY, ' Mrd. €'::YFORMAT, '%Y'::XFORMAT,
       'Ausgaben:#127a72; Ausgaben (Prognose):#9fd6cf'::COLORS, 'none'::LEGEND,
       round(pct_gdp, 1) AS "% des BIP" ::LINECHART, '% des BIP'::Y2, 'percent'::Y2FORMAT, 'Mrd. €'::YTITLE,
       year::VARCHAR || CASE WHEN kind = 'Prognose' THEN ' (Prognose)' ELSE '' END AS "Jahr" ::TOOLTIP,
       replace(round(pct_gdp, 1)::VARCHAR, '.', ',') || ' %' AS "Anteil am BIP" ::TOOLTIP,
       replace(format('{:,}', round(head)::INT), ',', '.') || ' €' AS "je Einwohner" ::TOOLTIP,
       '{Jahr}'::TOOLTIP_HEADER, 'single'::TOOLTIP_MODE,
       'Gesundheitsausgaben insgesamt: 2015 ' || (SELECT round(bn)::INT FROM s WHERE year = 2015) || ' Mrd. €, ' || (SELECT year FROM s WHERE kind = 'Prognose') || ' ' || (SELECT round(bn)::INT FROM s WHERE kind = 'Prognose') || ' Mrd. € (Prognose)' ::TITLE,
       'Gesundheitsausgaben aller Ausgabenträger je Jahr (Mrd. €); der letzte Balken ist die Prognose von Destatis. Linie: Anteil am Bruttoinlandsprodukt (% des BIP, rechte Achse; im letzten Jahr mit der Prognose). Klicken Sie auf ein Jahr, um seine Geldflüsse zu sehen.'::INFO,
       year AS yr ::TOOLTIP,
       '/gesundheitsausgaben-deutschland/d/flows?v.fl_year={yr}'::LINK
FROM s ORDER BY year;

-- Kassen vs Fonds: who carries the deficit
SELECT 6::COL; SELECT 300::HEIGHT;
SELECT period ::XAXIS, 'none'::HOVER_FOCUS, fund ::CATEGORY, round(balance_mio / 1000, 2) ::BARCHART, ' Mrd.'::YFORMAT, 0::REFLINE,
       'Alle Krankenkassen:#127a72; Gesundheitsfonds:#c27a1a'::COLORS, 'top'::LEGEND,
       balance_source AS "Quelle" ::TOOLTIP, '{series}: {y} Mrd. € (Quelle: {Quelle})'::TOOLTIP_FORMAT,
       'Die Krankenkassen bauen Rücklagen auf (+' || (SELECT replace(round(balance_mio / 1000, 1)::VARCHAR, '.', ',') FROM fin WHERE kassenart = 'BUND' AND period = getvariable('last_period')) ||
         ' Mrd. €, ' || getvariable('last_period') || '), der Gesundheitsfonds macht ein Defizit' ::TITLE,
       'Kumulierter Saldo (Einnahmen minus Ausgaben) aller Krankenkassen und des Gesundheitsfonds je Zeitraum seit 2024 (vorläufige KV45; das Gesamtjahr ist das Ergebnis Q1–4). Das Defizit des Fonds in den ersten Quartalen ist teilweise saisonal. Gesundheitsfonds im 1. Quartal 2025: Wert aus der Anlage der BMG-Pressemitteilung (KV45 ohne Angabe). Quelle: BMG.'::INFO
FROM fin
WHERE kassenart IN ('BUND', 'BAS') AND quarters <> 'KJ1' AND year >= 2024 AND balance_mio IS NOT NULL
ORDER BY period_end, fund;

SELECT 12::COL;
SELECT 'Quellen: BMG, KV45 und KJ1 (gesetzliche Krankenversicherung, vorläufige Quartals- und endgültige Jahresergebnisse); Schätzerkreis vom 14. Oktober 2026 (BAS); Destatis, Gesundheitsausgabenrechnung (dl-de/by-2-0); bundeshaushalt.de. Jüngste GKV-Ergebnisse: **' || getvariable('last_period') ||
       '** (die Ergebnisse Q1–3 werden Anfang Dezember 2026 erwartet). Mehr unter [Kassen und Haushalt](/gesundheitsausgaben-deutschland/d/insurance) und [Daten](/gesundheitsausgaben-deutschland/d/data).'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
