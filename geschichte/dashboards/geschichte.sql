-- @title Mehr als Alterung: Wie sich die Gesundheitsausgaben zusammensetzen
-- @nav Geschichte
-- @order 0
-- @group Gesundheitsausgaben Deutschland
-- @tags Gesundheit, Gesundheitsausgaben, Deutschland, Alterung, Pflege, Prognose, Geschichte
-- @description Elf Kapitel: wie viel die Alterung rechnerisch zum Wachstum der Gesundheitsausgaben beiträgt, wohin das Mehr geht und welche Szenarien es bis 2035 gibt.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- A guided sequence (::GUIDE_STEP, Zurück/Weiter, ?v.kapitel=n), one step per
-- chapter, each a short text and one or two charts. Every number is computed here from data/v1,
-- none is typed in. The calculations are those of dashboards/drivers.sql
-- (tabs Demografie-Korrektur, Mehr Versorgung, Pflege, Ausblick),
-- dashboards/overview.sql (GKV) and dashboards/compare.sql (OECD); see
-- docs/methoden.md. Links '/d/<id>' point into the main site: on the static
-- site scripts/build-site.sh points them at /gesundheitsausgaben-deutschland/d/<id>.
--
-- Every CREATE and every SET VARIABLE that reads a table comes before the first
-- ::GUIDE_STEP: the browser runs a step's CREATEs only when it opens, but the
-- SET VARIABLEs at load.

-- @lint_allow design/too-many-panels   (a guided sequence: one chapter at a time)
SELECT 'de-DE'::LOCALE;   -- Deutsch mit EUR
SELECT 'Mehr als Alterung: Wie sich die Gesundheitsausgaben zusammensetzen'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');
-- Bezugsjahr der bereinigten Werte: Altersstruktur, Bevölkerung und Preise (wie dashboards/drivers.sql
-- und BASE_YEAR in pipeline/demography/run.sh)
SET VARIABLE base_year = 2017;
-- @materialize
CREATE OR REPLACE TEMP TABLE cube AS FROM read_parquet(getvariable('root') || '/gar_cube.parquet');
CREATE OR REPLACE TEMP TABLE dims AS FROM read_parquet(getvariable('root') || '/gar_dims.parquet');
CREATE OR REPLACE TEMP VIEW macro AS FROM read_parquet(getvariable('root') || '/macro.parquet');
CREATE OR REPLACE TEMP VIEW cpi AS FROM read_parquet(getvariable('root') || '/cpi.parquet');
CREATE OR REPLACE TEMP VIEW est AS FROM read_parquet(getvariable('root') || '/estimates.parquet');
CREATE OR REPLACE TEMP TABLE it AS FROM read_parquet(getvariable('root') || '/intl_totals.parquet');
CREATE OR REPLACE TEMP TABLE hist AS FROM read_parquet(getvariable('root') || '/demo_history.parquet');
CREATE OR REPLACE TEMP TABLE ix AS FROM read_parquet(getvariable('root') || '/demo_index.parquet');
CREATE OR REPLACE TEMP TABLE prof AS FROM read_parquet(getvariable('root') || '/demo_profile.parquet');
CREATE OR REPLACE TEMP TABLE icd AS FROM read_parquet(getvariable('root') || '/icd_chapters.parquet');
CREATE OR REPLACE TEMP TABLE cdec AS FROM read_parquet(getvariable('root') || '/care_decomp.parquet');
CREATE OR REPLACE TEMP TABLE cq AS FROM read_parquet(getvariable('root') || '/care_quote.parquet');
CREATE OR REPLACE TEMP TABLE q AS FROM read_parquet(getvariable('root') || '/gkv_quarterly.parquet');
CREATE OR REPLACE TEMP VIEW fin AS FROM read_parquet(getvariable('root') || '/gkv_finance.parquet');
CREATE OR REPLACE TEMP VIEW kf AS FROM read_parquet(getvariable('root') || '/gkv_keyfigures.parquet');
CREATE OR REPLACE TEMP TABLE sp AS FROM read_parquet(getvariable('root') || '/sim_paths.parquet');
CREATE OR REPLACE TEMP TABLE sds AS FROM read_parquet(getvariable('root') || '/sim_decomp_steep.parquet');
CREATE OR REPLACE TEMP TABLE sbt AS FROM read_parquet(getvariable('root') || '/sim_backtest.parquet');
CREATE OR REPLACE TEMP TABLE scf AS FROM read_parquet(getvariable('root') || '/sim_coef.parquet');

SET VARIABLE gy = (SELECT max(year) FROM cube);
SET VARIABLE dy0 = (SELECT min(year) FROM hist);
SET VARIABLE dy1 = (SELECT max(year) FROM hist);
SET VARIABLE yh = (SELECT max(year) FROM sp);
SET VARIABLE age_share = (SELECT sum(g_age) / (sum(g_pop) + sum(g_age) + sum(g_rest)) FROM hist WHERE year > getvariable('dy0'));
SET VARIABLE pop_share = (SELECT sum(g_pop) / (sum(g_pop) + sum(g_age) + sum(g_rest)) FROM hist WHERE year > getvariable('dy0'));
-- je Kopf altersbereinigt, preisbereinigt dy0 → dy1 (% je Jahr): mit Verbraucherpreisen und mit dem Preisindex der Gesundheitsausgaben (gar_real)
SET VARIABLE g_std_cpi = (SELECT 100 * (power(max(h.std_per_head) FILTER (WHERE h.year = getvariable('dy1')) / max(h.std_per_head) FILTER (WHERE h.year = getvariable('dy0'))
                                        / (max(c.index_2020) FILTER (WHERE c.year = getvariable('dy1')) / max(c.index_2020) FILTER (WHERE c.year = getvariable('dy0'))), 1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1)
                          FROM hist h JOIN cpi c ON c.year = h.year AND c.coicop = 'ALL');
SET VARIABLE g_std_ges = (SELECT 100 * (power(max(h.std_per_head) FILTER (WHERE h.year = getvariable('dy1')) / max(h.std_per_head) FILTER (WHERE h.year = getvariable('dy0'))
                                        / (max(r.deflator) FILTER (WHERE r.year = getvariable('dy1')) / max(r.deflator) FILTER (WHERE r.year = getvariable('dy0'))), 1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1)
                          FROM hist h JOIN read_parquet(getvariable('root') || '/gar_real.parquet') r ON r.year = h.year AND r.dim = 'total');
SET VARIABLE g_var = 'Mittel (V2)';
SET VARIABLE g_infl = 'Inflation 2 % (Basis)';
SET VARIABLE oecd = ['AUS','AUT','BEL','CAN','CHE','CHL','COL','CRI','CZE','DEU','DNK','ESP','EST','FIN','FRA','GBR','GRC','HUN','IRL','ISL','ISR','ITA','JPN','KOR','LTU','LUX','LVA','MEX','NLD','NOR','NZL','POL','PRT','SVK','SVN','SWE','TUR','USA'];
-- the latest year with values for most OECD members
SET VARIABLE i_full = (SELECT max(year) FROM (SELECT year, count(*) n FROM it GROUP BY year) WHERE n >= 30);
SET VARIABLE i_le = (SELECT max(year) FROM it WHERE life_exp IS NOT NULL AND iso3 = 'DEU');
SET VARIABLE last_end = (SELECT max(period_end) FROM q WHERE statistic = 'KV45');
SET VARIABLE last_period = (SELECT any_value(period) FROM q WHERE statistic = 'KV45' AND period_end = getvariable('last_end'));
SET VARIABLE cur_year = year(getvariable('last_end'));
SET VARIABLE prev_year = getvariable('cur_year') - 1;
SET VARIABLE prev_period = getvariable('prev_year') || ' 1.–4. Q.';

-- ---------------------------------------------------------------- 1 Befund
CREATE OR REPLACE TEMP VIEW tot AS
SELECT c.year, c.mio / 1000 AS bn, 100 * c.mio / 1000 / m.gdp_bn AS pct, 1e6 * c.mio / m.population AS head, 'Endgültig' AS kind
FROM cube c JOIN macro m USING (year) WHERE c.payer = 'TOTAL' AND c.service = 'TOTAL' AND c.provider = 'TOTAL'
UNION ALL
SELECT e.year, e.value / 1000, 100 * e.value / 1000 / m.gdp_bn, 1e6 * e.value / m.population, 'Projektion'
FROM est e JOIN macro m USING (year) WHERE e.key = 'health_spending_total';

CREATE OR REPLACE TEMP VIEW le AS
SELECT iso3, country, usd_ppp_pc, life_exp FROM it
WHERE year = getvariable('i_le') AND list_contains(getvariable('oecd'), iso3) AND usd_ppp_pc IS NOT NULL AND life_exp IS NOT NULL;

SET VARIABLE oecd_rank = (SELECT count(*) + 1 FROM it o, it d WHERE d.iso3 = 'DEU' AND d.year = getvariable('i_full') AND o.year = d.year AND list_contains(getvariable('oecd'), o.iso3) AND o.pct_gdp > d.pct_gdp);
SET VARIABLE oecd_n = (SELECT count(*) FROM it WHERE year = getvariable('i_full') AND list_contains(getvariable('oecd'), iso3) AND pct_gdp IS NOT NULL);

-- ---------------------------------------------------------------- 4 Mehr Versorgung (as dashboards/drivers.sql, tab Mehr Versorgung)
-- nach Leistungsart: Ausgaben in Preisen des Bezugsjahres b bei Bevölkerung und Altersstruktur von b
-- @materialize
CREATE OR REPLACE TEMP VIEW mv_service AS
-- d: in Verbraucherpreisen (VPI); d_ges: in Gesundheitspreisen (Preisindex der Leistungsart, gar_real; Investitionen: Index insgesamt)
WITH gr AS (FROM read_parquet(getvariable('root') || '/gar_real.parquet')),
f AS (
  SELECT h.year, (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / c.index_2020 AS fc,
                 (SELECT n * d FROM hist WHERE year = getvariable('base_year')) / (h.n * h.d) AS a
  FROM hist h JOIN cpi c ON c.year = h.year AND c.coicop = 'ALL'),
s AS (
  SELECT d.name, c.year, sum(c.mio * f.a * f.fc) / 1000 AS bn,
         sum(c.mio * f.a * coalesce(gb.deflator, tb.deflator) / coalesce(g.deflator, t.deflator)) / 1000 AS bn_ges
  FROM cube c
  JOIN dims d ON d.dim = 'service' AND d.code = c.service AND (d.level = 2 OR d.code = 'GESUNDHSTAT001')
  JOIN f ON f.year = c.year
  JOIN gr t ON t.dim = 'total' AND t.year = c.year
  JOIN gr tb ON tb.dim = 'total' AND tb.year = getvariable('base_year')
  LEFT JOIN gr g ON g.dim = 'service' AND g.code = c.service AND g.year = c.year
  LEFT JOIN gr gb ON gb.dim = 'service' AND gb.code = c.service AND gb.year = getvariable('base_year')
  WHERE c.payer = 'TOTAL' AND c.provider = 'TOTAL' AND c.year IN (2015, 2024)
  GROUP BY ALL)
SELECT name, max(bn) FILTER (WHERE year = 2024) - max(bn) FILTER (WHERE year = 2015) AS d,
       max(bn_ges) FILTER (WHERE year = 2024) - max(bn_ges) FILTER (WHERE year = 2015) AS d_ges FROM s GROUP BY name;
-- Preise 2015 → 2024: Verbraucherpreise und Preisindex der Gesundheitsausgaben (Destatis)
CREATE OR REPLACE TEMP VIEW mv_prices AS
SELECT 100 * ((SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = 2024) / (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = 2015) - 1) AS cpi_pct,
       100 * (max(deflator) FILTER (WHERE year = 2024) / max(deflator) FILTER (WHERE year = 2015) - 1) AS ges_pct
FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'total';

-- nach Altersgruppe: Δ = pop_b · (c_2024 · P_b / P_2024 − c_2015 · P_b / P_2015)
-- @materialize
CREATE OR REPLACE TEMP VIEW mv_age AS
WITH k AS (SELECT (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = 2015) AS f15,
                  (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = 2024) AS f24),
a AS (
  SELECT age, age_from,
         max(eur_per_head) FILTER (WHERE year = 2024) AS c24, max(eur_per_head) FILTER (WHERE year = 2015) AS c15
  FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE sex = 'Insgesamt' AND age_from >= 0 GROUP BY ALL),
pbg AS (SELECT CASE WHEN age_from < 15 THEN 0 WHEN age_from < 30 THEN 15 WHEN age_from < 45 THEN 30 WHEN age_from < 65 THEN 45 WHEN age_from < 85 THEN 65 ELSE 85 END AS g, sum(pop) AS pop
        FROM read_parquet(getvariable('root') || '/demo_pop.parquet') WHERE year = getvariable('base_year') GROUP BY 1)
SELECT age, age_from, popb * (c24 * (SELECT f24 FROM k) - c15 * (SELECT f15 FROM k)) / 1e9 AS d,
       100 * (c24 * (SELECT f24 FROM k) / (c15 * (SELECT f15 FROM k)) - 1) AS real_pct, popb
FROM (SELECT a.*, pbg.pop AS popb FROM a JOIN pbg ON pbg.g = a.age_from) a;

-- nach Krankheitskapitel, exakt altersbereinigt über Kapitel × Altersgruppe
-- @materialize
CREATE OR REPLACE TEMP VIEW mv_icd AS
WITH k AS (SELECT (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = 2015) AS f15,
                  (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = 2024) AS f24),
p AS (SELECT year, age_from AS g, mio * 1e6 / eur_per_head AS pop FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE sex = 'Insgesamt' AND age_from >= 0),
pbg AS (SELECT CASE WHEN age_from < 15 THEN 0 WHEN age_from < 30 THEN 15 WHEN age_from < 45 THEN 30 WHEN age_from < 65 THEN 45 WHEN age_from < 85 THEN 65 ELSE 85 END AS g, sum(pop) AS pop
        FROM read_parquet(getvariable('root') || '/demo_pop.parquet') WHERE year = getvariable('base_year') GROUP BY 1),
c AS (
  SELECT d.year, d.chapter, CASE WHEN d.age_from < 15 THEN 0 WHEN d.age_from < 30 THEN 15 WHEN d.age_from < 45 THEN 30 WHEN d.age_from < 65 THEN 45 WHEN d.age_from < 85 THEN 65 ELSE 85 END AS g,
         sum(d.mio) * 1e6 AS cost
  FROM read_parquet(getvariable('root') || '/dis_age.parquet') d
  WHERE d.sex = 'Insgesamt' AND d.age_from >= 0 AND d.chapter IN (SELECT chapter FROM icd) AND d.year IN (2015, 2024) GROUP BY ALL),
x AS (
  SELECT c.chapter, sum(pb.pop * (coalesce(c24.cost, 0) / p24.pop * (SELECT f24 FROM k) - coalesce(c.cost, 0) / p15.pop * (SELECT f15 FROM k))) / 1e9 AS d
  FROM c JOIN p p15 ON p15.g = c.g AND p15.year = 2015
  JOIN p p24 ON p24.g = c.g AND p24.year = 2024
  JOIN pbg pb ON pb.g = c.g
  LEFT JOIN c c24 ON c24.chapter = c.chapter AND c24.g = c.g AND c24.year = 2024
  WHERE c.year = 2015 GROUP BY c.chapter)
SELECT coalesce(ch.short, x.chapter) AS name, x.d FROM x LEFT JOIN icd ch ON ch.chapter = x.chapter;

-- Krankenhäuser: Fälle je bedarfsgewichtetem Einwohner und reale Kosten je Fall, Index 2015 = 100
-- @materialize
CREATE OR REPLACE TEMP VIEW mv_hosp AS
WITH b AS (
  SELECT hs.year, hs.cases / (h.n * h.d) AS vol,
         hs.cost_per_case_eur * (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / c.index_2020 AS price
  FROM read_parquet(getvariable('root') || '/hospitals.parquet') hs JOIN hist h ON h.year = hs.year JOIN cpi c ON c.year = hs.year AND c.coicop = 'ALL'
  WHERE hs.year >= 2005)
SELECT year, 100 * vol / (SELECT vol FROM b WHERE year = 2015) AS vol_ix, 100 * price / (SELECT price FROM b WHERE year = 2015) AS price_ix FROM b;

-- did the care quote rise in every age group (care_quote, the years of care_decomp)?
SET VARIABLE care_all = (SELECT bool_and(q1 > q0) FROM (
  SELECT max(quote) FILTER (WHERE year = (SELECT any_value(y0) FROM cdec)) AS q0, max(quote) FILTER (WHERE year = (SELECT any_value(y1) FROM cdec)) AS q1
  FROM cq GROUP BY age_from));

-- ---------------------------------------------------------------- 6 GKV
CREATE OR REPLACE TEMP VIEW gkv_g AS
SELECT period, period_end, chg_pct, mio
FROM q WHERE statistic = 'KV45' AND area = 'Ausgaben insgesamt' AND chg_pct IS NOT NULL
  AND (period LIKE '%1.–4. Q.' OR period_end = getvariable('last_end'));

-- ---------------------------------------------------------------- 7 Ausblick
-- (die Annahme zu mehr Versorgung je Person wählt der Schalter im Kapitel, g_vers; die Panels filtern danach)
CREATE OR REPLACE TEMP VIEW dec35 AS
SELECT versorgung, i, step, bn FROM sds WHERE variant = getvariable('g_var') AND inflation = getvariable('g_infl');




-- ================================================================ 1
SELECT 'Der Befund' AS kapitel ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Die Gesundheitsausgaben in Deutschland wachsen seit Jahrzehnten schneller als die Wirtschaft. Oft wird das vor allem mit der Alterung der Bevölkerung erklärt. Diese Geschichte prüft in elf Kapiteln, wie viel die Alterung rechnerisch dazu beiträgt und was sonst dahintersteht. Mit **Next** und **Back** (oder den Nummern oben rechts) gehen Sie durch die Kapitel; ein Klick auf ein Diagramm öffnet die vertiefende Seite. Nominal sind die Ausgaben ' || getvariable('gy') || ' etwa das ' || (SELECT replace(round(max(bn) FILTER (WHERE year = getvariable('gy')) / max(bn) FILTER (WHERE year = getvariable('dy0')), 1)::VARCHAR, '.', ',') FROM tot) || '-Fache von ' || getvariable('dy0') || '. Alle Zahlen stammen aus amtlichen Quellen; Zerlegungen und Projektionen sind eigene Berechnungen und hängen von ihren Annahmen ab. [← Zu den Dashboards](/gesundheitsausgaben-deutschland/d/overview)' || chr(10) || chr(10) ||
       getvariable('gy') || ' wurden in Deutschland rund **' || (SELECT round(bn)::INT FROM tot WHERE year = getvariable('gy')) || ' Mrd. €** für Gesundheit ausgegeben, ' ||
       (SELECT replace(round(pct, 1)::VARCHAR, '.', ',') FROM tot WHERE year = getvariable('gy')) || ' % des Bruttoinlandsprodukts oder ' ||
       (SELECT replace(format('{:,}', round(head)::INT), ',', '.') FROM tot WHERE year = getvariable('gy')) || ' € je Einwohner (Destatis). Für ' || (SELECT year FROM tot WHERE kind = 'Projektion') ||
       ' projiziert Destatis rund ' || (SELECT round(bn)::INT FROM tot WHERE kind = 'Projektion') || ' Mrd. € (' ||
       (SELECT replace(round(pct, 1)::VARCHAR, '.', ',') FROM tot WHERE kind = 'Projektion') || ' % des BIP). Im OECD-Vergleich liegt Deutschland beim Anteil am BIP auf Platz ' ||
       getvariable('oecd_rank') || ' von ' || getvariable('oecd_n') || ' (' || getvariable('i_full') ||
       (SELECT CASE WHEN status IS NOT NULL THEN ', vorläufig' ELSE '' END FROM it WHERE iso3 = 'DEU' AND year = getvariable('i_full')) || '; die OECD zählt nur laufende Ausgaben, ihr Anteil ist daher etwas niedriger).'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::BARCHART, CASE kind WHEN 'Projektion' THEN 'Ausgaben (Projektion)' ELSE 'Ausgaben' END ::CATEGORY, 'Ausgaben:#127a72; Ausgaben (Projektion):#9fd6cf'::COLORS, 'none'::LEGEND,
       round(pct, 1) AS "% des BIP" ::LINECHART, '% des BIP'::Y2, 'percent'::Y2FORMAT, 'Mrd. €'::YTITLE,
       ' Mrd. €'::YFORMAT, '%Y'::XFORMAT,
       year::VARCHAR || CASE WHEN kind = 'Projektion' THEN ' (Projektion)' ELSE '' END AS "Jahr" ::TOOLTIP,
       replace(round(pct, 1)::VARCHAR, '.', ',') || ' %' AS "Anteil am BIP" ::TOOLTIP,
       replace(format('{:,}', round(head)::INT), ',', '.') || ' €' AS "je Einwohner" ::TOOLTIP,
       '{Jahr}'::TOOLTIP_HEADER, 'single'::TOOLTIP_MODE,
       '/gesundheitsausgaben-deutschland/d/overview'::LINK,
       'Rund ' || (SELECT round(bn)::INT FROM tot WHERE year = getvariable('gy')) || ' Mrd. € im Jahr ' || getvariable('gy') || ', ' ||
         (SELECT replace(round(pct, 1)::VARCHAR, '.', ',') FROM tot WHERE year = getvariable('gy')) || ' % des BIP' ::TITLE,
       'Balken: Gesundheitsausgaben insgesamt je Jahr (Mrd. €, laufende Preise, linke Achse), der letzte Balken eine Projektion von Destatis (Pressemitteilung vom 2. April 2026). Linie: Anteil am Bruttoinlandsprodukt (% des BIP, rechte Achse; ' || (SELECT year FROM tot WHERE kind = 'Projektion') || ' mit der Projektion). Quelle BIP: Destatis, Volkswirtschaftliche Gesamtrechnungen (81000). Quelle: Destatis, Gesundheitsausgabenrechnung (23611). Klick: Übersicht.'::INFO
FROM tot ORDER BY year;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT round(usd_ppp_pc) ::XAXIS, 'none'::HOVER_FOCUS, life_exp ::SCATTER, '$'::XFORMAT, 'Ausgaben je Einwohner, US-$ KKP'::XTITLE, 'Lebenserwartung bei Geburt (Jahre)'::YTITLE,
       CASE WHEN iso3 = 'DEU' THEN 'Deutschland' ELSE 'Übrige OECD' END ::CATEGORY,
       'Deutschland:#c03a62; Übrige OECD:#127a72'::COLORS, 'none'::LEGEND,
       country ::LABEL, 8::LABEL_TOP, usd_ppp_pc ::RANK, 6::SIZE,
       replace(format('{:,}', round(usd_ppp_pc)::INT), ',', '.') || ' US-$ (KKP)' AS "Ausgaben je Einwohner" ::TOOLTIP,
       getvariable('i_le')::VARCHAR AS "Jahr" ::TOOLTIP,
       country AS "Land" ::TOOLTIP, '{Land}'::TOOLTIP_HEADER, 'Lebenserwartung: {y} Jahre'::TOOLTIP_FORMAT, 'single'::TOOLTIP_MODE,
       '/gesundheitsausgaben-deutschland/d/compare?tab=Internationaler%20Vergleich'::LINK,
       (SELECT 'Platz ' || (SELECT count(*) + 1 FROM le o WHERE o.usd_ppp_pc > d.usd_ppp_pc) || ' bei den Ausgaben je Einwohner, Lebenserwartung ' ||
               replace(round(d.life_exp, 1)::VARCHAR, '.', ',') || ' Jahre (' || getvariable('i_le') || ')'
        FROM le d WHERE d.iso3 = 'DEU') ::TITLE,
       'Jeder Punkt ein OECD-Staat: Ausgaben je Einwohner (US-$ zu Kaufkraftparitäten) gegen Lebenserwartung bei Geburt, ' || getvariable('i_le') ||
         '. Staaten mit über 6.000 US-$ je Einwohner (ohne Deutschland) erreichen im Mittel ' ||
         (SELECT replace(round(avg(life_exp), 1)::VARCHAR, '.', ',') FROM le WHERE usd_ppp_pc > 6000 AND iso3 <> 'DEU') ||
         ' Jahre. Das ist kein Maß für die Leistung des Gesundheitswesens: Die Lebenserwartung hängt von vielen weiteren Faktoren ab (u. a. Rauchen, Ernährung, Alkohol, Einkommen). Quelle: OECD Health Statistics (CC BY 4.0). Klick: Vergleich.'::INFO
FROM le;


-- ================================================================ 2
SELECT 'Die naheliegende Erklärung' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Ältere Menschen brauchen im Mittel mehr Versorgung: Ab 85 Jahren sind die Krankheitskosten je Kopf rund **' ||
       (SELECT replace(round(r, 1)::VARCHAR, '.', ',') FROM prof WHERE kind LIKE 'Modell%' AND age_from = 85) ||
       '-mal so hoch** wie im Bevölkerungsmittel. Zugleich wird die Bevölkerung älter: Der Anteil der ab 65-Jährigen stieg von ' ||
       (SELECT round(share65)::INT FROM ix WHERE variant = 'Ist' AND year = getvariable('dy0')) || ' % (' || getvariable('dy0') || ') auf ' ||
       (SELECT round(share65)::INT FROM ix WHERE variant = 'Ist' AND year = getvariable('dy1')) || ' % (' || getvariable('dy1') || '), in der mittleren Variante der Bevölkerungsvorausberechnung auf rund ' ||
       (SELECT round(share65)::INT FROM ix WHERE variant = getvariable('g_var') AND year = 2035) || ' % im Jahr 2035. Naheliegend also, das Wachstum der Ausgaben vor allem der Alterung zuzuschreiben.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, kind ::CATEGORY, round(r, 2) ::LINECHART, 'none'::POINTS,
       round(r_lo, 2) ::YMIN, round(r_hi, 2) ::YMAX, 1::REFLINE, 'Kosten je Kopf (Bevölkerungsmittel = 1)'::YTITLE,
       'Modell (credentia):#111827; beobachtet 2015:#cfe6e2; beobachtet 2020:#9fd6cf; beobachtet 2023:#3bb3a6; beobachtet 2024:#0b5d5e'::COLORS, 'bottom'::LEGEND,
       '{series}: {y}'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers'::LINK,
       'Ab 85 rund das ' || (SELECT replace(round(r, 1)::VARCHAR, '.', ',') FROM prof WHERE kind LIKE 'Modell%' AND age_from = 85) || '-Fache des Mittels' ::TITLE,
       'Krankheitskosten je Kopf jeder Altersgruppe relativ zum Bevölkerungsmittel (Modell: Bevölkerung ' || getvariable('base_year') || ' = 1; beobachtete Jahre: jeweils das eigene Jahr = 1). Linien: die vier beobachteten Jahre (2015, 2020, 2023, 2024); schwarz: ein Modell über alle vier Jahre (credentia) mit 90-%-Intervall. Quelle: Destatis, Krankheitskostenrechnung; eigene Berechnung. Klick: Treiber und Ausblick.'::INFO
FROM prof ORDER BY kind, age_from;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, variant ::CATEGORY, round(share65, 1) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       'percent'::YFORMAT, 'Anteil 65+ an der Bevölkerung'::YTITLE,
       round(d, 3) AS "Index" ::TOOLTIP, '{series}: {y} % (Altersstruktur-Index {Index})'::TOOLTIP_FORMAT,
       'Ist:#111827; Mittel (V2):#127a72; Älter (V4):#c03a62; Jünger (V5):#2ca02c'::COLORS, 'bottom'::LEGEND,
       '/gesundheitsausgaben-deutschland/d/drivers'::LINK,
       'Anteil 65+: ' || (SELECT round(share65)::INT FROM ix WHERE variant = 'Ist' AND year = getvariable('dy0')) || ' % (' || getvariable('dy0') || '), ' ||
         (SELECT round(share65)::INT FROM ix WHERE variant = 'Ist' AND year = getvariable('dy1')) || ' % (' || getvariable('dy1') || '), rund ' ||
         (SELECT round(share65)::INT FROM ix WHERE variant = getvariable('g_var') AND year = 2035) || ' % (2035, V2)' ::TITLE,
       'Anteil der ab 65-Jährigen, 1992–2024 aus der Bevölkerungsfortschreibung, danach drei Varianten der 16. koordinierten Bevölkerungsvorausberechnung (V2 mittel, V4 relativ alt, V5 relativ jung). Im Tooltip der Altersstruktur-Index (Versorgungsbedarf je Einwohner bei festen relativen Kosten je Altersgruppe; ' || getvariable('base_year') || ' = 1). Quelle: Destatis 12411, 12421; eigene Berechnung.'::INFO
FROM ix WHERE year >= getvariable('dy0') AND year <= 2045 AND variant IN ('Ist', 'Mittel (V2)', 'Älter (V4)', 'Jünger (V5)')
ORDER BY year, variant;


-- ================================================================ 3
SELECT 'Was die Alterung rechnerisch erklärt' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Rechnet man die Alterung heraus, bleibt der größte Teil des Wachstums bestehen. Je Einwohner stiegen die Ausgaben ' || getvariable('dy0') || '–' || getvariable('dy1') || ' um rund ' ||
       replace(round(100 * (power(max(per_head) FILTER (WHERE year = getvariable('dy1')) / max(per_head) FILTER (WHERE year = getvariable('dy0')), 1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1), 1)::VARCHAR, '.', ',') ||
       ' % im Jahr, bei gleichbleibender Altersstruktur (altersbereinigt) um ' ||
       replace(round(100 * (power(max(std_per_head) FILTER (WHERE year = getvariable('dy1')) / max(std_per_head) FILTER (WHERE year = getvariable('dy0')), 1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1), 1)::VARCHAR, '.', ',') ||
       ' %, zusätzlich preisbereinigt um ' ||
       replace(round(getvariable('g_std_cpi'), 1)::VARCHAR, '.', ',') ||
       ' %. Rechnerisch entfallen damit nur rund **' || round(100 * getvariable('age_share'))::INT ||
       ' %** des Ausgabenwachstums seit ' || getvariable('dy0') || ' auf die veränderte Altersstruktur und ' ||
       round(100 * getvariable('pop_share'))::INT ||
       ' % auf die Bevölkerungszahl; der Rest auf höhere Ausgaben je Person gleichen Alters (Preise und Löhne, Menge und Art der Versorgung). Das ist eine rechnerische Zerlegung (eigene Berechnung, mit einem festen Altersprofil der Kosten), kein Nachweis von Ursachen.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE
FROM hist;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, '€'::YFORMAT,
       make_date(getvariable('base_year'), 7, 1) ::XLINE, 'Bezugsjahr ' || getvariable('base_year') ::XLINE_LABEL,
       'Je Einwohner:#c03a62; Altersbereinigt:#127a72; Alters- und preisbereinigt:#2ca02c'::COLORS, 'top'::LEGEND,
       '/gesundheitsausgaben-deutschland/d/drivers'::LINK,
       'Je Einwohner nominal etwa ' || (SELECT replace(round(per_head / (SELECT per_head FROM hist WHERE year = getvariable('dy0')), 1)::VARCHAR, '.', ',') FROM hist WHERE year = getvariable('dy1')) ||
         '-mal so viel wie ' || getvariable('dy0') || ', altersbereinigt etwa ' ||
         (SELECT replace(round(std_per_head / (SELECT std_per_head FROM hist WHERE year = getvariable('dy0')), 1)::VARCHAR, '.', ',') FROM hist WHERE year = getvariable('dy1')) || '-mal' ::TITLE,
       'Rot: Gesundheitsausgaben je Einwohner (laufende Preise). Blau: so, als hätte die Bevölkerung jedes Jahr die Altersstruktur von ' || getvariable('base_year') || '. Grün: zusätzlich in Preisen von ' || getvariable('base_year') || ' (Verbraucherpreisindex insgesamt: ' || replace(round(getvariable('g_std_cpi'), 1)::VARCHAR, '.', ',') || ' % je Jahr; mit dem Preisindex der Gesundheitsausgaben von Destatis ' || replace(round(getvariable('g_std_ges'), 1)::VARCHAR, '.', ',') || ' %, weil die Gesundheitspreise ' || CASE WHEN getvariable('g_std_ges') > getvariable('g_std_cpi') THEN 'langsamer' ELSE 'schneller' END || ' stiegen). Die senkrechte Linie markiert das Bezugsjahr ' || getvariable('base_year') || ': dort treffen sich die drei Linien. Die Faktoren im Titel (x-mal so viel) hängen nicht vom Bezugsjahr ab, nur die Euro-Niveaus. Quelle: Destatis (Gesundheitsausgaben, Bevölkerung, Krankheitskosten, Verbraucherpreise); eigene Berechnung. Klick: Treiber und Ausblick.'::INFO
FROM hist h
JOIN (SELECT year, (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / index_2020 AS f FROM cpi WHERE coicop = 'ALL') pf USING (year),
LATERAL (VALUES ('Je Einwohner', h.per_head, h.std_per_head), ('Altersbereinigt', h.std_per_head, NULL), ('Alters- und preisbereinigt', h.std_per_head * pf.f, NULL)) t(s, v, v2)
ORDER BY year, s;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT part ::XAXIS, 'none'::HOVER_FOCUS, round(100 * v / sum(v) OVER (), 1) ::BARCHART, 'percent'::YFORMAT, 1::FLIP,
       part ::CATEGORY, 'Bevölkerungszahl:#9ca3af; Alterung:#c03a62; Ausgaben je Person gleichen Alters:#127a72'::COLORS, 'none'::LEGEND,
       '{y} % des Wachstums'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers'::LINK,
       'Rechnerisch rund ' || round(100 * max(v) FILTER (WHERE part = 'Alterung') OVER () / sum(v) OVER ())::INT || ' % des Wachstums seit ' || getvariable('dy0') || ' aus der Alterung' ::TITLE,
       'Anteile am Wachstum der Gesundheitsausgaben ' || getvariable('dy0') || '–' || getvariable('dy1') || ', logarithmische Zerlegung der jährlichen Veränderungen: Bevölkerungszahl, Altersstruktur (Altersstruktur-Index, festes Altersprofil der Kosten) und der Rest, die Ausgaben je bedarfsgewichtetem Einwohner (Preise, Löhne, Menge und Art der Versorgung). Eigene Berechnung (docs/methoden.md); mit einem anderen Altersprofil oder Bezugsjahr ändern sich die Anteile etwas.'::INFO
FROM (SELECT 'Bevölkerungszahl' AS part, sum(g_pop) AS v, 1 AS o FROM hist WHERE year > getvariable('dy0')
      UNION ALL SELECT 'Alterung', sum(g_age), 2 FROM hist WHERE year > getvariable('dy0')
      UNION ALL SELECT 'Ausgaben je Person gleichen Alters', sum(g_rest), 3 FROM hist WHERE year > getvariable('dy0'))
ORDER BY v DESC;


-- ================================================================ 4
SELECT 'Wohin das Mehr geht: Leistungen und Alter' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Was bleibt, wenn man Alterung und allgemeine Teuerung herausrechnet? Zwischen 2015 und 2024 stiegen die Ausgaben alters- und preisbereinigt um rund **' ||
       (SELECT round(sum(d))::INT FROM mv_service) || ' Mrd. €** (Preise, Bevölkerung und Altersstruktur ' || getvariable('base_year') || '). Rund ' ||
       (SELECT round(100 * max(d) FILTER (WHERE name = 'Pflege und Therapie') / sum(d))::INT FROM mv_service) || ' % davon entfallen auf Pflege und Therapie (eine Leistungsart, auch im Krankenhaus). Bei den Krankheitskosten entfallen ' ||
       (SELECT round(100 * sum(d) FILTER (WHERE age_from >= 65) / sum(d))::INT FROM mv_age) || ' % des Plus auf die ab 65-Jährigen (' ||
       (SELECT round(100 * sum(popb) FILTER (WHERE age_from >= 65) / sum(popb))::INT FROM mv_age) || ' % der Bevölkerung ' || getvariable('base_year') || '); je Kopf stiegen ihre Kosten real um ' ||
       (SELECT round(min(real_pct))::INT || '–' || round(max(real_pct))::INT FROM mv_age WHERE age_from >= 65) || ' %, bei den unter 45-Jährigen um ' ||
       (SELECT round(min(real_pct))::INT || '–' || round(max(real_pct))::INT FROM mv_age WHERE age_from < 45) || ' %. Im Krankenhaus änderte sich die Zahl der Fälle je bedarfsgewichtetem Einwohner um ' ||
       (SELECT CASE WHEN vol_ix >= 100 THEN '+' ELSE '−' END || abs(round(vol_ix - 100))::INT FROM mv_hosp WHERE year = 2024) || ' %, die realen Kosten je Fall um +' ||
       (SELECT round(price_ix - 100)::INT FROM mv_hosp WHERE year = 2024) || ' %; der Sprung ab 2020 fällt mit dem Rückgang der Fallzahlen in der Pandemie zusammen, höhere Personalkosten und aufwendigere Behandlungen lassen sich davon nicht trennen. Preisbereinigt ist hier mit Verbraucherpreisen; mit dem Preisindex der Gesundheitsausgaben von Destatis (2015 → 2024 +' ||
       (SELECT round(ges_pct)::INT || ' % statt +' || round(cpi_pct)::INT FROM mv_prices) || ' %) wären es rund ' ||
       (SELECT round(sum(d_ges))::INT FROM mv_service) || ' Mrd. € Menge.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT name ::XAXIS, 'none'::HOVER_FOCUS, round(d, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP, 0::REFLINE,
       CASE WHEN d >= 0 THEN 'mehr' ELSE 'weniger' END ::CATEGORY, 'mehr:#c03a62; weniger:#2ca02c'::COLORS, 'none'::LEGEND,
       '{y} Mrd. €'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Mehr%20Versorgung'::LINK,
       (SELECT 'Nach Leistungsart: rund ' || round(100 * max(d) FILTER (WHERE name = 'Pflege und Therapie') / sum(d))::INT || ' % des Plus bei Pflege und Therapie' FROM mv_service) ::TITLE,
       'Beitrag jeder Leistungsart zum alters- und preisbereinigten Plus 2015 → 2024 (Mrd. €, Preise, Bevölkerung und Altersstruktur ' || getvariable('base_year') || '; zusammen rund ' ||
         (SELECT round(sum(d))::INT FROM mv_service) || ' Mrd. €). Näherung: alle Leistungsarten mit demselben Altersstruktur-Index bereinigt. Quelle: Destatis, Gesundheitsausgabenrechnung; eigene Berechnung. Klick: Treiber, Tab Mehr Versorgung.'::INFO
FROM mv_service ORDER BY d DESC;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
-- @lint_allow design/unsorted-bars   (Altersgruppen in Altersfolge)
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, round(d, 1) ::BARCHART, ' Mrd.'::YFORMAT,
       round(real_pct) AS "real je Kopf" ::TOOLTIP, round(popb / 1e6, 1) AS "Mio. Menschen" ::TOOLTIP,
       '{y} Mrd. € (je Kopf real {real je Kopf} %, {Mio. Menschen} Mio. Menschen ' || getvariable('base_year') || ')' ::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Mehr%20Versorgung'::LINK,
       (SELECT 'Nach Alter: ' || round(100 * sum(d) FILTER (WHERE age_from >= 65) / sum(d))::INT || ' % des Plus bei den ab 65-Jährigen, ' ||
               round(100 * sum(popb) FILTER (WHERE age_from >= 65) / sum(popb))::INT || ' % der Bevölkerung ' || getvariable('base_year') FROM mv_age) ::TITLE,
       'Plus der Krankheitskosten 2015 → 2024 je Altersgruppe, alters- und preisbereinigt: Bevölkerung der Gruppe ' || getvariable('base_year') || ' × (Kosten je Kopf 2024 − Kosten je Kopf 2015, beide in Preisen von ' || getvariable('base_year') || '); im Tooltip die reale Veränderung je Kopf. Quelle: Destatis, Krankheitskostenrechnung; eigene Berechnung.'::INFO
FROM mv_age ORDER BY age_from;

SELECT 'Mehr Versorgung: Krankheiten und Krankenhaus' ::GUIDE_STEP;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT name ::XAXIS, 'none'::HOVER_FOCUS, round(d, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP, 0::REFLINE,
       CASE WHEN d >= 0 THEN 'mehr' ELSE 'weniger' END ::CATEGORY, 'mehr:#c03a62; weniger:#2ca02c'::COLORS, 'none'::LEGEND,
       '{y} Mrd. €'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Mehr%20Versorgung'::LINK,
       (SELECT 'Nach Krankheit: am meisten bei ' || string_agg(name, ', ' ORDER BY d DESC) FROM (SELECT * FROM mv_icd ORDER BY d DESC LIMIT 3)) ::TITLE,
       'Plus der Krankheitskosten 2015 → 2024 je ICD-10-Kapitel, alters- und preisbereinigt: in jeder Altersgruppe die Kosten je Kopf 2024 gegen die von 2015, beide in Preisen von ' || getvariable('base_year') || ', gewichtet mit der Bevölkerung ' || getvariable('base_year') || '. Negativ: real weniger je Person gleichen Alters. Quelle: Destatis, Krankheitskostenrechnung (23631); eigene Berechnung.'::INFO
FROM mv_icd ORDER BY d DESC;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, m ::CATEGORY, round(v, 1) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 100::REFLINE,
       'Index (2015 = 100)'::YTITLE, 'Fälle je bedarfsgew. Einwohner:#127a72; Reale Kosten je Fall:#c03a62'::COLORS, 'top'::LEGEND,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Krankenh%C3%A4user'::LINK,
       (SELECT 'Krankenhaus 2015 → 2024: Fälle je bedarfsgewichtetem Einwohner ' || CASE WHEN vol_ix >= 100 THEN '+' ELSE '−' END || abs(round(vol_ix - 100))::INT ||
               ' %, reale Kosten je Fall +' || round(price_ix - 100)::INT || ' %' FROM mv_hosp WHERE year = 2024) ::TITLE,
       'Krankenhausbehandlung als Menge (stationäre Fälle je bedarfsgewichtetem Einwohner, also altersbereinigt) und Preis (bereinigte Kosten je Fall in Preisen von ' || getvariable('base_year') || ', Verbraucherpreisindex). Der Einbruch 2020 fällt zeitlich mit der Pandemie zusammen. Quelle: Destatis, Grunddaten und Kostennachweis der Krankenhäuser; eigene Berechnung. Klick: Treiber, Tab Krankenhäuser.'::INFO
FROM mv_hosp, LATERAL (VALUES ('Fälle je bedarfsgew. Einwohner', vol_ix), ('Reale Kosten je Fall', price_ix)) t(m, v)
ORDER BY year, m;


-- ================================================================ 5
SELECT 'Pflege' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Die Leistungsausgaben der sozialen Pflegeversicherung stiegen von rund ' ||
       replace(round(max(bn) FILTER (WHERE i = 1), 1)::VARCHAR, '.', ',') || ' Mrd. € (' || any_value(y0) || ') auf ' || replace(round(max(bn) FILTER (WHERE i = 7), 1)::VARCHAR, '.', ',') || ' Mrd. € (' || any_value(y1) ||
       ', jüngste Pflegestatistik). Rechnerisch entfallen rund **' || round(100 * max(bn) FILTER (WHERE i = 4) / (max(bn) FILTER (WHERE i = 7) - max(bn) FILTER (WHERE i = 1)))::INT ||
       ' %** des Anstiegs auf höhere Pflegequoten je Altersgruppe und rund ' || round(100 * max(bn) FILTER (WHERE i = 3) / (max(bn) FILTER (WHERE i = 7) - max(bn) FILTER (WHERE i = 1)))::INT ||
       ' % auf die Alterung (eigene Berechnung). Der Anteil der als pflegebedürftig Anerkannten stieg ' ||
       CASE WHEN getvariable('care_all') THEN 'in allen Altersgruppen' ELSE 'in den meisten Altersgruppen' END ||
       '; zeitlich fällt das mit der Pflegereform 2017 zusammen (fünf Pflegegrade, Demenz einbezogen). Ob dahinter mehr Bedarf oder eine erweiterte Anerkennung steht, lässt sich mit diesen Daten nicht trennen.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE
FROM cdec;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::WATERFALL, CASE WHEN i IN (1, 7) THEN 'total' END ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Pflege'::LINK,
       (SELECT 'Pflege ' || any_value(y0) || ' → ' || any_value(y1) || ': rechnerisch ' || round(100 * max(bn) FILTER (WHERE i = 4) / (max(bn) FILTER (WHERE i = 7) - max(bn) FILTER (WHERE i = 1)))::INT ||
               ' % aus der Pflegequote, ' || round(100 * max(bn) FILTER (WHERE i = 3) / (max(bn) FILTER (WHERE i = 7) - max(bn) FILTER (WHERE i = 1)))::INT || ' % aus der Alterung'
        FROM cdec) ::TITLE,
       'Leistungsausgaben der sozialen Pflegeversicherung (Mrd. €) = Bevölkerung × Pflegequote je Altersgruppe × Ausgaben je Pflegebedürftigem, schrittweise zerlegt: Bevölkerungszahl; Alterung (Bevölkerung des Endjahres mit den Pflegequoten des Anfangsjahres); Pflegequote je Altersgruppe; Preise (Verbraucherpreise); reale Ausgaben je Pflegebedürftigem. Die Anteile hängen von der Reihenfolge der Schritte ab. Quelle: Destatis, Pflegestatistik, Bevölkerungsfortschreibung; BMG; eigene Berechnung. Klick: Treiber, Tab Pflege.'::INFO
FROM cdec ORDER BY i;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, year::VARCHAR ::CATEGORY, round(quote, 1) ::BARCHART, 'percent'::YFORMAT, 'top'::LEGEND,
       '2015:#9ca3af; 2023:#127a72'::COLORS, '{series}: {y} %'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Pflege'::LINK,
       (SELECT 'Pflegequote der 75- bis 79-Jährigen: ' || replace(round(max(quote) FILTER (WHERE year = 2015), 1)::VARCHAR, '.', ',') || ' % (2015), ' ||
               replace(round(max(quote) FILTER (WHERE year = 2023), 1)::VARCHAR, '.', ',') || ' % (2023)'
        FROM cq WHERE age_from = 75) ::TITLE,
       'Anteil der als pflegebedürftig Anerkannten an der Bevölkerung je Altersgruppe (Dezember 2015 und 2023; 85+ zusammengefasst). Quelle: Destatis, Pflegestatistik 22421, Bevölkerungsfortschreibung 12411; eigene Berechnung.'::INFO
FROM cq WHERE year IN (2015, 2023) AND age_from >= 50
ORDER BY age_from, year;



-- ================================================================ Pflege: Szenario (dashboards/snippets/pflege_szenario.sql)
SELECT 'Pflege: Trend 1999–2015 fortgesetzt' ::GUIDE_STEP;

SELECT 12::COL;
WITH c AS (SELECT * FROM read_parquet(getvariable('root') || '/care_cf.parquet') WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_cf.parquet')))
SELECT 'Was wäre, wenn sich die Trends von 1999 bis 2015 einfach fortgesetzt hätten? Dann hätte die soziale Pflegeversicherung ' || year || ' (jüngstes Jahr mit SPV-Finanzdaten) rechnerisch rund **' ||
       round(cf_bn)::INT || ' statt ' || round(actual_bn)::INT || ' Mrd. €** für Leistungen ausgegeben; der Abstand beträgt ' ||
       replace(round(diff_bn, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || replace(round(diff_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_q95, 1)::VARCHAR, '.', ',') ||
       '), kumuliert 2017–' || year || ' rund ' || round(cum_diff)::INT || ' Mrd. € (90 %: ' || round(cum_q05)::INT || ' bis ' || round(cum_q95)::INT ||
       '). Das ist ein Rechenszenario mit fortgesetzten Trends, keine Kausalaussage: Seit 2017 zählt auch Pflegegrad 1, es geht nur um die soziale Pflegeversicherung, und die früheren Reformen 2013 und 2015 stecken zum Teil schon im Abstand.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE
FROM c;

SELECT 12::COL; SELECT '32vh'::HEIGHT;
WITH c AS (FROM read_parquet(getvariable('root') || '/care_cf.parquet')),
l AS (
  SELECT year, 'Tatsächlich' AS s, bn AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi
  FROM read_parquet(getvariable('root') || '/spv_years.parquet') WHERE item_de = 'Leistungsausgaben' AND year >= 1999 AND year <= (SELECT max(year) FROM c)
  UNION ALL
  SELECT year, 'Trend 1999–2015 fortgesetzt (Median)', cf_bn, cf_q05, cf_q95 FROM c)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, ' Mrd. €'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(lo, 1) ::BAND_LOWER, round(hi, 1) ::BAND_UPPER, 'top'::LEGEND,
       'Tatsächlich:#127a72; Trend 1999–2015 fortgesetzt (Median):#9ca3af'::COLORS,
       CASE WHEN s = 'Tatsächlich' THEN 'solid' ELSE 'flow' END ::LINESTYLE,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Pflege'::LINK,
       (SELECT 'Szenario: Trends von 1999–2015 fortgesetzt · ' || year || ' etwa ' || round(cf_bn)::INT || ' statt ' || round(actual_bn)::INT || ' Mrd. € Leistungsausgaben'
        FROM c WHERE year = (SELECT max(year) FROM c)) ::TITLE,
       'Leistungsausgaben der sozialen Pflegeversicherung (Mrd. €, nominal). Grau mit 90-%-Band: ein Rechenszenario (altersstandardisierte Pflegequote und reale Ausgaben je Pflegebedürftigem auf ihren Trends 1999–2015, mit der tatsächlichen Bevölkerung und den Verbraucherpreisen des Jahres), kein Ergebnis „ohne Reform“. Methode: docs/methoden.md, Abschnitt 7. Quelle: Destatis (Pflegestatistik, Bevölkerung, VPI), BMG; eigene Berechnung (credentia). Klick: Treiber und Ausblick, Tab Pflege.'::INFO
FROM l ORDER BY s, year;


-- ================================================================ Gesamtausgaben im Szenario (dashboards/snippets/gesamt_szenario.sql)
SELECT 'Was das für die Gesamtausgaben bedeutet' ::GUIDE_STEP;

SELECT 12::COL;
WITH c AS (SELECT * FROM read_parquet(getvariable('root') || '/care_cf_total.parquet')
           WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/gar_cube.parquet')))
SELECT 'Überträgt man das Pflege-Szenario auf alle Gesundheitsausgaben, lägen diese ' || year || ' (jüngstes Jahr der Gesundheitsausgabenrechnung) rechnerisch um rund **' ||
       round(diff_bn_s05)::INT || ' bis ' || round(diff_bn_s1)::INT || ' Mrd. €** niedriger, ' ||
       replace(round(diff_pp_gdp_s05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_pp_gdp_s1, 1)::VARCHAR, '.', ',') ||
       ' Prozentpunkte des BIP. Die Spanne ist eine Annahme: ob die zusätzlichen Pflegeleistungen andere Ausgaben ersetzt haben (halb oder gar nicht). Die Intervalle zeigen nur die Modellunsicherheit; betrachtet wird nur der Weg über die Leistungen der Pflegeversicherung, und eine Kausalaussage ist das nicht.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE
FROM c;


-- Gesamtausgaben tatsächlich und im Szenario, zwei Annahmen zur Substitution
SELECT 8::COL; SELECT '32vh'::HEIGHT;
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
       'Tatsächlich:#127a72; Szenario ohne Substitution:#9ca3af; Szenario mit halber Substitution:#5fb3a9'::COLORS,
       CASE WHEN s <> 'Tatsächlich' THEN 'flow' WHEN year > (SELECT max(year) FROM read_parquet(getvariable('root') || '/gar_cube.parquet')) THEN 'dashed' ELSE 'solid' END ::LINESTYLE,
       year::VARCHAR || CASE WHEN s = 'Tatsächlich' AND year > (SELECT max(year) FROM read_parquet(getvariable('root') || '/gar_cube.parquet')) THEN ' (Prognose)' ELSE '' END AS "Jahr" ::TOOLTIP,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       (SELECT 'Szenario: Trends von 1999–2015 fortgesetzt · Gesundheitsausgaben ' || year || ' um ' || round(diff_bn_s05)::INT || ' bis ' || round(diff_bn_s1)::INT ||
               ' Mrd. € niedriger (' || replace(round(diff_pct_s05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_pct_s1, 1)::VARCHAR, '.', ',') || ' %)'
        FROM c WHERE year = (SELECT max(year) FROM c WHERE year IN (SELECT year FROM read_parquet(getvariable('root') || '/gar_cube.parquet')))) ::TITLE,
       'Gesundheitsausgaben aller Ausgabenträger (Mrd. €, nominal; ' || (SELECT max(year) FROM c) || ' Prognose von Destatis, gestrichelt). Szenario = tatsächlich − s × Differenz der Leistungsausgaben der sozialen Pflegeversicherung zum Szenario „Trends von 1999–2015 fortgesetzt“ (Grafik oben). s = Anteil, der ohne Reform wirklich weggefallen wäre; den Rest hätten private Haushalte, Sozialhilfe oder andere getragen. Grau: s = 1 (keine Substitution, Obergrenze); hellblau: s = 0,5 (Annahme, kein geschätzter Wert). Bänder: 90 % der Modellunsicherheit, nicht der Unsicherheit über s. Nur der Weg über SPV-Leistungen ist gerechnet; Wirkungen auf andere Ausgabenträger und Leistungen sind nicht modelliert. Seit 2017 zählt auch Pflegegrad 1; die Reformen 2013 und 2015 stecken teils im Abstand. Ein Rechenszenario: der Abstand fällt zeitlich mit der Reform zusammen und ist kein Nachweis ihrer Wirkung. Quelle: Destatis (Gesundheitsausgaben, Pflegestatistik, Bevölkerung, VPI), BMG; eigene Berechnung (credentia).'::INFO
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


-- ================================================================ 6
SELECT 'Die GKV ' || getvariable('prev_year') || ' und ' || getvariable('cur_year') ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'In der gesetzlichen Krankenversicherung ist das Wachstum aktuell. Ihre Ausgaben je Versicherten stiegen ' || getvariable('prev_year') || ' um ' ||
       (SELECT replace(round(chg_pct, 1)::VARCHAR, '.', ',') FROM gkv_g WHERE period = getvariable('prev_period')) || ' % und im Zeitraum ' || getvariable('last_period') || ' um ' ||
       (SELECT replace(round(chg_pct, 1)::VARCHAR, '.', ',') FROM gkv_g WHERE period_end = getvariable('last_end')) || ' % gegenüber dem Vorjahreszeitraum (vorläufige Ergebnisse, BMG). Der durchschnittlich erhobene Zusatzbeitrag liegt ' || getvariable('cur_year') || ' bei ' ||
       (SELECT replace(round(arg_max(value, day), 2)::VARCHAR, '.', ',') FROM kf WHERE key = 'zusatzbeitrag_durchschnitt_erhoben' AND year(day) = getvariable('cur_year')) || ' % (' || getvariable('prev_year') || ': ' ||
       (SELECT replace(round(arg_max(value, day), 2)::VARCHAR, '.', ',') FROM kf WHERE key = 'zusatzbeitrag_durchschnitt_erhoben' AND year(day) = getvariable('prev_year')) || ' %), zusätzlich zum allgemeinen Beitragssatz von 14,6 %. Der Gesundheitsfonds weist für ' || getvariable('last_period') || ' einen Saldo von ' ||
       (SELECT replace(replace(round(balance_mio / 1000, 1)::VARCHAR, '.', ','), '-', '−') FROM fin WHERE kassenart = 'BAS' AND period = getvariable('last_period')) || ' Mrd. € aus; ein Defizit in den ersten Quartalen ist teilweise saisonal.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT period ::XAXIS, 'none'::HOVER_FOCUS, round(chg_pct, 1) ::BARCHART, 'percent'::YFORMAT, 'center'::DATALABELS,
       CASE WHEN period_end = getvariable('last_end') THEN 'jüngster Zeitraum' ELSE 'Gesamtjahr' END ::CATEGORY,
       'Gesamtjahr:#127a72; jüngster Zeitraum:#9fd6cf'::COLORS, 'none'::LEGEND,
       round(mio / 1000, 1) AS "Mrd. €" ::TOOLTIP, '{y} % je Versicherten ({Mrd. €} Mrd. €)'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/overview'::LINK,
       'GKV-Ausgaben je Versicherten: +' || (SELECT replace(round(chg_pct, 1)::VARCHAR, '.', ',') FROM gkv_g WHERE period = getvariable('prev_period')) || ' % (' || getvariable('prev_year') || '), +' ||
         (SELECT replace(round(chg_pct, 1)::VARCHAR, '.', ',') FROM gkv_g WHERE period_end = getvariable('last_end')) || ' % (' || getvariable('last_period') || ')' ::TITLE,
       'Veränderung der Ausgaben aller Krankenkassen je Versicherten gegenüber dem Vorjahreszeitraum (%, vorläufige KV45-Ergebnisse, kumuliert; das Gesamtjahr ist das Ergebnis Q1–4). Quelle: BMG, KV45. Klick: Übersicht.'::INFO
FROM gkv_g ORDER BY period_end;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT period ::XAXIS, 'none'::HOVER_FOCUS, fund ::CATEGORY, round(balance_mio / 1000, 2) ::BARCHART, ' Mrd.'::YFORMAT, 0::REFLINE,
       'Alle Krankenkassen:#127a72; Gesundheitsfonds:#c27a1a'::COLORS, 'top'::LEGEND,
       '{series}: {y} Mrd. €'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance'::LINK,
       'Saldo ' || getvariable('last_period') || ': Krankenkassen ' || (SELECT CASE WHEN balance_mio >= 0 THEN '+' ELSE '' END || replace(replace(round(balance_mio / 1000, 1)::VARCHAR, '.', ','), '-', '−') FROM fin WHERE kassenart = 'BUND' AND period = getvariable('last_period')) ||
         ' Mrd. €, Gesundheitsfonds ' || (SELECT CASE WHEN balance_mio >= 0 THEN '+' ELSE '' END || replace(replace(round(balance_mio / 1000, 1)::VARCHAR, '.', ','), '-', '−') FROM fin WHERE kassenart = 'BAS' AND period = getvariable('last_period')) || ' Mrd. €' ::TITLE,
       'Kumulierter Saldo (Einnahmen minus Ausgaben) aller Krankenkassen und des Gesundheitsfonds je Zeitraum seit 2024 (vorläufige KV45). Ein Defizit des Fonds in den ersten Quartalen ist teilweise saisonal. Quelle: BMG. Klick: Kassen und Haushalt.'::INFO
FROM fin
WHERE kassenart IN ('BUND', 'BAS') AND quarters <> 'KJ1' AND year >= 2024 AND balance_mio IS NOT NULL
ORDER BY period_end, fund;


-- ================================================================ 7
SELECT 'Ausblick bis ' || getvariable('yh') ::GUIDE_STEP;

SELECT m AS g_vers ::BUTTONS, m = '1 % je Jahr' AS d ::DEFAULT, 'Mehr Versorgung je Person'::LABEL
FROM (SELECT DISTINCT versorgung AS m FROM sp) ORDER BY CASE WHEN m LIKE 'Trend%' THEN 9 ELSE 0 END, m;

SELECT 12::COL;
WITH v AS (SELECT versorgung, bn FROM sp WHERE year = getvariable('yh') AND variant = getvariable('g_var') AND inflation = getvariable('g_infl'))
SELECT 'Die Altersstruktur bis ' || getvariable('yh') || ' ist weitgehend absehbar; offen ist vor allem, wie viel mehr Versorgung je Person hinzukommt. **Das ist die schwächste Annahme:** im Modell ein Rest, kein Mechanismus, 1994–' || getvariable('dy1') || ' rund ' ||
       (SELECT replace(round(mean, 1)::VARCHAR, '.', ',') FROM scf WHERE term = 'Intercept') ||
       ' % je Jahr (Achsenabschnitt; die Inflation geht nur zu ' || (SELECT replace(round(mean, 2)::VARCHAR, '.', ',') FROM scf WHERE term = 'pi') || ' ein, ein Teil steckt hier, daher nicht die ' ||
       replace(round(getvariable('g_std_cpi'), 1)::VARCHAR, '.', ',') || ' % aus Kapitel 3), mit Sprüngen (Pflegereform 2017, Pflegebudget ab 2020, Pandemie). Darum Szenarien: mit 0 % je Jahr wären es ' ||
       (SELECT round(bn)::INT FROM v WHERE versorgung = '0 % je Jahr') || ' statt ' || (SELECT round(bn)::INT FROM v WHERE versorgung = 'Trend 1994–2024 fortgesetzt') ||
       ' Mrd. € bei fortgesetztem Trend. Rückblick-Test (bis 2014 geschätzt): 2015–2024 nur ' ||
       count(*) FILTER (WHERE inside AND year > 2014) || ' von ' || count(*) FILTER (WHERE year > 2014) || ' Jahren im 90-%-Bereich, 2024 ' ||
       round(100 * (1 - max(bn) FILTER (WHERE year = 2024) / max(actual) FILTER (WHERE year = 2024)))::INT || ' % unter dem Ist.'::MARKDOWN,
       'caution: Grenzen'::MARKDOWN_TONE
FROM sbt;

SELECT 6::COL; SELECT '25vh'::HEIGHT;
WITH s AS (
  SELECT year, 'Ist' AS s, spend_bn AS v, NULL::DOUBLE AS l90, NULL::DOUBLE AS h90, NULL::DOUBLE AS l50, NULL::DOUBLE AS h50 FROM hist WHERE year >= 2005
  UNION ALL
  SELECT getvariable('dy1'), 'Szenario (Median)', spend_bn, spend_bn, spend_bn, spend_bn, spend_bn FROM hist WHERE year = getvariable('dy1')
  UNION ALL
  SELECT year, 'Szenario (Median)', bn, q05, q95, q25, q75 FROM sp WHERE variant = getvariable('g_var') AND inflation = getvariable('g_infl') AND versorgung = coalesce(getvariable('g_vers'), '1 % je Jahr'))
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(l90, 1) ::BAND_LOWER, round(h90, 1) ::BAND_UPPER, round(l50, 1) ::BAND_LOWER, round(h50, 1) ::BAND_UPPER,
       'Ist:#111827; Szenario (Median):#127a72'::COLORS, 'top'::LEGEND,
       CASE WHEN year > getvariable('dy1') THEN 'flow' ELSE 'solid' END ::LINESTYLE,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Ausblick%20bis%20' || getvariable('yh') ::LINK,
       'Szenario „' || CASE WHEN coalesce(getvariable('g_vers'), '1 % je Jahr') LIKE 'Trend%' THEN 'Trend 1994–2024 fortgesetzt' ELSE 'mehr Versorgung ' || coalesce(getvariable('g_vers'), '1 % je Jahr') END || '“: ' || getvariable('yh') || ' rund ' || (SELECT round(bn)::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('g_var') AND inflation = getvariable('g_infl') AND versorgung = coalesce(getvariable('g_vers'), '1 % je Jahr')) ||
         ' Mrd. € (90 %: ' || (SELECT round(q05)::INT || '–' || round(q95)::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('g_var') AND inflation = getvariable('g_infl') AND versorgung = coalesce(getvariable('g_vers'), '1 % je Jahr')) || ')' ::TITLE,
       'Gesundheitsausgaben insgesamt (Mrd. €, nominal). Grün: Median der 2000 simulierten Pfade mit 50- und 90-%-Band (Bevölkerungsvariante V2, Inflation 2 %, mehr Versorgung je Person wie gewählt). Ein Szenario, keine Vorhersage: Reformen, neue Therapien oder Krisen sind nicht modelliert. Eigene Berechnung (credentia), Daten: Destatis. Klick: Treiber, Tab Ausblick (weitere Szenarien und Rückblick-Test).'::INFO
FROM s ORDER BY year, s;

SELECT 6::COL; SELECT '25vh'::HEIGHT;
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::WATERFALL, CASE WHEN i IN (1, 8) THEN 'total' END ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Ausblick%20bis%20' || getvariable('yh') ::LINK,
       'Mittel ' || getvariable('yh') || ' (mit Versteilerung) ' || (SELECT round(max(bn) FILTER (WHERE i = 8))::INT FROM dec35 WHERE versorgung = coalesce(getvariable('g_vers'), '1 % je Jahr')) || ' Mrd. €: Alterung +' ||
         (SELECT round(sum(bn) FILTER (WHERE step IN ('Alterung', 'Versteilerung')))::INT FROM dec35 WHERE versorgung = coalesce(getvariable('g_vers'), '1 % je Jahr')) || ', mehr Versorgung +' ||
         (SELECT round(max(bn) FILTER (WHERE step = 'Mehr Versorgung'))::INT FROM dec35 WHERE versorgung = coalesce(getvariable('g_vers'), '1 % je Jahr')) ::TITLE,
       'Rechnerische Zerlegung der mittleren Mehrausgaben ' || getvariable('dy1') || ' → ' || getvariable('yh') || ' (Mrd. €, nominal; V2, Inflation 2 %; Mittel der Pfade mit Versteilerung, daher etwas über dem Median links): Bevölkerungszahl, Alterung (Altersstruktur-Index), Versteilerung (die Kosten der Älteren wachsen weiter schneller als die der Jüngeren, wie 2015–2024), Preise, mehr Versorgung je Person (die gewählte Annahme), Zufall. Die Aufteilung hängt von der Reihenfolge der Schritte und den Modellannahmen ab. Eigene Berechnung (docs/methoden.md).'::INFO
FROM dec35 WHERE versorgung = coalesce(getvariable('g_vers'), '1 % je Jahr') ORDER BY i;

SELECT 'Vorbehalte und Quellen' ::GUIDE_STEP;

SELECT 12::COL;
SELECT '**Was diese Geschichte nicht sagt.** Die Alterung trägt zum Wachstum bei, nur rechnerisch weniger, als oft angenommen; und sie wirkt weiter. Alle Zerlegungen sind rechnerische Aufteilungen mit einem festen Altersprofil der Kosten (aus vier Jahren der Krankheitskostenrechnung) und hängen von der Reihenfolge der Schritte ab; sie belegen keine Ursachen. „Real“ und „preisbereinigt“ heißt: mit dem allgemeinen Verbraucherpreisindex; wie sich das Bild mit dem Preisindex der Gesundheitsausgaben von Destatis ändert, zeigt Schritt 4. Bei der Pflege lassen sich mehr Bedarf und erweiterte Anerkennung nicht trennen. Der Ausblick ist nominal, eine Reihe von Szenarien ohne Reformen und mit breitem Unsicherheitsbereich; seine stärkste Annahme ist, wie viel mehr Versorgung je Person hinzukommt. Der Vergleich mit der Lebenserwartung sagt nichts über Ursache und Wirkung.'::MARKDOWN,
       'caution: Vorbehalte'::MARKDOWN_TONE;

SELECT 12::COL;
SELECT 'Quellen: Destatis (Gesundheitsausgabenrechnung 23611, Krankheitskostenrechnung 23631, Pflegestatistik 22421, Krankenhausstatistik 23111/23121, Bevölkerung 12411/12421, Verbraucherpreise 61111; dl-de/by-2-0; preisbereinigte Gesundheitsausgaben über GBE-Bund, als Berechnungsgrundlage verwendet), BMG (KV45, Gesundheitsfonds, Zusatzbeiträge), OECD Health Statistics (CC BY 4.0); Zerlegungen und Szenarien: eigene Berechnung, beschrieben in docs/methoden.md. Mehr dazu: [Treiber und Ausblick](/gesundheitsausgaben-deutschland/d/drivers), [Übersicht](/gesundheitsausgaben-deutschland/d/overview), [Vergleich](/gesundheitsausgaben-deutschland/d/compare), [Daten](/gesundheitsausgaben-deutschland/d/data). Die zweite Geschichte: [Wer wird mein Hausarzt?](/gesundheitsausgaben-deutschland/hausaerzte/)'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
