-- @title Wie schneiden die Bundesländer und andere Staaten im Vergleich ab?
-- @nav Vergleich
-- @order 6
-- @group Gesundheitsausgaben Deutschland
-- @tags gesundheit, ausgaben, länder, bundesländer, regionen, oecd, eurostat, international, lebenserwartung
-- @description Gesundheitsausgaben je Bundesland und wer sie trägt, dazu Deutschland im internationalen Vergleich: Anteil am BIP, je Einwohner, Zwecke, Lebenserwartung.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Reads <anofox_data>/laender_total, laender_payer, laender_gkv (AG GGRdL, build_regional.sql)
-- and intl_totals, intl_function, intl_financing (OECD, Eurostat, build_intl.sql).
--   * Länder: health spending of the Land as a whole (all payers), Destatis
--     concept; GKV spending per insured by the insured's Land of residence.
--   * Countries: current health expenditure (CHE, System of Health Accounts):
--     without investment, so Germany's is a little lower than Destatis' total.
--     OECD values of the latest year are provisional (P) or estimated (E).

SELECT 'de-DE'::LOCALE;   -- Deutsch mit EUR
SELECT 'Vergleich: Bundesländer und Staaten'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');


-- @materialize
CREATE OR REPLACE TEMP TABLE lt AS FROM read_parquet(getvariable('root') || '/laender_total.parquet');
SET VARIABLE l_last = (SELECT max(year) FROM lt);

-- the Länder tab's year, in the filter bar
SELECT y AS cp_year ::DROPDOWN, y = getvariable('l_last') AS d ::DEFAULT, 'Jahr (Bundesländer)'::LABEL
FROM (SELECT DISTINCT year AS y FROM lt) ORDER BY y DESC;

-- Tables and views of every tab, created up front: the browser runs a tab's
-- CREATEs only when the tab opens, but the SET VARIABLEs that read them at load.
CREATE OR REPLACE TEMP VIEW lv AS
SELECT t.iso, t.land, t.year,
       CASE getvariable('lm') WHEN 'Anteil am BIP' THEN t.pct_gdp
            WHEN 'GKV je Versicherten' THEN g.per_insured_eur ELSE t.per_head_eur END AS v
FROM lt t LEFT JOIN read_parquet(getvariable('root') || '/laender_gkv.parquet') g
  ON g.iso = t.iso AND g.year = t.year AND g.level = 'total'
WHERE t.year = getvariable('ly');

-- @materialize
CREATE OR REPLACE TEMP TABLE it AS FROM read_parquet(getvariable('root') || '/intl_totals.parquet');


-- ================================================================ Länder
SELECT 'Bundesländer'::TAB;

SELECT m AS cp_measure ::BUTTONS, m = 'je Einwohner' AS d ::DEFAULT, 'Anzeigen'::LABEL
FROM (VALUES ('je Einwohner', 1), ('Anteil am BIP', 2), ('GKV je Versicherten', 3)) t(m, n) ORDER BY n;
SET VARIABLE ly = coalesce(getvariable('cp_year'), getvariable('l_last'))::INT;
SET VARIABLE lm = coalesce(getvariable('cp_measure'), 'je Einwohner');
-- the measure as a phrase for the titles
SET VARIABLE lm_title = CASE getvariable('lm') WHEN 'Anteil am BIP' THEN 'Gesundheitsausgaben in % des BIP'
                             WHEN 'GKV je Versicherten' THEN 'GKV-Ausgaben je Versicherten' ELSE 'Gesundheitsausgaben je Einwohner' END;

SET VARIABLE lfmt = CASE getvariable('lm') WHEN 'Anteil am BIP' THEN 'percent' ELSE '€' END;
SET VARIABLE de_v = (SELECT v FROM lv WHERE iso = 'DE');

SELECT 6::COL; SELECT 460::HEIGHT;
SELECT iso ::REGION, round(v, 1) AS "Wert" ::BARCHART, getvariable('lfmt')::YFORMAT, 'de-states'::BOUNDARIES,
       land || ': ' || CASE getvariable('lfmt') WHEN 'percent' THEN replace(round(v, 1)::VARCHAR, '.', ',') || ' % des BIP' ELSE replace(format('{:,}', round(v)::INT), ',', '.') || ' €' END ||
         ' (' || CASE WHEN v >= getvariable('de_v') THEN '+' ELSE '−' END || replace(abs(round(100 * (v / getvariable('de_v') - 1), 1))::VARCHAR, '.', ',') || ' % ggü. Deutschland)' ::LABEL,
       getvariable('lm_title') || ', ' || getvariable('ly') || ': ' ||
         (SELECT arg_max(land, v) FROM lv WHERE iso <> 'DE') || ' am höchsten, ' || (SELECT arg_min(land, v) FROM lv WHERE iso <> 'DE') || ' am niedrigsten' ::TITLE,
       'Je Einwohner und Anteil am BIP: alle Gesundheitsausgaben im Land (alle Ausgabenträger). GKV je Versicherten: was die gesetzliche Krankenversicherung je Versicherten mit Wohnsitz im Land ausgibt. Der Anteil am BIP ist hoch, wo die Einkommen niedrig sind (östliche Länder), und niedrig in reichen Stadtstaaten (Hamburg). Deutschland ' || getvariable('ly') || ': ' || (SELECT replace(round(pct_gdp, 1)::VARCHAR, '.', ',') FROM lt WHERE iso = 'DE' AND year = getvariable('ly')) || ' % des BIP, auf den Geldflüssen ' ||
         coalesce((SELECT replace(round(100 * g.mio / 1000 / m.gdp_bn, 1)::VARCHAR, '.', ',') FROM read_parquet(getvariable('root') || '/gar_cube.parquet') g JOIN read_parquet(getvariable('root') || '/macro.parquet') m USING (year)
                   WHERE g.year = getvariable('ly') AND g.payer = 'TOTAL' AND g.service = 'TOTAL' AND g.provider = 'TOTAL'), '–') || ' %: gleiche Ausgaben, das BIP der Länderrechnung hat einen anderen Revisionsstand. Quelle: AG Gesundheitsökonomische Gesamtrechnungen der Länder, Regionaldatenbank Deutschland; Karte: © BKG (VG2500), dl-de/by-2-0.'::INFO
FROM lv WHERE iso <> 'DE'
ORDER BY v DESC;

SELECT 6::COL; SELECT 460::HEIGHT;
SELECT land ::XAXIS, 'none'::HOVER_FOCUS, round(v, 1) ::BARCHART, getvariable('lfmt')::YFORMAT, 1::FLIP, getvariable('de_v') ::REFLINE, 'Deutschland'::REFLINE_LABEL,
       CASE WHEN v >= getvariable('de_v') THEN 'Über Deutschland' ELSE 'Unter Deutschland' END ::CATEGORY,
       'Über Deutschland:#c03a62; Unter Deutschland:#127a72'::COLORS, 'none'::LEGEND,
       'Rangfolge: ' || getvariable('lm_title') || ', ' || getvariable('ly') || ' (Linie: Deutschland)' ::TITLE,
       'Die Bundesländer in der Rangfolge; die Linie ist der Wert für Deutschland. Klicken Sie ein Land auf der Karte oder hier an, um es unten zu vergleichen.'::INFO
FROM lv WHERE iso <> 'DE'
ORDER BY v DESC;

-- who pays, per Land: shares of the Land's health spending
SELECT 6::COL; SELECT 440::HEIGHT;
WITH p AS (
  SELECT land, iso, payer, mio, sum(mio) OVER (PARTITION BY iso) AS tot
  FROM read_parquet(getvariable('root') || '/laender_payer.parquet') WHERE year = getvariable('ly'))
SELECT CASE WHEN payer IN ('Rentenversicherung (GRV)', 'Unfallversicherung (GUV)', 'Arbeitgeber') THEN 'Arbeitgeber, GRV, GUV'
            WHEN payer = 'Gesetzliche Krankenversicherung (GKV)' THEN 'GKV' WHEN payer = 'Private Krankenversicherung (PKV)' THEN 'PKV'
            WHEN payer = 'Soziale Pflegeversicherung (SPV)' THEN 'SPV' ELSE payer END ::XAXIS,
       land ::YAXIS, round(100 * sum(mio) / any_value(tot), 1) ::HEATMAP, 'percent'::YFORMAT, 'center 9'::DATALABELS,
       'Wer in den Ländern zahlt, ' || getvariable('ly') || ': private Krankenversicherung ' ||
         (SELECT round(min(100 * mio / tot))::INT || '–' || round(max(100 * mio / tot))::INT FROM p WHERE payer = 'Private Krankenversicherung (PKV)' AND iso <> 'DE') || ' %' ::TITLE,
       'Anteil jedes Ausgabenträgers an den Gesundheitsausgaben des Landes (jede Zeile ergibt 100 %): GKV, PKV, soziale Pflegeversicherung (SPV), öffentliche und private Haushalte sowie Arbeitgeber, Renten- (GRV) und Unfallversicherung (GUV). Die private Krankenversicherung ist dort am stärksten, wo viele Beamte und Gutverdienende leben. Quelle: AG GGRdL (88111-Z-02).'::INFO
FROM p GROUP BY 1, land
ORDER BY CASE WHEN land = 'Deutschland' THEN 0 ELSE 1 END, land, 1;

-- what GKV pays per insured, by service group: difference from Germany
SELECT 6::COL; SELECT 440::HEIGHT;
WITH g AS (
  SELECT land, iso, item, per_insured_eur AS v
  FROM read_parquet(getvariable('root') || '/laender_gkv.parquet') WHERE year = getvariable('ly') AND level = 'group'),
d AS (SELECT item, v AS de FROM g WHERE iso = 'DE')
SELECT CASE item WHEN 'Waren (Arznei- und Hilfsmittel und Zahnersatz)' THEN 'Waren' ELSE item END ::XAXIS, land ::YAXIS, round(100 * (v / de - 1), 1) ::HEATMAP, 'percent'::YFORMAT, 'center 9'::DATALABELS,
       v AS "€ je Versicherten" ::TOOLTIP, '{y} % ggü. Deutschland ({€ je Versicherten} € je Versicherten)'::TOOLTIP_FORMAT,
       'GKV-Ausgaben je Versicherten nach Leistungsart, Abweichung von Deutschland, ' || getvariable('ly') ::TITLE,
       'Was die gesetzliche Krankenversicherung in jedem Land je Versicherten für jede Leistungsgruppe ausgibt (Waren: Arznei- und Hilfsmittel, Zahnersatz), als Abweichung vom Bundesdurchschnitt (petrol: mehr, rosa: weniger). Die östlichen Länder mit älterer Bevölkerung geben mehr für Pflege und Therapie aus. Quelle: AG GGRdL (88112-Z-03).'::INFO
FROM g JOIN d USING (item) WHERE g.iso <> 'DE'
ORDER BY land, item;


-- ================================================================ Countries
SELECT 'Internationaler Vergleich'::TAB;

-- the latest year with a value for most OECD members, and the one before (complete)
SET VARIABLE i_last = (SELECT max(year) FROM it WHERE iso3 = 'DEU');
SET VARIABLE i_full = (SELECT max(year) FROM (SELECT year, count(*) n FROM it GROUP BY year) WHERE n >= 30);
SET VARIABLE oecd = ['AUS','AUT','BEL','CAN','CHE','CHL','COL','CRI','CZE','DEU','DNK','ESP','EST','FIN','FRA','GBR','GRC','HUN','IRL','ISL','ISR','ITA','JPN','KOR','LTU','LUX','LVA','MEX','NLD','NOR','NZL','POL','PRT','SVK','SVN','SWE','TUR','USA'];

SELECT 'Deutschland ' || getvariable('i_last') || ' (OECD, vorläufig)'::GROUP;
-- (a ::METRIC, not ::PERCENT: the renderer writes 'pp' for the absolute delta of a ::PERCENT)
SELECT round(pct_gdp, 1) ::METRIC, '% des BIP für Gesundheit'::LABEL,
       (SELECT round(pct_gdp, 1) FROM it WHERE iso3 = 'DEU' AND year = getvariable('i_last') - 1) ::DELTA_LOWER_GOOD, 'abs'::DELTA_FORMAT, 'Pp. ggü. ' || (getvariable('i_last') - 1) ::DELTA_LABEL,
       'Laufende Gesundheitsausgaben im Verhältnis zum BIP (OECD, System of Health Accounts).'::INFO
FROM it WHERE iso3 = 'DEU' AND year = getvariable('i_last');
SELECT (SELECT count(*) + 1 FROM it o WHERE o.year = getvariable('i_full') AND list_contains(getvariable('oecd'), o.iso3) AND o.pct_gdp > d.pct_gdp) ::METRIC,
       'Rang unter ' || (SELECT count(*) FROM it o WHERE o.year = getvariable('i_full') AND list_contains(getvariable('oecd'), o.iso3)) || ' OECD-Staaten, ' || getvariable('i_full') ::LABEL,
       'Rang Deutschlands beim Anteil der Gesundheitsausgaben am BIP unter den OECD-Mitgliedern mit Daten für ' || getvariable('i_full') || '.'::INFO
FROM it d WHERE d.iso3 = 'DEU' AND d.year = getvariable('i_full');
SELECT round(usd_ppp_pc) ::METRIC, 'US-$ je Einwohner (KKP)'::LABEL,
       (SELECT round(avg(o.usd_ppp_pc)) FROM it o WHERE o.year = getvariable('i_full') AND list_contains(getvariable('oecd'), o.iso3)) ::DELTA, 'ggü. OECD-Durchschnitt ' || getvariable('i_full') ::DELTA_LABEL,
       'Ausgaben je Einwohner in US-Dollar zu Kaufkraftparitäten (zwischen Staaten vergleichbar).'::INFO
FROM it WHERE iso3 = 'DEU' AND year = getvariable('i_last');
SELECT life_exp ::METRIC, 'Jahre Lebenserwartung, ' || year ::LABEL,
       (SELECT round(avg(o.life_exp), 1) FROM it o WHERE o.year = d.year AND list_contains(getvariable('oecd'), o.iso3) AND o.life_exp IS NOT NULL) ::DELTA, 'abs'::DELTA_FORMAT, 'Jahre ggü. OECD-Durchschnitt'::DELTA_LABEL,
       'Lebenserwartung bei Geburt (OECD), letztes verfügbares Jahr; Durchschnitt: ungewichtetes Mittel der ' ||
         (SELECT count(*) FROM it o WHERE o.year = d.year AND list_contains(getvariable('oecd'), o.iso3) AND o.life_exp IS NOT NULL) || ' OECD-Staaten mit Wert (' ||
         replace(round((SELECT avg(o.life_exp) FROM it o WHERE o.year = d.year AND list_contains(getvariable('oecd'), o.iso3) AND o.life_exp IS NOT NULL), 1)::VARCHAR, '.', ',') || ' Jahre); Deutschland liegt ' ||
         CASE WHEN d.life_exp >= (SELECT avg(o.life_exp) FROM it o WHERE o.year = d.year AND list_contains(getvariable('oecd'), o.iso3) AND o.life_exp IS NOT NULL) THEN 'darüber' ELSE 'darunter' END || '.'::INFO
FROM it d WHERE iso3 = 'DEU' AND life_exp IS NOT NULL ORDER BY year DESC LIMIT 1;
SELECT 1::ENDGROUP;

-- spending per head against life expectancy
SELECT 7::COL; SELECT 460::HEIGHT;
WITH x AS (
  SELECT iso3, country, usd_ppp_pc, life_exp FROM it
  WHERE year = (SELECT max(year) FROM it WHERE life_exp IS NOT NULL AND iso3 = 'DEU') AND list_contains(getvariable('oecd'), iso3)
    AND usd_ppp_pc IS NOT NULL AND life_exp IS NOT NULL)
SELECT round(usd_ppp_pc) ::XAXIS, 'none'::HOVER_FOCUS, life_exp ::SCATTER, '$'::XFORMAT, 'Ausgaben je Einwohner, US-$ KKP'::XTITLE, 'Lebenserwartung bei Geburt (Jahre)'::YTITLE,
       CASE WHEN iso3 = 'DEU' THEN 'Deutschland' WHEN iso3 = 'USA' THEN 'USA' ELSE 'Übrige OECD' END ::CATEGORY,
       'Deutschland:#c03a62; USA:#6b7280; Übrige OECD:#127a72'::COLORS, 'top'::LEGEND,
       country ::LABEL, 12::LABEL_TOP, usd_ppp_pc ::RANK, 6::SIZE,
       replace(format('{:,}', round(usd_ppp_pc)::INT), ',', '.') || ' US-$ (KKP)' AS "Ausgaben je Einwohner" ::TOOLTIP,
       (SELECT max(year) FROM it WHERE life_exp IS NOT NULL AND iso3 = 'DEU')::VARCHAR AS "Jahr" ::TOOLTIP,
       country AS "Land" ::TOOLTIP, '{Land}'::TOOLTIP_HEADER, 'Lebenserwartung: {y} Jahre'::TOOLTIP_FORMAT, 'single'::TOOLTIP_MODE,
       (SELECT 'Deutschland: OECD-Platz ' || r || ' bei Ausgaben je Einwohner, aber Lebenserwartung ' ||
               replace(round(avg_big - le, 1)::VARCHAR, '.', ',') || ' Jahre unter anderen Spitzenreitern'
        FROM (SELECT (SELECT count(*) + 1 FROM x o WHERE o.usd_ppp_pc > d.usd_ppp_pc) AS r, d.life_exp AS le,
                     (SELECT avg(life_exp) FROM x o WHERE o.usd_ppp_pc > 6000 AND o.iso3 <> 'DEU') AS avg_big
              FROM x d WHERE d.iso3 = 'DEU')) ::TITLE,
       'Jeder Punkt ein OECD-Staat: Gesundheitsausgaben je Einwohner (US-$ zu Kaufkraftparitäten) gegen Lebenserwartung bei Geburt, ' ||
         (SELECT max(year) FROM it WHERE life_exp IS NOT NULL AND iso3 = 'DEU') || '. Spitzenreiter = über 6.000 US-$ je Einwohner. Die Lebenserwartung hängt von viel mehr ab als von der Gesundheitsversorgung (Rauchen, Ernährung, Alkohol, Einkommen). Quelle: OECD Health Statistics (CC BY 4.0).'::INFO
FROM x ORDER BY usd_ppp_pc;

-- % of GDP ranking, peers
SELECT 5::COL; SELECT 460::HEIGHT;
SELECT country ::XAXIS, 'none'::HOVER_FOCUS, round(pct_gdp, 1) ::BARCHART, 'percent'::YFORMAT, 1::FLIP,
       CASE WHEN iso3 = 'DEU' THEN 'Deutschland' ELSE 'Andere' END ::CATEGORY, 'Deutschland:#c03a62; Andere:#127a72'::COLORS, 'none'::LEGEND,
       coalesce(status, '') AS "Status" ::TOOLTIP, '{y} % des BIP {Status}'::TOOLTIP_FORMAT,
       'Gesundheitsausgaben in % des BIP, ' || getvariable('i_full') || ': die 15 höchsten der OECD' ::TITLE,
       'Laufende Gesundheitsausgaben als Anteil am BIP (OECD). P = vorläufig, E = geschätzt.'::INFO
FROM it WHERE year = getvariable('i_full') AND list_contains(getvariable('oecd'), iso3)
ORDER BY pct_gdp DESC LIMIT 15;

-- what for: function mix, Germany vs EU and peers
SELECT 7::COL; SELECT 380::HEIGHT;
WITH f AS (
  SELECT geo, country, func_name, pct_che FROM read_parquet(getvariable('root') || '/intl_function.parquet')
  WHERE func IN ('HC1_2', 'HC3', 'HC4', 'HC5', 'HC6', 'HC7')
    AND year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/intl_function.parquet') WHERE geo = 'EU27' AND func = 'HC3')
    AND geo IN ('DE', 'EU27', 'FR', 'NL', 'AT', 'DK', 'SE', 'CH', 'IT', 'ES'))
SELECT country ::XAXIS, CASE func_name WHEN 'Hilfsleistungen (Labor und Bildgebung und Transport)' THEN 'Labor' WHEN 'Kuration und Rehabilitation' THEN 'Behandlung' WHEN 'Langzeitpflege' THEN 'Pflege'
                             WHEN 'Waren' THEN 'Güter' ELSE func_name END ::CATEGORY,
       round(pct_che, 1) ::BARCHART_STACKED_PERCENT, 1::FLIP, 'bottom'::LEGEND,
       'Behandlung:#127a72; Pflege:#c03a62; Güter:#2ca02c; Labor:#bcbd22; Prävention:#17becf; Verwaltung:#5a6fc0'::COLORS,
       (SELECT 'Deutschland gibt ' || round(max(pct_che) FILTER (WHERE geo = 'DE'))::INT || ' % für Langzeitpflege aus, die EU ' || round(max(pct_che) FILTER (WHERE geo = 'EU27'))::INT || ' %' FROM f WHERE func_name = 'Langzeitpflege') ::TITLE,
       'Laufende Gesundheitsausgaben nach Funktion (Anteil, Eurostat, System of Health Accounts), letztes Jahr mit EU-Wert. Behandlung: kurative Versorgung und Rehabilitation; Pflege: Langzeitpflege; Güter: Arzneimittel und andere medizinische Güter; Labor: Labor, Bildgebung und Krankentransporte. Quelle: Eurostat, hlth_sha11_hc.'::INFO
FROM f ORDER BY CASE geo WHEN 'DE' THEN 0 WHEN 'EU27' THEN 1 ELSE 2 END DESC, country DESC, 2;

-- who pays: out of pocket share
SELECT 5::COL; SELECT 380::HEIGHT;
WITH o AS (
  SELECT geo, country, pct_che FROM read_parquet(getvariable('root') || '/intl_financing.parquet')
  WHERE scheme = 'HF3' AND year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/intl_financing.parquet') WHERE geo = 'EU27' AND scheme = 'HF3')
    AND geo IN ('DE', 'EU27', 'FR', 'NL', 'AT', 'DK', 'SE', 'CH', 'IT', 'ES', 'BE', 'PL', 'CZ', 'EL', 'PT', 'IE'))
SELECT country ::XAXIS, 'none'::HOVER_FOCUS, round(pct_che, 1) ::BARCHART, 'percent'::YFORMAT, 1::FLIP,
       CASE WHEN geo = 'DE' THEN 'Deutschland' WHEN geo = 'EU27' THEN 'EU' ELSE 'Andere' END ::CATEGORY,
       'Deutschland:#c03a62; EU:#111827; Andere:#9fd6cf'::COLORS, 'none'::LEGEND,
       'Selbstzahlung: ' || (SELECT round(pct_che)::INT FROM o WHERE geo = 'DE') || ' % der Gesundheitsausgaben in Deutschland, ' || (SELECT round(pct_che)::INT FROM o WHERE geo = 'EU27') || ' % in der EU' ::TITLE,
       'Anteil der laufenden Gesundheitsausgaben, den die privaten Haushalte direkt zahlen (Zuzahlungen sowie selbst gekaufte Waren und Leistungen), letztes Jahr mit EU-Wert; Deutschland, die EU und 14 europäische Staaten. Quelle: Eurostat, hlth_sha11_hf.'::INFO
FROM o ORDER BY pct_che DESC;


SELECT 12::COL;
SELECT 'Quellen: AG Gesundheitsökonomische Gesamtrechnungen der Länder, Regionaldatenbank Deutschland (© Statistische Ämter des Bundes und der Länder); Kartengrundlage: © Bundesamt für Kartographie und Geodäsie (BKG), VG2500, Stand 31.12.2025, dl-de/by-2-0; OECD Health Statistics (CC BY 4.0); Eurostat (hlth_sha11_hc, hlth_sha11_hf).'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
