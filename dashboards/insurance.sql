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
--   ha_honorar, ha_honorar_kv, ha_kosten, ha_aerzte, ha_hzv (pipeline/build_hausaerzte.sql) for the tab „Hausärzte“:
--   KBV-Honorarbericht (to 3. Quartal 2024), Destatis-Kostenstruktur, Bundesarztregister, KJ1 § 73b.
--   hag_pb, hag_kreis, hag_regional (pipeline/build_hausaerzte_story.sql, Abschnitt 11): Versorgungsgrad je hausärztlichem
--   Planungsbereich (Karte aus BKG VG250 Gemeinden, WKT), Hausärzte über 65 je Kreis, freie Zulassungen je Land.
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

-- Hausärzte (Tab „Hausärzte“, pipeline/build_hausaerzte.sql): KBV-Honorarbericht je Quartal (ha_honorar),
-- Destatis-Kostenstruktur je Praxis (ha_kosten), Bundesarztregister (ha_aerzte), KJ1 § 73b SGB V (ha_hzv).
-- Deflated like the rest of the page: quarters with dqtr, cumulative quarters with dcum, years with dyear.
CREATE OR REPLACE TEMP VIEW ha_h AS FROM read_parquet(getvariable('root') || '/ha_honorar.parquet');
CREATE OR REPLACE TEMP VIEW hah AS
SELECT h.*, h.honorar_eur * s.m AS v FROM ha_h h JOIN dqtr s ON s.year = h.year AND s.qn = h.q;
-- full years (four quarters): Honorar; je Arzt = Summe der vier Quartalswerte je Arzt; je Fall = Honorar / Fälle;
-- Fälle je Arzt = Summe der Quartalswerte; Ärzte = Mittel der Quartale
CREATE OR REPLACE TEMP VIEW hay AS
SELECT h.year, h.gruppe, sum(h.honorar_eur) * d.m AS v, sum(h.je_arzt_eur) * d.m AS ja, sum(h.honorar_eur) / sum(h.faelle) * d.m AS jf,
       sum(h.faelle_je_arzt) AS fpa, avg(h.aerzte) AS aerzte, avg(h.aerzte_tu) AS aerzte_tu, avg(h.auszahlungsquote_pct) AS aq
FROM ha_h h JOIN dyear d USING (year)
GROUP BY h.year, h.gruppe, d.m HAVING count(*) = 4;
-- January to quarter k of every year (for the latest, incomplete year against the same quarters a year earlier)
CREATE OR REPLACE TEMP VIEW hac AS
SELECT h.year, k.k AS n, h.gruppe, sum(h.honorar_eur) * c.m AS v
FROM ha_h h JOIN (SELECT unnest([1, 2, 3, 4]) AS k) k ON h.q <= k.k JOIN dcum c ON c.year = h.year AND c.k = 3 * k.k
GROUP BY h.year, k.k, h.gruppe, c.m HAVING count(*) = k.k;
CREATE OR REPLACE TEMP VIEW hak AS
SELECT k.*, CASE WHEN kind = 'struktur' THEN NULL ELSE k.tsd_eur * d.m END AS v
FROM read_parquet(getvariable('root') || '/ha_kosten.parquet') k JOIN dyear d USING (year);
CREATE OR REPLACE TEMP VIEW haa AS FROM read_parquet(getvariable('root') || '/ha_aerzte.parquet');
CREATE OR REPLACE TEMP VIEW hazv AS
SELECT z.*, z.hzv_mio * d.m AS v, z.aerzte_mio * d.m AS va FROM read_parquet(getvariable('root') || '/ha_hzv.parquet') z JOIN dyear d USING (year);
SET VARIABLE ha_end = (SELECT max(quarter_end) FROM ha_h);
SET VARIABLE ha_y = year(getvariable('ha_end'));
SET VARIABLE ha_n = quarter(getvariable('ha_end'));
SET VARIABLE ha_full = (SELECT max(year) FROM hay);
SET VARIABLE ha_y0 = (SELECT min(year) FROM hay);
SET VARIABLE ha_part = CASE WHEN getvariable('ha_n') < 4 THEN getvariable('ha_y') || ' ' || CASE getvariable('ha_n') WHEN 1 THEN '1. Q.' WHEN 2 THEN '1. Hj.' ELSE '1.–3. Q.' END END;
SET VARIABLE ha_bar = (SELECT max(year) FROM haa);
SET VARIABLE ha_bar0 = (SELECT min(year) FROM haa);
SET VARIABLE ha_ks = (SELECT max(year) FROM hak WHERE kind = 'aufwendungen');
SET VARIABLE ha_ks0 = (SELECT min(year) FROM hak WHERE kind = 'aufwendungen');
SET VARIABLE ha_zv = (SELECT max(year) FROM hazv);
SET VARIABLE ha_kbv_src = 'Quelle: Abrechnungsstatistik der Kassenärztlichen Bundesvereinigung; Honorarbericht nach § 87c SGB V 1. Quartal ' || (SELECT min(year) FROM ha_h) ||
  ' bis ' || getvariable('ha_n') || '. Quartal ' || getvariable('ha_y') || '; Stand September 2026.';
-- Hausärzte regional (pipeline/build_hausaerzte_story.sql, Abschnitt 11): 985 Planungsbereiche mit Versorgungsgrad und
-- Geometrie (WKT), Hausärzte je Kreis (Alter), freie Zulassungen je Land
CREATE OR REPLACE TEMP TABLE hpb AS FROM read_parquet(getvariable('root') || '/hag_pb.parquet');
CREATE OR REPLACE TEMP TABLE hkr AS FROM read_parquet(getvariable('root') || '/hag_kreis.parquet')
WHERE typ = 'kreis' AND year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/hag_kreis.parquet'));
CREATE OR REPLACE TEMP VIEW hreg AS
SELECT iso, land, max(value) FILTER (WHERE measure = 'offene_sitze') AS frei, max(je_100k) FILTER (WHERE measure = 'offene_sitze') AS je_100k,
       max(value) FILTER (WHERE measure = 'planungsbereiche_derived') AS pb, max(value) FILTER (WHERE measure = 'mb_vg_unter_100_derived') AS pb_u100
FROM read_parquet(getvariable('root') || '/hag_regional.parquet')
WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/hag_regional.parquet') WHERE measure = 'offene_sitze') GROUP BY iso, land;
-- Patienten (Behandlungsfälle) je Quartal je volle Stelle (Ärzte nach Teilnahmeumfang) je KV-Region im letzten vollen Jahr
-- (ha_honorar_kv, pipeline/build_hausaerzte.sql): Mittel der vier Quartale = Fälle des Jahres / mittlere Ärzte / 4
CREATE OR REPLACE TEMP VIEW hakv AS
SELECT kv_de, kv = 'Bund' AS bund, sum(faelle) / avg(aerzte_tu) / 4 AS je_vza, sum(faelle) / avg(aerzte) / 4 AS je_kopf, avg(aerzte_tu) AS vza
FROM read_parquet(getvariable('root') || '/ha_honorar_kv.parquet')
WHERE gruppe = 'hausaerzte' AND year = (SELECT max(year) FROM hay) GROUP BY kv_de, kv;
SET VARIABLE ha_pb_u100 = (SELECT count(*) FROM hpb WHERE vg < 100);
SET VARIABLE ha_pb_u75 = (SELECT count(*) FROM hpb WHERE vg < 75);
SET VARIABLE ha_pb_n = (SELECT count(*) FROM hpb);
SET VARIABLE ha_kr_y = (SELECT max(year) FROM hkr);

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
SELECT strftime(period_end, '%Y') || ' ' || quarter(period_end) || '. Q.' ::XAXIS, 'none'::HOVER_FOCUS, round(sq / 1000, 2) ::BARCHART, ' Mrd.'::YFORMAT,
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
SELECT period ::XAXIS, 'none'::HOVER_FOCUS, item ::CATEGORY, round(v / 1000, 1) ::BARCHART_STACKED, ' Mrd.'::YFORMAT,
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
SELECT replace(printf('%.1f', c.lo), '.', ',') || '–' || replace(printf('%.1f', c.lo + 0.5), '.', ',') || ' %' ::XAXIS, 'none'::HOVER_FOCUS,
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
SELECT fund ::XAXIS, 'none'::HOVER_FOCUS, round(v, 0) ::BARCHART, ' Mio.'::YFORMAT, 0::REFLINE, 1::FLIP,
       round(1e6 * v / insured, 0) AS "Je Versicherten" ::TOOLTIP, '{y} Mio. € ({Je Versicherten} € je Versicherten)'::TOOLTIP_FORMAT,
       'Finanzergebnis nach Kassenart, ' || getvariable('last_period') || getvariable('in_p') ::TITLE,
       'Einnahmen minus Ausgaben in Mio. € je Kassenart (AOK, Ersatzkassen wie TK, Barmer und DAK, Betriebs- und Innungskrankenkassen, Knappschaft, landwirtschaftliche Krankenkasse). Quelle: BMG, KV45.' || getvariable('rinfo') ::INFO
FROM kfin
WHERE period = getvariable('last_period') AND kassenart NOT IN ('BUND', 'BAS')
ORDER BY balance_mio DESC;

-- the forecast: 2025 actual, 2026 and 2027
SELECT 6::COL; SELECT 300::HEIGHT;
SELECT year::VARCHAR || CASE WHEN getvariable('preis_real') AND proj THEN '*' ELSE '' END ::XAXIS, 'none'::HOVER_FOCUS,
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
SELECT year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS,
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
GROUP BY ALL ORDER BY 1, 3;

SELECT 4::COL; SELECT 420::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, CASE item WHEN 'Einnahmen insgesamt' THEN 'Einnahmen' ELSE 'Ausgaben' END ::CATEGORY, round(v, 2) ::LINECHART, ' Mrd.'::YFORMAT, 'none'::POINTS, 'top'::LEGEND,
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
SELECT year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(x / 1000, 2) ::BARCHART_STACKED, ' Mrd.'::YFORMAT, 'top'::LEGEND,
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
SELECT series ::XAXIS, 'none'::HOVER_FOCUS, round(v / 1000, 2) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP,
       round(100 * (v / lag(v) OVER (PARTITION BY series ORDER BY year) - 1), 1) AS "Veränderung" ::TOOLTIP,
       '{y} Mrd. € ({Veränderung}' || getvariable('chg_word') || ')' ::TOOLTIP_FORMAT,
       'Wofür die PKV zahlt, ' || getvariable('pkv_detail') || ': Arztbehandlung vorn, Chefarzt und Wahlleistung Unterkunft ' || (SELECT replace(round(sum(v) / 1000, 1)::VARCHAR, '.', ',') FROM pkvd WHERE year = getvariable('pkv_detail') AND series IN ('Chefarztbehandlung', 'Wahlleistung Unterkunft')) || ' Mrd. €' || getvariable('in_p') ::TITLE,
       'Leistungen der privaten Versicherer nach Leistungsart, ' || getvariable('pkv_detail') || ' (Mrd. €). Quelle: PKV-Verband, PKV-Zahlenportal.' || getvariable('rinfo') ::INFO
FROM pkvd
WHERE year IN (getvariable('pkv_detail'), getvariable('pkv_detail') - 1)
  AND series IN ('Arztbehandlung', 'Allgemeine Krankenhausleistungen', 'Arznei- und Verbandmittel', 'Zahnersatz', 'Chefarztbehandlung', 'Zahnbehandlung', 'Heilmittel', 'Hilfsmittel', 'Wahlleistung Unterkunft', 'Heilpraktiker', 'Kieferorthopädie')
QUALIFY year = getvariable('pkv_detail')
ORDER BY v DESC;


-- ================================================================ General practitioners
SELECT 'Hausärzte'::TAB;

-- key figures: the last full year of the KBV Honorarbericht, the register at 31.12.
SELECT 'Hausärzte: GKV-Honorar ' || getvariable('ha_full') || getvariable('in_p') || ', Zahl am 31.12.' || getvariable('ha_bar') ::GROUP;
SELECT round(max(v) FILTER (WHERE year = getvariable('ha_full')) / 1e9, 2) ::METRIC, ' Mrd. €'::YFORMAT,
       round(max(v) FILTER (WHERE year = getvariable('ha_full') - 1) / 1e9, 2) ::DELTA_LOWER_GOOD, 'ggü. ' || (getvariable('ha_full') - 1) ::DELTA_LABEL,
       'GKV-Honorar der Hausärzte ' || getvariable('ha_full') || ', Mrd. €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') ELSE '' END ::LABEL,
       'Honorarumsatz aller zugelassenen und angestellten Allgemeinmediziner und hausärztlichen Internisten aus der vertragsärztlichen Versorgung, Summe der vier Quartale: das Geld, das die Kassenärztlichen Vereinigungen aus der Gesamtvergütung der Krankenkassen an die Praxen auszahlen. Nicht enthalten: Selektivverträge wie die hausarztzentrierte Versorgung (§ 73b SGB V), Privatpatienten, Kinder- und Jugendärzte. Es ist der Umsatz der Praxis, nicht das Einkommen der Ärzte. ' || getvariable('ha_kbv_src') || getvariable('rinfo') ::INFO
FROM hay WHERE gruppe = 'hausaerzte';
SELECT round(100 * max(v) FILTER (WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) / max(v) FILTER (WHERE gruppe = 'alle' AND year = getvariable('ha_full')), 1) ::METRIC,
       ' %'::YFORMAT, '% des Honorars aller Ärzte und Psychotherapeuten ' || getvariable('ha_full') || ' (' || getvariable('ha_y0') || ': ' ||
         replace(round(100 * max(v) FILTER (WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_y0')) / max(v) FILTER (WHERE gruppe = 'alle' AND year = getvariable('ha_y0')), 1)::VARCHAR, '.', ',') || ' %)' ::LABEL,
       'Anteil der Hausärzte (Allgemeinmedizin, hausärztliche Internisten) am Honorarumsatz aller an der vertragsärztlichen Versorgung teilnehmenden Ärzte und Psychotherapeuten (' ||
         replace(round(max(v) FILTER (WHERE gruppe = 'alle' AND year = getvariable('ha_full')) / 1e9, 1)::VARCHAR, '.', ',') || ' Mrd. €' || getvariable('in_p') || '). Ein Anteil, unabhängig von der Preisbereinigung.' ::INFO
FROM hay;
SELECT round(max(ja) FILTER (WHERE year = getvariable('ha_full'))) ::METRIC, ' €'::YFORMAT,
       round(max(ja) FILTER (WHERE year = getvariable('ha_full') - 1)) ::DELTA_LOWER_GOOD, 'ggü. ' || (getvariable('ha_full') - 1) ::DELTA_LABEL,
       'Honorar je Hausarzt ' || getvariable('ha_full') || ', €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') ELSE '' END ::LABEL,
       'Honorarumsatz je Arzt (Köpfe, angestellte Ärzte eingeschlossen), Summe der vier Quartalswerte des KBV-Honorarberichts. Davon zahlt die Praxis Personal, Miete und Material (siehe Kostenstruktur unten); die KBV schätzt für das 3. Quartal 2024 einen Überschuss von 33 182 € je Hausarzt bei 62 516 € Honorarumsatz (mit Kostensätzen des Zi-Praxis-Panels)' || getvariable('nom') || '.' || getvariable('rinfo') ::INFO
FROM hay WHERE gruppe = 'hausaerzte';
SELECT round(max(jf) FILTER (WHERE year = getvariable('ha_full')), 2) ::METRIC, ' €'::YFORMAT,
       round(max(jf) FILTER (WHERE year = getvariable('ha_full') - 1), 2) ::DELTA_LOWER_GOOD, 'ggü. ' || (getvariable('ha_full') - 1) ::DELTA_LABEL,
       'Honorar je Behandlungsfall ' || getvariable('ha_full') || ', €' || CASE WHEN getvariable('preis_real') THEN ', Preise ' || getvariable('base_year') ELSE '' END ::LABEL,
       'Honorarumsatz je Behandlungsfall. Ein Behandlungsfall ist die Behandlung desselben Versicherten durch dieselbe Praxis in einem Quartal zulasten derselben Krankenkasse; wer in einem Jahr in jedem Quartal kommt, zählt vier Fälle. ' ||
         (SELECT replace(format('{:,}', round(sum(faelle) / 1e6)::INT), ',', '.') FROM ha_h WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) || ' Mio. Fälle im Jahr ' || getvariable('ha_full') || '.' || getvariable('rinfo') ::INFO
FROM hay WHERE gruppe = 'hausaerzte';
SELECT max(value) FILTER (WHERE year = getvariable('ha_bar') AND measure = 'insgesamt') ::METRIC,
       max(value) FILTER (WHERE year = getvariable('ha_bar0') AND measure = 'insgesamt') ::DELTA, 'ggü. ' || getvariable('ha_bar0') ::DELTA_LABEL,
       'Hausärzte am 31.12.' || getvariable('ha_bar') || ', ' || replace(round(max(value) FILTER (WHERE year = getvariable('ha_bar') AND measure = 'je_100000'), 1)::VARCHAR, '.', ',') || ' je 100 000 Einwohner' ::LABEL,
       'Bundesarztregister der KBV: an der vertragsärztlichen Versorgung teilnehmende Ärztinnen und Ärzte der hausärztlichen Versorgung nach der Bedarfsplanungs-Richtlinie (Allgemeinmedizin, praktische Ärzte, hausärztlich tätige Internisten; ohne Kinder- und Jugendmedizin), gezählt nach Personen, Teilzeit und Anstellung eingeschlossen. Einwohner: Jahresdurchschnitt (Destatis).' ::INFO
FROM haa WHERE gruppe = 'hausaerzte';
SELECT 1::ENDGROUP;

-- Honorar je Quartal: Hausärzte und Fachärzte
SELECT 6::COL; SELECT 330::HEIGHT;
SELECT quarter_end ::XAXIS, 'none'::HOVER_FOCUS, '%Y'::XFORMAT, q || '. Quartal ' || year AS "Quartal" ::TOOLTIP, '{series}, {Quartal}: {y} Mrd. €'::TOOLTIP_FORMAT,
       CASE gruppe WHEN 'hausaerzte' THEN 'Hausärzte' ELSE 'Fachärzte' END ::CATEGORY, round(v / 1e9, 2) ::LINECHART, ' Mrd.'::YFORMAT, 'none'::POINTS, 'top'::LEGEND,
       'Hausärzte:#127a72; Fachärzte:#c03a62'::COLORS,
       (SELECT 'Honorar ' || getvariable('ha_y0') || '–' || getvariable('ha_full') || CASE WHEN getvariable('preis_real') THEN ' (real)' ELSE '' END || ': Hausärzte ' ||
               CASE WHEN h < 0 THEN '−' ELSE '+' END || replace(round(abs(h))::INT::VARCHAR, '.', ',') || ' %, Fachärzte ' || CASE WHEN f < 0 THEN '−' ELSE '+' END || round(abs(f))::INT || ' %'
        FROM (SELECT 100 * (max(v) FILTER (WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) / max(v) FILTER (WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_y0')) - 1) AS h,
                     100 * (max(v) FILTER (WHERE gruppe = 'fachaerzte' AND year = getvariable('ha_full')) / max(v) FILTER (WHERE gruppe = 'fachaerzte' AND year = getvariable('ha_y0')) - 1) AS f FROM hay)) ::TITLE,
       'GKV-Honorarumsatz je Quartal (Mrd. €): Hausärzte (Allgemeinmedizin, hausärztliche Internisten) und fachärztlicher Versorgungsbereich (mit Psychotherapeuten). Die Hausärzte in Baden-Württemberg und Bayern rechnen viele Patienten über die hausarztzentrierte Versorgung ab; deren Honorar fehlt hier, und die Gesamtvergütung der KV wird dafür bereinigt (gekürzt). Im Titel: Jahressummen ' || getvariable('ha_y0') || ' und ' || getvariable('ha_full') || '. ' || getvariable('ha_kbv_src') || getvariable('rinfo') ::INFO
FROM hah WHERE gruppe IN ('hausaerzte', 'fachaerzte')
ORDER BY quarter_end, gruppe DESC;

-- growth per year, and the latest incomplete year against the same quarters a year earlier
SELECT 6::COL; SELECT 330::HEIGHT;
WITH g AS (
  SELECT year::VARCHAR AS x, year AS o, gruppe, 100 * (v / lag(v) OVER (PARTITION BY gruppe ORDER BY year) - 1) AS chg FROM hay WHERE gruppe IN ('hausaerzte', 'fachaerzte')
  UNION ALL
  SELECT getvariable('ha_part'), getvariable('ha_y'), a.gruppe, 100 * (a.v / b.v - 1)
  FROM hac a JOIN hac b ON b.gruppe = a.gruppe AND b.n = a.n AND b.year = a.year - 1
  WHERE a.year = getvariable('ha_y') AND a.n = getvariable('ha_n') AND getvariable('ha_n') < 4 AND a.gruppe IN ('hausaerzte', 'fachaerzte'))
SELECT x ::XAXIS, 'none'::HOVER_FOCUS, CASE gruppe WHEN 'hausaerzte' THEN 'Hausärzte' ELSE 'Fachärzte' END ::CATEGORY, round(chg, 1) ::BARCHART, 'percent'::YFORMAT, 'top'::LEGEND,
       'Hausärzte:#127a72; Fachärzte:#c03a62'::COLORS, 0::REFLINE, '{series}: {y}' || getvariable('chg_word') ::TOOLTIP_FORMAT,
       (SELECT getvariable('ha_part') || ': Honorar der Hausärzte ' || CASE WHEN a.v < b.v THEN '−' ELSE '+' END || replace(round(abs(100 * (a.v / b.v - 1)), 1)::VARCHAR, '.', ',') || ' %' ||
               CASE WHEN getvariable('preis_real') THEN ' (real)' ELSE '' END || ' gegenüber dem Vorjahreszeitraum'
        FROM hac a JOIN hac b ON b.gruppe = a.gruppe AND b.n = a.n AND b.year = a.year - 1
        WHERE a.gruppe = 'hausaerzte' AND a.year = getvariable('ha_y') AND a.n = getvariable('ha_n') AND getvariable('ha_n') < 4) ::TITLE,
       'Veränderung des GKV-Honorarumsatzes gegenüber dem Vorjahr (%), Jahressummen der Quartale; zuletzt ' || getvariable('ha_part') || ' gegenüber denselben Quartalen des Vorjahres. Neuere Quartale hat die KBV noch nicht veröffentlicht. Die Entbudgetierung der hausärztlichen Leistungen (Gesundheitsversorgungsstärkungsgesetz, § 87a Abs. 3c SGB V, seit 1. Oktober 2025) liegt nach dem letzten Quartal dieser Daten; ihre Wirkung zeigen sie noch nicht. ' || getvariable('ha_kbv_src') || getvariable('rinfo') ::INFO
FROM g WHERE chg IS NOT NULL
ORDER BY o, gruppe DESC;

-- je Arzt, je Fall, Fälle je Arzt, Ärzte: index
SELECT 6::COL; SELECT 330::HEIGHT;
WITH b AS (SELECT * FROM hay WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_y0')),
i AS (
  SELECT h.year, 'Honorar je Arzt' AS s, 100 * h.ja / b.ja AS ix, replace(format('{:,}', round(h.ja)::INT), ',', '.') || ' €' AS w FROM hay h, b WHERE h.gruppe = 'hausaerzte'
  UNION ALL SELECT h.year, 'Honorar je Fall', 100 * h.jf / b.jf, replace(round(h.jf, 2)::VARCHAR, '.', ',') || ' €' FROM hay h, b WHERE h.gruppe = 'hausaerzte'
  UNION ALL SELECT h.year, 'Fälle je Arzt', 100 * h.fpa / b.fpa, round(h.fpa)::INT::VARCHAR FROM hay h, b WHERE h.gruppe = 'hausaerzte'
  UNION ALL SELECT h.year, 'Ärzte', 100 * h.aerzte / b.aerzte, replace(format('{:,}', round(h.aerzte)::INT), ',', '.') FROM hay h, b WHERE h.gruppe = 'hausaerzte')
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, s ::CATEGORY, round(ix, 1) ::LINECHART, 'top'::LEGEND, 'none'::POINTS, 100::REFLINE,
       'Honorar je Arzt:#127a72; Honorar je Fall:#5fb3a9; Fälle je Arzt:#c27a1a; Ärzte:#5a6fc0'::COLORS,
       w AS "Wert" ::TOOLTIP, '{series}: {y} ({Wert})'::TOOLTIP_FORMAT,
       (SELECT 'Je Hausarzt ' || replace(format('{:,}', round(ja)::INT), ',', '.') || ' € im Jahr ' || year || getvariable('in_p') || ', je Fall ' || replace(round(jf, 2)::VARCHAR, '.', ',') || ' €; ' ||
               replace(format('{:,}', round(fpa)::INT), ',', '.') || ' Fälle je Arzt' FROM hay WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) ::TITLE,
       'Index ' || getvariable('ha_y0') || ' = 100. Honorar je Arzt: Summe der vier Quartalswerte (€); je Fall: Jahreshonorar durch Fälle (€); Fälle je Arzt: Summe der Quartalswerte; Ärzte: Köpfe im Mittel der Quartale (ohne Teilzeit-Gewichtung; nach Teilnahmeumfang waren es ' ||
         (SELECT replace(format('{:,}', round(aerzte_tu)::INT), ',', '.') || ' statt ' || replace(format('{:,}', round(aerzte)::INT), ',', '.') FROM hay WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) || ' im Jahr ' || getvariable('ha_full') || '). Werte im Hinweis in Klammern. ' || getvariable('ha_kbv_src') || getvariable('rinfo') ::INFO
FROM i ORDER BY year, s;

-- Auszahlungsquote: how much of the requested services was paid
SELECT 6::COL; SELECT 330::HEIGHT;
SELECT quarter_end ::XAXIS, 'none'::HOVER_FOCUS, '%Y'::XFORMAT, q || '. Quartal ' || year AS "Quartal" ::TOOLTIP, '{series}, {Quartal}: {y} %'::TOOLTIP_FORMAT,
       CASE gruppe WHEN 'hausaerzte' THEN 'Hausärzte' ELSE 'Fachärzte' END ::CATEGORY, round(auszahlungsquote_pct, 1) ::LINECHART, 'percent'::YFORMAT, 'none'::POINTS, 'top'::LEGEND,
       'Hausärzte:#127a72; Fachärzte:#c03a62'::COLORS,
       (SELECT 'Auszahlungsquote ' || getvariable('ha_full') || ': Hausärzte ' || replace(round(max(aq) FILTER (WHERE gruppe = 'hausaerzte'), 1)::VARCHAR, '.', ',') || ' %, Fachärzte ' ||
               replace(round(max(aq) FILTER (WHERE gruppe = 'fachaerzte'), 1)::VARCHAR, '.', ',') || ' %' FROM hay WHERE year = getvariable('ha_full')) ::TITLE,
       'Auszahlungsquote: das für die einzelnen Leistungen ausgezahlte Honorar geteilt durch den von den Ärzten angeforderten Leistungsbedarf (KBV). 100 % heißt: alle abgerechneten Leistungen wurden voll zu den Preisen der Euro-Gebührenordnung vergütet. Darunter liegt sie vor allem, weil die morbiditätsbedingte Gesamtvergütung (das „Budget“) Menge und Preis begrenzt. Im Titel: Mittel der vier Quartale. Ein Verhältnis, deshalb ohne Preisbereinigung. ' || getvariable('ha_kbv_src') ::INFO
FROM ha_h WHERE gruppe IN ('hausaerzte', 'fachaerzte')
ORDER BY quarter_end, gruppe DESC;

-- Kostenstruktur: where the money of a practice goes
SELECT 7::COL; SELECT 340::HEIGHT;
SELECT CASE fach WHEN 'allgemeinmedizin' THEN 'Allgemeinmedizin ' || year ELSE 'Alle Arztpraxen ' || year END ::XAXIS, 'none'::HOVER_FOCUS,
       item_de ::CATEGORY, round(v, 1) ::BARCHART_STACKED, ' Tsd.'::YFORMAT, 1::FLIP, 'bottom'::LEGEND,
       'Personal:#c03a62; Miete und Leasing:#c27a1a; Material und Fremdlabor:#5a6fc0; Abschreibungen:#8c564b; Übrige Aufwendungen:#bcbd22; Reinertrag:#127a72'::COLORS,
       replace(round(pct, 1)::VARCHAR, '.', ',') AS "Anteil" ::TOOLTIP, '{series}: {y} Tsd. € ({Anteil} % der Einnahmen)'::TOOLTIP_FORMAT,
       (SELECT 'Eine Praxis für Allgemeinmedizin ' || getvariable('ha_ks') || getvariable('in_p') || ': ' || round(max(v) FILTER (WHERE item = 'einnahmen'))::INT || ' Tsd. € Einnahmen, ' ||
               round(max(v) FILTER (WHERE item = 'reinertrag'))::INT || ' Tsd. € Reinertrag'
        FROM hak WHERE fach = 'allgemeinmedizin' AND kind = 'summe' AND year = getvariable('ha_ks')) ::TITLE,
       'Destatis, Kostenstrukturstatistik im medizinischen Bereich (Stichprobe, hochgerechnet), Mittelwerte je Praxis in Tsd. €: Aufwendungen nach Art und der Reinertrag, zusammen die Einnahmen der Praxis aus selbstständiger ärztlicher Tätigkeit (alle Kostenträger). Praxen des Fachgebiets Allgemeinmedizin ' ||
         '(Einzelpraxen und fachgleiche Gemeinschaftspraxen; hausärztliche Internisten zählen zur Inneren Medizin) und zum Vergleich alle Arztpraxen ohne fachübergreifende Berufsausübungsgemeinschaften und MVZ. Destatis veröffentlicht Anteile an den Einnahmen; die Euro-Beträge sind daraus berechnet (Anteil × Einnahmen), „Übrige Aufwendungen“ sind der Rest (Energie, Versicherungen, Kfz, Sonstiges). ' ||
         'Der Reinertrag ist der Überschuss der ganzen Praxis vor Steuern, Altersvorsorge und Krankenversicherung der Inhaber; er verteilt sich auf ' ||
         (SELECT replace(round(max(value) FILTER (WHERE item = 'inhaber') / max(value) FILTER (WHERE item = 'praxen'), 2)::VARCHAR, '.', ',') FROM hak WHERE fach = 'allgemeinmedizin' AND year = getvariable('ha_ks')) ||
         ' Inhaberinnen und Inhaber je Praxis (' || getvariable('ha_ks') || ') und ist kein Gehalt einer Person. Quelle: Statistisches Bundesamt (Destatis), Statistische Berichte Kostenstrukturstatistik im medizinischen Bereich ' || getvariable('ha_ks0') || '–' || getvariable('ha_ks') || '.' || getvariable('rinfo') ::INFO
FROM hak
WHERE kind IN ('aufwendungen', 'reinertrag') AND (fach = 'allgemeinmedizin' OR year = getvariable('ha_ks'))
ORDER BY CASE fach WHEN 'allgemeinmedizin' THEN year ELSE 9999 END,
         CASE item WHEN 'personal' THEN 1 WHEN 'miete' THEN 2 WHEN 'material' THEN 3 WHEN 'abschreibungen' THEN 4 WHEN 'uebrige' THEN 5 ELSE 6 END;

-- Einnahmen nach Herkunft, und Einnahmen, Aufwendungen, Reinertrag über die Jahre
SELECT 5::COL; SELECT 340::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, item_de ::CATEGORY, round(v, 1) ::LINECHART, ' Tsd.'::YFORMAT, 'top'::LEGEND,
       'Einnahmen:#5a6fc0; Aufwendungen:#c03a62; Reinertrag:#127a72'::COLORS,
       (SELECT 'Allgemeinmedizin ' || y0 || '–' || y1 || CASE WHEN getvariable('preis_real') THEN ' (real)' ELSE '' END || ': Aufwendungen je Praxis ' ||
               CASE WHEN a < 0 THEN '−' ELSE '+' END || round(abs(a))::INT || ' %, Reinertrag ' || CASE WHEN r < 0 THEN '−' ELSE '+' END || round(abs(r))::INT || ' %'
        FROM (SELECT min(year) AS y0, max(year) AS y1,
                     100 * (arg_max(v, year) FILTER (WHERE item = 'aufwendungen') / arg_min(v, year) FILTER (WHERE item = 'aufwendungen') - 1) AS a,
                     100 * (arg_max(v, year) FILTER (WHERE item = 'reinertrag') / arg_min(v, year) FILTER (WHERE item = 'reinertrag') - 1) AS r
              FROM hak WHERE fach = 'allgemeinmedizin' AND kind = 'summe')) ::TITLE,
       'Mittelwerte je Praxis für Allgemeinmedizin (Tsd. €). Erhebungsjahre ' || (SELECT string_agg(DISTINCT year::VARCHAR, ', ' ORDER BY year::VARCHAR) FROM hak WHERE fach = 'allgemeinmedizin' AND kind = 'summe') ||
         ' (bis 2019 alle vier Jahre, seit 2021 jährlich; Werte wie im Zeitvergleich des Berichts ' || getvariable('ha_ks') || '). Einnahmen ' || getvariable('ha_ks') || ': ' ||
         (SELECT string_agg(item_de || ' ' || replace(round(pct, 1)::VARCHAR, '.', ',') || ' %', ', ' ORDER BY item) FROM hak WHERE fach = 'allgemeinmedizin' AND kind = 'einnahmen' AND year = getvariable('ha_ks')) ||
         '. Kassenabrechnung ist nicht dasselbe wie das KBV-Honorar: andere Abgrenzung (Praxis statt Arzt, alle Kassenarten der Abrechnung, Stichprobe statt Vollerhebung) und andere Zuordnung zum Fachgebiet. Quelle: Destatis, Kostenstrukturstatistik im medizinischen Bereich.' || getvariable('rinfo') ::INFO
FROM hak WHERE fach = 'allgemeinmedizin' AND kind = 'summe'
ORDER BY year, item;

-- Hausärzte je 100 000 Einwohner
SELECT 6::COL; SELECT 330::HEIGHT;
WITH p AS (SELECT year, population FROM read_parquet(getvariable('root') || '/macro.parquet')),
s AS (
  SELECT year, 'Hausärzte (Köpfe am 31.12.)' AS s, value AS x FROM haa WHERE gruppe = 'hausaerzte' AND measure = 'je_100000'
  UNION ALL
  SELECT h.year, 'nach Teilnahmeumfang (4. Q.)', 100000 * h.aerzte_tu / p.population FROM ha_h h JOIN p USING (year) WHERE h.gruppe = 'hausaerzte' AND h.q = 4
  UNION ALL
  SELECT year, 'Kinder- und Jugendärzte (Köpfe)', value FROM haa WHERE gruppe = 'kinder' AND measure = 'je_100000')
SELECT make_date(year, 12, 31) ::XAXIS, 'none'::HOVER_FOCUS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, s ::CATEGORY, round(x, 1) ::LINECHART, 'top'::LEGEND,
       'Hausärzte (Köpfe am 31.12.):#127a72; nach Teilnahmeumfang (4. Q.):#5fb3a9; Kinder- und Jugendärzte (Köpfe):#c27a1a'::COLORS,
       (SELECT replace(round(max(value) FILTER (WHERE year = getvariable('ha_bar')), 1)::VARCHAR, '.', ',') || ' Hausärzte je 100 000 Einwohner am 31.12.' || getvariable('ha_bar') || ' (' || getvariable('ha_bar0') || ': ' ||
               replace(round(max(value) FILTER (WHERE year = getvariable('ha_bar0')), 1)::VARCHAR, '.', ',') || ')' FROM haa WHERE gruppe = 'hausaerzte' AND measure = 'je_100000') ::TITLE,
       'Hausärzte und Kinder- und Jugendärzte je 100 000 Einwohner (Jahresdurchschnitt der Bevölkerung). Köpfe: Bundesarztregister der KBV, Stand 31.12., hausärztliche Versorgung nach der Bedarfsplanungs-Richtlinie (ohne Kinder- und Jugendmedizin; nach § 73 Abs. 1a SGB V gehören diese auch zur hausärztlichen Versorgung). Nach Teilnahmeumfang: KBV-Honorarbericht, Allgemeinmediziner und hausärztliche Internisten im 4. Quartal, ein voller Versorgungsauftrag oder über 30 Wochenstunden zählt 1, weniger 0,25 bis 0,75. Die beiden KBV-Zählungen grenzen etwas anders ab (Register gegen Abrechnung).' ::INFO
FROM s ORDER BY year, s;

-- age structure
SELECT 6::COL; SELECT 330::HEIGHT;
WITH a AS (
  SELECT year, value,
         CASE WHEN measure IN ('alter_bis34', 'alter_35_39', 'alter_40_49') THEN 'unter 50' WHEN measure = 'alter_50_59' THEN '50–59' WHEN measure = 'alter_60_65' THEN '60–65' ELSE 'über 65' END AS ag,
         CASE WHEN measure IN ('alter_bis34', 'alter_35_39', 'alter_40_49') THEN 1 WHEN measure = 'alter_50_59' THEN 2 WHEN measure = 'alter_60_65' THEN 3 ELSE 4 END AS o
  FROM haa WHERE gruppe = 'hausaerzte' AND measure LIKE 'alter%')
SELECT year::VARCHAR ::XAXIS, ag ::CATEGORY, sum(value) ::BARCHART_STACKED_PERCENT, 'bottom'::LEGEND,
       'unter 50:#5fb3a9; 50–59:#127a72; 60–65:#c27a1a; über 65:#c03a62'::COLORS,
       (SELECT replace(round(100 * sum(value) FILTER (WHERE year = getvariable('ha_bar') AND measure IN ('alter_60_65', 'alter_ueber65')) / sum(value) FILTER (WHERE year = getvariable('ha_bar') AND measure LIKE 'alter%'), 1)::VARCHAR, '.', ',') ||
               ' % der Hausärzte sind 60 Jahre oder älter (' || getvariable('ha_bar0') || ': ' ||
               replace(round(100 * sum(value) FILTER (WHERE year = getvariable('ha_bar0') AND measure IN ('alter_60_65', 'alter_ueber65')) / sum(value) FILTER (WHERE year = getvariable('ha_bar0') AND measure LIKE 'alter%'), 1)::VARCHAR, '.', ',') || ' %)'
        FROM haa WHERE gruppe = 'hausaerzte') ::TITLE,
       'Altersstruktur der Hausärzte (hausärztliche Versorgung ohne Kinder- und Jugendmedizin), Anteile in %, Stand 31.12. Über 65: ' ||
         (SELECT replace(format('{:,}', value::INT), ',', '.') FROM haa WHERE gruppe = 'hausaerzte' AND measure = 'alter_ueber65' AND year = getvariable('ha_bar')) || ' Ärztinnen und Ärzte am 31.12.' || getvariable('ha_bar') || '. Quelle: KBV, Statistische Informationen aus dem Bundesarztregister.' ::INFO
FROM a
GROUP BY year, ag, o
ORDER BY year, o;

-- Zulassung or Anstellung
SELECT 6::COL; SELECT 330::HEIGHT;
WITH t AS (SELECT year,
                  max(value) FILTER (WHERE measure = 'insgesamt') AS n,
                  sum(value) FILTER (WHERE measure IN ('angestellt_einrichtung', 'angestellt_praxis')) AS ang,
                  sum(value) FILTER (WHERE tabelle = '8') AS t8,
                  sum(value) FILTER (WHERE tabelle = '8' AND measure NOT IN ('zulassung_voll', 'angestellt_ueber30h')) AS tz
           FROM haa WHERE gruppe = 'hausaerzte' GROUP BY year)
SELECT year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS, st ::CATEGORY, sum(value) ::BARCHART_STACKED, 'bottom'::LEGEND,
       'Zugelassen:#127a72; Angestellt in einer Praxis:#5fb3a9; Angestellt in MVZ und Einrichtungen:#c27a1a'::COLORS,
       (SELECT replace(round(100 * ang / n, 1)::VARCHAR, '.', ',') || ' % der Hausärzte sind angestellt (' || getvariable('ha_bar0') || ': ' ||
               (SELECT replace(round(100 * ang / n, 1)::VARCHAR, '.', ',') FROM t WHERE year = getvariable('ha_bar0')) || ' %), ' ||
               replace(round(100 * tz / t8, 1)::VARCHAR, '.', ',') || ' % arbeiten in Teilzeit'
        FROM t WHERE year = getvariable('ha_bar')) ::TITLE,
       'Hausärzte nach Teilnahmestatus am 31.12. (Personen): zugelassen (Vertragsärzte, einschließlich Jobsharing-Juniorpartner), angestellt in einer Praxis oder in einem Medizinischen Versorgungszentrum oder einer anderen Einrichtung. Teilzeit (Titel): hälftiger oder dreiviertel Versorgungsauftrag bzw. Anstellung bis 30 Wochenstunden, in % der Ärzte mit Angabe zum Umfang (' ||
         (SELECT replace(round(100 * tz / t8, 1)::VARCHAR, '.', ',') FROM t WHERE year = getvariable('ha_bar0')) || ' % im Jahr ' || getvariable('ha_bar0') || '). Quelle: KBV, Bundesarztregister.' ::INFO
FROM (SELECT year, value,
             CASE measure WHEN 'angestellt_einrichtung' THEN 'Angestellt in MVZ und Einrichtungen' WHEN 'angestellt_praxis' THEN 'Angestellt in einer Praxis' ELSE 'Zugelassen' END AS st,
             CASE measure WHEN 'angestellt_einrichtung' THEN 3 WHEN 'angestellt_praxis' THEN 2 ELSE 1 END AS o
      FROM haa WHERE gruppe = 'hausaerzte' AND tabelle = '1.0' AND measure NOT IN ('insgesamt', 'ermaechtigt'))
GROUP BY year, st, o
ORDER BY year, o;

-- hausarztzentrierte Versorgung (§ 73b SGB V), paid by the Krankenkassen outside the KV
SELECT 6::COL; SELECT 330::HEIGHT;
SELECT year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS, round(v / 1000, 2) ::BARCHART, ' Mrd.'::YFORMAT,
       replace(round(hzv_eur_je_vers, 2)::VARCHAR, '.', ',') AS "Je Versicherten" ::TOOLTIP, replace(round(100 * hzv_mio / aerzte_mio, 1)::VARCHAR, '.', ',') AS "Anteil" ::TOOLTIP,
       '{y} Mrd. € ({Je Versicherten} € je Versicherten' || getvariable('nom') || ', {Anteil} % der ärztlichen Behandlung)'::TOOLTIP_FORMAT,
       (SELECT 'Hausarztzentrierte Versorgung: ' || replace(round(v / 1000, 1)::VARCHAR, '.', ',') || ' Mrd. € im Jahr ' || year || getvariable('in_p') || ', ' ||
               replace(round(100 * hzv_mio / aerzte_mio, 1)::VARCHAR, '.', ',') || ' % der ärztlichen Behandlung' FROM hazv WHERE year = getvariable('ha_zv')) ::TITLE,
       'Ausgaben der Krankenkassen für die hausarztzentrierte Versorgung (§ 73b SGB V, Konto 04080 der Jahresrechnung KJ1, Mrd. €). Die Kassen schließen diese Verträge direkt mit Hausärzteverbänden; das Geld fließt an der Kassenärztlichen Vereinigung vorbei und fehlt im KBV-Honorar (am meisten in Baden-Württemberg und Bayern). Je Versicherten ' ||
         (SELECT string_agg(year || ' ' || CASE WHEN hzv_chg_pct < 0 THEN '−' ELSE '+' END || replace(round(abs(hzv_chg_pct), 1)::VARCHAR, '.', ',') || ' %', ', ' ORDER BY year) FROM hazv WHERE hzv_chg_pct IS NOT NULL) ||
         ' (nominal). Anteil: an der „Summe ärztliche Behandlung“ der KJ1 (' || (SELECT replace(round(va / 1000, 1)::VARCHAR, '.', ',') FROM hazv WHERE year = getvariable('ha_zv')) || ' Mrd. € im Jahr ' || getvariable('ha_zv') || getvariable('in_p') || ', Tab „GKV nach Bereichen“: Ärzte (ambulant)). Quelle: BMG, KJ1.' || getvariable('rinfo') ::INFO
FROM hazv ORDER BY year;

-- regional: Versorgungsgrad je Planungsbereich, die Bereiche unter 75 %, Alter je Kreis, freie Zulassungen je Land
SELECT 7::COL; SELECT 640::HEIGHT;
SELECT wkt ::MAP, klasse ::CATEGORY,
       'unter 75 %:#8e1b3e; 75 bis 90 %:#c03a62; 90 bis 100 %:#eaa3b5; 100 bis 110 %:#9fd6cf; 110 % und mehr:#127a72'::COLORS, 'bottom'::LEGEND,
       pb || ' (KV ' || kv || '): Versorgungsgrad ' || replace(round(vg, 1)::VARCHAR, '.', ',') || ' %; ' ||
         CASE WHEN uv THEN 'Unterversorgung festgestellt' WHEN duv THEN 'drohende Unterversorgung festgestellt' WHEN lvb THEN 'zusätzlicher lokaler Bedarf festgestellt' ELSE 'keine Feststellung des Landesausschusses' END ||
         '; freie Zulassungen ' || coalesce('(geschätzt) ' || replace(round(frei, 2)::VARCHAR, '.', ','), 'für Berlin nicht geschätzt') ||
         coalesce('; Kreis ' || krs_name || ': ' || replace(round(k_ueber65_pct, 1)::VARCHAR, '.', ',') || ' % der Hausärzte über 65', '; liegt in mehreren Kreisen') ::LABEL,
       getvariable('ha_pb_u100') || ' von ' || getvariable('ha_pb_n') || ' hausärztlichen Planungsbereichen unter 100 %, ' || getvariable('ha_pb_u75') || ' unter 75 %' ::TITLE,
       'Versorgungsgrad der Hausärzte je Planungsbereich (meist ein Mittelbereich: eine Stadt mit ihrem Umland) am 31.12.' || getvariable('ha_kr_y') || ', ohne ermächtigte Ärzte: Ist-Einwohner je Hausarzt gegen das Soll der Bedarfsplanungs-Richtlinie (rund ' ||
         (SELECT replace(format('{:,}', round(median(vg * ewa / 100))::INT), ',', '.') FROM hpb) || ' Einwohner je Hausarzt, angepasst an Alter und Krankheitslast). Unter 75 %: Schwelle zur Unterversorgung; ab 110 % gilt der Bereich als überversorgt und ist für neue Zulassungen gesperrt. ' ||
         'Unterversorgung und drohende Unterversorgung sind Feststellungen des Landesausschusses (§ 100 SGB V): ' || (SELECT count(*) FILTER (WHERE uv) || ' bzw. ' || count(*) FILTER (WHERE duv) FROM hpb) || ' Bereiche. ' ||
         'Freie Hausarztzulassungen (Niederlassungsmöglichkeiten bis 110 %) veröffentlicht die KBV nur je KV; je Bereich sind sie geschätzt aus Versorgungsgrad, Einwohnern je Arzt und Einwohnerzahl (BBSR), zusammen ' ||
         (SELECT replace(format('{:,}', round(sum(frei))::INT), ',', '.') FROM hpb) || ' ohne Berlin, etwa 6 % weniger als die KBV-Werte der KVen. Kreiswert nur, wenn mindestens 90 % der Einwohner in einem Kreis leben. ' ||
         'Quelle: KBV-Gesundheitsdaten (Bedarfsplanungsumfrage der KVen); BBSR Bonn 2026, Raumgliederungen (Einwohner); Zuordnung und Schätzung: eigene Berechnung. Karte: © BKG (' || getvariable('ha_kr_y') || ') dl-de/by-2-0, VG250 Gemeinden, und Geoportal Berlin (Bezirke), dl-de/zero-2.0; Geometrie verändert (zusammengefasst, vereinfacht).'::INFO
FROM hpb ORDER BY klasse_o, kbv_id;

SELECT 5::COL; SELECT 640::HEIGHT;
SELECT pb || ' (' || kv || ')' AS "Planungsbereich (KV)" ::TABLE, round(vg, 1) AS "VG %",
       CASE WHEN uv THEN 'Unterversorgung' WHEN duv THEN 'drohend' ELSE '–' END AS "Festgestellt",
       round(k_ueber65_pct, 1) AS "Ü65 %",
       'Die ' || getvariable('ha_pb_u75') || ' Planungsbereiche unter 75 %: ' || count(*) FILTER (WHERE uv) OVER () || ' mit festgestellter Unterversorgung' ::TITLE,
       'Planungsbereiche mit einem Versorgungsgrad unter 75 % am 31.12.' || getvariable('ha_kr_y') || ', der niedrigste zuerst. Festgestellt: Beschluss des Landesausschusses über Unterversorgung oder drohende Unterversorgung. VG: Versorgungsgrad. Ü65: Anteil der Hausärzte über 65 Jahre in dem Kreis, in dem mindestens 90 % der Einwohner des Bereichs leben (leer: mehrere Kreise). Quelle: KBV-Gesundheitsdaten; eigene Zuordnung.'::INFO
FROM hpb WHERE vg < 75 ORDER BY vg;

SELECT 6::COL; SELECT 480::HEIGHT;
SELECT ags ::REGION, 'de-districts'::BOUNDARIES, round(ueber65_pct, 1) AS "Hausärzte über 65 (%)" ::BARCHART, '0,10,15,20,25,50'::CLASSES,
       name || ': ' || replace(round(ueber65_pct, 1)::VARCHAR, '.', ',') || ' % über 65, im Mittel ' || replace(round(alter_mean, 1)::VARCHAR, '.', ',') || ' Jahre, ' ||
         replace(round(je_100k, 1)::VARCHAR, '.', ',') || ' Hausärzte je 100.000 Einwohner' ||
         CASE WHEN n_pb_u90 > 0 THEN '; ' || n_pb_u90 || ' Planungsbereich' || CASE WHEN n_pb_u90 > 1 THEN 'e' ELSE '' END || ' unter 90 %' ELSE '' END ::LABEL,
       'Hausärzte über 65 je Kreis, ' || getvariable('ha_kr_y') || ': von ' || (SELECT replace(round(min(ueber65_pct), 1)::VARCHAR, '.', ',') FROM hkr) || ' % (' || (SELECT arg_min(name, ueber65_pct) FROM hkr) || ') bis ' ||
         (SELECT replace(round(max(ueber65_pct), 1)::VARCHAR, '.', ',') FROM hkr) || ' % (' || (SELECT arg_max(name, ueber65_pct) FROM hkr) || ')' ::TITLE,
       'Anteil der Hausärzte (Personen, angestellte eingeschlossen) über 65 Jahre je Kreis am 31.12.' || getvariable('ha_kr_y') || ', nach dem Ort der Hauptpraxis. Feiner als je Kreis und für 60 Jahre und älter veröffentlicht die KBV keine regionalen Altersangaben. Kreise und Planungsbereiche decken sich nicht; deshalb eine eigene Karte, im Hinweis die Zahl der Planungsbereiche unter 90 %, die zu mindestens 90 % im Kreis liegen. Quelle: KBV-Gesundheitsdaten, Regionale Verteilung der Ärzte (Bundesarztregister). Karte: © BKG (VG2500), dl-de/by-2-0.'::INFO
FROM hkr ORDER BY ueber65_pct DESC;

SELECT 6::COL; SELECT 480::HEIGHT;
SELECT land ::XAXIS, 'none'::HOVER_FOCUS, round(je_100k, 1) ::BARCHART, 1::FLIP,
       replace(format('{:,}', round(frei)::INT), ',', '.') AS "Zulassungen" ::TOOLTIP, round(pb_u100)::INT || ' von ' || round(pb)::INT AS "Bereiche unter 100 %" ::TOOLTIP,
       '{y} je 100.000 Einwohner ({Zulassungen} freie Zulassungen; Planungsbereiche unter 100 %: {Bereiche unter 100 %})'::TOOLTIP_FORMAT,
       'Freie Hausarztzulassungen je 100.000 Einwohner, Ende ' || getvariable('ha_kr_y') || ': ' || (SELECT arg_max(land, je_100k) FROM hreg) || ' ' || (SELECT replace(round(max(je_100k), 1)::VARCHAR, '.', ',') FROM hreg) || ', ' ||
         (SELECT arg_min(land, je_100k) FROM hreg) || ' ' || (SELECT replace(round(min(je_100k), 1)::VARCHAR, '.', ',') FROM hreg) ::TITLE,
       'Freie Hausarztzulassungen = Niederlassungsmöglichkeiten nach der Bedarfsplanung, bis die Region als überversorgt gilt (110 %), Summe je Land (Nordrhein-Westfalen: KV Nordrhein und Westfalen-Lippe), je 100.000 Einwohner. Eine Obergrenze für zusätzliche Hausärzte, nicht die Zahl der fehlenden: Auch Bereiche mit einem Versorgungsgrad über 100 % haben freie Zulassungen. Quelle: KBV-Gesundheitsdaten (Bedarfsplanungsumfrage der KVen); Einwohner: AG GGRdL; eigene Berechnung.'::INFO
FROM hreg ORDER BY je_100k DESC;

-- Patienten je Hausarzt im Quartal: Bund je Quartal, KV-Regionen im letzten vollen Jahr
SELECT 6::COL; SELECT 380::HEIGHT;
SELECT quarter_end ::XAXIS, 'none'::HOVER_FOCUS, '%Y'::XFORMAT, q || '. Quartal ' || year AS "Quartal" ::TOOLTIP, s ::CATEGORY, round(v) ::LINECHART, 'top'::LEGEND, 'none'::POINTS,
       'je volle Stelle:#c03a62; je Kopf:#127a72'::COLORS, '{series}, {Quartal}: {y} Patienten'::TOOLTIP_FORMAT, 'Patienten im Quartal'::YTITLE,
       'Patienten je volle Hausarztstelle im Quartal: ' || (SELECT round(sum(faelle) / avg(aerzte_tu) / 4)::INT FROM ha_h WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_y0')) || ' (' || getvariable('ha_y0') || ') → ' ||
         (SELECT round(sum(faelle) / avg(aerzte_tu) / 4)::INT FROM ha_h WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) || ' (' || getvariable('ha_full') || ', Mittel der Quartale)' ::TITLE,
       'Patienten = Behandlungsfälle der Hausärzte (Allgemeinmedizin, hausärztliche Internisten) im Quartal: eine Patientin oder ein Patient in einer Praxis in einem Quartal, gleich wie oft sie kommt (zulasten derselben Krankenkasse); wer im selben Quartal zwei Hausarztpraxen aufsucht, zählt doppelt. Wie viele verschiedene Menschen im Jahr zum Hausarzt gehen, ist bundesweit nicht veröffentlicht. ' ||
         'Je volle Stelle: Fälle / Ärzte nach Teilnahmeumfang (voller Versorgungsauftrag = 1, dreiviertel 0,75, hälftig 0,5, viertel 0,25); je Kopf: Fälle / Ärzte. Jedes Quartal einzeln (das vierte liegt meist höher, 2020 weniger Besuche durch die Pandemie); der Titel nennt das Mittel der vier Quartale (eigene Berechnung). Nur über die KV abgerechnete Fälle, ohne die Patienten der hausarztzentrierten Versorgung (§ 73b SGB V), die nur über den Hausarztvertrag abgerechnet werden. ' || getvariable('ha_kbv_src') ::INFO
FROM ha_h, LATERAL (VALUES ('je volle Stelle', faelle / aerzte_tu), ('je Kopf', faelle / aerzte)) t(s, v)
WHERE gruppe = 'hausaerzte'
ORDER BY quarter_end, s;

SELECT 6::COL; SELECT 380::HEIGHT;
SELECT kv_de ::XAXIS, 'none'::HOVER_FOCUS, round(je_vza) ::BARCHART, 1::FLIP,
       CASE WHEN bund THEN 'Deutschland' WHEN kv_de IN ('Baden-Württemberg', 'Bayern') THEN 'viele Patienten in Hausarztverträgen' ELSE 'KV-Region' END ::CATEGORY,
       'KV-Region:#127a72; viele Patienten in Hausarztverträgen:#9fd6cf; Deutschland:#111827'::COLORS, 'bottom'::LEGEND,
       round(je_kopf)::INT::VARCHAR AS "je Kopf" ::TOOLTIP, replace(format('{:,}', round(vza)::INT), ',', '.') AS "volle Stellen" ::TOOLTIP,
       '{y} Patienten im Quartal je volle Stelle ({je Kopf} je Kopf; {volle Stellen} volle Stellen)'::TOOLTIP_FORMAT,
       'Patienten je volle Hausarztstelle im Quartal nach KV, ' || getvariable('ha_full') || ': ' ||
         (SELECT replace(format('{:,}', round(min(je_vza))::INT), ',', '.') || ' (' || arg_min(kv_de, je_vza) || ') bis ' || replace(format('{:,}', round(max(je_vza))::INT), ',', '.') || ' (' || arg_max(kv_de, je_vza) || ')' FROM hakv WHERE NOT bund) ::TITLE,
       'Behandlungsfälle der Hausärzte je Arzt nach Teilnahmeumfang (volle Stelle) im Quartal, Mittel der vier Quartale ' || getvariable('ha_full') || ' (eigene Berechnung), je Kassenärztlicher Vereinigung (Nordrhein-Westfalen hat zwei: Nordrhein und Westfalen-Lippe). Ein Behandlungsfall ist eine Patientin oder ein Patient in einer Praxis in einem Quartal; wer zwei Hausarztpraxen aufsucht, zählt doppelt. ' ||
         'Nur über die KV abgerechnete Fälle: Patienten der hausarztzentrierten Versorgung (§ 73b SGB V) fehlen, soweit sie nur über den Hausarztvertrag abgerechnet werden, vor allem in Baden-Württemberg und Bayern; dort ist der Wert zu niedrig. Ärzte, die in zwei KVs abrechnen, zählen in beiden (die Köpfe der KVs ergeben bis zu 0,3 % mehr als der Bund). ' || getvariable('ha_kbv_src') ::INFO
FROM hakv ORDER BY je_vza DESC;

SELECT 12::COL;
SELECT '- **Hausärzte** heißen hier, wie in der Bedarfsplanung, Allgemeinmediziner, praktische Ärzte und hausärztlich tätige Internisten. Kinder- und Jugendärzte gehören nach § 73 SGB V auch zur hausärztlichen Versorgung; der KBV-Honorarbericht und das Bundesarztregister weisen sie getrennt aus, hier nur in der Kurve je 100 000 Einwohner.
- **Drei Geldgrößen, drei Abgrenzungen.** *KBV-Honorar* (' || replace(round((SELECT v FROM hay WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) / 1e9, 1)::VARCHAR, '.', ',') || ' Mrd. € im Jahr ' || getvariable('ha_full') || getvariable('in_p') || '): was die Kassenärztlichen Vereinigungen den Hausärzten für GKV-Patienten auszahlen. *Hausarztzentrierte Versorgung* (KJ1, § 73b): zusätzlich, direkt von den Kassen. *Kostenstruktur* (Destatis): Einnahmen einer Praxis aus allen Quellen, auch Privatpatienten. Auf anderen Seiten stehen größere Summen: die GKV-Ausgaben für **Ärzte (ambulant)** (Tab „GKV nach Bereichen“: alle Fachgruppen, Psychotherapie, Dialyse-Sachkosten, Selektivverträge) und die **Arztpraxen** der Gesundheitsausgabenrechnung (Geldflüsse: alle Ausgabenträger, auch private Haushalte und PKV).
- **Entbudgetierung.** Seit dem 1. Oktober 2025 werden die hausärztlichen Leistungen (EBM-Kapitel 3 und Hausbesuche) ohne Mengenbegrenzung zu den Preisen der Euro-Gebührenordnung bezahlt (Gesundheitsversorgungsstärkungsgesetz, § 87a Abs. 3c SGB V). Die KBV-Daten enden mit dem ' || getvariable('ha_n') || '. Quartal ' || getvariable('ha_y') || ', zeigen die Wirkung also noch nicht; im Jahr ' || getvariable('ha_full') || ' lag die Auszahlungsquote der Hausärzte bei rund ' ||
         (SELECT round(aq)::INT FROM hay WHERE gruppe = 'hausaerzte' AND year = getvariable('ha_full')) || ' %.
- **Freie Hausarztzulassungen und Versorgungsgrad.** Freie Zulassungen sind Niederlassungsmöglichkeiten nach der Bedarfsplanung, bis die Region als überversorgt gilt (110 %): eine Obergrenze für zusätzliche Hausärzte, nicht die Zahl der fehlenden. Wo Hausärzte fehlen, zeigt der Versorgungsgrad (unter 75 %: Schwelle zur Unterversorgung, die der Landesausschuss förmlich feststellt).
- **Nicht enthalten:** Honorare aus der Behandlung von Privatpatienten (nur in der Kostenstruktur), das Zi-Praxis-Panel (nur Kostensätze, über die KBV zitiert).
- **Die Geschichte dazu:** [Wer wird mein Hausarzt? Warum Praxen keine neuen Patienten aufnehmen →](/gesundheitsausgaben-deutschland/hausaerzte/) – Arztzeit, Ruhestand und Nachwuchs, ein Szenario bis 2035 und was helfen könnte.'::MARKDOWN,
       'caution: Was hier „Hausärzte“ und „Honorar“ heißt'::MARKDOWN_TONE;


-- ================================================================ Federal budget
SELECT 'Bundeshaushalt'::TAB;


SELECT 7::COL; SELECT 380::HEIGHT;
SELECT year || ' ' || status || CASE WHEN getvariable('preis_real') AND proj THEN '*' ELSE '' END ::XAXIS, 'none'::HOVER_FOCUS,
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
GROUP BY year, status, kind, proj ORDER BY year, CASE status WHEN 'Soll' THEN 1 WHEN 'Ist' THEN 2 ELSE 3 END, 3;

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
