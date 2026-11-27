-- @title Wie steht es 2025 und 2026 um Kranken- und Pflegeversicherung und den Gesundheitsetat des Bundes?
-- @nav Kassen und Haushalt
-- @order 4
-- @group Gesundheitsausgaben Deutschland
-- @tags gkv, spv, pkv, krankenkassen, gesundheitsfonds, zusatzbeitrag, bundeshaushalt, 2026
-- @description GKV-Ausgaben je Leistungsbereich und Quartal, Gesundheitsfonds und Zusatzbeiträge, Pflegeversicherung, PKV und der Gesundheitsetat des Bundes.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Reads <anofox_data>/gkv_quarterly, gkv_finance, gkv_fonds, gkv_forecast, gkv_keyfigures,
-- gkv_rates, spv_years, pkv_years (pipeline/build_gkv.sql) and bund_titel (build_bund.sql).
--   * KV45 results are provisional and cumulative (Q1, H1, Q1–3, Q1–4); a
--     single quarter is the difference of two releases. KJ1 is the final year.
--   * Growth rates per insured person, as BMG publishes them; home nursing
--     care has none and shows the change in volume.
--   * Federal budget: Einzelplan 15 as budgeted (Soll), actual (Ist) for
--     2024 and 2025, and the government draft for 2027 (not yet passed).
--   * Switch „Werte“: nominal or in prices of 2017, deflated with the CPI (cpi.parquet
--     yearly, cpi_monthly.parquet for quarters and cumulative periods; months not yet
--     published continued with the BMWE Herbstprojektion, pipeline/build_cpi_monthly.sql).
--     Changes in % are then real. gar_cube is read only for the PKV comparison sentence.

SELECT 'de-DE'::LOCALE;   -- Deutsch mit EUR
SELECT 'Kassen und Haushalt: Kranken- und Pflegeversicherung, Bundeshaushalt'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');
-- @materialize
CREATE OR REPLACE TEMP TABLE q AS FROM read_parquet(getvariable('root') || '/gkv_quarterly.parquet');
SET VARIABLE last_end = (SELECT max(period_end) FROM q WHERE statistic = 'KV45');
SET VARIABLE last_period = (SELECT any_value(period) FROM q WHERE statistic = 'KV45' AND period_end = getvariable('last_end'));
SET VARIABLE cur_year = year(getvariable('last_end'));
SET VARIABLE prev_period = (getvariable('cur_year') - 1) || ' 1.–4. Q.';

-- Bezugsjahr der Preisbereinigung („Preise 2017“), auf allen Seiten dasselbe
SET VARIABLE base_year = 2017;

-- one switch for every money series of the page: nominal or in prices of base_year
SELECT w AS kh_werte ::BUTTONS, w = 'nominal' AS d ::DEFAULT, 'Werte'::LABEL
FROM (VALUES ('nominal', 1), ('Preise ' || getvariable('base_year') || ' (VPI)', 2)) t(w, n) ORDER BY n;
SET VARIABLE preis_real = coalesce(getvariable('kh_werte'), 'nominal') <> 'nominal';
SET VARIABLE in_p = CASE WHEN getvariable('preis_real') THEN ' in Preisen von ' || getvariable('base_year') ELSE '' END;
SET VARIABLE nom = CASE WHEN getvariable('preis_real') THEN ' (nominal)' ELSE '' END;
SET VARIABLE chg_word = CASE WHEN getvariable('preis_real') THEN ' % gegenüber dem Vorjahr, real' ELSE ' % gegenüber dem Vorjahr' END;

-- Tables and views of every tab, created up front: the browser runs a tab's
-- CREATEs only when the tab opens, but the SET VARIABLEs that read them at load.
CREATE OR REPLACE TEMP VIEW fonds AS FROM read_parquet(getvariable('root') || '/gkv_fonds.parquet');

CREATE OR REPLACE TEMP VIEW fc AS FROM read_parquet(getvariable('root') || '/gkv_forecast.parquet') WHERE measure = 'value';

CREATE OR REPLACE TEMP VIEW kf AS FROM read_parquet(getvariable('root') || '/gkv_keyfigures.parquet');

CREATE OR REPLACE TEMP VIEW spv AS FROM read_parquet(getvariable('root') || '/spv_years.parquet');

CREATE OR REPLACE TEMP VIEW pkv AS FROM read_parquet(getvariable('root') || '/pkv_years.parquet');

CREATE OR REPLACE TEMP VIEW bund AS FROM read_parquet(getvariable('root') || '/bund_titel.parquet');

-- PKV in Destatis' Gesundheitsausgabenrechnung (Geldflüsse), for the comparison on the PKV tab
CREATE OR REPLACE TEMP VIEW gar_pkv AS
SELECT year, service, mio FROM read_parquet(getvariable('root') || '/gar_cube.parquet')
WHERE payer = 'KRKPRIVAT01' AND provider = 'TOTAL' AND service IN ('TOTAL', 'LSTVERWALT01');

-- Preisbereinigung: Verbraucherpreisindex insgesamt (Destatis 61111), f = VPI(base_year) / VPI(Zeitraum);
-- m = f bei „Preise 2017“, sonst 1. Monatswerte (61111-0002) für Quartale und kumulierte Zeiträume,
-- die noch nicht veröffentlichten Monate mit der Projektion der Bundesregierung (cpi_monthly, projected).
CREATE OR REPLACE TEMP VIEW vm AS FROM read_parquet(getvariable('root') || '/cpi_monthly.parquet');
SET VARIABLE vpi_base = (SELECT index_2020 FROM read_parquet(getvariable('root') || '/cpi.parquet') WHERE coicop = 'ALL' AND year = getvariable('base_year'));
-- January to month k of a year (KV45: 1. Q. = 3, 1. Hj. = 6, 1.–3. Q. = 9, 1.–4. Q. = 12)
CREATE OR REPLACE TEMP VIEW dcum AS
SELECT a.year, a.month AS k, bool_or(b.projected) AS proj,
       CASE WHEN getvariable('preis_real') THEN getvariable('vpi_base') / avg(b.index_2020) ELSE 1 END AS m
FROM vm a JOIN vm b ON b.year = a.year AND b.month <= a.month
GROUP BY a.year, a.month;
-- single quarters
CREATE OR REPLACE TEMP VIEW dqtr AS
SELECT year, (month + 2) // 3 AS qn, bool_or(projected) AS proj,
       CASE WHEN getvariable('preis_real') THEN getvariable('vpi_base') / avg(index_2020) ELSE 1 END AS m
FROM vm GROUP BY ALL;
-- years: the yearly index (61111-0001, as on the other pages) where there is one, else the mean of the months
CREATE OR REPLACE TEMP VIEW dyear AS
SELECT d.year, c.index_2020 IS NULL AND d.proj AS proj,
       CASE WHEN getvariable('preis_real') THEN coalesce(getvariable('vpi_base') / c.index_2020, getvariable('vpi_base') / d.ix) ELSE 1 END AS m
FROM (SELECT year, avg(index_2020) AS ix, bool_or(projected) AS proj FROM vm GROUP BY year HAVING count(*) = 12) d
LEFT JOIN (SELECT year, index_2020 FROM read_parquet(getvariable('root') || '/cpi.parquet') WHERE coicop = 'ALL') c USING (year);
-- the text for the deflated view: what was done, and where the projection starts
SET VARIABLE vpi_last = (SELECT max(month_start) FROM vm WHERE NOT projected);
SET VARIABLE vpi_last_txt = ['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember'][month(getvariable('vpi_last'))] || ' ' || year(getvariable('vpi_last'));
SET VARIABLE proj_rates = (SELECT string_agg('+' || replace(round(rate_pct, 1)::VARCHAR, '.', ',') || ' % ' || year, ', ' ORDER BY year)
                           FROM (SELECT DISTINCT year, rate_pct FROM vm WHERE projected));
SET VARIABLE rinfo = CASE WHEN getvariable('preis_real') THEN
  ' Preise ' || getvariable('base_year') || ': alle Euro-Beträge mit dem Verbraucherpreisindex insgesamt (Destatis 61111) umgerechnet, je Zeitraum mit dem Mittel seiner Monate (Jahre: Jahresindex); Veränderungen in % sind dann real, also um den Preisanstieg im gleichen Zeitraum bereinigt.'
  ELSE '' END;
SET VARIABLE pinfo = CASE WHEN getvariable('preis_real') THEN
  ' Der Verbraucherpreisindex ist bis ' || getvariable('vpi_last_txt') || ' veröffentlicht; für die Monate danach (mit * markiert) gilt die Projektion der Bundesregierung (BMWE, Herbstprojektion vom 8. Oktober 2026: Verbraucherpreise ' || getvariable('proj_rates') || ').'
  ELSE '' END;

-- the money series, deflated (v, sq) and their changes (chg: real when deflated)
CREATE OR REPLACE TEMP VIEW qd AS
SELECT q.*, q.mio * c.m AS v, q.single_q_mio * s.m AS sq,
       100 * ((1 + coalesce(q.chg_pct, q.chg_vol_pct) / 100) * c.m / p.m - 1) AS chg
FROM q JOIN dcum c ON c.year = year(q.period_end) AND c.k = month(q.period_end)
       JOIN dcum p ON p.year = year(q.period_end) - 1 AND p.k = month(q.period_end)
       LEFT JOIN dqtr s ON s.year = year(q.period_end) AND s.qn = quarter(q.period_end);
CREATE OR REPLACE TEMP VIEW fondsd AS
SELECT f.*, f.mio * c.m AS v, 100 * ((1 + f.chg_pct / 100) * c.m / p.m - 1) AS chg
FROM (SELECT *, CASE WHEN quarters IN ('year', 'KJ1') THEN 12 ELSE 3 * right(quarters, 1)::INT END AS k FROM fonds) f
JOIN dcum c ON c.year = f.year AND c.k = f.k JOIN dcum p ON p.year = f.year - 1 AND p.k = f.k;
CREATE OR REPLACE TEMP VIEW kfin AS
SELECT g.*, g.balance_mio * c.m AS v
FROM read_parquet(getvariable('root') || '/gkv_finance.parquet') g JOIN dcum c ON c.year = year(g.period_end) AND c.k = month(g.period_end);
CREATE OR REPLACE TEMP VIEW fcd AS SELECT fc.*, fc.value * d.m AS v, d.proj FROM fc JOIN dyear d USING (year);
CREATE OR REPLACE TEMP VIEW spvd AS SELECT s.*, s.bn * d.m AS v FROM spv s JOIN dyear d USING (year);
CREATE OR REPLACE TEMP VIEW pkvd AS SELECT p.*, p.mio * d.m AS v FROM pkv p JOIN dyear d USING (year);
CREATE OR REPLACE TEMP VIEW bundd AS SELECT b.*, b.amount_mio * d.m AS v, d.proj FROM bund b JOIN dyear d USING (year);

-- share of the benefit areas shown in the GKV table in all benefit spending, last year
SET VARIABLE gkv_cover = (SELECT 100 * sum(mio) FILTER (WHERE kind = 'benefit') / max(mio) FILTER (WHERE area = 'Leistungsausgaben insgesamt')
                          FROM q WHERE statistic = 'KV45' AND period = getvariable('prev_period'));
SET VARIABLE pkv_detail = (SELECT max(year) FROM pkv WHERE series = 'Arztbehandlung');
SET VARIABLE pkv_last = (SELECT max(year) FROM pkv);


-- ================================================================ GKV by area
SELECT 'GKV nach Bereichen'::TAB;

SELECT area AS in_area ::DROPDOWN, area = 'Krankenhausbehandlung' AS d ::DEFAULT, 'Bereich'::LABEL
FROM (SELECT DISTINCT area, sort FROM q WHERE kind IN ('benefit', 'admin')) ORDER BY sort;
SET VARIABLE area = coalesce(getvariable('in_area'), 'Krankenhausbehandlung');

-- every area at a glance: latest period, last year, growth, and the quarters as a sparkline
SELECT 12::COL; SELECT 560::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'Vorjahr in Mrd. €: sum; Anteil an den Leistungen in %: sum; Aktuell in Mrd. €: sum; Veränderung aktuell in %: none; Veränderung Vorjahr in %: none'::TOTALS;
WITH lst AS (SELECT * FROM qd WHERE statistic = 'KV45' AND period = getvariable('last_period')),
prv AS (SELECT * FROM qd WHERE statistic = 'KV45' AND period = getvariable('prev_period')),
sp AS (SELECT area, list(round(sq / 1000, 2) ORDER BY period_end) AS qs FROM qd WHERE statistic = 'KV45' GROUP BY area)
SELECT p.area AS "Bereich" ::TABLE,
       round(p.v / 1000, 1) AS "Vorjahr in Mrd. €",
       CASE WHEN p.kind = 'benefit' THEN round(100 * p.mio / (SELECT mio FROM prv WHERE area = 'Leistungsausgaben insgesamt'), 1) END AS "Anteil an den Leistungen in %",
       round(p.chg, 1) AS "Veränderung Vorjahr in %" ::COLORSCALE,
       round(l.v / 1000, 1) AS "Aktuell in Mrd. €",
       round(l.chg, 1) AS "Veränderung aktuell in %" ::COLORSCALE,
       sp.qs AS "Je Quartal seit 2023" ::SPARKLINE,
       '?v.in_area={Bereich}' AS "Details" ::LINK,
       'Gesetzliche Krankenversicherung nach Bereichen' || getvariable('in_p') || ': ' || getvariable('prev_period') || ' und ' || getvariable('last_period') ::TITLE,
       'Ausgaben aller Krankenkassen je Leistungsbereich und die Verwaltungskosten. Veränderung: je Versicherten gegenüber dem gleichen Zeitraum des Vorjahres (Behandlungspflege: Volumen). Anteil: an allen Leistungsausgaben; die Verwaltungskosten sind keine Leistung und haben keinen Anteil. Die gezeigten Leistungsbereiche decken ' ||
         replace(round(getvariable('gkv_cover'), 1)::VARCHAR, '.', ',') || ' % der Leistungsausgaben ab; der Rest sind Schutzimpfungen, Früherkennung und sonstige Leistungen. Die Balken: Ausgaben in jedem Quartal seit 2023. Quelle: BMG, KV45.' || getvariable('rinfo') ::INFO
FROM prv p JOIN lst l USING (area) JOIN sp USING (area)
WHERE p.kind IN ('benefit', 'admin')
ORDER BY p.mio DESC;

-- the chosen area, quarter by quarter
SELECT 6::COL; SELECT 320::HEIGHT;
SELECT strftime(period_end, '%Y') || ' ' || quarter(period_end) || '. Q.' ::XAXIS, round(sq / 1000, 2) ::BARCHART, ' Mrd.'::YFORMAT,
       CASE year(period_end) WHEN getvariable('cur_year') THEN 'Laufendes Jahr' WHEN getvariable('cur_year') - 1 THEN 'Vorjahr' ELSE 'Früher' END ::CATEGORY,
       'Laufendes Jahr:#127a72; Vorjahr:#5fb3a9; Früher:#cfe6e2'::COLORS, 'none'::LEGEND,
       getvariable('area') || ': ' || (SELECT replace(round(sq / 1000, 1)::VARCHAR, '.', ',') FROM qd WHERE statistic = 'KV45' AND area = getvariable('area') AND period_end = getvariable('last_end')) || ' Mrd. € im letzten Quartal' || getvariable('in_p') ::TITLE,
       'GKV-Ausgaben für ' || getvariable('area') || ' in jedem einzelnen Quartal (Mrd. €), aus den kumulierten KV45-Ergebnissen errechnet. Wählen Sie oben oder in der Tabelle einen anderen Bereich.' || getvariable('rinfo') ::INFO
FROM qd WHERE statistic = 'KV45' AND area = getvariable('area')
ORDER BY period_end;

-- growth of every area in every period
SELECT 6::COL; SELECT 320::HEIGHT;
SELECT period ::XAXIS, area ::YAXIS, round(chg, 1) ::HEATMAP, 'percent'::YFORMAT, 'center 8'::DATALABELS,
       '{y}' || getvariable('chg_word') ::TOOLTIP_FORMAT,
       (SELECT 'Veränderung je Bereich' || CASE WHEN getvariable('preis_real') THEN ' (real)' ELSE '' END || ': Krankenhäuser seit 2024 stets zwischen ' ||
               CASE WHEN min(chg) < 0 THEN '−' ELSE '+' END || replace(round(abs(min(chg)), 1)::VARCHAR, '.', ',') || ' % und ' ||
               CASE WHEN max(chg) < 0 THEN '−' ELSE '+' END || replace(round(abs(max(chg)), 1)::VARCHAR, '.', ',') || ' %'
        FROM qd WHERE statistic = 'KV45' AND area = 'Krankenhausbehandlung' AND year(period_end) >= 2024) ::TITLE,
       'Veränderung je Versicherten gegenüber dem gleichen Zeitraum des Vorjahres, je kumuliertem KV45-Zeitraum (1. Q., 1. Hj., 1.–3. Q., 1.–4. Q.). Quelle: BMG, KV45.' || getvariable('rinfo') ::INFO
FROM qd WHERE statistic = 'KV45' AND kind IN ('benefit', 'admin') AND year(period_end) >= 2024
ORDER BY period_end, sort DESC;


-- ================================================================ Funds and contributions
SELECT 'Fonds und Beiträge'::TAB;


SELECT 'Der Gesundheitsfonds und die Prognose des Schätzerkreises'::GROUP;
SELECT round(v / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'GKV-Ausgaben ' || year || ' (Prognose), Mrd. €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') || CASE WHEN proj THEN '*' ELSE '' END ELSE '' END ::LABEL,
       'Schätzerkreis vom 14. Oktober 2026 (BAS, BMG, GKV-Spitzenverband).' || getvariable('rinfo') || CASE WHEN proj THEN getvariable('pinfo') ELSE '' END ::INFO
FROM fcd WHERE item = 'GKV-Ausgaben insgesamt' AND year = getvariable('cur_year');
SELECT round(-v / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Deckungslücke für Zusatzbeiträge ' || year || ', Mrd. €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') || CASE WHEN proj THEN '*' ELSE '' END ELSE '' END ::LABEL,
       'Der Teil der GKV-Ausgaben, den die Zuweisungen aus dem Gesundheitsfonds nicht decken und den die Zusatzbeiträge tragen müssen: die Grundlage des amtlichen durchschnittlichen Zusatzbeitragssatzes.' || getvariable('rinfo') || CASE WHEN proj THEN getvariable('pinfo') ELSE '' END ::INFO
FROM fcd WHERE item = 'Deckungslücke (Zusatzbeiträge)' AND year = getvariable('cur_year');
SELECT round(v / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Bundeszuschüsse ' || year || ', Mrd. €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') || CASE WHEN proj THEN '*' ELSE '' END ELSE '' END ::LABEL,
       'Bundeszuschüsse an den Gesundheitsfonds ' || year || ' (Prognose): der reguläre Bundeszuschuss von 14,5 Mrd. €' || getvariable('nom') || ' plus zusätzliche Zuschüsse (z. B. für die Kosten der Krankenhaustransformation). Darlehen sind nicht enthalten.' || getvariable('rinfo') || CASE WHEN proj THEN getvariable('pinfo') ELSE '' END ::INFO
FROM fcd WHERE item = 'Bundeszuschüsse' AND year = getvariable('cur_year');
SELECT round(v / 1000, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Liquiditätsreserve des Fonds Mitte Januar ' || (year + 1) || ', Mrd. €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') || CASE WHEN proj THEN '*' ELSE '' END ELSE '' END ::LABEL,
       'Die Reserve des Gesundheitsfonds nach Ablauf des Jahres (Prognose). Gesetzlich vorgeschrieben sind mindestens 20 % einer Monatsausgabe, rund 5,9 Mrd. €' || getvariable('nom') || '.' || getvariable('rinfo') || CASE WHEN proj THEN getvariable('pinfo') ELSE '' END ::INFO
FROM fcd WHERE item = 'Liquiditätsreserve Gesundheitsfonds (Mitte Januar danach)' AND year = getvariable('cur_year');
SELECT 1::ENDGROUP;

-- where the Fonds' money comes from
SELECT 6::COL; SELECT 330::HEIGHT;
SELECT period ::XAXIS, item ::CATEGORY, round(v / 1000, 1) ::BARCHART_STACKED, ' Mrd.'::YFORMAT,
       'Beiträge (allgemeiner Satz):#127a72; Zusatzbeiträge:#5fb3a9; Bundeszuschüsse:#2ca02c'::COLORS, 'bottom'::LEGEND,
       round(chg, 1) AS "Veränderung" ::TOOLTIP, '{series}: {y} Mrd. € ({Veränderung}' || getvariable('chg_word') || ')' ::TOOLTIP_FORMAT,
       (SELECT 'Bundeszuschüsse ' || CASE WHEN chg < 0 THEN '−' ELSE '+' END || abs(round(chg))::INT || ' %' || CASE WHEN getvariable('preis_real') THEN ' real' ELSE '' END || ' (' || period || ')'
        FROM fondsd WHERE item = 'Bundeszuschüsse' AND period = getvariable('last_period')) || ': woher das Geld des Gesundheitsfonds kommt' ::TITLE,
       'Einnahmen des Gesundheitsfonds im letzten Zeitraum und im gleichen Zeitraum des Vorjahres (Mrd. €): der allgemeine Beitragssatz von 14,6 % des Bruttolohns, die Zusatzbeiträge (an die Kassen weitergeleitet) und die Bundeszuschüsse. Quelle: BMG, Anlage zu den Quartalspressemitteilungen.' || getvariable('rinfo') ::INFO
FROM fondsd
WHERE item IN ('Beiträge (allgemeiner Satz)', 'Zusatzbeiträge', 'Bundeszuschüsse')
  AND period IN (getvariable('last_period'), replace(getvariable('last_period'), getvariable('cur_year')::VARCHAR, (getvariable('cur_year') - 1)::VARCHAR))
ORDER BY year, item;

-- top-up rate: each fund's rate in July 2025 and November 2026, in classes of 0.5 points, bars side by side
SELECT 6::COL; SELECT 330::HEIGHT;
WITH r AS (
  SELECT day, fund, rate_pct, CASE WHEN year(day) = 2025 THEN '2025' ELSE '2026' END AS yr
  FROM read_parquet(getvariable('root') || '/gkv_rates.parquet')
  WHERE rate_pct IS NOT NULL AND day IN (DATE '2025-07-07', DATE '2026-11-27')),
cls AS (SELECT lo / 2 AS lo FROM range(2, 9) t(lo)),   -- 1,0 … 4,0 (classes up to 4,5 %)
yrs AS (SELECT * FROM (VALUES ('2025'), ('2026')) t(yr)),
n AS (SELECT least(greatest(floor(rate_pct * 2) / 2, 1.0), 4.0) AS lo, yr, count(*) AS n FROM r GROUP BY ALL)
SELECT replace(printf('%.1f', c.lo), '.', ',') || '–' || replace(printf('%.1f', c.lo + 0.5), '.', ',') || ' %' ::XAXIS,
       y.yr ::CATEGORY, coalesce(n.n, 0) ::BARCHART, '2025:#9ca3af; 2026:#127a72'::COLORS, 'top'::LEGEND,
       'Zusatzbeitrag der Kasse (amtlicher Durchschnitt 2026: 2,9 %)'::XTITLE, 'Kassen'::YTITLE,
       '{series}: {y} Kassen'::TOOLTIP_FORMAT,
       (SELECT count(*) FILTER (WHERE b.rate_pct > a.rate_pct) || ' von ' || count(*) || ' Kassen (in beiden Listen) haben ihren Zusatzbeitrag erhöht; ' FROM r a JOIN r b ON b.fund = a.fund AND b.yr = '2026' WHERE a.yr = '2025') ||
         (SELECT count(*) FILTER (WHERE rate_pct >= 3) FROM r WHERE yr = '2026') || ' von ' || (SELECT count(*) FROM r WHERE yr = '2026') || ' (alle Kassen Nov. 2026) verlangen 3 % oder mehr' ::TITLE,
       'Der Zusatzbeitrag jeder Krankenkasse (Liste des GKV-Spitzenverbands) im Juli 2025 und im November 2026, zusätzlich zum allgemeinen Beitragssatz von 14,6 %, gezählt in Klassen von 0,5 Prozentpunkten (untere Grenze eingeschlossen). Nenner: „erhöht“ vergleicht die ' ||
         (SELECT count(*) FROM r a JOIN r b ON b.fund = a.fund AND b.yr = '2026' WHERE a.yr = '2025') || ' Kassen, die in beiden Listen stehen (Juli 2025: ' || (SELECT count(*) FROM r WHERE yr = '2025') || ' Kassen; dazwischen Fusionen und Schließungen); „3 % oder mehr“ zählt alle ' ||
         (SELECT count(*) FROM r WHERE yr = '2026') || ' Kassen im November 2026. Der amtliche durchschnittliche Zusatzbeitragssatz für 2026 ist 2,9 % (Klasse 2,5–3,0 %). Tatsächlich zahlten die Mitglieder 2026 im Schnitt 3,13 % (BMG, nach Mitgliedern gewichtet), Anfang 2025 waren es 2,92 %.' ::INFO
FROM cls c CROSS JOIN yrs y LEFT JOIN n ON n.lo = c.lo AND n.yr = y.yr
ORDER BY c.lo, y.yr;

-- balance per Kassenart
SELECT 6::COL; SELECT 300::HEIGHT;
SELECT fund ::XAXIS, round(v, 0) ::BARCHART, ' Mio.'::YFORMAT, 0::REFLINE, 1::FLIP,
       round(1e6 * v / insured, 0) AS "Je Versicherten" ::TOOLTIP, '{y} Mio. € ({Je Versicherten} € je Versicherten)'::TOOLTIP_FORMAT,
       'Finanzergebnis nach Kassenart, ' || getvariable('last_period') || getvariable('in_p') ::TITLE,
       'Einnahmen minus Ausgaben in Mio. € je Kassenart (AOK, Ersatzkassen wie TK, Barmer und DAK, Betriebs- und Innungskrankenkassen, Knappschaft, landwirtschaftliche Krankenkasse). Quelle: BMG, KV45.' || getvariable('rinfo') ::INFO
FROM kfin
WHERE period = getvariable('last_period') AND kassenart NOT IN ('BUND', 'BAS')
ORDER BY balance_mio DESC;

-- the forecast: 2025 actual, 2026 and 2027
SELECT 6::COL; SELECT 300::HEIGHT;
SELECT year::VARCHAR || CASE WHEN getvariable('preis_real') AND proj THEN '*' ELSE '' END ::XAXIS,
       CASE item WHEN 'GKV-Ausgaben insgesamt' THEN 'GKV-Ausgaben' ELSE item END ::CATEGORY, round(v / 1000, 1) ::BARCHART, ' Mrd.'::YFORMAT, 'top'::LEGEND,
       'GKV-Ausgaben:#c03a62; Zuweisungen an die Krankenkassen:#127a72'::COLORS,
       'Ausgaben über den Zuweisungen: ' || (getvariable('cur_year') + 1) || ' tragen die Zusatzbeiträge eine Lücke von ' || (SELECT replace(round(-v / 1000, 1)::VARCHAR, '.', ',') FROM fcd WHERE item = 'Deckungslücke (Zusatzbeiträge)' AND year = getvariable('cur_year') + 1) || ' Mrd. €' ||
         CASE WHEN getvariable('preis_real') THEN getvariable('in_p') || ' (Preise ' || (getvariable('cur_year') + 1) || ' Projektion)' ELSE '' END ::TITLE,
       'Schätzerkreis vom 14. Oktober 2026: GKV-Ausgaben und Zuweisungen des Gesundheitsfonds an die Krankenkassen, 2025 Ist, 2026 und 2027 Prognose. Die Differenz decken die Zusatzbeiträge. Quelle: Bundesamt für Soziale Sicherung (zitierte Werte).' || getvariable('rinfo') || getvariable('pinfo') ::INFO
FROM fcd WHERE item IN ('GKV-Ausgaben insgesamt', 'Zuweisungen an die Krankenkassen')
ORDER BY year, item DESC;


-- ================================================================ Long-term care
SELECT 'Pflegeversicherung (SPV)'::TAB;

SET VARIABLE spv_last = (SELECT max(year) FROM spv);

SELECT 'Soziale Pflegeversicherung' || getvariable('in_p') ::GROUP;
SELECT round(max(v) FILTER (WHERE year = getvariable('spv_last')), 1) ::METRIC, ' Mrd. €'::YFORMAT,
       round(max(v) FILTER (WHERE year = getvariable('spv_last') - 1), 1) ::DELTA_LOWER_GOOD, 'ggü. ' || (getvariable('spv_last') - 1) ::DELTA_LABEL,
       'Ausgaben ' || getvariable('spv_last') || ', Mrd. €'::LABEL
FROM spvd WHERE item = 'Ausgaben insgesamt';
SELECT round(max(v) FILTER (WHERE year = getvariable('spv_last')) / max(v) FILTER (WHERE year = 2015), 1) ::METRIC,
       'mal so hohe Ausgaben wie 2015' || CASE WHEN getvariable('preis_real') THEN ' (real)' ELSE '' END ::LABEL,
       'Die Reform 2017 (Pflegegrade statt Pflegestufen, Demenz einbezogen) und die Begrenzung der Eigenanteile im Pflegeheim (ab 2022) haben die Ausgaben mehr als verdoppelt.' || getvariable('rinfo') ::INFO
FROM spvd WHERE item = 'Ausgaben insgesamt';
SELECT round(-max(v) FILTER (WHERE year = getvariable('spv_last')), 1) ::METRIC, ' Mrd. €'::YFORMAT, 'Finanzergebnis ' || getvariable('spv_last') || ', Mrd. €'::LABEL,
       '<0:bad; good'::THRESHOLDS,
       'Einnahmen minus Ausgaben der sozialen Pflegeversicherung; ein negativer Wert ist ein Defizit.' || getvariable('rinfo') ::INFO
FROM spvd WHERE item = 'Defizit';
SELECT round(k.value / 1000 * d.m, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Erwartetes Finanzergebnis 2026, Mrd. €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') || CASE WHEN d.proj THEN '*' ELSE '' END ELSE '' END ::LABEL, '<0:bad; good'::THRESHOLDS,
       'GKV-Spitzenverband, 31.08.2026: ein Defizit trotz eines Bundesdarlehens von 3,2 Mrd. €; erstes Halbjahr −0,77 Mrd. €' || CASE WHEN getvariable('preis_real') THEN ' (beides nominal)' ELSE '' END || '. Das BMG veröffentlicht die Ergebnisse der Pflegeversicherung nur einmal im Jahr.' || getvariable('rinfo') || CASE WHEN d.proj THEN getvariable('pinfo') ELSE '' END ::INFO
FROM kf k JOIN dyear d ON d.year = year(k.day) WHERE k.key = 'spv_defizit_prognose_gkvsv';
SELECT 1::ENDGROUP;

SELECT 8::COL; SELECT 420::HEIGHT;
SELECT year::VARCHAR ::XAXIS,
       CASE item WHEN 'Pflegegeld' THEN 'Pflegegeld' WHEN 'Vollstationäre Pflege' THEN 'Vollstationäre Pflege'
                 WHEN 'Begrenzung Eigenanteil' THEN 'Begrenzung Eigenanteil' WHEN 'Pflegesachleistung' THEN 'Pflegesachleistung'
                 WHEN 'Rentenbeiträge Pflegepersonen' THEN 'Rentenbeiträge Pflegepersonen'
                 WHEN 'Verhinderungspflege' THEN 'Entlastung und Kurzzeitpflege' WHEN 'Entlastungsleistungen' THEN 'Entlastung und Kurzzeitpflege'
                 WHEN 'Tages- und Nachtpflege' THEN 'Entlastung und Kurzzeitpflege' WHEN 'Kurzzeitpflege' THEN 'Entlastung und Kurzzeitpflege'
                 ELSE 'Sonstige' END ::CATEGORY,
       round(sum(v), 2) ::BARCHART_STACKED, ' Mrd.'::YFORMAT, 'bottom'::LEGEND,
       'Pflegegeld:#127a72; Vollstationäre Pflege:#c03a62; Begrenzung Eigenanteil:#f4a582; Pflegesachleistung:#5fb3a9; Rentenbeiträge Pflegepersonen:#5a6fc0; Entlastung und Kurzzeitpflege:#2ca02c; Sonstige:#bcbd22'::COLORS,
       'Leistungen der Pflegeversicherung: Das Pflegegeld für pflegende Angehörige ist der größte Posten (' || (SELECT replace(round(v, 1)::VARCHAR, '.', ',') FROM spvd WHERE year = getvariable('spv_last') AND item = 'Pflegegeld') || ' Mrd. € im Jahr ' || getvariable('spv_last') || getvariable('in_p') || ')' ::TITLE,
       'Leistungsausgaben der sozialen Pflegeversicherung je Jahr (Mrd. €). Die Begrenzung der Eigenanteile im Pflegeheim (§ 43c SGB XI) gilt seit 2022. Entlastung und Kurzzeitpflege: Verhinderungspflege, Entlastungsleistungen, Tages- und Nachtpflege, Kurzzeitpflege. Quelle: BMG, Finanzentwicklung der sozialen Pflegeversicherung.' || getvariable('rinfo') ::INFO
FROM spvd
WHERE is_part AND section = 'Ausgaben' AND year >= 2015
GROUP BY ALL ORDER BY 1, 2;

SELECT 4::COL; SELECT 420::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, CASE item WHEN 'Einnahmen insgesamt' THEN 'Einnahmen' ELSE 'Ausgaben' END ::CATEGORY, round(v, 2) ::LINECHART, ' Mrd.'::YFORMAT, 'none'::POINTS, 'top'::LEGEND,
       'Einnahmen:#2ca02c; Ausgaben:#c03a62'::COLORS,
       'Einnahmen und Ausgaben' || getvariable('in_p') || ': ein Defizit in ' || (SELECT count(*) FROM spv WHERE item = 'Defizit' AND year >= 2015 AND bn > 0) || ' der ' || (getvariable('spv_last') - 2014) || ' Jahre seit 2015' ::TITLE,
       'Einnahmen (Beiträge) und Ausgaben der sozialen Pflegeversicherung je Jahr (Mrd. €). Der Beitragssatz stieg 2025 auf 3,6 %.' || getvariable('rinfo') ::INFO
FROM spvd WHERE item IN ('Einnahmen insgesamt', 'Ausgaben insgesamt') AND year >= 2015
ORDER BY year, item;


-- ================================================================ Private insurance
SELECT 'Private Versicherung (PKV)'::TAB;

-- by area up to the last year with a breakdown, the rest of the total as „Übrige Leistungen“;
-- later years only as the provisional total, so the bars end where the title's year is
SELECT 6::COL; SELECT 360::HEIGHT;
SELECT year::VARCHAR ::XAXIS, s ::CATEGORY, round(x / 1000, 2) ::BARCHART_STACKED, ' Mrd.'::YFORMAT, 'top'::LEGEND,
       'Ambulant:#127a72; Stationär:#c03a62; Zahnbereich:#5a6fc0; Pflegeversicherung:#5fb3a9; Übrige Leistungen:#bcbd22; Summe (vorläufig):#9ca3af'::COLORS,
       'Die privaten Versicherer zahlten ' || (SELECT replace(round(v / 1000, 1)::VARCHAR, '.', ',') FROM pkvd WHERE series = 'Insgesamt' AND year = getvariable('pkv_last')) || ' Mrd. € im Jahr ' || getvariable('pkv_last') ||
         CASE WHEN (SELECT bool_or(provisional) FROM pkv WHERE series = 'Insgesamt' AND year = getvariable('pkv_last')) THEN ' (vorläufig)' ELSE '' END ||
         CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') ELSE '' END ::TITLE,
       'Leistungen der privaten Kranken- und Pflegeversicherer je Jahr (Mrd. €) nach Bereichen bis ' || getvariable('pkv_detail') || '; Übrige Leistungen: Krankentagegeld, Krankenhaustagegeld und Sonstiges (Rest bis zur Summe). Für ' || getvariable('pkv_last') ||
         ' gibt es nur die vorläufige, auf den Gesamtmarkt hochgerechnete Summe. Quelle: PKV-Verband, PKV-Zahlenportal. Die Geldflüsse (Destatis, Gesundheitsausgabenrechnung) zeigen für die PKV ' ||
         (SELECT max(year) FROM gar_pkv) || ' mehr, nominal ' || (SELECT replace(round(mio / 1000, 1)::VARCHAR, '.', ',') FROM gar_pkv WHERE service = 'TOTAL' AND year = (SELECT max(year) FROM gar_pkv)) || ' Mrd. € statt ' ||
         (SELECT replace(round(mio / 1000, 1)::VARCHAR, '.', ',') FROM pkv WHERE series = 'Insgesamt' AND year = (SELECT max(year) FROM gar_pkv)) || ' Mrd. €: Die Abgrenzung ist eine andere. Destatis zählt die Verwaltungskosten der Versicherer mit (' ||
         (SELECT replace(round(mio / 1000, 1)::VARCHAR, '.', ',') FROM gar_pkv WHERE service = 'LSTVERWALT01' AND year = (SELECT max(year) FROM gar_pkv)) || ' Mrd. €), das Krankentagegeld als Einkommensleistung aber nicht.' || getvariable('rinfo') ::INFO
FROM (SELECT year, series AS s, v AS x FROM pkvd
      WHERE series IN ('Ambulant', 'Stationär', 'Zahnbereich', 'Pflegeversicherung') AND year <= getvariable('pkv_detail')
      UNION ALL
      SELECT year, 'Übrige Leistungen', sum(v) FILTER (WHERE series = 'Insgesamt') - sum(v) FILTER (WHERE series IN ('Ambulant', 'Stationär', 'Zahnbereich', 'Pflegeversicherung'))
      FROM pkvd WHERE year <= getvariable('pkv_detail') GROUP BY year
      UNION ALL
      SELECT year, 'Summe (vorläufig)', v FROM pkvd WHERE series = 'Insgesamt' AND year > getvariable('pkv_detail'))
ORDER BY year, CASE s WHEN 'Ambulant' THEN 1 WHEN 'Stationär' THEN 2 WHEN 'Zahnbereich' THEN 3 WHEN 'Pflegeversicherung' THEN 4 WHEN 'Übrige Leistungen' THEN 5 ELSE 6 END;

SELECT 6::COL; SELECT 360::HEIGHT;
SELECT series ::XAXIS, round(v / 1000, 2) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP,
       round(100 * (v / lag(v) OVER (PARTITION BY series ORDER BY year) - 1), 1) AS "Veränderung" ::TOOLTIP,
       '{y} Mrd. € ({Veränderung}' || getvariable('chg_word') || ')' ::TOOLTIP_FORMAT,
       'Wofür die PKV zahlt, ' || getvariable('pkv_detail') || ': Arztbehandlung vorn, Chefarzt und Wahlleistung Unterkunft ' || (SELECT replace(round(sum(v) / 1000, 1)::VARCHAR, '.', ',') FROM pkvd WHERE year = getvariable('pkv_detail') AND series IN ('Chefarztbehandlung', 'Wahlleistung Unterkunft')) || ' Mrd. €' || getvariable('in_p') ::TITLE,
       'Leistungen der privaten Versicherer nach Leistungsart, ' || getvariable('pkv_detail') || ' (Mrd. €). Quelle: PKV-Verband, PKV-Zahlenportal.' || getvariable('rinfo') ::INFO
FROM pkvd
WHERE year IN (getvariable('pkv_detail'), getvariable('pkv_detail') - 1)
  AND series IN ('Arztbehandlung', 'Allgemeine Krankenhausleistungen', 'Arznei- und Verbandmittel', 'Zahnersatz', 'Chefarztbehandlung', 'Zahnbehandlung', 'Heilmittel', 'Hilfsmittel', 'Wahlleistung Unterkunft', 'Heilpraktiker', 'Kieferorthopädie')
QUALIFY year = getvariable('pkv_detail')
ORDER BY v DESC;


-- ================================================================ Federal budget
SELECT 'Bundeshaushalt'::TAB;


SELECT 7::COL; SELECT 380::HEIGHT;
SELECT year || ' ' || status || CASE WHEN getvariable('preis_real') AND proj THEN '*' ELSE '' END ::XAXIS,
       CASE kind WHEN 'Bundeszuschuss Gesundheitsfonds' THEN 'Bundeszuschuss' WHEN 'Sonstige Zuweisungen und Zuschüsse' THEN 'Zuweisungen'
                 WHEN 'Sächliche Verwaltungsausgaben' THEN 'Sachausgaben' ELSE kind END ::CATEGORY, round(sum(v) / 1000, 2) ::BARCHART_STACKED, ' Mrd.'::YFORMAT, 'bottom'::LEGEND,
       'Bundeszuschuss:#127a72; Darlehen:#c27a1a; Investitionen:#c03a62; Zuweisungen:#2ca02c; Sachausgaben:#5a6fc0; Personal:#8c564b; Sonstige:#bcbd22'::COLORS,
       'Bund ' || getvariable('cur_year') || CASE WHEN getvariable('preis_real') THEN getvariable('in_p') || '*' ELSE '' END || ': ' ||
         (SELECT replace(round(sum(v) / 1000, 1)::VARCHAR, '.', ',') FROM bundd WHERE year = getvariable('cur_year') AND status = 'Soll') || ' Mrd. € für Gesundheit, darunter ' ||
         (SELECT replace(round(sum(v) / 1000, 1)::VARCHAR, '.', ',') FROM bundd WHERE year = getvariable('cur_year') AND status = 'Soll' AND kapitel = '6093') || ' Mrd. € Krankenhaustransformation aus dem Sondervermögen und ' ||
         (SELECT replace(round(sum(v) / 1000, 1)::VARCHAR, '.', ',') FROM bundd WHERE year = getvariable('cur_year') AND status = 'Soll' AND kind = 'Darlehen') || ' Mrd. € Darlehen' ::TITLE,
       'Ausgaben des Einzelplans 15 (Bundesministerium für Gesundheit) und die Bundesmittel für die Krankenhaustransformation aus dem Sondervermögen Infrastruktur und Klimaneutralität (Investitionen, Kapitel 6093), nach Ausgabeart (Mrd. €): Bundeszuschuss an den Gesundheitsfonds, sonstige Zuweisungen und Zuschüsse, sächliche Verwaltungsausgaben. Ohne das Sondervermögen (Einzelplan 15 allein, wie in der Übersicht) sind es ' ||
         (SELECT replace(round(sum(v) / 1000, 1)::VARCHAR, '.', ',') FROM bundd WHERE year = getvariable('cur_year') AND status = 'Soll' AND kapitel <> '6093') || ' Mrd. € im Jahr ' || getvariable('cur_year') ||
         '. Soll = beschlossener Haushalt, Ist = tatsächliche Ausgaben, Entwurf = Regierungsentwurf für 2027. Quelle: Bundesministerium der Finanzen, bundeshaushalt.de.' || getvariable('rinfo') || getvariable('pinfo') ::INFO
FROM bundd
GROUP BY year, status, kind, proj ORDER BY year, CASE status WHEN 'Soll' THEN 1 WHEN 'Ist' THEN 2 ELSE 3 END, 2;

SELECT 5::COL; SELECT 380::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
WITH t AS (
  SELECT titel_name, kapitel, titel, area,
         sum(v) FILTER (WHERE year = getvariable('cur_year') - 1 AND status = 'Ist') AS a_prev,
         sum(v) FILTER (WHERE year = getvariable('cur_year') AND status = 'Soll') AS b_cur,
         sum(v) FILTER (WHERE year = getvariable('cur_year') + 1 AND status = 'Entwurf') AS d_next
  FROM bundd GROUP BY ALL)
SELECT titel_name AS "Titel" ::TABLE, area AS "Bereich",
       round(a_prev) AS "Ist Vorjahr", round(b_cur) AS "Soll", round(d_next) AS "Entwurf",
       'Die 12 größten Haushaltstitel ' || getvariable('cur_year') || ' (Mio. €' || getvariable('in_p') || CASE WHEN getvariable('preis_real') THEN '*' ELSE '' END || ')' ::TITLE,
       'Haushaltstitel nach ihrem Soll ' || getvariable('cur_year') || ', in Mio. €: Ist ' || (getvariable('cur_year') - 1) || ', Soll ' || getvariable('cur_year') || ', Regierungsentwurf ' || (getvariable('cur_year') + 1) || '.' || getvariable('rinfo') || getvariable('pinfo') ::INFO
FROM t WHERE b_cur > 0 ORDER BY b_cur DESC LIMIT 12;


SELECT 12::COL;
SELECT 'Quellen: BMG (KV45, KJ1, Finanzentwicklung der sozialen Pflegeversicherung, Anlage zu den Quartalspressemitteilungen), unverändert übernommen; Schätzerkreis (Bundesamt für Soziale Sicherung, 14.10.2026), zitierte Werte; GKV-Spitzenverband (Liste der Zusatzbeitragssätze, Pressemitteilung vom 31.08.2026); PKV-Verband (PKV-Zahlenportal); Bundesministerium der Finanzen (bundeshaushalt.de). Preise ' || getvariable('base_year') || ': Verbraucherpreisindex (Destatis, GENESIS 61111-0001 und 61111-0002, bis ' || getvariable('vpi_last_txt') || '), danach Projektion der Bundesregierung (BMWE, Eckwerte der Herbstprojektion 2026 vom 08.10.2026: ' || getvariable('proj_rates') || '). Letzter GKV-Zeitraum: **' || getvariable('last_period') || '**'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
