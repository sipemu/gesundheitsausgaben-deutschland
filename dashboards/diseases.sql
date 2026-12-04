-- @title Welche Krankheiten, Altersgruppen und Patienten kosten am meisten?
-- @nav Krankheiten
-- @order 3
-- @group Gesundheitsausgaben Deutschland
-- @tags Gesundheit, Krankheitskosten, Krankheiten, ICD-10, Alter, Geschlecht, Deutschland
-- @description Krankheitskosten in Deutschland (Destatis) nach Diagnose, Alter, Geschlecht und Einrichtung, 2015 bis 2024, mit Drill-down in 130 Diagnosegruppen.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Reads <anofox_data>/dis_costs.parquet, dis_age.parquet, dis_age_head.parquet,
-- dis_provider.parquet and icd_chapters.parquet (pipeline/build_destatis.sql).
--   * Disease costs = current health spending (Destatis), allocated to the
--     main diagnosis (ICD-10) of each treatment: they add up to current
--     health spending (528 bn € in 2024), without investment.
--   * Years: 2015, 2020, 2023, 2024 (Destatis computes them every few years).
--   * dis_costs holds the ICD tree: chapters (level 1) and groups below
--     (levels 2–4); sum one level only.
--   * Category values are German (pipeline/i18n_de.csv): sex 'Insgesamt',
--     'Frauen', 'Männer'; chapter short names from icd_chapters.short.

SELECT 'de-DE'::LOCALE;   -- German number format with EUR
SELECT 'Krankheiten: Kosten nach Diagnose, Alter und Geschlecht'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');
-- @materialize
CREATE OR REPLACE TEMP TABLE dc AS FROM read_parquet(getvariable('root') || '/dis_costs.parquet');
CREATE OR REPLACE TEMP TABLE ch AS FROM read_parquet(getvariable('root') || '/icd_chapters.parquet');
SET VARIABLE last_year = (SELECT max(year) FROM dc);

SELECT y AS di_year ::DROPDOWN, y = getvariable('last_year') AS d ::DEFAULT, 'Jahr'::LABEL
FROM (SELECT DISTINCT year AS y FROM dc) ORDER BY y DESC;
SET VARIABLE yr = coalesce(getvariable('di_year'), getvariable('last_year'))::INT;
SET VARIABLE first_year = (SELECT min(year) FROM dc);
-- Tab „Veränderung“ vergleicht first_year mit dem gewählten Jahr; ist das erste Jahr gewählt, mit dem letzten
SET VARIABLE yc = CASE WHEN getvariable('yr') = getvariable('first_year') THEN getvariable('last_year') ELSE getvariable('yr') END;


-- ================================================================ Diagnoses
SELECT 'Diagnosen'::TAB;

SELECT 'Krankheitskosten ' || getvariable('yr') ::GROUP;
SELECT round(mio / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT, 'Krankheitskosten ' || getvariable('yr') || ', Mrd. €'::LABEL,
       (SELECT round(mio / 1000, 1) FROM dc WHERE code = 'TOTAL' AND year = getvariable('first_year')) ::DELTA_LOWER_GOOD,
       'gegenüber ' || getvariable('first_year') ::DELTA_LABEL,
       'Laufende Gesundheitsausgaben, zugeordnet den Diagnosen, die sie verursacht haben.'::INFO
FROM dc WHERE code = 'TOTAL' AND year = getvariable('yr');
SELECT eur_per_head ::MONEY, 'je Einwohner'::LABEL,
       (SELECT eur_per_head FROM dc WHERE code = 'TOTAL' AND year = getvariable('first_year')) ::DELTA_LOWER_GOOD,
       'gegenüber ' || getvariable('first_year') ::DELTA_LABEL
FROM dc WHERE code = 'TOTAL' AND year = getvariable('yr');
SELECT round(100 * sum(mio) FILTER (WHERE age_from >= 65) / sum(mio) FILTER (WHERE age_from = -1)) ::PERCENT,
       'entfallen auf Menschen ab 65 Jahren'::LABEL,
       'Anteil der gesamten Krankheitskosten für Patientinnen und Patienten ab 65 Jahren, die ' || getvariable('yr') || ' rund ' ||
         round(100 * sum(mio / eur_per_head) FILTER (WHERE age_from >= 65) / sum(mio / eur_per_head) FILTER (WHERE age_from = -1))::INT ||
         ' % der Bevölkerung ausmachen (Bevölkerung = Kosten / Kosten je Kopf).'::INFO
FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE year = getvariable('yr') AND sex = 'Insgesamt';
SELECT (SELECT eur_per_head FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE year = getvariable('yr') AND sex = 'Frauen' AND age_from = -1) ::MONEY,
       'je Frau, gegenüber ' || (SELECT replace(format('{:,d}', eur_per_head::INT), ',', '.') FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE year = getvariable('yr') AND sex = 'Männer' AND age_from = -1) || ' € je Mann'::LABEL,
       'Frauen leben länger (mehr Jahre im hohen Alter, mehr Demenz und Pflege) und haben Schwangerschaften und Geburten; mit 15–64 und ab 85 kosten sie je Kopf mehr, unter 15 und mit 65–84 kosten Männer etwas mehr.'::INFO;
SELECT 1::ENDGROUP;

-- the drill-down: chapters, then their groups, then subgroups
SELECT 8::COL; SELECT 520::HEIGHT;
SELECT 'di_ch > di_grp > di_sub'::DRILL;
WITH lvl AS (
  SELECT d.code, d.name, d.mio, d.eur_per_head, p.mio AS first_mio
  FROM dc d LEFT JOIN dc p ON p.code = d.code AND p.year = getvariable('first_year')
  WHERE d.year = getvariable('yr') AND d.level >= 1
    AND d.parent = CASE WHEN coalesce(getvariable('di_grp'), '') <> '' THEN getvariable('di_grp')
                        WHEN coalesce(getvariable('di_ch'), '') <> '' THEN getvariable('di_ch')
                        ELSE 'TOTAL' END)
SELECT l.code ::XAXIS, coalesce(c.short, l.name) ::LABEL, round(l.mio / 1000, 2) ::TREEMAP, ' Mrd. €'::YFORMAT,
       round(100 * (l.mio / l.first_mio - 1)) AS "Seit dem ersten Jahr" ::COLORSCALE_DIVERGING,
       l.name AS "Diagnose" ::TOOLTIP, l.eur_per_head AS "Je Einwohner" ::TOOLTIP,
       '{Diagnose}: {y} Mrd. €, {Je Einwohner} € je Einwohner'::TOOLTIP_FORMAT,
       CASE WHEN coalesce(getvariable('di_ch'), '') = '' THEN
              (SELECT string_agg(short, ', ' ORDER BY mio DESC) FROM (SELECT c2.short, d2.mio FROM dc d2 JOIN ch c2 ON c2.chapter = d2.code WHERE d2.year = getvariable('yr') AND d2.level = 1 ORDER BY d2.mio DESC LIMIT 3)) ||
              ': die drei teuersten Krankheitsgruppen, ' || getvariable('yr')
            ELSE (SELECT name FROM dc WHERE year = getvariable('yr') AND code = coalesce(nullif(getvariable('di_grp'), ''), getvariable('di_ch'))) || ', ' || getvariable('yr') END ::TITLE,
       'Fläche: Krankheitskosten (Mrd. €). Farbe: Veränderung seit ' || getvariable('first_year') || ' in % (grün: am stärksten gewachsen). Klicken Sie auf ein Kapitel, um seine Diagnosegruppen zu sehen, und auf eine Gruppe für ihre Untergruppen (soweit Destatis sie ausweist); die Untergruppen ergeben nicht unbedingt die Summe der Gruppe. Quelle: Destatis, Krankheitskostenrechnung (23631-0001).'::INFO
FROM lvl l LEFT JOIN ch c ON c.chapter = l.code
WHERE l.mio > 0
ORDER BY l.mio DESC;

-- the most expensive single diagnoses: the finest groups Destatis gives
SELECT 4::COL; SELECT 520::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
WITH leaf AS (
  SELECT d.code, d.name, d.mio, d.eur_per_head, p.mio AS first_mio
  FROM dc d LEFT JOIN dc p ON p.code = d.code AND p.year = getvariable('first_year')
  WHERE d.year = getvariable('yr') AND d.level >= 2
    AND NOT EXISTS (SELECT 1 FROM dc c WHERE c.year = d.year AND c.parent = d.code))
SELECT name AS "Diagnose" ::TABLE, code AS "ICD-10", round(mio / 1000, 1) AS "Mrd. €",
       round(100 * (mio / first_mio - 1)) AS "Seit dem ersten Jahr, %" ::COLORSCALE_DIVERGING,
       'Die 15 teuersten Diagnosen, ' || getvariable('yr') ::TITLE,
       'Die feinsten Diagnosegruppen, die Destatis veröffentlicht (Gruppen ohne weitere Untergruppen), nach Kosten geordnet; Veränderung seit ' || getvariable('first_year') || '.'::INFO
FROM leaf ORDER BY mio DESC LIMIT 15;


-- ================================================================ Age and sex
SELECT 'Alter und Geschlecht'::TAB;

SELECT 5::COL; SELECT 420::HEIGHT;
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, sex ::CATEGORY, eur_per_head ::BARCHART, '€'::YFORMAT, 'Frauen:#c2410c; Männer:#127a72'::COLORS, 'top'::LEGEND,
       '{series}, {x}: {y} € im Jahr'::TOOLTIP_FORMAT,
       'Ab 85 kostet ein Mensch rund ' || (SELECT round(eur_per_head / 1000)::INT FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE year = getvariable('yr') AND sex = 'Insgesamt' AND age_from = 85) ||
         ' Tsd. € im Jahr: ' || (SELECT round(a.eur_per_head / b.eur_per_head)::INT FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') a, read_parquet(getvariable('root') || '/dis_age_head.parquet') b
                                WHERE a.year = getvariable('yr') AND b.year = getvariable('yr') AND a.sex = 'Insgesamt' AND b.sex = 'Insgesamt' AND a.age_from = 85 AND b.age_from = 15) || '-mal so viel wie mit 15–29' ::TITLE,
       'Krankheitskosten je Einwohner nach Altersgruppe und Geschlecht, ' || getvariable('yr') || '. Quelle: Destatis, Krankheitskostenrechnung (23631-0002).'::INFO
FROM read_parquet(getvariable('root') || '/dis_age_head.parquet')
WHERE year = getvariable('yr') AND sex <> 'Insgesamt' AND age_from >= 0
ORDER BY age_from, sex;   -- Frauen before Männer

-- each chapter's costs by age: where in life a disease group costs
SELECT 7::COL; SELECT 420::HEIGHT;
WITH a AS (
  SELECT c.short, d.age_from, coalesce(d.mio, 0) AS mio, sum(d.mio) OVER (PARTITION BY d.chapter) AS tot
  FROM read_parquet(getvariable('root') || '/dis_age.parquet') d JOIN ch c USING (chapter)
  WHERE d.year = getvariable('yr') AND d.sex = 'Insgesamt' AND d.age_from >= 0 AND d.chapter NOT IN ('U00-U99'))
SELECT CASE WHEN age_from = 90 THEN '90+' ELSE age_from::VARCHAR END ::XAXIS, short ::YAXIS,
       least(round(100 * mio / tot, 1), 15) ::HEATMAP, 'percent'::YFORMAT,
       round(100 * mio / tot, 1) AS "Anteil" ::TOOLTIP, '{Anteil} % der Kosten des Kapitels in der Altersgruppe ab {x}'::TOOLTIP_FORMAT,
       (WITH m AS (SELECT short, min(age_from) FILTER (WHERE cum >= tot / 2) AS med FROM (SELECT short, age_from, tot, sum(mio) OVER (PARTITION BY short ORDER BY age_from) AS cum FROM a) GROUP BY short)
        SELECT 'Kostenhälfte erreicht: Schwangerschaft mit ' || (SELECT med + 5 FROM m WHERE short = 'Schwangerschaft und Geburt') || ', psychische Störungen mit ' || (SELECT med + 5 FROM m WHERE short = 'Psychische Störungen') ||
               ', Herz und Kreislauf erst mit ' || (SELECT med + 5 FROM m WHERE short = 'Herz und Kreislauf') || ' (' || getvariable('yr') || ')') ::TITLE,
       'Jede Zeile: die Kosten eines ICD-10-Kapitels nach 5-Jahres-Altersgruppen (die Zeile ergibt 100 %); Zeilen nach dem Alter geordnet, bis zu dem die Hälfte der Kosten des Kapitels erreicht ist, die älteste oben. Der Titel nennt das Ende dieser 5-Jahres-Gruppe. Die Farbskala endet bei 15 % (perinatale Zustände: 88 % in den ersten fünf Lebensjahren).'::INFO
FROM a
-- rows by the age at which the chapter reaches half its costs
ORDER BY (SELECT min(b.age_from) FROM a b WHERE b.short = a.short AND
          (SELECT sum(x.mio) FROM a x WHERE x.short = b.short AND x.age_from <= b.age_from) >= b.tot / 2) DESC, short, age_from;


-- ================================================================ Where treated
SELECT 'Wo behandelt'::TAB;

SELECT 12::COL; SELECT 520::HEIGHT;
WITH p AS (
  SELECT c.short, d.provider, coalesce(d.mio, 0) AS mio, sum(d.mio) OVER (PARTITION BY d.code) AS tot
  FROM read_parquet(getvariable('root') || '/dis_provider.parquet') d JOIN ch c ON c.chapter = d.code
  WHERE d.year = getvariable('yr') AND d.code <> 'U00-U99'
    AND (d.level = 2 OR d.provider_code IN ('GEINR-1', 'GEINR-4', 'GEINR-5', 'GEINR-6')))
SELECT provider ::XAXIS, short ::YAXIS, round(100 * mio / tot, 1) ::HEATMAP, 'percent'::YFORMAT, 'center 9'::DATALABELS,
       round(mio / 1000, 1) AS "Kosten" ::TOOLTIP, '{y} % der Kosten des Kapitels ({Kosten} Mrd. €)'::TOOLTIP_FORMAT,
       (SELECT 'Wo die Krankheiten behandelt werden, ' || getvariable('yr') || ': Krankenhäuser ' || round(100 * max(mio) FILTER (WHERE short = 'Verletzungen und Vergiftungen' AND provider = 'Krankenhäuser') / max(tot) FILTER (WHERE short = 'Verletzungen und Vergiftungen'))::INT ||
               ' % der Verletzungen, Zahnarztpraxen ' || round(100 * max(mio) FILTER (WHERE short = 'Verdauung (inkl. Zähne)' AND provider = 'Zahnarztpraxen') / max(tot) FILTER (WHERE short = 'Verdauung (inkl. Zähne)'))::INT ||
               ' % der Verdauungskrankheiten, Apotheken ' || round(100 * max(mio) FILTER (WHERE short = 'Stoffwechsel (inkl. Diabetes)' AND provider = 'Apotheken') / max(tot) FILTER (WHERE short = 'Stoffwechsel (inkl. Diabetes)'))::INT || ' % der Stoffwechselkrankheiten' FROM p) ::TITLE,
       'Jede Zeile: die Kosten eines ICD-10-Kapitels nach der Einrichtung, die behandelt hat (ergibt 100 %). Zeilen nach Gesamtkosten geordnet. Quelle: Destatis, Krankheitskostenrechnung (23631-0004).'::INFO
FROM p
ORDER BY tot DESC, short, provider;


-- ================================================================ Change
SELECT 'Veränderung'::TAB;

SELECT 12::COL;
SELECT CASE WHEN getvariable('yr') = getvariable('first_year')
            THEN 'Gewählt ist ' || getvariable('yr') || ', das erste Jahr der Krankheitskostenrechnung. Dieser Tab vergleicht deshalb ' || getvariable('first_year') || ' mit ' || getvariable('last_year') || '; für einen anderen Vergleich oben ein späteres Jahr wählen.'
            ELSE 'Verglichen wird ' || getvariable('first_year') || ' (das erste Jahr der Krankheitskostenrechnung) mit ' || getvariable('yc') || ' (oben gewählt).' END ::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 12::COL; SELECT 320::HEIGHT;
WITH t AS (
  SELECT d.year, c.short, d.mio / 1000 AS bn,
         dense_rank() OVER (ORDER BY (SELECT x.mio FROM read_parquet(getvariable('root') || '/dis_costs.parquet') x
                                      WHERE x.code = d.code AND x.year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/dis_costs.parquet'))) DESC) AS rk
  FROM read_parquet(getvariable('root') || '/dis_costs.parquet') d JOIN read_parquet(getvariable('root') || '/icd_chapters.parquet') c ON c.chapter = d.code
  WHERE d.level = 1),
v AS (SELECT year, short AS s, bn, rk FROM t WHERE rk <= 6),
g AS (SELECT s, max(bn) FILTER (WHERE year = (SELECT max(year) FROM v)) / max(bn) FILTER (WHERE year = (SELECT min(year) FROM v)) AS f, min(rk) AS rk FROM v GROUP BY s)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(bn, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'always'::POINTS, 'end'::LEGEND,
       '{series}: {y} Mrd. €'::TOOLTIP_FORMAT,
       'Seit ' || (SELECT min(year) FROM v) || ': ' || (SELECT string_agg(s || ' +' || round(100 * (f - 1))::INT || ' %', ', ' ORDER BY rk) FROM g WHERE rk <= 3) ::TITLE,
       'Krankheitskosten der sechs teuersten ICD-10-Kapitel (Stand ' || (SELECT max(year) FROM v) || '; zusammen ' || (SELECT round(100 * sum(bn) FILTER (WHERE year = (SELECT max(year) FROM v)) / (SELECT sum(x.mio) / 1000 FROM read_parquet(getvariable('root') || '/dis_costs.parquet') x WHERE x.level = 1 AND x.year = (SELECT max(year) FROM v)))::INT FROM v) || ' % aller Krankheitskosten), Mrd. €, laufende Preise; alle Kapitel je Einwohner im Diagramm darunter. Destatis berechnet die Krankheitskosten nur für ' ||
         (SELECT string_agg(DISTINCT year::VARCHAR, ', ' ORDER BY year::VARCHAR) FROM v) || '; die Linien verbinden diese Jahre.'::INFO
FROM v ORDER BY year, rk;

SELECT 6::COL; SELECT 520::HEIGHT;
SELECT c.short ::DUMBBELL, a.eur_per_head AS "Erstes Jahr" ::XMIN, b.eur_per_head AS "Verglichenes Jahr" ::XMAX, '€'::YFORMAT,
       CASE WHEN round(100 * (b.eur_per_head / a.eur_per_head - 1)) < 0 THEN '−' ELSE '+' END || abs(round(100 * (b.eur_per_head / a.eur_per_head - 1)))::INT || ' %' ::LABEL,
       (SELECT 'Stärkster Anstieg je Einwohner ' || getvariable('first_year') || ' → ' || getvariable('yc') || ': ' ||
               string_agg(s || ' (' || CASE WHEN round(dd) < 0 THEN '−' ELSE '+' END || abs(round(dd))::INT || ' €)', ', ' ORDER BY dd DESC)
        FROM (SELECT c2.short AS s, b2.eur_per_head - a2.eur_per_head AS dd FROM dc a2 JOIN dc b2 ON b2.code = a2.code AND b2.year = getvariable('yc') JOIN ch c2 ON c2.chapter = a2.code
              WHERE a2.year = getvariable('first_year') AND a2.level = 1 ORDER BY dd DESC LIMIT 2)) ::TITLE,
       'Krankheitskosten je Einwohner nach ICD-10-Kapitel, ' || getvariable('first_year') || ' (linker Punkt) und ' || getvariable('yc') || ' (rechter Punkt), in jeweiligen Preisen. Im selben Zeitraum stieg der Preisindex der laufenden Gesundheitsausgaben von Destatis um ' ||
         (SELECT round(100 * (max(deflator) FILTER (WHERE year = getvariable('yc')) / max(deflator) FILTER (WHERE year = getvariable('first_year')) - 1))::INT
          FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'provider' AND code = 'CURRENT') ||
         ' %, die Verbraucherpreise um ' ||
         (SELECT round(100 * (max(index_2020) FILTER (WHERE year = getvariable('yc')) / max(index_2020) FILTER (WHERE year = getvariable('first_year')) - 1))::INT
          FROM read_parquet(getvariable('root') || '/cpi.parquet') WHERE coicop = 'ALL') || ' %.'::INFO
FROM dc a JOIN dc b ON b.code = a.code AND b.year = getvariable('yc') JOIN ch c ON c.chapter = a.code
WHERE a.year = getvariable('first_year') AND a.level = 1 AND a.code <> 'U00-U99'
ORDER BY b.eur_per_head DESC;

SELECT 6::COL; SELECT 520::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
WITH g AS (
  SELECT d.name, d.code, d.mio, f.mio AS first_mio
  FROM dc d JOIN dc f ON f.code = d.code AND f.year = getvariable('first_year')
  WHERE d.year = getvariable('yc') AND d.level >= 2 AND f.mio >= 500)
SELECT name AS "Diagnose" ::TABLE, code AS "ICD-10",
       round(first_mio / 1000, 1) AS "Mrd. € erstes Jahr", round(mio / 1000, 1) AS "Mrd. €",
       round(100 * (mio / first_mio - 1)) AS "Veränderung, %" ::COLORSCALE_DIVERGING,
       'Am stärksten wachsende und schrumpfende Diagnosen, ' || getvariable('first_year') || '–' || getvariable('yc') ::TITLE,
       'Diagnosegruppen mit Kosten von mindestens 0,5 Mrd. € im Jahr ' || getvariable('first_year') || ': die 10 mit dem stärksten und die 5 mit dem schwächsten Wachstum (oder einem Rückgang).'::INFO
FROM (SELECT *, row_number() OVER (ORDER BY mio / first_mio DESC) AS up, row_number() OVER (ORDER BY mio / first_mio) AS dn FROM g)
WHERE up <= 10 OR dn <= 5
ORDER BY mio / first_mio DESC;


SELECT 12::COL;
SELECT 'Quelle: Statistisches Bundesamt (Destatis), Krankheitskostenrechnung, GENESIS-Online-Tabellen 23631-0001 bis -0005, Datenlizenz Deutschland – Namensnennung 2.0. Die Kosten sind der Hauptdiagnose zugeordnet; berechnete Jahre: ' ||
       (SELECT string_agg(DISTINCT year::VARCHAR, ', ' ORDER BY year::VARCHAR) FROM dc) || '.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
