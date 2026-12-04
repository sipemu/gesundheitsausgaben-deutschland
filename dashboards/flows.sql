-- @title Wer zahlt, welche Einrichtungen erhalten das Geld, und für welche Leistungen?
-- @nav Geldflüsse
-- @order 2
-- @group Gesundheitsausgaben Deutschland
-- @tags Gesundheit, Gesundheitsausgaben, Deutschland, Ausgabenträger, Einrichtungen, Leistungsarten, Sankey
-- @description Gesundheitsausgaben in Deutschland vom Ausgabenträger über die Einrichtung zur Leistung, jedes Jahr seit 1992: Fluss, Drilldown, Finanzierung, Verlauf.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Reads <anofox_data>/gar_cube.parquet and gar_dims.parquet (pipeline/build_destatis.sql),
-- macro.parquet (population, GDP). Definitions shared by every dashboard:
--   * Health spending = Destatis' Gesundheitsausgaben: current spending plus
--     investment, without income support (sick pay, early retirement), Mio. EUR.
--   * The cube holds every level of each tree (payer, service, provider), so
--     every query fixes each dimension to ONE level: 'TOTAL', or the codes of
--     one level from gar_dims.
--   * The latest Destatis year is 2024; 2025 and 2026 are on Overview and
--     Insurance and budgets (statutory insurance and federal budget).

SELECT 'de-DE'::LOCALE;   -- deutsches Zahlenformat, EUR
SELECT 'Geldflüsse: wer zahlt, wer das Geld erhält und wofür'::DASHBOARD_TITLE;

SET VARIABLE f_cube = getvariable('anofox_data') || '/gar_cube.parquet';
SET VARIABLE f_dims = getvariable('anofox_data') || '/gar_dims.parquet';

-- @materialize
CREATE OR REPLACE TEMP TABLE cube AS FROM read_parquet(getvariable('f_cube'));
-- @materialize
CREATE OR REPLACE TEMP TABLE dims AS FROM read_parquet(getvariable('f_dims'));
CREATE OR REPLACE TEMP VIEW macro AS FROM read_parquet(getvariable('anofox_data') || '/macro.parquet');

SET VARIABLE last_year = (SELECT max(year) FROM cube);
-- Bezugsjahr der Preisbereinigung (Verlauf: „Preise …“); auf allen Seiten dasselbe
SET VARIABLE base_year = 2017;

SELECT y AS fl_year ::DROPDOWN, y = getvariable('last_year') AS d ::DEFAULT, 'Jahr'::LABEL
FROM (SELECT DISTINCT year AS y FROM cube) ORDER BY y DESC;
SELECT code AS fl_payer ::DROPDOWN, name AS l ::OPTION_LABEL, code = 'TOTAL' AS d ::DEFAULT, 'Ausgabenträger'::LABEL
FROM dims WHERE dim = 'payer' ORDER BY sort;

SET VARIABLE yr = coalesce(getvariable('fl_year'), getvariable('last_year'))::INT;
SET VARIABLE pay = coalesce(getvariable('fl_payer'), 'TOTAL');
SET VARIABLE pay_name = (SELECT name FROM dims WHERE dim = 'payer' AND code = getvariable('pay'));
SET VARIABLE pay_label = (SELECT CASE getvariable('pay') WHEN 'TOTAL' THEN '' ELSE ', getragen von ' || getvariable('pay_name') END);
SET VARIABLE total_bn = (SELECT sum(mio) / 1000 FROM cube WHERE year = getvariable('yr') AND payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL');
SET VARIABLE sel_bn = (SELECT sum(mio) / 1000 FROM cube WHERE year = getvariable('yr') AND payer = getvariable('pay') AND service = 'TOTAL' AND provider = 'TOTAL');
SET VARIABLE cur_bn = (SELECT sum(mio) / 1000 FROM cube WHERE year = getvariable('yr') AND payer = getvariable('pay') AND service = 'GESUNDHSTAT002' AND provider = 'TOTAL');

-- the provider leaves (outpatient and inpatient split, the rest as they are)
-- and the service groups: the levels the flow and the heatmap use
CREATE OR REPLACE TEMP VIEW prov_leaf AS
SELECT code, name, sort FROM dims d
WHERE dim = 'provider' AND code <> 'TOTAL'
  AND NOT EXISTS (SELECT 1 FROM dims c WHERE c.dim = 'provider' AND c.parent = d.code);
CREATE OR REPLACE TEMP VIEW svc_grp AS
SELECT code, CASE code WHEN 'LSTVERWALT01' THEN 'Verwaltungsleistungen' ELSE name END AS name, sort, color
FROM dims WHERE dim = 'service' AND level = 2;

-- Tables and views of every tab, created up front: the browser runs a tab's
-- CREATEs only when the tab opens, but the SET VARIABLEs that read them at load.
-- Preisbereinigung: Verbraucherpreisindex insgesamt, in Preisen des Bezugsjahres (base_year)
CREATE OR REPLACE TEMP VIEW defl AS
SELECT c.year, b.index_2020 / c.index_2020 AS f
FROM read_parquet(getvariable('anofox_data') || '/cpi.parquet') c,
     (SELECT index_2020 FROM read_parquet(getvariable('anofox_data') || '/cpi.parquet') WHERE coicop = 'ALL' AND year = getvariable('base_year')) b
WHERE c.coicop = 'ALL';
-- Gesundheitspreise: Preisindex der Gesundheitsausgaben (Destatis über GBE-Bund, gar_real) je
-- Ausgabenträger, Leistungsart und Einrichtung, in Preisen des Bezugsjahres; Investitionen (ohne
-- eigenen Index) und Codes ohne Index mit dem Index der Gesundheitsausgaben insgesamt
CREATE OR REPLACE TEMP VIEW gdefl AS
SELECT r.year, r.dim, r.code, b.deflator / r.deflator AS f
FROM read_parquet(getvariable('anofox_data') || '/gar_real.parquet') r
JOIN read_parquet(getvariable('anofox_data') || '/gar_real.parquet') b ON b.dim = r.dim AND b.code = r.code AND b.year = getvariable('base_year');
CREATE OR REPLACE TEMP VIEW hist AS
SELECT c.year, c.payer, c.service, c.provider, c.mio,
       CASE getvariable('unit') WHEN 'Mrd. €' THEN c.mio / 1000
            WHEN 'Mrd. € (Preise ' || getvariable('base_year') || ')' THEN d.f * c.mio / 1000
            WHEN 'Mrd. € (Gesundheitspreise ' || getvariable('base_year') || ')' THEN coalesce(g.f, gt.f) * c.mio / 1000
            WHEN '% des BIP' THEN 100 * c.mio / 1000 / m.gdp_bn
            WHEN '€ je Einwohner (Preise ' || getvariable('base_year') || ')' THEN d.f * 1e6 * c.mio / m.population
            WHEN '€ je Einwohner (Gesundheitspreise ' || getvariable('base_year') || ')' THEN coalesce(g.f, gt.f) * 1e6 * c.mio / m.population
            ELSE 1e6 * c.mio / m.population END AS v
FROM cube c JOIN macro m USING (year) JOIN defl d USING (year)
LEFT JOIN gdefl g ON g.year = c.year
     AND (g.dim, g.code) = CASE WHEN c.provider <> 'TOTAL' THEN ('provider', c.provider) WHEN c.service <> 'TOTAL' THEN ('service', c.service)
                                WHEN c.payer <> 'TOTAL' THEN ('payer', c.payer) ELSE ('total', 'TOTAL') END
LEFT JOIN gdefl gt ON gt.year = c.year AND gt.dim = 'total';
-- Preisindex je Einrichtung (Bezugsjahr = 100) neben dem Verbraucherpreisindex, für den Verlauf
CREATE OR REPLACE TEMP VIEW pix AS
SELECT g.year, CASE g.code WHEN 'EINRICHT01' THEN 'Krankenhäuser' WHEN 'GESUNDHSTAT026' THEN 'Arztpraxen'
                           WHEN 'GESUNDHSTAT029' THEN 'Apotheken' WHEN 'GESUNDHSTAT031' THEN 'Ambulante Pflege' WHEN 'GESUNDHSTAT035' THEN 'Stationäre Pflege' END AS s,
       100 / g.f AS ix
FROM gdefl g WHERE g.dim = 'provider' AND g.code IN ('EINRICHT01', 'GESUNDHSTAT026', 'GESUNDHSTAT029', 'GESUNDHSTAT031', 'GESUNDHSTAT035')
UNION ALL
SELECT year, 'Gesundheit insgesamt', 100 / f FROM gdefl WHERE dim = 'total'
UNION ALL
SELECT year, 'Verbraucherpreise', 100 / f FROM defl WHERE year BETWEEN 1992 AND (SELECT max(year) FROM gdefl);


-- ================================================================ Flow
SELECT 'Fluss'::TAB;

SELECT 'Wer zahlt ' || CASE getvariable('pay') WHEN 'TOTAL' THEN '' ELSE '(' || getvariable('pay_name') || ') ' END ||
       '→ an welche Einrichtung → wofür, ' || getvariable('yr') ::GROUP;
SELECT round(getvariable('sel_bn'), 1) ::METRIC, ' Mrd. €'::YFORMAT,
       CASE getvariable('pay') WHEN 'TOTAL' THEN 'Gesundheitsausgaben ' || getvariable('yr') || ', Mrd. €'
            ELSE getvariable('pay_name') || ', ' || getvariable('yr') || ', Mrd. €' END ::LABEL,
       (SELECT round(sum(mio) / 1000, 1) FROM cube WHERE year = getvariable('yr') - 1 AND payer = getvariable('pay') AND service = 'TOTAL' AND provider = 'TOTAL') ::DELTA_LOWER_GOOD,
       'ggü. ' || (getvariable('yr') - 1) ::DELTA_LABEL,
       'Gesundheitsausgaben (Gesundheitsausgabenrechnung von Destatis): laufende Ausgaben plus Investitionen, ohne Einkommensleistungen wie Krankengeld.'::INFO;
SELECT round(1e9 * getvariable('sel_bn') / population) ::MONEY, 'je Einwohner'::LABEL,
       'Ausgaben geteilt durch die durchschnittliche Bevölkerung des Jahres.'::INFO
FROM macro WHERE year = getvariable('yr');
SELECT round(100 * getvariable('sel_bn') / gdp_bn, 1) ::PERCENT, 'Anteil am BIP'::LABEL,
       'Ausgaben im Verhältnis zum nominalen Bruttoinlandsprodukt (Volkswirtschaftliche Gesamtrechnungen von Destatis, heutiger Revisionsstand).'::INFO
FROM macro WHERE year = getvariable('yr');
SELECT CASE getvariable('pay') WHEN 'TOTAL' THEN round(100 * (power(getvariable('sel_bn') / sum(mio) * 1000, 0.1) - 1), 1)
            ELSE round(100 * getvariable('sel_bn') / getvariable('total_bn'), 1) END ::PERCENT,
       CASE getvariable('pay') WHEN 'TOTAL' THEN 'Wachstum pro Jahr, ' || (getvariable('yr') - 10) || '–' || getvariable('yr') ELSE 'Anteil an allen Gesundheitsausgaben' END ::LABEL,
       'Alle Ausgabenträger: das durchschnittliche jährliche Wachstum über zehn Jahre. Ein Ausgabenträger: sein Anteil an allen Gesundheitsausgaben.'::INFO
FROM cube WHERE year = getvariable('yr') - 10 AND payer = getvariable('pay') AND service = 'TOTAL' AND provider = 'TOTAL';
SELECT 1::ENDGROUP;

SELECT 'Keine Ausgaben dieses Ausgabenträgers in diesem Jahr.'::EMPTY;
SELECT 12::COL; SELECT 560::HEIGHT;
WITH pp AS (
  -- payer -> provider (all services)
  SELECT p.name AS a, coalesce(pl.name, 'Sonstige') AS b, sum(c.mio) / 1000 AS bn
  FROM cube c JOIN dims p ON p.dim = 'payer' AND p.code = c.payer AND p.level = 1
  JOIN prov_leaf pl ON pl.code = c.provider
  WHERE c.year = getvariable('yr') AND c.service = 'GESUNDHSTAT002'
    AND (getvariable('pay') = 'TOTAL' OR c.payer = getvariable('pay'))
  GROUP BY ALL),
ps AS (
  -- provider -> service group (the selected payer, or all)
  SELECT pl.name AS a, s.name AS b, sum(c.mio) / 1000 AS bn
  FROM cube c JOIN prov_leaf pl ON pl.code = c.provider JOIN svc_grp s ON s.code = c.service
  WHERE c.year = getvariable('yr') AND c.payer = getvariable('pay')
  GROUP BY ALL)
SELECT a ::ORIGIN, b ::DEST, round(bn, 2) ::SANKEY,
       ' Mrd. €'::YFORMAT,
       'Laufende Ausgaben ' || getvariable('yr') || getvariable('pay_label') || ': ' || round(getvariable('cur_bn'))::INT || ' Mrd. € fließen von den Ausgabenträgern (links) über die Einrichtungen (Mitte) zu den Leistungsarten (rechts)' ::TITLE,
       'Links: wer zahlt (Ausgabenträger). Mitte: die Einrichtungen, die das Geld erhalten. Rechts: wofür gezahlt wird (Leistungsarten). Nur laufende Ausgaben: Investitionen (rund 2 % der Gesamtausgaben) haben keine Leistungsart. Wählen Sie oben einen Ausgabenträger, um nur seinem Geld zu folgen. Waren = Arznei- und Hilfsmittel, Zahnersatz und sonstiger medizinischer Bedarf. Quelle: Destatis, Gesundheitsausgabenrechnung (23611-0004).'::INFO
FROM (FROM pp UNION ALL FROM ps)
WHERE bn > 0.05
ORDER BY bn DESC;


-- ================================================================ Drill down
SELECT 'Aufschlüsseln'::TAB;

SELECT p AS fl_dim ::BUTTONS, p = 'Leistungsarten' AS d ::DEFAULT, 'Aufschlüsseln nach'::LABEL
FROM (VALUES ('Leistungsarten', 1), ('Einrichtungen', 2)) t(p, n) ORDER BY n;
SET VARIABLE dim = CASE coalesce(getvariable('fl_dim'), 'Leistungsarten') WHEN 'Einrichtungen' THEN 'provider' ELSE 'service' END;

-- the treemap: the groups of the tree, a click on one opens its children;
-- colours by the year-on-year change of each tile
SELECT 8::COL; SELECT 520::HEIGHT;
SELECT 'fl_grp > fl_item'::DRILL;
WITH cur AS (
  SELECT d.code, d.name, d.parent, sum(c.mio) FILTER (WHERE c.year = getvariable('yr')) AS mio,
         sum(c.mio) FILTER (WHERE c.year = getvariable('yr') - 1) AS prev
  FROM cube c JOIN dims d ON d.dim = getvariable('dim') AND d.code = CASE getvariable('dim') WHEN 'service' THEN c.service ELSE c.provider END
  WHERE c.payer = getvariable('pay') AND c.year IN (getvariable('yr'), getvariable('yr') - 1)
    AND CASE getvariable('dim') WHEN 'service' THEN c.provider ELSE c.service END = 'TOTAL'
  GROUP BY ALL),
lvl AS (
  SELECT * FROM cur
  WHERE CASE WHEN coalesce(getvariable('fl_grp'), '') = ''
             THEN parent = CASE getvariable('dim') WHEN 'service' THEN 'GESUNDHSTAT002' ELSE 'TOTAL' END
                  OR (getvariable('dim') = 'service' AND code = 'GESUNDHSTAT001')
             ELSE parent = (SELECT code FROM dims WHERE dim = getvariable('dim') AND name = getvariable('fl_grp')) END)
SELECT name ::XAXIS, round(mio / 1000, 1) ::TREEMAP, ' Mrd. €'::YFORMAT,
       round(100 * (mio / prev - 1), 1) AS "Veränderung" ::COLORSCALE_DIVERGING,
       round(100 * mio / sum(mio) OVER (), 1) AS "Anteil" ::TOOLTIP,
       round(100 * (mio / prev - 1), 1) AS "Wachstum" ::TOOLTIP,
       '{y} Mrd. € · {Anteil} % · {Wachstum} % ggü. ' || (getvariable('yr') - 1) ::TOOLTIP_FORMAT,
       CASE WHEN coalesce(getvariable('fl_grp'), '') = '' THEN 'Ausgaben ' || getvariable('yr') || getvariable('pay_label') || ' nach ' || coalesce(getvariable('fl_dim'), 'Leistungsarten') || ' (Klicken Sie auf eine Kachel, um sie zu öffnen)'
            ELSE getvariable('fl_grp') || ', ' || getvariable('yr') || getvariable('pay_label') END ::TITLE,
       'Kachelfläche: Ausgaben in Mrd. €. Farbe: Veränderung gegenüber dem Vorjahr (petrol: gestiegen, rosa: gesunken). Klicken Sie auf eine Gruppe (ärztliche Leistungen, Waren, ambulante Einrichtungen …), um ihre Teile zu sehen; die Brotkrumen-Navigation führt zurück. Wählen Sie oben einen Ausgabenträger, um zu sehen, was nur er bezahlt.'::INFO
FROM lvl WHERE mio > 0
ORDER BY mio DESC;

-- the same numbers as a table, with the change and the 10-year growth
SELECT 4::COL; SELECT 520::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
WITH x AS (
  SELECT d.name, d.level, d.sort,
         sum(c.mio) FILTER (WHERE c.year = getvariable('yr')) AS mio,
         sum(c.mio) FILTER (WHERE c.year = getvariable('yr') - 1) AS prev,
         sum(c.mio) FILTER (WHERE c.year = getvariable('yr') - 10) AS ten
  FROM cube c JOIN dims d ON d.dim = getvariable('dim') AND d.code = CASE getvariable('dim') WHEN 'service' THEN c.service ELSE c.provider END
  WHERE c.payer = getvariable('pay') AND d.level >= 1 AND d.code NOT IN ('GESUNDHSTAT002')
    AND CASE getvariable('dim') WHEN 'service' THEN c.provider ELSE c.service END = 'TOTAL'
  GROUP BY ALL)
SELECT CASE WHEN level = CASE getvariable('dim') WHEN 'service' THEN 2 ELSE 1 END OR (level = 1 AND getvariable('dim') = 'service')
            THEN name ELSE '   · ' || name END AS "Position" ::TABLE,
       round(mio / 1000, 1) AS "Mrd. €",
       round(100 * (mio / prev - 1), 1) AS "ggü. Vorjahr, %" ::COLORSCALE_DIVERGING,
       round(100 * (power(mio / nullif(ten, 0), 0.1) - 1), 1) AS "pro Jahr über 10 J., %",
       'Alle Positionen, ' || getvariable('yr') || getvariable('pay_label') ::TITLE,
       'Jede Gruppe mit ihren Teilen (eingerückt). Die letzte Spalte zeigt das durchschnittliche jährliche Wachstum in den zehn Jahren bis ' || getvariable('yr') || '.'::INFO
FROM x WHERE mio IS NOT NULL
ORDER BY sort;


-- ================================================================ Who pays for what
SELECT 'Wer zahlt wofür'::TAB;

-- which payer finances each service group: share of the service's spending
SELECT 12::COL; SELECT 360::HEIGHT;
WITH m AS (
  SELECT s.name AS svc, s.sort AS ss, p.name AS payer, p.sort AS ps, sum(c.mio) AS mio
  FROM cube c JOIN dims p ON p.dim = 'payer' AND p.code = c.payer AND p.level = 1
  JOIN svc_grp s ON s.code = c.service
  WHERE c.year = getvariable('yr') AND c.provider = 'TOTAL'
  GROUP BY ALL)
SELECT payer ::XAXIS, svc ::YAXIS, round(100 * mio / sum(mio) OVER (PARTITION BY svc), 1) ::HEATMAP,
       'percent'::YFORMAT, 'center 10'::DATALABELS,
       round(mio / 1000, 1) AS "Mrd. €" ::TOOLTIP, '{y} % der Ausgaben dieser Leistungsart ({Mrd. €} Mrd. €)'::TOOLTIP_FORMAT,
       'Wer zahlt wofür, ' || getvariable('yr') || ': jede Zeile ergibt 100 %' ::TITLE,
       'Anteil, den jeder Ausgabenträger an den Ausgaben einer Leistungsart trägt. Die Gesetzliche Krankenversicherung (GKV) bezahlt den Großteil der ärztlichen Leistungen und der Krankenhausrechnungen; Soziale Pflegeversicherung (SPV) und private Haushalte tragen die Pflege; private Haushalte zahlen einen großen Teil der Waren (rezeptfreie Arzneimittel, Brillen, Zahnersatz).'::INFO
FROM m ORDER BY ps, ss;

-- what each payer's money goes to: share of the payer's spending by service group
SELECT 12::COL; SELECT 360::HEIGHT;
WITH m AS (
  SELECT p.name AS payer, p.sort AS ps, s.name AS svc, s.sort AS ss, sum(c.mio) AS mio
  FROM cube c JOIN dims p ON p.dim = 'payer' AND p.code = c.payer AND p.level = 1
  JOIN svc_grp s ON s.code = c.service
  WHERE c.year = getvariable('yr') AND c.provider = 'TOTAL'
  GROUP BY ALL)
SELECT svc ::XAXIS, payer ::YAXIS, round(100 * mio / sum(mio) OVER (PARTITION BY payer), 1) ::HEATMAP,
       'percent'::YFORMAT, 'center 10'::DATALABELS,
       round(mio / 1000, 1) AS "Mrd. €" ::TOOLTIP, '{y} % der Ausgaben dieses Trägers ({Mrd. €} Mrd. €)'::TOOLTIP_FORMAT,
       'Wofür jeder Ausgabenträger sein Geld ausgibt, ' || getvariable('yr') || ': jede Zeile ergibt 100 %' ::TITLE,
       'Anteil der Leistungsarten an den laufenden Ausgaben jedes Ausgabenträgers. Die Soziale Pflegeversicherung (SPV) gibt fast alles für Pflege aus; private Haushalte vor allem für Waren (Arzneimittel, Brillen, Zahnersatz) sowie für Unterkunft und Verpflegung im Pflegeheim.'::INFO
FROM m ORDER BY ps, ss;


-- ================================================================ History
SELECT 'Verlauf'::TAB;

SELECT u AS fl_unit ::BUTTONS, u = 'Mrd. €' AS d ::DEFAULT, 'Anzeigen'::LABEL
FROM (VALUES ('Mrd. €', 1), ('Mrd. € (Preise ' || getvariable('base_year') || ')', 2), ('€ je Einwohner', 3),
             ('€ je Einwohner (Preise ' || getvariable('base_year') || ')', 4),
             ('Mrd. € (Gesundheitspreise ' || getvariable('base_year') || ')', 5), ('€ je Einwohner (Gesundheitspreise ' || getvariable('base_year') || ')', 6),
             ('% des BIP', 7)) t(u, n) ORDER BY n;
SET VARIABLE unit = coalesce(getvariable('fl_unit'), 'Mrd. €');
SET VARIABLE ufmt = CASE WHEN getvariable('unit') LIKE 'Mrd.%' THEN ' Mrd. €' WHEN getvariable('unit') = '% des BIP' THEN 'percent' ELSE '€' END;
-- the unit without nested parentheses ('Mrd. €, Gesundheitspreise 2017'), for the titles
SET VARIABLE unit_txt = replace(replace(getvariable('unit'), ' (', ', '), ')', '');
-- the title's numbers in the chosen unit: first year with a value (per head: 2000, population in
-- macro from 2000), the last year, the factor between them, nominal in the same denominator
SET VARIABLE t_y0 = (SELECT min(year) FROM hist WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL' AND v IS NOT NULL);
SET VARIABLE t_v0 = (SELECT v FROM hist WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL' AND year = getvariable('t_y0'));
SET VARIABLE t_v1 = (SELECT v FROM hist WHERE payer = 'TOTAL' AND service = 'TOTAL' AND provider = 'TOTAL' AND year = getvariable('last_year'));
SET VARIABLE t_nom = (SELECT max(c.mio / CASE WHEN getvariable('unit') LIKE '€%' THEN m.population ELSE 1 END) FILTER (WHERE c.year = getvariable('last_year'))
                           / max(c.mio / CASE WHEN getvariable('unit') LIKE '€%' THEN m.population ELSE 1 END) FILTER (WHERE c.year = getvariable('t_y0'))
                      FROM cube c JOIN macro m USING (year) WHERE c.payer = 'TOTAL' AND c.service = 'TOTAL' AND c.provider = 'TOTAL');
SET VARIABLE t_txt = getvariable('last_year') || ' ' ||
  CASE WHEN getvariable('unit') = '% des BIP'
       THEN replace(round(getvariable('t_v1'), 1)::VARCHAR, '.', ',') || ' % des BIP (' || getvariable('t_y0') || ': ' || replace(round(getvariable('t_v0'), 1)::VARCHAR, '.', ',') || ' %)'
       ELSE CASE WHEN getvariable('unit') LIKE 'Mrd.%' THEN round(getvariable('t_v1'))::INT || ' Mrd. €' ELSE replace(format('{:,}', round(getvariable('t_v1'))::INT), ',', '.') || ' € je Einwohner' END ||
            CASE WHEN getvariable('unit') LIKE '%reise%'
                 THEN ', real das ' || replace(round(getvariable('t_v1') / getvariable('t_v0'), 1)::VARCHAR, '.', ',') || '-Fache von ' || getvariable('t_y0') || ' (nominal ' || replace(round(getvariable('t_nom'), 1)::VARCHAR, '.', ',') || '-fach)'
                 ELSE ', das ' || replace(round(getvariable('t_v1') / getvariable('t_v0'), 1)::VARCHAR, '.', ',') || '-Fache von ' || getvariable('t_y0') END END;

SELECT 'Gestapelt' AS fl_form ::VIEW;

-- ein Wert in der gewählten Einheit

SELECT 12::COL; SELECT 320::HEIGHT;
SELECT h.year ::XAXIS, 'none'::HOVER_FOCUS,
       CASE p.code WHEN 'VSIKRANKGES01' THEN 'GKV' WHEN 'VSISOZPFLEGE01' THEN 'SPV' WHEN 'KRKPRIVAT01' THEN 'PKV'
            WHEN 'VSIGESETZRENT01' THEN 'GRV und GUV' WHEN 'VSIUNFALLGES01' THEN 'GRV und GUV' ELSE p.name END ::CATEGORY,
       round(sum(h.v), 2) ::AREACHART_STACKED, getvariable('ufmt')::YFORMAT, 'none'::POINTS,
       'GKV:#127a72; SPV:#5fb3a9; Private Haushalte:#c27a1a; PKV:#5a6fc0; Öffentliche Haushalte:#2ca02c; Arbeitgeber:#8c564b; GRV und GUV:#bcbd22'::COLORS,
       '{x}'::TOOLTIP_HEADER, 'bottom'::LEGEND,
       'Gesundheitsausgaben nach Ausgabenträger seit ' || getvariable('t_y0') || ' (in ' || getvariable('unit_txt') || '): ' || getvariable('t_txt') ::TITLE,
       'Gestapelt nach Ausgabenträger: GKV = Gesetzliche Krankenversicherung, SPV = Soziale Pflegeversicherung (ab 1995), PKV = Private Krankenversicherung, GRV und GUV = Renten- und Unfallversicherung. Auffällig sind die Pflegereform 2017 (neue Pflegegrade) und die Pandemiejahre 2020–2022 (öffentliche Haushalte). Oben können Sie auf je Einwohner, % des BIP oder preisbereinigt umschalten: „Preise ' || getvariable('base_year') || '“ rechnet jedes Jahr mit dem Verbraucherpreisindex (insgesamt, Destatis) in Preisen von ' || getvariable('base_year') || ' um, „Gesundheitspreise ' || getvariable('base_year') || '“ mit dem Preisindex der Gesundheitsausgaben von Destatis, und zwar je Ausgabenträger, Leistungsart und Einrichtung mit dem eigenen Index (Investitionen: Index insgesamt). Gesundheitspreise zeigen die Menge an Leistungen, Verbraucherpreise die Kaufkraft, auf die verzichtet wird. Je Einwohner erst ab 2000 (Bevölkerung im Jahresmittel, Destatis 12411).'::INFO,
       '/gesundheitsausgaben-deutschland/d/flows?v.fl_year={x}'::LINK
FROM hist h JOIN dims p ON p.dim = 'payer' AND p.code = h.payer AND p.level = 1
WHERE h.service = 'TOTAL' AND h.provider = 'TOTAL'
GROUP BY ALL ORDER BY h.year, min(p.sort);

-- service groups over time, and the share of the biggest ones
SELECT 6::COL; SELECT 300::HEIGHT;
SELECT h.year ::XAXIS, 'none'::HOVER_FOCUS,
       CASE WHEN s.code IN ('GESUNDHSTAT023', 'GESUNDHSTAT001') THEN 'Transporte und Investitionen' ELSE s.name END ::CATEGORY,
       round(sum(h.v), 2) ::AREACHART_STACKED, getvariable('ufmt')::YFORMAT, 'none'::POINTS,
       'Pflege und Therapie:#127a72; Ärztliche Leistungen:#c03a62; Waren:#2ca02c; Unterkunft und Verpflegung:#c27a1a; Prävention:#17becf; Verwaltung:#5a6fc0; Transporte und Investitionen:#bcbd22'::COLORS,
       '{x}'::TOOLTIP_HEADER,
       'bottom'::LEGEND,
       'Nach Leistungsart (in ' || getvariable('unit_txt') || ')' ::TITLE,
       'Gesundheitsausgaben nach Art der Leistung.'::INFO
FROM hist h JOIN dims s ON s.dim = 'service' AND s.code = h.service AND (s.level = 2 OR s.code = 'GESUNDHSTAT001')
WHERE h.payer = 'TOTAL' AND h.provider = 'TOTAL'
GROUP BY ALL ORDER BY h.year, min(s.sort);

SELECT 6::COL; SELECT 300::HEIGHT;
SELECT h.year ::XAXIS, 'none'::HOVER_FOCUS,
       CASE WHEN p.code IN ('GESUNDHSTAT026', 'GESUNDHSTAT027', 'GESUNDHSTAT028') THEN 'Arzt- und Therapiepraxen'
            WHEN p.code IN ('GESUNDHSTAT029', 'GESUNDHSTAT030') THEN 'Apotheken und Einzelhandel'
            WHEN p.code IN ('GESUNDHSTAT031', 'GESUNDHSTAT035') THEN 'Pflege'
            WHEN p.code IN ('EINRICHT01', 'GESUNDHSTAT034') THEN 'Krankenhäuser und Reha'
            WHEN p.code = 'AFGA21' THEN 'Verwaltung'
            ELSE 'Sonstige' END ::CATEGORY,
       round(sum(h.v), 2) ::AREACHART_STACKED, getvariable('ufmt')::YFORMAT, 'none'::POINTS,
       'Krankenhäuser und Reha:#c03a62; Arzt- und Therapiepraxen:#127a72; Apotheken und Einzelhandel:#2ca02c; Pflege:#5fb3a9; Verwaltung:#5a6fc0; Sonstige:#bcbd22'::COLORS,
       '{x}'::TOOLTIP_HEADER,
       'bottom'::LEGEND,
       'Nach Einrichtung (in ' || getvariable('unit_txt') || ')' ::TITLE,
       'Gesundheitsausgaben nach der Art der Einrichtung, die sie erhält.'::INFO
FROM hist h JOIN dims p ON p.dim = 'provider' AND p.code = h.provider
WHERE h.payer = 'TOTAL' AND h.service = 'TOTAL'
  AND NOT EXISTS (SELECT 1 FROM dims c WHERE c.dim = 'provider' AND c.parent = p.code) AND p.code <> 'TOTAL'
GROUP BY ALL ORDER BY h.year, 3;

SELECT 'Linien' AS fl_form ::VIEW;

-- ein Wert in der gewählten Einheit

SELECT 12::COL; SELECT 320::HEIGHT;
SELECT h.year ::XAXIS, 'none'::HOVER_FOCUS,
       CASE p.code WHEN 'VSIKRANKGES01' THEN 'GKV' WHEN 'VSISOZPFLEGE01' THEN 'SPV' WHEN 'KRKPRIVAT01' THEN 'PKV'
            WHEN 'VSIGESETZRENT01' THEN 'GRV und GUV' WHEN 'VSIUNFALLGES01' THEN 'GRV und GUV' ELSE p.name END ::CATEGORY,
       round(sum(h.v), 2) ::LINECHART, getvariable('ufmt')::YFORMAT, 'none'::POINTS,
       'GKV:#127a72; SPV:#5fb3a9; Private Haushalte:#c27a1a; PKV:#5a6fc0; Öffentliche Haushalte:#2ca02c; Arbeitgeber:#8c564b; GRV und GUV:#bcbd22'::COLORS,
       '{x}'::TOOLTIP_HEADER, 'bottom'::LEGEND,
       'Gesundheitsausgaben nach Ausgabenträger seit ' || getvariable('t_y0') || ' (in ' || getvariable('unit_txt') || '): ' || getvariable('t_txt') ::TITLE,
       'Nach Ausgabenträger: GKV = Gesetzliche Krankenversicherung, SPV = Soziale Pflegeversicherung (ab 1995), PKV = Private Krankenversicherung, GRV und GUV = Renten- und Unfallversicherung. Auffällig sind die Pflegereform 2017 (neue Pflegegrade) und die Pandemiejahre 2020–2022 (öffentliche Haushalte). Oben können Sie auf je Einwohner, % des BIP oder preisbereinigt umschalten: „Preise ' || getvariable('base_year') || '“ rechnet jedes Jahr mit dem Verbraucherpreisindex (insgesamt, Destatis) in Preisen von ' || getvariable('base_year') || ' um, „Gesundheitspreise ' || getvariable('base_year') || '“ mit dem Preisindex der Gesundheitsausgaben von Destatis, und zwar je Ausgabenträger, Leistungsart und Einrichtung mit dem eigenen Index (Investitionen: Index insgesamt). Gesundheitspreise zeigen die Menge an Leistungen, Verbraucherpreise die Kaufkraft, auf die verzichtet wird. Je Einwohner erst ab 2000 (Bevölkerung im Jahresmittel, Destatis 12411).'::INFO,
       '/gesundheitsausgaben-deutschland/d/flows?v.fl_year={x}'::LINK
FROM hist h JOIN dims p ON p.dim = 'payer' AND p.code = h.payer AND p.level = 1
WHERE h.service = 'TOTAL' AND h.provider = 'TOTAL'
GROUP BY ALL ORDER BY h.year, min(p.sort);

-- service groups over time, and the share of the biggest ones
SELECT 6::COL; SELECT 300::HEIGHT;
SELECT h.year ::XAXIS, 'none'::HOVER_FOCUS,
       CASE WHEN s.code IN ('GESUNDHSTAT023', 'GESUNDHSTAT001') THEN 'Transporte und Investitionen' ELSE s.name END ::CATEGORY,
       round(sum(h.v), 2) ::LINECHART, getvariable('ufmt')::YFORMAT, 'none'::POINTS,
       'Pflege und Therapie:#127a72; Ärztliche Leistungen:#c03a62; Waren:#2ca02c; Unterkunft und Verpflegung:#c27a1a; Prävention:#17becf; Verwaltung:#5a6fc0; Transporte und Investitionen:#bcbd22'::COLORS,
       '{x}'::TOOLTIP_HEADER,
       'bottom'::LEGEND,
       'Nach Leistungsart (in ' || getvariable('unit_txt') || ')' ::TITLE,
       'Gesundheitsausgaben nach Art der Leistung.'::INFO
FROM hist h JOIN dims s ON s.dim = 'service' AND s.code = h.service AND (s.level = 2 OR s.code = 'GESUNDHSTAT001')
WHERE h.payer = 'TOTAL' AND h.provider = 'TOTAL'
GROUP BY ALL ORDER BY h.year, min(s.sort);

SELECT 6::COL; SELECT 300::HEIGHT;
SELECT h.year ::XAXIS, 'none'::HOVER_FOCUS,
       CASE WHEN p.code IN ('GESUNDHSTAT026', 'GESUNDHSTAT027', 'GESUNDHSTAT028') THEN 'Arzt- und Therapiepraxen'
            WHEN p.code IN ('GESUNDHSTAT029', 'GESUNDHSTAT030') THEN 'Apotheken und Einzelhandel'
            WHEN p.code IN ('GESUNDHSTAT031', 'GESUNDHSTAT035') THEN 'Pflege'
            WHEN p.code IN ('EINRICHT01', 'GESUNDHSTAT034') THEN 'Krankenhäuser und Reha'
            WHEN p.code = 'AFGA21' THEN 'Verwaltung'
            ELSE 'Sonstige' END ::CATEGORY,
       round(sum(h.v), 2) ::LINECHART, getvariable('ufmt')::YFORMAT, 'none'::POINTS,
       'Krankenhäuser und Reha:#c03a62; Arzt- und Therapiepraxen:#127a72; Apotheken und Einzelhandel:#2ca02c; Pflege:#5fb3a9; Verwaltung:#5a6fc0; Sonstige:#bcbd22'::COLORS,
       '{x}'::TOOLTIP_HEADER,
       'bottom'::LEGEND,
       'Nach Einrichtung (in ' || getvariable('unit_txt') || ')' ::TITLE,
       'Gesundheitsausgaben nach der Art der Einrichtung, die sie erhält.'::INFO
FROM hist h JOIN dims p ON p.dim = 'provider' AND p.code = h.provider
WHERE h.payer = 'TOTAL' AND h.service = 'TOTAL'
  AND NOT EXISTS (SELECT 1 FROM dims c WHERE c.dim = 'provider' AND c.parent = p.code) AND p.code <> 'TOTAL'
GROUP BY ALL ORDER BY h.year, 3;
SELECT 1::ENDVIEW;

SELECT 12::COL; SELECT 300::HEIGHT;
SELECT year ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(ix, 1) ::LINECHART, 'none'::POINTS, '{x}'::TOOLTIP_HEADER, '{series}: {y}'::TOOLTIP_FORMAT, 'bottom'::LEGEND,
       'Index ' || getvariable('base_year') || ' = 100' ::YTITLE,
       'Verbraucherpreise:#7f7f7f; Gesundheit insgesamt:#222222; Krankenhäuser:#c03a62; Arztpraxen:#127a72; Apotheken:#2ca02c; Ambulante Pflege:#5fb3a9; Stationäre Pflege:#c27a1a'::COLORS,
       CASE WHEN s IN ('Verbraucherpreise', 'Gesundheit insgesamt') THEN 'dashed' ELSE 'solid' END ::LINESTYLE,
       (SELECT 'Preise seit 1992: Gesundheit +' || round(100 * (max(ix) FILTER (WHERE s = 'Gesundheit insgesamt' AND year = (SELECT max(year) FROM pix)) / max(ix) FILTER (WHERE s = 'Gesundheit insgesamt' AND year = 1992) - 1))::INT ||
               ' %, Verbraucherpreise +' || round(100 * (max(ix) FILTER (WHERE s = 'Verbraucherpreise' AND year = (SELECT max(year) FROM pix)) / max(ix) FILTER (WHERE s = 'Verbraucherpreise' AND year = 1992) - 1))::INT || ' %' FROM pix) ::TITLE,
       'Preisindex der Gesundheitsausgaben je Einrichtung (laufende Ausgaben, Destatis, über GBE-Bund) und Verbraucherpreisindex insgesamt, ' || getvariable('base_year') || ' = 100. Steigt eine Linie schneller als die Verbraucherpreise, wurden die Leistungen dieser Einrichtung teurer als der allgemeine Warenkorb. Destatis veröffentlicht die Indizes mit 2020 = 100; hier auf ' || getvariable('base_year') || ' = 100 umbasiert. Der Index ist verkettet; er misst Preise für gleichbleibende Leistungen, nicht die Qualität. Der Index der ambulanten Pflege springt 2003 → 2004 um ' ||
         (SELECT round(100 * (max(ix) FILTER (WHERE year = 2004) / max(ix) FILTER (WHERE year = 2003) - 1))::INT FROM pix WHERE s = 'Ambulante Pflege') || ' % (so von Destatis veröffentlicht).'::INFO
FROM pix ORDER BY year, s;

SELECT 12::COL;
SELECT 'Quelle: Statistisches Bundesamt (Destatis), Gesundheitsausgabenrechnung, GENESIS-Online-Tabelle 23611-0004, Datenlizenz Deutschland – Namensnennung 2.0; Preisindex: Statistisches Bundesamt, Gesundheitsausgaben, preisbereinigt, Gesundheitsberichterstattung des Bundes (www.gbe-bund.de, abgerufen 27.11.2026), als Berechnungsgrundlage verwendet (2017 = 100). Letztes Jahr **' || getvariable('last_year') || '**; die Schätzung für 2025 und das Jahr 2026 finden Sie unter [Übersicht](/gesundheitsausgaben-deutschland/d/overview).'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
