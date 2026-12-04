-- @title Deutschlands Gesundheitsausgaben in 6 Schritten
-- @nav Einstieg
-- @order 0
-- @group Gesundheitsausgaben Deutschland
-- @tags Gesundheit, Gesundheitsausgaben, Deutschland, Einführung, Geschichte
-- @description Ein Rundgang: wie viel Deutschland für Gesundheit ausgibt, wer zahlt, wohin das Geld fließt, für welche Krankheiten, was 2025/26 bringt und warum es wächst.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Every number in a title is computed here from the data, none is typed in.
-- A click on a chart opens the page that goes deeper (::LINK).
-- Reads gar_cube, gar_dims, estimates, macro, dis_costs, icd_chapters,
-- dis_age_head, gkv_quarterly, cpi (definitions as on the other pages).

SELECT 'de-DE'::LOCALE;   -- Deutsch mit EUR
SELECT 'Einstieg: das Geld im Gesundheitswesen in 6 Schritten'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');
-- @materialize
CREATE OR REPLACE TEMP TABLE cube AS FROM read_parquet(getvariable('root') || '/gar_cube.parquet');
CREATE OR REPLACE TEMP TABLE dims AS FROM read_parquet(getvariable('root') || '/gar_dims.parquet');
CREATE OR REPLACE TEMP VIEW macro AS FROM read_parquet(getvariable('root') || '/macro.parquet');
SET VARIABLE gy = (SELECT max(year) FROM cube);
SET VARIABLE total = (SELECT mio FROM cube WHERE year = getvariable('gy') AND payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL');

SELECT 12::COL;
SELECT '**[Die Geschichte: Mehr als Alterung – wie sich die Gesundheitsausgaben zusammensetzen →](/gesundheitsausgaben-deutschland/geschichte/)** · **[Die Geschichte zu den Hausärzten: Wer wird mein Hausarzt? →](/gesundheitsausgaben-deutschland/hausaerzte/)**

Deutschland gibt mehr für Gesundheit aus als fast jedes andere Land: rund **einen von acht Euro**, die es erwirtschaftet. Sechs Diagramme zeigen, wohin das Geld fließt; ein Klick auf ein Diagramm öffnet die vertiefende Seite. Die jüngste vollständige Rechnung gilt für ' || getvariable('gy') || '; die Summe für ' || (getvariable('gy') + 1) || ' ist eine Prognose von Destatis, die Zahlen für ' || (getvariable('gy') + 2) || ' stammen von der gesetzlichen Krankenversicherung.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

-- ---------------------------------------------------------------- 1 how much
CREATE OR REPLACE TEMP VIEW tot AS
SELECT c.year, c.mio / 1000 AS bn, 100 * c.mio / 1000 / m.gdp_bn AS pct, 1e6 * c.mio / m.population AS head, 'Endgültig' AS kind
FROM cube c JOIN macro m USING (year) WHERE c.payer = 'TOTAL' AND c.service = 'TOTAL' AND c.provider = 'TOTAL'
UNION ALL
SELECT e.year, e.value / 1000, 100 * e.value / 1000 / m.gdp_bn, 1e6 * e.value / m.population, 'Prognose'
FROM read_parquet(getvariable('root') || '/estimates.parquet') e JOIN macro m USING (year) WHERE e.key = 'health_spending_total';

SELECT 6::COL; SELECT 280::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::BARCHART, kind ::CATEGORY, 'Endgültig:#127a72; Prognose:#9fd6cf'::COLORS, 'none'::LEGEND,
       ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, '{y} Mrd. €'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/overview'::LINK,
       '1 · Wie viel: ' || (SELECT round(bn)::INT || ' Mrd. € im Jahr ' || year FROM tot WHERE kind = 'Prognose') || ' (Prognose)' ::TITLE,
       'Alle Gesundheitsausgaben in Deutschland je Jahr (Destatis), der letzte Balken ist die Prognose von Destatis (Pressemitteilung vom 2. April 2026). Klicken Sie, um die Übersicht zu öffnen.'::INFO
FROM tot ORDER BY year;

-- ---------------------------------------------------------------- 2 who pays
CREATE OR REPLACE TEMP VIEW pay AS
SELECT CASE WHEN p.code IN ('VSIGESETZRENT01', 'VSIUNFALLGES01', 'ARBEITGEBER01') THEN 'Arbeitgeber und GRV/GUV' ELSE p.name END AS payer,
       sum(c.mio) / 1000 AS bn, 100 * sum(c.mio) / getvariable('total') AS pct
FROM cube c JOIN dims p ON p.dim = 'payer' AND p.code = c.payer AND p.level = 1
WHERE c.year = getvariable('gy') AND c.service = 'TOTAL' AND c.provider = 'TOTAL'
GROUP BY 1;

SELECT 6::COL; SELECT 280::HEIGHT;
SELECT payer ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP,
       round(pct, 1) AS "Anteil" ::TOOLTIP, '{y} Mrd. € ({Anteil} %)'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/flows'::LINK,
       '2 · Wer zahlt: die GKV ' || (SELECT round(pct)::INT FROM pay WHERE payer = 'Gesetzliche Krankenversicherung (GKV)') || ' %, ' || getvariable('gy') ::TITLE,
       'Gesundheitsausgaben nach Ausgabenträgern (Mrd. €). Klicken Sie, um die Geldflüsse zu öffnen: Sie verfolgen das Geld jedes Ausgabenträgers bis zu Einrichtungen und Leistungsarten.'::INFO
FROM pay ORDER BY bn DESC;

-- ---------------------------------------------------------------- 3 where it goes
CREATE OR REPLACE TEMP VIEW prov AS
SELECT d.name, sum(c.mio) / 1000 AS bn, 100 * sum(c.mio) / getvariable('total') AS pct
FROM cube c JOIN dims d ON d.dim = 'provider' AND d.code = c.provider
WHERE c.year = getvariable('gy') AND c.payer = 'TOTAL' AND c.service = 'TOTAL'
  AND d.code IN ('EINRICHT01', 'GESUNDHSTAT035', 'GESUNDHSTAT026', 'GESUNDHSTAT029', 'GESUNDHSTAT031', 'GESUNDHSTAT027', 'AFGA21', 'GESUNDHSTAT028', 'GESUNDHSTAT030', 'GESUNDHSTAT034')
GROUP BY 1;

SELECT 6::COL; SELECT 280::HEIGHT;
SELECT name ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP,
       round(pct, 1) AS "Anteil" ::TOOLTIP, '{y} Mrd. € ({Anteil} %)'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/flows'::LINK,
       '3 · Wohin es fließt: Krankenhäuser, Praxen, Apotheken, Pflege' ::TITLE,
       'Gesundheitsausgaben nach Einrichtungen, die zehn größten (Mrd. €). Klicken Sie, um die Geldflüsse zu öffnen.'::INFO
FROM prov ORDER BY bn DESC;

-- ---------------------------------------------------------------- 4 which diseases
CREATE OR REPLACE TEMP VIEW dis AS
SELECT c.short, d.mio / 1000 AS bn, d.year, d.code
FROM read_parquet(getvariable('root') || '/dis_costs.parquet') d JOIN read_parquet(getvariable('root') || '/icd_chapters.parquet') c ON c.chapter = d.code
WHERE d.year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/dis_costs.parquet')) AND d.level = 1;

-- Tabellen der Schritte 5 und 6 vor dem Ansichts-Umschalter: im Browser laufen CREATEs
-- nach einem ::VIEW erst verzögert, die SET VARIABLEs aber beim Laden.
CREATE OR REPLACE TEMP TABLE q AS FROM read_parquet(getvariable('root') || '/gkv_quarterly.parquet');
CREATE OR REPLACE TEMP TABLE ah AS
SELECT year, age_from, mio * 1e6 / eur_per_head AS pop, eur_per_head
FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE sex = 'Insgesamt' AND age_from >= 0;
CREATE OR REPLACE TEMP VIEW dc AS
WITH a AS (SELECT x.pop AS p0, x.eur_per_head AS c0, y.pop AS p1, y.eur_per_head AS c1
           FROM ah x JOIN ah y ON y.age_from = x.age_from AND y.year = (SELECT max(year) FROM ah) WHERE x.year = (SELECT min(year) FROM ah)),
t AS (SELECT sum(p0 * c0) / 1e9 AS cost0, sum(p1 * c1) / 1e9 AS cost1, sum(p1) / sum(p0) AS pf, sum(p1 * c0) / 1e9 AS ca,
             (SELECT max(index_2020) FILTER (WHERE year = (SELECT max(year) FROM ah)) / max(index_2020) FILTER (WHERE year = (SELECT min(year) FROM ah))
              FROM read_parquet(getvariable('root') || '/cpi.parquet') WHERE coicop = 'ALL') AS infl FROM a)
SELECT * FROM (VALUES (1, 'Mehr Menschen'), (2, 'Ältere Menschen'), (3, 'Allgemeine Inflation'), (4, 'Mehr Versorgung je Kopf')) s(i, step),
       LATERAL (SELECT CASE s.i WHEN 1 THEN cost0 * pf - cost0 WHEN 2 THEN ca - cost0 * pf WHEN 3 THEN ca * (infl - 1) ELSE cost1 - ca * infl END AS bn,
                       cost1 - cost0 AS d FROM t);
SET VARIABLE last_end = (SELECT max(period_end) FROM q WHERE statistic = 'KV45');
SET VARIABLE last_period = (SELECT any_value(period) FROM q WHERE statistic = 'KV45' AND period_end = getvariable('last_end'));

SELECT 6::COL;   -- die Breite der Ansichten (vor dem ersten ::VIEW)
SELECT 'header'::VIEW_PLACEMENT;
SELECT 'Stand' AS st_dis ::VIEW;
SELECT 280::HEIGHT;
SELECT short ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP,
       '{y} Mrd. €'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/diseases'::LINK,
       '4 · Welche Krankheiten: ' || (SELECT string_agg(short, ', ' ORDER BY bn DESC) FROM (SELECT short, bn FROM dis ORDER BY bn DESC LIMIT 3)) ::TITLE,
       'Krankheitskosten nach Kapiteln der ICD-10, die zehn größten (Mrd. €). Klicken Sie, um die Krankheiten zu öffnen, mit 130 Diagnosegruppen, Altersgruppen und Einrichtungen.'::INFO
FROM dis ORDER BY bn DESC LIMIT 10;
SELECT 'Verlauf' AS st_dis ::VIEW;
SELECT 280::HEIGHT;
WITH t AS (
  SELECT d.year, c.short, d.mio / 1000 AS bn,
         dense_rank() OVER (ORDER BY (SELECT x.mio FROM read_parquet(getvariable('root') || '/dis_costs.parquet') x
                                      WHERE x.code = d.code AND x.year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/dis_costs.parquet'))) DESC) AS rk
  FROM read_parquet(getvariable('root') || '/dis_costs.parquet') d JOIN read_parquet(getvariable('root') || '/icd_chapters.parquet') c ON c.chapter = d.code
  WHERE d.level = 1),
v AS (SELECT year, short AS s, bn, rk FROM t WHERE rk <= 6),
g AS (SELECT s, max(bn) FILTER (WHERE year = (SELECT max(year) FROM v)) / max(bn) FILTER (WHERE year = (SELECT min(year) FROM v)) AS f, min(rk) AS rk FROM v GROUP BY s)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(bn, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'always'::POINTS, 'none'::LEGEND,
       '{series}: {y} Mrd. €'::TOOLTIP_FORMAT,
       'Seit ' || (SELECT min(year) FROM v) || ': ' || (SELECT string_agg(s || ' +' || round(100 * (f - 1))::INT || ' %', ', ' ORDER BY rk) FROM g WHERE rk <= 3) ::TITLE, '/gesundheitsausgaben-deutschland/d/diseases?tab=Ver%C3%A4nderung'::LINK,
       'Krankheitskosten der sechs teuersten ICD-10-Kapitel (Stand ' || (SELECT max(year) FROM v) || '; zusammen ' || (SELECT round(100 * sum(bn) FILTER (WHERE year = (SELECT max(year) FROM v)) / (SELECT sum(x.mio) / 1000 FROM read_parquet(getvariable('root') || '/dis_costs.parquet') x WHERE x.level = 1 AND x.year = (SELECT max(year) FROM v)))::INT FROM v) || ' % aller Krankheitskosten), Mrd. €, laufende Preise; alle Kapitel im Tab Veränderung der Seite Krankheiten. Destatis berechnet die Krankheitskosten nur für ' ||
         (SELECT string_agg(DISTINCT year::VARCHAR, ', ' ORDER BY year::VARCHAR) FROM v) || '; die Linien verbinden diese Jahre.'::INFO
FROM v ORDER BY year, rk;
SELECT 1::ENDVIEW;

-- ---------------------------------------------------------------- 5 2025 and 2026

SELECT 6::COL; SELECT 280::HEIGHT;
SELECT area || CASE WHEN chg_pct IS NULL THEN ' (Volumen)' ELSE '' END ::XAXIS, 'none'::HOVER_FOCUS, round(coalesce(chg_pct, chg_vol_pct), 1) ::BARCHART, 'percent'::YFORMAT, 1::FLIP,
       round(mio / 1000, 1) AS "Mrd. €" ::TOOLTIP, CASE WHEN chg_pct IS NULL THEN 'Volumen' ELSE 'je Versicherten' END AS "Maß" ::TOOLTIP,
       '{y} % {Maß} ({Mrd. €} Mrd. €)'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance'::LINK,
       '5 · ' || getvariable('last_period') || ': GKV-Ausgaben wachsen um ' || (SELECT replace(round(chg_pct, 1)::VARCHAR, '.', ',') FROM q WHERE statistic = 'KV45' AND period = getvariable('last_period') AND area = 'Ausgaben insgesamt') || ' %' ::TITLE,
       'Veränderung der Ausgaben der gesetzlichen Krankenversicherung (GKV) je Versicherten nach Leistungsbereichen, jüngster Zeitraum gegenüber dem Vorjahreszeitraum (BMG, KV45). Behandlungspflege: Veränderung des Volumens (das BMG weist keine Rate je Versicherten aus). Klicken Sie, um Kassen und Haushalt zu öffnen.'::INFO
FROM q WHERE statistic = 'KV45' AND period = getvariable('last_period') AND kind IN ('benefit', 'admin')
ORDER BY coalesce(chg_pct, chg_vol_pct) DESC;

-- ---------------------------------------------------------------- 6 why it grows

SELECT 6::COL; SELECT 280::HEIGHT;
-- @lint_allow design/unsorted-bars   (the four steps in the order of the decomposition)
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::BARCHART, ' Mrd.'::YFORMAT,
       round(100 * bn / d) AS "Anteil" ::TOOLTIP, '+{y} Mrd. € ({Anteil} % des Anstiegs)'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers'::LINK,
       '6 · Warum es wächst: Krankheitskosten ' || (SELECT min(year) FROM ah) || '–' || (SELECT max(year) FROM ah) || ' +' || (SELECT round(any_value(d))::INT FROM dc) || ' Mrd. €' ::TITLE,
       'Der Anstieg der Krankheitskosten ' || (SELECT min(year) FROM ah) || ' → ' || (SELECT max(year) FROM ah) || ', zerlegt in vier Schritte. Krankheitskosten sind die laufenden Gesundheitsausgaben, ohne Investitionen; die Gesundheitsausgaben insgesamt (Übersicht) stiegen im selben Zeitraum um ' ||
         (SELECT round((max(mio) FILTER (WHERE year = (SELECT max(year) FROM ah)) - max(mio) FILTER (WHERE year = (SELECT min(year) FROM ah))) / 1000)::INT FROM cube WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL') ||
         ' Mrd. €, der Unterschied sind die Investitionen. Klicken Sie, um die Treiber zu öffnen.'::INFO
FROM dc ORDER BY i;

SELECT 12::COL;
SELECT 'Quellen: Destatis (Gesundheitsausgabenrechnung, Krankheitskostenrechnung, Verbraucherpreisindex; dl-de/by-2-0), BMG (KV45). Alle Quellen und Lizenzen: [Daten](/gesundheitsausgaben-deutschland/d/data).'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
