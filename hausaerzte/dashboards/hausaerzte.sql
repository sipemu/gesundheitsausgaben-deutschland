-- @title Wer wird mein Hausarzt? Warum Praxen keine neuen Patienten aufnehmen
-- @nav Hausärzte
-- @order 0
-- @group Gesundheitsausgaben Deutschland
-- @tags Gesundheit, Hausärzte, Allgemeinmedizin, Versorgung, Nachwuchs, Szenario, Geschichte
-- @description Elf Kapitel: warum es schwerer wird, einen Hausarzt zu finden, und was bis 2035 helfen könnte – mit Szenario und Hebeln.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- A guided sequence (::GUIDE_STEP, Next/Back, ?v.kapitel=n) like geschichte/geschichte.sql: one step per
-- chapter, a short text and one or two charts. Every number is computed here from data/v1, none is typed in;
-- cited figures (surveys, open seats, evidence on the options) come from pipeline/hausaerzte/*.csv through
-- pipeline/build_hausaerzte_story.sql (hag_*), each with its source. The scenario and its levers are computed
-- there (docs/methoden.md, Abschnitt 10). Links '/d/<id>' point into the main site: on the static site
-- scripts/build-site.sh points them at /gesundheitsausgaben-deutschland/d/<id>.
--
-- Every CREATE and every SET VARIABLE that reads a table comes before the first ::GUIDE_STEP: the browser
-- runs a step's CREATEs only when it opens, but the SET VARIABLEs at load.

-- @lint_allow design/too-many-panels   (a guided sequence: one chapter at a time)
SELECT 'de-DE'::LOCALE;   -- Deutsch mit EUR
SELECT 'Wer wird mein Hausarzt? Warum Praxen keine neuen Patienten aufnehmen'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');
-- @materialize
CREATE OR REPLACE TEMP TABLE fte AS FROM read_parquet(getvariable('root') || '/hag_fte.parquet');
CREATE OR REPLACE TEMP TABLE par AS FROM read_parquet(getvariable('root') || '/hag_params.parquet');
CREATE OR REPLACE TEMP TABLE nw AS FROM read_parquet(getvariable('root') || '/hag_nachwuchs.parquet');
CREATE OR REPLACE TEMP TABLE dem AS FROM read_parquet(getvariable('root') || '/hag_demand.parquet');
CREATE OR REPLACE TEMP TABLE agew AS FROM read_parquet(getvariable('root') || '/hag_agew.parquet');
CREATE OR REPLACE TEMP TABLE sc AS FROM read_parquet(getvariable('root') || '/hag_scenario.parquet');
CREATE OR REPLACE TEMP TABLE coh AS FROM read_parquet(getvariable('root') || '/hag_cohort.parquet');
CREATE OR REPLACE TEMP TABLE lev AS FROM read_parquet(getvariable('root') || '/hag_levers.parquet');
CREATE OR REPLACE TEMP TABLE sv AS FROM read_parquet(getvariable('root') || '/hag_survey.parquet');
CREATE OR REPLACE TEMP TABLE reg AS FROM read_parquet(getvariable('root') || '/hag_regional.parquet');
CREATE OR REPLACE TEMP TABLE regb AS FROM read_parquet(getvariable('root') || '/hag_regional_bund.parquet');
CREATE OR REPLACE TEMP TABLE ev AS SELECT key, try_cast(value AS DOUBLE) AS v, year FROM read_parquet(getvariable('root') || '/hag_evidence.parquet');
CREATE OR REPLACE TEMP TABLE opts AS FROM read_parquet(getvariable('root') || '/hag_options.parquet');
CREATE OR REPLACE TEMP TABLE intl AS FROM read_parquet(getvariable('root') || '/hag_intl.parquet');
CREATE OR REPLACE TEMP TABLE haa AS FROM read_parquet(getvariable('root') || '/ha_aerzte.parquet') WHERE gruppe = 'hausaerzte';
CREATE OR REPLACE TEMP TABLE hon AS FROM read_parquet(getvariable('root') || '/ha_honorar.parquet');
CREATE OR REPLACE TEMP TABLE kost AS FROM read_parquet(getvariable('root') || '/ha_kosten.parquet') WHERE fach = 'allgemeinmedizin' AND kind = 'summe';
CREATE OR REPLACE TEMP VIEW cpi AS SELECT year, index_2020 FROM read_parquet(getvariable('root') || '/cpi.parquet') WHERE coicop = 'ALL';
-- 5 Regional: 985 hausärztliche Planungsbereiche (Versorgungsgrad, WKT) und Hausärzte je Kreis (Alter), jüngster Stand
CREATE OR REPLACE TEMP TABLE pb AS FROM read_parquet(getvariable('root') || '/hag_pb.parquet');
CREATE OR REPLACE TEMP TABLE kr AS FROM read_parquet(getvariable('root') || '/hag_kreis.parquet')
WHERE typ = 'kreis' AND year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/hag_kreis.parquet'));

SET VARIABLE y0 = (SELECT value::INT FROM par WHERE key = 'y0');
SET VARIABLE y1 = (SELECT value::INT FROM par WHERE key = 'y1');
SET VARIABLE b0 = (SELECT min(year) FROM fte);
SET VARIABLE cal_from = (SELECT value::INT FROM par WHERE key = 'cal_from');
SET VARIABLE heads0 = (SELECT heads FROM fte WHERE year = getvariable('b0'));
SET VARIABLE heads1 = (SELECT heads FROM fte WHERE year = getvariable('y0'));
SET VARIABLE fte_b0 = (SELECT fte FROM fte WHERE year = getvariable('b0'));
SET VARIABLE fte_y0 = (SELECT fte FROM fte WHERE year = getvariable('y0'));
-- the last full year of the KBV Honorarbericht (four quarters)
SET VARIABLE hy = (SELECT max(year) FROM (SELECT year FROM hon WHERE gruppe = 'hausaerzte' GROUP BY year HAVING count(*) = 4));
SET VARIABLE hy0 = (SELECT min(year) FROM hon);
-- Kostenstruktur: first and last year
SET VARIABLE ky0 = (SELECT min(year) FROM kost);
SET VARIABLE ky1 = (SELECT max(year) FROM kost);
-- Befragung: erstes und letztes Jahr der Frage nach Hausärzten am Wohnort; freie Zulassungen: jüngster Stichtag
SET VARIABLE sv0 = (SELECT min(year) FROM sv WHERE measure = 'zu_wenig_hausaerzte_wohnort');
SET VARIABLE sv1 = (SELECT max(year) FROM sv WHERE measure = 'zu_wenig_hausaerzte_wohnort');
SET VARIABLE sw0 = (SELECT min(year) FROM sv WHERE measure = 'ha_termin_keine_wartezeit');
SET VARIABLE sw1 = (SELECT max(year) FROM sv WHERE measure = 'ha_termin_keine_wartezeit');
SET VARIABLE ry = (SELECT max(year) FROM reg WHERE measure = 'offene_sitze');
-- freie Hausarztzulassungen (Niederlassungsmöglichkeiten, Messgröße offene_sitze) bundesweit: die Reihe der KBV-Auswertung
-- im Bundestag (BT-Drs. 21/1315), ohne den Wert einer anderen Quelle
SET VARIABLE rb0 = (SELECT min(year(stand)) FROM regb WHERE measure = 'offene_sitze_hausaerzte' AND source_url LIKE '%bundestag%');
SET VARIABLE rb1 = (SELECT max(year(stand)) FROM regb WHERE measure = 'offene_sitze_hausaerzte' AND source_url LIKE '%bundestag%');
-- OECD: the latest year with values for at least 25 members
SET VARIABLE iy = (SELECT max(year) FROM (SELECT year, count(*) n FROM intl GROUP BY year) WHERE n >= 25);

-- ---------------------------------------------------------------- 5 Regional: Planungsbereiche nach Versorgungsgrad, Alter der Hausärzte je Kreis
-- „alt“: mindestens jeder fünfte Hausarzt im Kreis ist über 65 (KBV veröffentlicht regional nur den Anteil über 65, nicht 60+).
-- Ein Planungsbereich bekommt den Wert eines Kreises nur, wenn ≥ 90 % seiner Einwohner darin leben (hag_pb.k_ueber65_pct).
SET VARIABLE alt = 20;
SET VARIABLE pb_n = (SELECT count(*) FROM pb);
SET VARIABLE pb_u100 = (SELECT count(*) FROM pb WHERE vg < 100);
SET VARIABLE pb_u90 = (SELECT count(*) FROM pb WHERE vg < 90);
SET VARIABLE pb_u75 = (SELECT count(*) FROM pb WHERE vg < 75);
SET VARIABLE pb_uv = (SELECT count(*) FROM pb WHERE uv);
SET VARIABLE pb_duv = (SELECT count(*) FROM pb WHERE duv);
SET VARIABLE pb_ew_u90 = (SELECT sum(ew) FROM pb WHERE vg < 90);
SET VARIABLE pb_risk = (SELECT count(*) FROM pb WHERE vg < 90 AND k_ueber65_pct >= getvariable('alt'));
SET VARIABLE pb_risk_ew = (SELECT sum(ew) FROM pb WHERE vg < 90 AND k_ueber65_pct >= getvariable('alt'));
SET VARIABLE pb_risk_top = (SELECT string_agg(pb || ' (' || round(vg)::INT || ' %, ' || krs_name || ')', ', ' ORDER BY vg)
                            FROM (FROM pb WHERE vg < 90 AND k_ueber65_pct >= getvariable('alt') ORDER BY vg LIMIT 3));
SET VARIABLE kr_alt = (SELECT count(*) FROM kr WHERE ueber65_pct >= getvariable('alt'));
SET VARIABLE ha65 = (SELECT 100 * max(value) FILTER (WHERE measure = 'alter_ueber65') / sum(value) FILTER (WHERE measure LIKE 'alter%') FROM haa WHERE year = (SELECT max(year) FROM haa));
SET VARIABLE ha60 = (SELECT 100 * sum(value) FILTER (WHERE measure IN ('alter_60_65', 'alter_ueber65')) / sum(value) FILTER (WHERE measure LIKE 'alter%') FROM haa WHERE year = (SELECT max(year) FROM haa));

-- ---------------------------------------------------------------- 3 Ruhestand und Nachwuchs: Altersgruppen y0 und, im Szenario, y1
CREATE OR REPLACE TEMP VIEW agegrp AS
WITH a AS (
  SELECT year, value,
         CASE WHEN measure IN ('alter_bis34', 'alter_35_39') THEN 'unter 40' WHEN measure = 'alter_40_49' THEN '40–49' WHEN measure = 'alter_50_59' THEN '50–59'
              WHEN measure = 'alter_60_65' THEN '60–65' ELSE 'über 65' END AS ag,
         CASE WHEN measure IN ('alter_bis34', 'alter_35_39') THEN 1 WHEN measure = 'alter_40_49' THEN 2 WHEN measure = 'alter_50_59' THEN 3 WHEN measure = 'alter_60_65' THEN 4 ELSE 5 END AS o
  FROM haa WHERE measure LIKE 'alter%')
SELECT year, ag, o, sum(value) AS n FROM a GROUP BY ALL;

-- ---------------------------------------------------------------- 6 Geld: Jahressummen des Honorars, nominal und in Preisen von y(hy0)
CREATE OR REPLACE TEMP VIEW honj AS
SELECT h.year, h.gruppe, sum(h.honorar_eur) AS eur, sum(h.honorar_eur) * (SELECT index_2020 FROM cpi WHERE year = getvariable('hy0')) / c.index_2020 AS eur_real,
       avg(h.auszahlungsquote_pct) AS aq
FROM hon h JOIN cpi c USING (year) WHERE h.gruppe IN ('hausaerzte', 'fachaerzte') AND h.year <= getvariable('hy') GROUP BY h.year, h.gruppe, c.index_2020;

-- ---------------------------------------------------------------- 2 Patienten je Arzt: Behandlungsfälle je Quartal (Mittel der vier Quartale eines Jahres)
-- je volle Stelle = Fälle des Jahres / mittlere Ärzte nach Teilnahmeumfang / 4 (= par.patienten_je_vza im letzten vollen Jahr, Kapitel 8)
CREATE OR REPLACE TEMP VIEW patj AS
SELECT year, sum(faelle) / avg(aerzte_tu) / 4 AS je_vza, sum(faelle) / avg(aerzte) / 4 AS je_kopf, sum(faelle) / 4 AS faelle_q
FROM hon WHERE gruppe = 'hausaerzte' GROUP BY year HAVING count(*) = 4;
SET VARIABLE pv0 = (SELECT round(je_vza) FROM patj WHERE year = getvariable('hy0'));
SET VARIABLE pv1 = (SELECT round(je_vza) FROM patj WHERE year = getvariable('hy'));
-- je KV-Region im Jahr hy (Honorarbericht je KV; KV Nordrhein und Westfalen-Lippe getrennt)
CREATE OR REPLACE TEMP TABLE hkv AS
SELECT kv_de, kv = 'Bund' AS bund, sum(faelle) / avg(aerzte_tu) / 4 AS je_vza, sum(faelle) / avg(aerzte) / 4 AS je_kopf, avg(aerzte_tu) AS vza
FROM read_parquet(getvariable('root') || '/ha_honorar_kv.parquet')
WHERE gruppe = 'hausaerzte' AND year = getvariable('hy') GROUP BY kv_de, kv;

-- ---------------------------------------------------------------- 7 OECD: das Jahr iy, alle Ärzte je 1 000 = GP je 1 000 / Anteil der GP an allen Ärzten
CREATE OR REPLACE TEMP VIEW oe AS
SELECT iso3, country, gp_per_1000, gp_pct_physicians, gp_per_1000 / (gp_pct_physicians / 100) AS phys_per_1000
FROM intl WHERE year = getvariable('iy') AND gp_pct_physicians > 0;
SET VARIABLE oe_n = (SELECT count(*) FROM oe);
SET VARIABLE oe_rank = (SELECT count(*) + 1 FROM oe o, oe d WHERE d.iso3 = 'DEU' AND o.gp_per_1000 > d.gp_per_1000);
SET VARIABLE oe_rank_pct = (SELECT count(*) + 1 FROM oe o, oe d WHERE d.iso3 = 'DEU' AND o.gp_pct_physicians > d.gp_pct_physicians);
SET VARIABLE oe_rank_phys = (SELECT count(*) + 1 FROM oe o, oe d WHERE d.iso3 = 'DEU' AND o.phys_per_1000 > d.phys_per_1000);

-- ---------------------------------------------------------------- 8 Szenario, Grundeinstellung (die Standardstufe jedes Hebels, hebel.csv)
SET VARIABLE d_ruhe = (SELECT option FROM lev WHERE lever = 'ruhestand' AND is_default);
SET VARIABLE d_wb = (SELECT option FROM lev WHERE lever = 'weiterbildung' AND is_default);
SET VARIABLE d_del = (SELECT option FROM lev WHERE lever = 'delegation' AND is_default);
SET VARIABLE d_bur = (SELECT option FROM lev WHERE lever = 'buerokratie' AND is_default);
CREATE OR REPLACE TEMP VIEW base AS
SELECT * FROM sc WHERE ruhestand = getvariable('d_ruhe') AND weiterbildung = getvariable('d_wb') AND delegation = getvariable('d_del') AND buerokratie = getvariable('d_bur');
-- 10 Optionen: die Wirkung der in optionen.csv genannten Stufe eines Hebels allein, im Jahr y1
CREATE OR REPLACE TEMP VIEW optfx AS
SELECT o.*, s.fte_eff - b.fte_eff AS fx, (s.fte_eff - b.fte_eff) * (SELECT value FROM par WHERE key = 'patienten_je_vza') AS fx_pat
FROM opts o
LEFT JOIN sc s ON o.lever IS NOT NULL AND s.year = getvariable('y1')
  AND s.ruhestand = CASE WHEN o.lever = 'ruhestand' THEN o.stufe ELSE getvariable('d_ruhe') END
  AND s.weiterbildung = CASE WHEN o.lever = 'weiterbildung' THEN o.stufe ELSE getvariable('d_wb') END
  AND s.delegation = CASE WHEN o.lever = 'delegation' THEN o.stufe ELSE getvariable('d_del') END
  AND s.buerokratie = CASE WHEN o.lever = 'buerokratie' THEN o.stufe ELSE getvariable('d_bur') END
LEFT JOIN base b ON b.year = getvariable('y1');
-- 9 die gewählten Hebel (Schalter im Kapitel; vor der ersten Wahl die Standardstufen)
CREATE OR REPLACE TEMP VIEW sel AS
SELECT * FROM sc WHERE ruhestand = coalesce(getvariable('h_ruhe'), getvariable('d_ruhe')) AND weiterbildung = coalesce(getvariable('h_wb'), getvariable('d_wb'))
                   AND delegation = coalesce(getvariable('h_del'), getvariable('d_del')) AND buerokratie = coalesce(getvariable('h_bur'), getvariable('d_bur'));
-- Wirkung jedes Hebels allein (die übrigen auf Standard) und zusammen, im Jahr y1, in vollen Stellen
CREATE OR REPLACE TEMP VIEW eff AS
WITH b AS (SELECT fte_eff FROM base WHERE year = getvariable('y1'))
SELECT 1 AS i, 'Ruhestand' AS hebel, coalesce(getvariable('h_ruhe'), getvariable('d_ruhe')) AS stufe, s.fte_eff - b.fte_eff AS v FROM sc s, b
WHERE s.year = getvariable('y1') AND s.ruhestand = coalesce(getvariable('h_ruhe'), getvariable('d_ruhe')) AND s.weiterbildung = getvariable('d_wb') AND s.delegation = getvariable('d_del') AND s.buerokratie = getvariable('d_bur')
UNION ALL
SELECT 2, 'Weiterbildung', coalesce(getvariable('h_wb'), getvariable('d_wb')), s.fte_eff - b.fte_eff FROM sc s, b
WHERE s.year = getvariable('y1') AND s.ruhestand = getvariable('d_ruhe') AND s.weiterbildung = coalesce(getvariable('h_wb'), getvariable('d_wb')) AND s.delegation = getvariable('d_del') AND s.buerokratie = getvariable('d_bur')
UNION ALL
SELECT 3, 'Delegation', coalesce(getvariable('h_del'), getvariable('d_del')), s.fte_eff - b.fte_eff FROM sc s, b
WHERE s.year = getvariable('y1') AND s.ruhestand = getvariable('d_ruhe') AND s.weiterbildung = getvariable('d_wb') AND s.delegation = coalesce(getvariable('h_del'), getvariable('d_del')) AND s.buerokratie = getvariable('d_bur')
UNION ALL
SELECT 4, 'Bürokratie', coalesce(getvariable('h_bur'), getvariable('d_bur')), s.fte_eff - b.fte_eff FROM sc s, b
WHERE s.year = getvariable('y1') AND s.ruhestand = getvariable('d_ruhe') AND s.weiterbildung = getvariable('d_wb') AND s.delegation = getvariable('d_del') AND s.buerokratie = coalesce(getvariable('h_bur'), getvariable('d_bur'))
UNION ALL
SELECT 5, 'Zusammen', NULL, s.fte_eff - b.fte_eff FROM sel s, b WHERE s.year = getvariable('y1')
UNION ALL
SELECT 6, 'Lücke ohne Hebel', NULL, gap FROM base WHERE year = getvariable('y1');
SET VARIABLE gap1 = (SELECT gap FROM base WHERE year = getvariable('y1'));
SET VARIABLE gap1_pat = (SELECT gap_patients FROM base WHERE year = getvariable('y1'));
SET VARIABLE gap1_pct = (SELECT 100 * gap / demand FROM base WHERE year = getvariable('y1'));



-- ================================================================ 1
SELECT 'Der Befund' AS kapitel ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Wer eine neue Hausarztpraxis sucht, hört immer öfter: „Wir nehmen keine neuen Patienten auf.“ In der Versichertenbefragung der KBV sagten ' || getvariable('sv0') || ' ' ||
       (SELECT round(value)::INT FROM sv WHERE measure = 'zu_wenig_hausaerzte_wohnort' AND year = getvariable('sv0')) || ' % der Befragten, an ihrem Wohnort gebe es zu wenig Hausärzte, ' || getvariable('sv1') || ' **' ||
       (SELECT round(value)::INT FROM sv WHERE measure = 'zu_wenig_hausaerzte_wohnort' AND year = getvariable('sv1')) || ' %**; selbst Probleme bei der Hausarztsuche hatten ' ||
       (SELECT round(value)::INT || ' % aller Befragten (' || year || ')' FROM sv WHERE measure = 'probleme_hausarzt_finden_alle' AND year = (SELECT min(year) FROM sv WHERE measure = 'probleme_hausarzt_finden_alle')) || ' und ' ||
       (SELECT round(value)::INT || ' % (' || year || ')' FROM sv WHERE measure = 'probleme_hausarzt_finden_alle' AND year = (SELECT max(year) FROM sv WHERE measure = 'probleme_hausarzt_finden_alle')) ||
       '. Ohne Wartezeit bekamen beim letzten Hausarztbesuch ' || (SELECT round(value)::INT FROM sv WHERE measure = 'ha_termin_keine_wartezeit' AND year = getvariable('sw0')) || ' % (' || getvariable('sw0') || ') und ' ||
       (SELECT round(value)::INT FROM sv WHERE measure = 'ha_termin_keine_wartezeit' AND year = getvariable('sw1')) || ' % (' || getvariable('sw1') || ') einen Termin; neuere Befragungen hat die KBV nicht veröffentlicht. Die Terminservicestellen (116117) vermittelten ' ||
       (SELECT max(year) FROM sv WHERE measure = 'tss_hausaerzte') || ' rund ' || (SELECT replace(format('{:,}', (round(value / 1000) * 1000)::INT), ',', '.') FROM sv WHERE measure = 'tss_hausaerzte' AND year = (SELECT max(year) FROM sv WHERE measure = 'tss_hausaerzte')) ||
       ' Hausarzttermine (' || (SELECT min(year) FROM sv WHERE measure = 'tss_hausaerzte' AND value > 0) || ': ' || (SELECT replace(format('{:,}', value::INT), ',', '.') FROM sv WHERE measure = 'tss_hausaerzte' AND year = (SELECT min(year) FROM sv WHERE measure = 'tss_hausaerzte' AND value > 0)) ||
       '; der Anstieg folgt vor allem dem Ausbau der Servicestellen nach dem Terminservice- und Versorgungsgesetz 2019). Ende ' || getvariable('rb1') || ' gab es **' ||
       (SELECT replace(format('{:,}', round(value)::INT), ',', '.') FROM regb WHERE measure = 'offene_sitze_hausaerzte' AND year(stand) = getvariable('rb1')) || ' freie Hausarztzulassungen**: Niederlassungsmöglichkeiten nach der Bedarfsplanung, bis die Region als überversorgt gilt (110 %). Diese Geschichte fragt in elf Kapiteln, warum, und was helfen könnte (weiter mit **Next**; ein Klick auf ein Diagramm führt tiefer). Die Zahlen sind aus den Quellen berechnet, das Szenario ist selbst gerechnet. [← Zu den Dashboards](/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte) · [Die andere Geschichte: Mehr als Alterung](/gesundheitsausgaben-deutschland/geschichte/)'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, measure_de ::CATEGORY, round(value) ::LINECHART, 'percent'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, '{series}: {y} %'::TOOLTIP_FORMAT,
       'zu wenig Hausärzte am Wohnort:#c03a62; selbst Probleme bei der Hausarztsuche:#c27a1a; Hausarzttermin ohne Wartezeit:#127a72'::COLORS, 'top'::LEGEND,
       '„Zu wenig Hausärzte am Wohnort“: ' || (SELECT round(value)::INT FROM sv WHERE measure = 'zu_wenig_hausaerzte_wohnort' AND year = getvariable('sv0')) || ' % (' || getvariable('sv0') || ') → ' ||
         (SELECT round(value)::INT FROM sv WHERE measure = 'zu_wenig_hausaerzte_wohnort' AND year = getvariable('sv1')) || ' % (' || getvariable('sv1') || ')' ::TITLE,
       'KBV-Versichertenbefragung (Forschungsgruppe Wahlen, telefonisch, rund 6.000 Befragte von 18 bis 79 Jahren). „Wie ist das dort, wo Sie wohnen, gibt es da genügend Hausärzte oder zu wenig Hausärzte?“ (alle Befragten); „Und hatten Sie persönlich deshalb schon einmal Probleme, einen geeigneten Hausarzt zu finden?“ (in % aller Befragten); „Wie lange hat es gedauert, bis Sie für Ihren letzten Praxisbesuch einen Termin bekommen haben?“ (Befragte, deren letzter Besuch beim Hausarzt war: keine Wartezeit; 2006 andere Basis). Die Fragen wurden nicht jedes Jahr gestellt; neuere Ergebnisse als ' || (SELECT max(year) FROM sv) || ' sind nicht veröffentlicht. Quelle: KBV, Versichertenbefragung, Berichtbände (Seiten in pipeline/hausaerzte/befragung.csv).'::INFO
FROM (SELECT year, value, CASE measure WHEN 'zu_wenig_hausaerzte_wohnort' THEN 'zu wenig Hausärzte am Wohnort' WHEN 'probleme_hausarzt_finden_alle' THEN 'selbst Probleme bei der Hausarztsuche'
                                       ELSE 'Hausarzttermin ohne Wartezeit' END AS measure_de
      FROM sv WHERE measure IN ('zu_wenig_hausaerzte_wohnort', 'probleme_hausarzt_finden_alle', 'ha_termin_keine_wartezeit'))
ORDER BY year, measure_de;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT year(stand)::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS, round(value) ::BARCHART, 'freie Zulassungen'::YTITLE, 'center'::DATALABELS,
       CASE WHEN source_url LIKE '%bundestag%' THEN 'KBV-Auswertung (Bundestag)' ELSE 'KBV-Gesundheitsdaten' END ::CATEGORY,
       'KBV-Auswertung (Bundestag):#127a72; KBV-Gesundheitsdaten:#9fd6cf'::COLORS, 'top'::LEGEND, '{y} freie Hausarztzulassungen am Jahresende'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       'Freie Hausarztzulassungen: ' || (SELECT replace(format('{:,}', round(value)::INT), ',', '.') FROM regb WHERE measure = 'offene_sitze_hausaerzte' AND year(stand) = getvariable('rb0')) || ' (' || getvariable('rb0') || ') → ' ||
         (SELECT replace(format('{:,}', round(value)::INT), ',', '.') FROM regb WHERE measure = 'offene_sitze_hausaerzte' AND year(stand) = getvariable('rb1')) || ' (' || getvariable('rb1') || ')' ::TITLE,
       'Freie Hausarztzulassungen = Niederlassungsmöglichkeiten nach der Bedarfsplanung am Jahresende (Summe der Kassenärztlichen Vereinigungen, in Versorgungsaufträgen; halbe und viertel möglich): so viele Hausärzte dürften sich noch niederlassen, bis ihr Planungsbereich als überversorgt gilt und gesperrt wird (Versorgungsgrad 110 %). Auch ein Bereich mit 100 % hat also noch freie Zulassungen; die Zahl ist eine Obergrenze, nicht die Zahl fehlender Ärzte (wo es knapp ist, zeigt der Versorgungsgrad, Kapitel 5). Bis ' || getvariable('rb1') || ': Auswertung der KBV in der Antwort der Bundesregierung (BT-Drs. 21/1315, S. 7); ' ||
         (SELECT max(year(stand)) FROM regb WHERE measure = 'offene_sitze_hausaerzte') || ': KBV-Gesundheitsdaten (Bedarfsplanungsumfrage der KVen), eine andere Auswertung: der Rückgang ist kein Trend. Die KBV spricht von „rund 5.000“ nicht besetzten Hausarztsitzen. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM regb WHERE measure = 'offene_sitze_hausaerzte' ORDER BY stand;



-- ================================================================ 2
SELECT 'Köpfe stabil, Arztzeit sinkt' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Die Zahl der Hausärztinnen und Hausärzte hat sich kaum verändert: ' || replace(format('{:,}', getvariable('heads0')::INT), ',', '.') || ' am Jahresende ' || getvariable('b0') || ', ' ||
       replace(format('{:,}', getvariable('heads1')::INT), ',', '.') || ' am Jahresende ' || getvariable('y0') || ', je 100.000 Einwohner ' ||
       (SELECT replace(round(heads_100k, 1)::VARCHAR, '.', ',') FROM fte WHERE year = getvariable('b0')) || ' und ' || (SELECT replace(round(heads_100k, 1)::VARCHAR, '.', ',') FROM fte WHERE year = getvariable('y0')) ||
       '. Verändert hat sich, wie viel sie arbeiten. Der Anteil der Angestellten stieg von ' || (SELECT round(angestellt_pct)::INT FROM fte WHERE year = getvariable('b0')) || ' auf ' ||
       (SELECT round(angestellt_pct)::INT FROM fte WHERE year = getvariable('y0')) || ' %, der Anteil in Teilzeit von ' || (SELECT round(teilzeit_pct)::INT FROM fte WHERE year = getvariable('b0')) || ' auf ' ||
       (SELECT round(teilzeit_pct)::INT FROM fte WHERE year = getvariable('y0')) || ' %. Rechnet man mit den Gewichten der Bedarfsplanung in volle Stellen um (Vollzeitäquivalente), sank die Arztzeit je 100.000 Einwohner um **' ||
       (SELECT round(100 * (1 - max(fte_100k) FILTER (WHERE year = getvariable('y0')) / max(fte_100k) FILTER (WHERE year = getvariable('b0'))))::INT FROM fte) || ' %**, von ' ||
       (SELECT replace(round(fte_100k, 1)::VARCHAR, '.', ',') FROM fte WHERE year = getvariable('b0')) || ' auf ' || (SELECT replace(round(fte_100k, 1)::VARCHAR, '.', ',') FROM fte WHERE year = getvariable('y0')) ||
       '. Eine volle Hausarztstelle behandelte ' || getvariable('hy') || ' im Mittel **' || getvariable('pv1')::INT || ' Patienten im Quartal** (Behandlungsfälle), ' || getvariable('hy0') || ' waren es ' || getvariable('pv0')::INT ||
       '. Die Zahl der Behandlungsfälle je Einwohner blieb etwa gleich (' || (SELECT CASE WHEN x >= 0 THEN '+' ELSE '−' END || abs(round(x))::INT FROM (SELECT 100 * (max(faelle_je_100k) FILTER (WHERE year = getvariable('hy')) / max(faelle_je_100k) FILTER (WHERE year = getvariable('b0')) - 1) AS x FROM fte)) || ' % von ' || getvariable('b0') || ' bis ' || getvariable('hy') ||
       '): Weniger Arztzeit verteilt sich auf ebenso viele Fälle.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 4::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'je 100.000 Einwohner'::YTITLE,
       'Köpfe:#127a72; Vollzeitäquivalente:#c03a62'::COLORS, 'top'::LEGEND, '{series}: {y} je 100.000 Einwohner'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       'Je 100.000 Einwohner: ' || (SELECT replace(round(heads_100k, 1)::VARCHAR, '.', ',') || ' Köpfe, ' || replace(round(fte_100k, 1)::VARCHAR, '.', ',') || ' volle Stellen (' || year || ')' FROM fte WHERE year = getvariable('y0')) ::TITLE,
       'Hausärztinnen und Hausärzte (hausärztliche Versorgung ohne Kinder- und Jugendmedizin, Bundesarztregister, 31.12.) je 100.000 Einwohner (Jahresdurchschnitt). Vollzeitäquivalente: Köpfe × Anteil der Arbeitszeit nach den Gewichten der Bedarfsplanung (voller Versorgungsauftrag oder Anstellung über 30 Wochenstunden = 1, dreiviertel oder 20–30 Stunden = 0,75, hälftig oder 10–20 Stunden = 0,5, bis 10 Stunden = 0,25; Tabelle 8 des Registers). Ein voller Versorgungsauftrag zählt 1, auch wenn die tatsächlichen Stunden davon abweichen. Quelle: KBV, Statistische Informationen aus dem Bundesarztregister; Destatis (Bevölkerung); eigene Berechnung. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM fte, LATERAL (VALUES ('Köpfe', heads_100k), ('Vollzeitäquivalente', fte_100k)) t(s, v)
ORDER BY year, s;

SELECT 4::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'Patienten im Quartal'::YTITLE,
       'je volle Stelle:#c03a62; je Kopf:#127a72'::COLORS, 'top'::LEGEND, '{series}: {y} Patienten im Quartal'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       'Je volle Stelle ' || getvariable('pv0')::INT || ' → ' || getvariable('pv1')::INT || ' Patienten im Quartal (' ||
         CASE WHEN getvariable('pv1') >= getvariable('pv0') THEN '+' ELSE '−' END || abs(round(100 * (getvariable('pv1') / getvariable('pv0') - 1)))::INT || ' %)' ::TITLE,
       'Patienten = Behandlungsfälle der Hausärzte (Allgemeinmedizin, hausärztliche Internisten) im Quartal, Mittel der vier Quartale eines Jahres (ohne ' || (SELECT max(year) FROM hon) || ', noch nicht alle Quartale veröffentlicht). Ein Behandlungsfall ist eine Patientin oder ein Patient in einer Praxis in einem Quartal, gleich wie oft sie kommt; wer im selben Quartal zwei Hausarztpraxen aufsucht (Vertretung, Wechsel), zählt doppelt. Wie viele verschiedene Menschen im Jahr zum Hausarzt gehen, ist bundesweit nicht veröffentlicht. ' ||
         'Je volle Stelle: Fälle / Ärzte nach Teilnahmeumfang des Honorarberichts (voller Versorgungsauftrag = 1, dreiviertel 0,75, hälftig 0,5, viertel 0,25), je Kopf: Fälle / Ärzte; beide nur zugelassene und angestellte Ärzte und ohne Patienten der hausarztzentrierten Versorgung (§ 73b SGB V, vor allem in Baden-Württemberg und Bayern), die nicht über die KV abgerechnet werden. ' ||
         'Die vollen Stellen sind hier die des Honorarberichts, nicht die des Bundesarztregisters (links). 2020 weniger Praxisbesuche (Pandemie), 2021–2022 mehr (Impfungen, Tests). Im Mittel der Quartale; das vierte Quartal liegt meist höher. Quelle: Abrechnungsstatistik der Kassenärztlichen Bundesvereinigung; Honorarbericht nach § 87c SGB V 1. Quartal 2013 bis 3. Quartal 2024; Stand September 2026; Jahresmittel eigene Berechnung. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM patj, LATERAL (VALUES ('je volle Stelle', je_vza), ('je Kopf', je_kopf)) t(s, v)
WHERE year <= getvariable('hy')
ORDER BY year, s;

SELECT 4::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'percent'::YFORMAT,
       'angestellt:#5fb3a9; in Teilzeit:#c27a1a; 60 Jahre und älter:#c03a62'::COLORS, 'top'::LEGEND, '{series}: {y} %'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       (SELECT round(angestellt_pct)::INT || ' % angestellt, ' || round(teilzeit_pct)::INT || ' % in Teilzeit, ' || round(ab60_pct)::INT || ' % 60 Jahre und älter (' || year || ')' FROM fte WHERE year = getvariable('y0')) ::TITLE,
       'Anteile an allen Hausärztinnen und Hausärzten am 31.12.: angestellt (in einer Praxis, einem MVZ oder einer anderen Einrichtung), in Teilzeit (hälftiger oder dreiviertel Versorgungsauftrag oder Anstellung bis 30 Wochenstunden; Anteil an den Ärzten mit Angabe zum Umfang) und 60 Jahre oder älter. Quelle: KBV, Bundesarztregister; eigene Berechnung. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM fte, LATERAL (VALUES ('angestellt', angestellt_pct), ('in Teilzeit', teilzeit_pct), ('60 Jahre und älter', ab60_pct)) t(s, v)
ORDER BY year, s;



-- ================================================================ 3
SELECT 'Die Ruhestandswelle und der Nachwuchs' ::GUIDE_STEP;

SELECT 12::COL;
SELECT (SELECT round(ab60_pct)::INT FROM fte WHERE year = getvariable('y0')) || ' % der Hausärztinnen und Hausärzte waren Ende ' || getvariable('y0') || ' 60 Jahre oder älter (' || (SELECT round(ab60_pct)::INT FROM fte WHERE year = getvariable('b0')) || ' % im Jahr ' || getvariable('b0') ||
       '). Viele arbeiten lange: Rechnerisch bleiben sie nach dem 65. Geburtstag im Mittel noch rund ' || (SELECT round(value)::INT FROM par WHERE key = 'jahre_nach_65') ||
       ' Jahre tätig. Bleibt es dabei, scheiden bis ' || getvariable('y1') || ' rund **' ||
       (SELECT replace(format('{:,}', (round((max(heads_old) FILTER (WHERE year = getvariable('y0')) - max(heads_old) FILTER (WHERE year = getvariable('y1'))) / 100) * 100)::INT), ',', '.') FROM base) ||
       '** der heutigen Hausärzte aus, gut ein Drittel. Dem stehen rund ' || (SELECT replace(format('{:,}', (round(avg(zugaenge) / 100) * 100)::INT), ',', '.') FROM nw WHERE year >= getvariable('cal_from')) ||
       ' Zugänge im Jahr gegenüber (netto, ' || getvariable('cal_from') || '–' || getvariable('y0') || '). Die Zahl der Facharztanerkennungen in Allgemeinmedizin hat sich seit ' || (SELECT min(year) FROM nw WHERE anerkennungen IS NOT NULL) || ' fast verdoppelt, auf ' ||
       (SELECT replace(format('{:,}', anerkennungen::INT), ',', '.') FROM nw WHERE year = (SELECT max(year) FROM nw WHERE anerkennungen IS NOT NULL)) || ' im Jahr ' || (SELECT max(year) FROM nw WHERE anerkennungen IS NOT NULL) ||
       '; die Zugänge in die hausärztliche Versorgung stiegen damit nicht im gleichen Maß. Woran das liegt, zeigen diese Daten nicht: Zugänge sind hier ein Saldo (Neue minus Ausscheidende unter 60), und ein Teil der neuen Fachärzte arbeitet in Kliniken oder anderswo.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
WITH c AS (
  SELECT year::VARCHAR || CASE WHEN year > getvariable('y0') THEN ' (Szenario)' ELSE '' END AS s, CASE WHEN g <= 2 THEN 'unter 40' ELSE ag_de END AS ag, CASE WHEN g <= 2 THEN 1 ELSE g - 1 END AS o, sum(n) AS n
  FROM coh WHERE ruhestand = getvariable('d_ruhe') AND weiterbildung = getvariable('d_wb') AND year IN (getvariable('y0'), getvariable('y1')) GROUP BY ALL
  UNION ALL
  SELECT year::VARCHAR, ag, o, n FROM agegrp WHERE year = getvariable('b0'))
SELECT ag ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(n) ::BARCHART, 'Köpfe'::YTITLE, 'top'::LEGEND,
       getvariable('b0') || ':#9ca3af; ' || getvariable('y0') || ':#127a72; ' || getvariable('y1') || ' (Szenario):#9fd6cf' ::COLORS,
       '{series}: {y} Hausärzte'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       'Altersaufbau ' || getvariable('b0') || ', ' || getvariable('y0') || ' und ' || getvariable('y1') || ' (Szenario): ' ||
         (SELECT replace(format('{:,}', round(sum(n) FILTER (WHERE o >= 4))::INT), ',', '.') FROM agegrp WHERE year = getvariable('y0')) || ' sind heute 60 oder älter' ::TITLE,
       'Hausärztinnen und Hausärzte nach Altersgruppe (Köpfe, 31.12.). ' || getvariable('y1') || ': Szenario mit Zugängen und Abgangsraten wie im Mittel ' || getvariable('cal_from') || '–' || getvariable('y0') ||
         ' (Kapitel 8; Methode: docs/methoden.md, Abschnitt 10), keine Vorhersage. Quelle: KBV, Bundesarztregister; eigene Berechnung. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM c ORDER BY o, s;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'je Jahr'::YTITLE,
       'Facharztanerkennungen Allgemeinmedizin:#c27a1a; Zugänge (netto):#127a72; Abgänge:#c03a62'::COLORS, 'top'::LEGEND, '{series}: {y}'::TOOLTIP_FORMAT,
       (SELECT 'Anerkennungen ' || min(year) FILTER (WHERE anerkennungen IS NOT NULL) || ' → ' || max(year) FILTER (WHERE anerkennungen IS NOT NULL) || ': ' ||
               replace(format('{:,}', arg_min(anerkennungen, year)::INT), ',', '.') || ' → ' || replace(format('{:,}', arg_max(anerkennungen, year)::INT), ',', '.') ||
               '; Zugänge rund ' || replace(format('{:,}', (round(avg(zugaenge) / 100) * 100)::INT), ',', '.') || ' je Jahr' FROM nw) ::TITLE,
       'Facharztanerkennungen in Allgemeinmedizin je Jahr (alle Ärztekammern; Bundesärztekammer, Ärztestatistik). Zugänge und Abgänge: aus der Altersstruktur des Bundesarztregisters berechnet (eigene Berechnung): Wer nicht von der jüngeren Gruppe nachrückt, ist hinzugekommen (unter 60, Saldo) oder ausgeschieden (ab 60). Dabei ist angenommen, dass sich die Ärzte einer Altersgruppe gleichmäßig auf ihre Jahrgänge verteilen; einzelne Jahre schwanken daher. Zugänge minus Abgänge ergeben genau die Veränderung der Köpfe. Quelle: Bundesärztekammer; KBV, Bundesarztregister.'::INFO
FROM nw, LATERAL (VALUES ('Facharztanerkennungen Allgemeinmedizin', anerkennungen), ('Zugänge (netto)', zugaenge), ('Abgänge', abgaenge)) t(s, v)
WHERE v IS NOT NULL ORDER BY year, s;


-- ================================================================ 4
SELECT 'Mehr Nachfrage durch Alterung' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Ältere Menschen brauchen öfter ärztliche Hilfe. Die gesetzlichen Kassen geben für die ärztliche Versorgung eines 80- bis 84-Jährigen rund ' ||
       (SELECT replace(round(max(eur) FILTER (WHERE age_from = 80) / max(eur) FILTER (WHERE age_from = 20), 1)::VARCHAR, '.', ',') FROM agew) || '-mal so viel aus wie für einen 20- bis 24-Jährigen (BAS, ' ||
       (SELECT max(year) FROM agew) || ', alle Arztgruppen). Der Anteil der ab 65-Jährigen steigt in der mittleren Variante der Bevölkerungsvorausberechnung von ' ||
       (SELECT replace(round(share65, 1)::VARCHAR, '.', ',') FROM dem WHERE variant = 'Ist' AND year = getvariable('y0')) || ' % (' || getvariable('y0') || ') auf ' ||
       (SELECT replace(round(share65, 1)::VARCHAR, '.', ',') FROM dem WHERE variant = 'V2' AND year = getvariable('y1')) || ' % (' || getvariable('y1') || '). Gewichtet man jede Altersgruppe ab 15 mit diesem Profil, wächst der Bedarf an hausärztlicher Arbeit bis ' || getvariable('y1') ||
       ' rechnerisch um **' || (SELECT replace(round(100 * (demand_ix - 1), 1)::VARCHAR, '.', ',') FROM dem WHERE variant = 'V2' AND year = getvariable('y1')) || ' %** (Varianten V1–V5: ' ||
       (SELECT replace(round(100 * (min(demand_ix) - 1), 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(100 * (max(demand_ix) - 1), 1)::VARCHAR, '.', ',') FROM dem WHERE variant <> 'Ist' AND year = getvariable('y1')) ||
       ' %), obwohl die Zahl der Menschen ab 15 kaum wächst. Das ist wenig gegen den Rückblick: Seit ' || getvariable('b0') || ' stieg der so gerechnete Bedarf um ' ||
       (SELECT replace(round(100 * (1 / demand_ix - 1), 1)::VARCHAR, '.', ',') FROM dem WHERE variant = 'Ist' AND year = getvariable('b0')) || ' %, die Arztzeit sank um ' ||
       replace(round(100 * (1 - getvariable('fte_y0') / getvariable('fte_b0')), 1)::VARCHAR, '.', ',') || ' %. Ob Ältere künftig gesünder sind, ist nicht berücksichtigt.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 5::COL; SELECT '27vh'::HEIGHT;
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, round(eur) ::BARCHART, '€'::YFORMAT, CASE WHEN w = 0 THEN 'nicht gezählt (Kinderärzte)' ELSE 'Gewicht der Nachfrage' END ::CATEGORY,
       'Gewicht der Nachfrage:#127a72; nicht gezählt (Kinderärzte):#cfd8d6'::COLORS, 'none'::LEGEND,
       '{x}: {y} € je Versichertenjahr'::TOOLTIP_FORMAT,
       'Ärztliche Versorgung je Versichertenjahr: ab 80 rund das ' || (SELECT replace(round(max(eur) FILTER (WHERE age_from = 80) / max(eur) FILTER (WHERE age_from = 20), 1)::VARCHAR, '.', ',') FROM agew) || '-Fache der 20- bis 24-Jährigen' ::TITLE,
       'Ausgaben der gesetzlichen Krankenversicherung für ärztliche Versorgung (alle Arztgruppen, nicht nur Hausärzte) je Versichertenjahr ' || (SELECT max(year) FROM agew) || ' nach Altersgruppe, beide Geschlechter (BAS, GKV-Altersausgabenprofile, Hauptleistungsbereich Ärzte; 5-Jahres-Gruppen eigene Aggregation). Diese Werte dienen als Gewichte der Nachfrage. Unter 15 nicht gezählt: Kinder behandeln vor allem Kinder- und Jugendärzte, die hier nicht zu den Hausärzten gehören. Ein Profil der Hausarztkontakte nach Alter ist nicht als amtliche Tabelle veröffentlicht. Quelle: Bundesamt für Soziale Sicherung.'::INFO
FROM agew ORDER BY age_from;

SELECT 7::COL; SELECT '27vh'::HEIGHT;
WITH l AS (
  SELECT year, 'Bedarf' AS s, 100 * demand_ix AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi FROM dem WHERE variant = 'Ist' AND year >= getvariable('b0')
  UNION ALL
  SELECT d.year, 'Bedarf', 100 * max(d.demand_ix) FILTER (WHERE d.variant = 'V2'), 100 * min(d.demand_ix), 100 * max(d.demand_ix) FROM dem d WHERE d.variant <> 'Ist' AND d.year <= getvariable('y1') GROUP BY d.year
  UNION ALL
  SELECT year, 'Arztzeit (Vollzeitäquivalente)', 100 * fte / getvariable('fte_y0'), NULL, NULL FROM fte)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 100::REFLINE, 'Index (' || getvariable('y0') || ' = 100)' ::YTITLE,
       round(lo, 1) ::BAND_LOWER, round(hi, 1) ::BAND_UPPER, 'Bedarf:#c03a62; Arztzeit (Vollzeitäquivalente):#127a72'::COLORS, 'top'::LEGEND,
       CASE WHEN year > getvariable('y0') THEN 'flow' ELSE 'solid' END ::LINESTYLE,
       '{series}: {y}'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/drivers?tab=Demografie-Korrektur'::LINK,
       'Bedarf ' || getvariable('b0') || ' → ' || getvariable('y0') || ' +' || (SELECT replace(round(100 * (1 / demand_ix - 1), 1)::VARCHAR, '.', ',') FROM dem WHERE variant = 'Ist' AND year = getvariable('b0')) ||
         ' %, bis ' || getvariable('y1') || ' weitere +' || (SELECT replace(round(100 * (demand_ix - 1), 1)::VARCHAR, '.', ',') FROM dem WHERE variant = 'V2' AND year = getvariable('y1')) || ' % (V2)' ::TITLE,
       'Index ' || getvariable('y0') || ' = 100. Bedarf: Bevölkerung ab 15 je Altersgruppe × Gewicht (links), bis ' || getvariable('y0') || ' Bevölkerungsfortschreibung, danach 16. koordinierte Bevölkerungsvorausberechnung (Linie V2, Band V1–V5). Arztzeit: Vollzeitäquivalente der Hausärzte (Kapitel 2). Rechnerisch, ohne Veränderung der Gesundheit oder der Versorgung je Altersgruppe. Quelle: Destatis 12411, 12421; BAS; KBV; eigene Berechnung. Klick: Treiber, Tab Demografie-Korrektur.'::INFO
FROM l ORDER BY year, s;


-- ================================================================ 5
SELECT 'Regional: wo Hausärzte fehlen' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Wo Hausärzte fehlen, zeigt der **Versorgungsgrad** (Hausärzte vor Ort gegen das Soll, rund einer je ' ||
       (SELECT replace(format('{:,}', round(median(vg * ewa / 100))::INT), ',', '.') FROM pb) || ' Einwohner): Ende ' || getvariable('ry') || ' lagen **' || getvariable('pb_u100') || ' von ' || getvariable('pb_n') ||
       '** Planungsbereichen unter 100 %, **' || getvariable('pb_u75') || ' unter 75 %** (Schwelle zur Unterversorgung; festgestellt in ' || getvariable('pb_uv') || ', drohend in ' || getvariable('pb_duv') ||
       '). Eng wird es, wo auch die Ärzte alt sind: **' || getvariable('pb_risk') || ' Bereiche** unter 90 % (' || replace(round(getvariable('pb_risk_ew') / 1e6, 1)::VARCHAR, '.', ',') ||
       ' Mio. Einwohner) liegen in Kreisen, in denen jeder fünfte Hausarzt über 65 ist, am knappsten ' || getvariable('pb_risk_top') || '. Patienten je volle Stelle und Quartal (' || getvariable('hy') || '): ' ||
       (SELECT replace(format('{:,}', round(min(je_vza))::INT), ',', '.') || ' (' || arg_min(kv_de, je_vza) || ', ohne Hausarztverträge) bis ' || replace(format('{:,}', round(max(je_vza))::INT), ',', '.') || ' (' || arg_max(kv_de, je_vza) || ')' FROM hkv WHERE NOT bund) || '.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 4::COL; SELECT '40vh'::HEIGHT;
SELECT wkt ::MAP, klasse ::CATEGORY,
       'unter 75 %:#8e1b3e; 75 bis 90 %:#c03a62; 90 bis 100 %:#eaa3b5; 100 bis 110 %:#9fd6cf; 110 % und mehr:#127a72'::COLORS, 'bottom'::LEGEND,
       pb || ' (KV ' || kv || '): Versorgungsgrad ' || replace(round(vg, 1)::VARCHAR, '.', ',') || ' %; ' ||
         CASE WHEN uv THEN 'Unterversorgung festgestellt' WHEN duv THEN 'drohende Unterversorgung festgestellt' WHEN lvb THEN 'zusätzlicher lokaler Bedarf festgestellt' ELSE 'keine Feststellung des Landesausschusses' END ||
         '; freie Zulassungen ' || coalesce('(geschätzt) ' || replace(round(frei, 2)::VARCHAR, '.', ','), 'für Berlin nicht geschätzt') ||
         coalesce('; Kreis ' || krs_name || ': ' || replace(round(k_ueber65_pct, 1)::VARCHAR, '.', ',') || ' % der Hausärzte über 65', '; liegt in mehreren Kreisen') ::LABEL,
       getvariable('pb_u100') || ' von ' || getvariable('pb_n') || ' Bereichen unter 100 %, ' || getvariable('pb_u75') || ' unter 75 %' ::TITLE,
       'Versorgungsgrad der Hausärzte je hausärztlichem Planungsbereich am 31.12.' || getvariable('ry') || ' (ohne ermächtigte Ärzte): Ist-Einwohner je Hausarzt gegen das Soll der Bedarfsplanungs-Richtlinie. Unter 75 %: Schwelle zur Unterversorgung; ab 110 %: überversorgt, keine neuen Zulassungen. Ob Unterversorgung vorliegt, stellt der Landesausschuss fest (§ 100 SGB V). ' ||
         'Freie Zulassungen je Bereich veröffentlicht die KBV nicht; die Schätzung im Hinweis rechnet aus Versorgungsgrad, Einwohnern je Arzt und Einwohnerzahl bis 110 % (Summe ' ||
         (SELECT replace(format('{:,}', round(sum(frei))::INT), ',', '.') FROM pb) || ' ohne Berlin; die KBV meldet je KV etwa 6 % mehr). Kreiswert nur, wenn mindestens 90 % der Einwohner in einem Kreis leben. Quelle: KBV-Gesundheitsdaten (Bedarfsplanungsumfrage der KVen, 31.12.' || getvariable('ry') || '); Zuordnung der Gemeinden und Schätzung: eigene Berechnung. Karte: © BKG (' || getvariable('ry') || ') dl-de/by-2-0, VG250 Gemeinden; Geoportal Berlin (Bezirke), dl-de/zero-2.0; Geometrie verändert (zusammengefasst, vereinfacht). Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK
FROM pb ORDER BY klasse_o, kbv_id;

SELECT 4::COL; SELECT '40vh'::HEIGHT;
SELECT kv_de ::XAXIS, 'none'::HOVER_FOCUS, round(je_vza) ::BARCHART, 1::FLIP, 'Patienten im Quartal'::YTITLE,
       CASE WHEN bund THEN 'Deutschland' WHEN kv_de IN ('Baden-Württemberg', 'Bayern') THEN 'viele Patienten in Hausarztverträgen' ELSE 'KV-Region' END ::CATEGORY,
       'KV-Region:#127a72; viele Patienten in Hausarztverträgen:#9fd6cf; Deutschland:#111827'::COLORS, 'none'::LEGEND,
       '{y} Patienten im Quartal je volle Stelle ({series})'::TOOLTIP_FORMAT, '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       'Patienten je volle Stelle im Quartal, nach KV (' || getvariable('hy') || ')' ::TITLE,
       'Behandlungsfälle der Hausärzte (Allgemeinmedizin, hausärztliche Internisten) je Arzt nach Teilnahmeumfang (volle Stelle) im Quartal, Mittel der vier Quartale ' || getvariable('hy') || ', je Kassenärztlicher Vereinigung (Nordrhein-Westfalen hat zwei: Nordrhein und Westfalen-Lippe). Ein Behandlungsfall ist eine Patientin oder ein Patient in einer Praxis in einem Quartal; wer im Quartal zwei Hausarztpraxen aufsucht, zählt doppelt. ' ||
         'Nur über die KV abgerechnete Fälle: Patienten der hausarztzentrierten Versorgung (§ 73b SGB V) fehlen, wo sie nur über den Hausarztvertrag abgerechnet werden, vor allem in Baden-Württemberg und Bayern (hell); dort ist der Wert zu niedrig. Je Kopf (Ärzte ohne Teilnahmeumfang) bundesweit ' ||
         (SELECT round(je_kopf)::INT FROM hkv WHERE bund) || '. Eine KV ist größer als ein Planungsbereich: Die Werte zeigen keine Lücken vor Ort. Quelle: Abrechnungsstatistik der Kassenärztlichen Bundesvereinigung; Honorarbericht nach § 87c SGB V 1. Quartal 2013 bis 3. Quartal 2024; Stand September 2026; Jahresmittel eigene Berechnung. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM hkv ORDER BY je_vza DESC;

SELECT 4::COL; SELECT '40vh'::HEIGHT;
SELECT ags ::REGION, 'de-districts'::BOUNDARIES, round(ueber65_pct, 1) AS "Hausärzte über 65 (%)" ::BARCHART, '0,10,15,20,25,50'::CLASSES,
       name || ': ' || replace(round(ueber65_pct, 1)::VARCHAR, '.', ',') || ' % über 65, im Mittel ' || replace(round(alter_mean, 1)::VARCHAR, '.', ',') || ' Jahre, ' ||
         replace(round(je_100k, 1)::VARCHAR, '.', ',') || ' Hausärzte je 100.000 Einwohner' ||
         CASE WHEN n_pb_u90 > 0 THEN '; ' || n_pb_u90 || ' Planungsbereich' || CASE WHEN n_pb_u90 > 1 THEN 'e' ELSE '' END || ' unter 90 %' ELSE '' END ::LABEL,
       'Hausärzte über 65: in ' || getvariable('kr_alt') || ' von ' || (SELECT count(*) FROM kr) || ' Kreisen mindestens jeder fünfte' ::TITLE,
       'Anteil der Hausärzte (Allgemeinmedizin, praktische Ärzte, hausärztliche Internisten; Personen, angestellte eingeschlossen) über 65 Jahre je Kreis am 31.12.' || (SELECT max(year) FROM kr) || ', zugeordnet nach dem Ort der Hauptpraxis. Feiner als je Kreis und für 60 Jahre und älter veröffentlicht die KBV keine Altersangaben; Kreise und Planungsbereiche decken sich nicht, deshalb zwei Karten. Bundesweit über 65: ' ||
         replace(round(getvariable('ha65'), 1)::VARCHAR, '.', ',') || ' %, 60 und älter: ' || replace(round(getvariable('ha60'), 1)::VARCHAR, '.', ',') || ' % (Bundesarztregister). Quelle: KBV-Gesundheitsdaten, Regionale Verteilung der Ärzte (Bundesarztregister). Karte: © BKG (VG2500), dl-de/by-2-0.'::INFO
FROM kr ORDER BY ueber65_pct DESC;



-- ================================================================ 6
SELECT 'Geld: Honorar, Kosten, Budget' ::GUIDE_STEP;

SELECT 12::COL;
WITH h AS (SELECT gruppe, max(eur) FILTER (WHERE year = getvariable('hy')) / max(eur) FILTER (WHERE year = getvariable('hy0')) - 1 AS g,
                  max(eur_real) FILTER (WHERE year = getvariable('hy')) / max(eur_real) FILTER (WHERE year = getvariable('hy0')) - 1 AS gr,
                  max(eur) FILTER (WHERE year = getvariable('hy')) AS e1, max(aq) FILTER (WHERE year = getvariable('hy')) AS aq1
           FROM honj GROUP BY gruppe),
k AS (SELECT max(tsd_eur) FILTER (WHERE item = 'aufwendungen' AND year = getvariable('ky1')) / max(tsd_eur) FILTER (WHERE item = 'aufwendungen' AND year = getvariable('ky0')) - 1 AS ga,
             max(tsd_eur) FILTER (WHERE item = 'reinertrag' AND year = getvariable('ky1')) / max(tsd_eur) FILTER (WHERE item = 'reinertrag' AND year = getvariable('ky0')) - 1 AS gr
      FROM kost)
SELECT 'Am Honorar allein lässt sich der Engpass nicht ablesen. Das GKV-Honorar der Hausärzte (KBV) stieg von ' || getvariable('hy0') || ' bis ' || getvariable('hy') || ' um ' ||
       (SELECT round(100 * g)::INT FROM h WHERE gruppe = 'hausaerzte') || ' %, das der Fachärzte um ' || (SELECT round(100 * g)::INT FROM h WHERE gruppe = 'fachaerzte') ||
       ' %; nach Abzug der Verbraucherpreise blieb es bei den Hausärzten etwa gleich (' || (SELECT CASE WHEN gr >= 0 THEN '+' ELSE '−' END || replace(round(abs(100 * gr), 1)::VARCHAR, '.', ',') FROM h WHERE gruppe = 'hausaerzte') ||
       ' %). Das Budget griff bei ihnen kaum: ' || getvariable('hy') || ' wurden **' || (SELECT replace(round(aq1, 1)::VARCHAR, '.', ',') FROM h WHERE gruppe = 'hausaerzte') ||
       ' %** der abgerechneten Leistungen voll bezahlt. Voll bezahlt hätte das rechnerisch rund ' ||
       (SELECT replace(round(e1 * (100 / aq1 - 1) / 1e9, 1)::VARCHAR, '.', ',') FROM h WHERE gruppe = 'hausaerzte') || ' Mrd. € mehr ergeben, ' ||
       (SELECT replace(round(100 * (100 / aq1 - 1), 1)::VARCHAR, '.', ',') FROM h WHERE gruppe = 'hausaerzte') ||
       ' % des Honorars. Seit dem 1. Oktober 2025 sind die hausärztlichen Leistungen entbudgetiert (§ 87a Abs. 3c SGB V); in den Daten bis ' || (SELECT max(year) FROM hon) || ' ist das noch nicht zu sehen. Eine Praxis für Allgemeinmedizin hatte ' || getvariable('ky1') || ' ' ||
       round(100 * k.ga)::INT || ' % mehr Aufwendungen als ' || getvariable('ky0') || ', ihr Reinertrag stieg um ' || round(100 * k.gr)::INT || ' % (Verbraucherpreise +' ||
       (SELECT round(100 * (max(index_2020) FILTER (WHERE year = getvariable('ky1')) / max(index_2020) FILTER (WHERE year = getvariable('ky0')) - 1))::INT FROM cpi) ||
       ' %). Ob das die Entscheidung für eine eigene Praxis bremst, zeigen diese Daten nicht.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE
FROM k;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
WITH b AS (SELECT gruppe, eur AS e0 FROM honj WHERE year = getvariable('hy0'))
SELECT make_date(h.year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 100::REFLINE, 'Index (' || getvariable('hy0') || ' = 100)' ::YTITLE,
       'Fachärzte:#c03a62; Hausärzte:#127a72; Hausärzte (in Preisen von ' || getvariable('hy0') || '):#9fd6cf' ::COLORS, 'top'::LEGEND, '{series}: {y}'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       'GKV-Honorar ' || getvariable('hy0') || ' → ' || getvariable('hy') || ': Hausärzte +' ||
         (SELECT round(100 * (max(eur) FILTER (WHERE year = getvariable('hy') AND gruppe = 'hausaerzte') / max(eur) FILTER (WHERE year = getvariable('hy0') AND gruppe = 'hausaerzte') - 1))::INT FROM honj) || ' %, Fachärzte +' ||
         (SELECT round(100 * (max(eur) FILTER (WHERE year = getvariable('hy') AND gruppe = 'fachaerzte') / max(eur) FILTER (WHERE year = getvariable('hy0') AND gruppe = 'fachaerzte') - 1))::INT FROM honj) || ' %' ::TITLE,
       'Honorarumsatz aus der vertragsärztlichen Versorgung je Jahr (Summe der vier Quartale), Index ' || getvariable('hy0') || ' = 100: Hausärzte (Allgemeinmedizin, hausärztliche Internisten) und fachärztlicher Versorgungsbereich (mit Psychotherapeuten); hellblau: Hausärzte in Preisen von ' || getvariable('hy0') || ' (Verbraucherpreisindex). Ohne hausarztzentrierte Versorgung (§ 73b SGB V, eigene Verträge mit den Kassen) und Privatpatienten. Quelle: Abrechnungsstatistik der Kassenärztlichen Bundesvereinigung; Honorarbericht nach § 87c SGB V; Destatis (Verbraucherpreise); eigene Berechnung. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM honj h JOIN b USING (gruppe),
LATERAL (SELECT CASE h.gruppe WHEN 'hausaerzte' THEN 'Hausärzte' ELSE 'Fachärzte' END AS s, 100 * h.eur / b.e0 AS v
         UNION ALL SELECT 'Hausärzte (in Preisen von ' || getvariable('hy0') || ')', 100 * h.eur_real / b.e0 WHERE h.gruppe = 'hausaerzte') t
ORDER BY h.year, s;

SELECT 6::COL; SELECT '27vh'::HEIGHT;
WITH e AS (SELECT year, max(tsd_eur) FILTER (WHERE item = 'einnahmen') AS ein, max(tsd_eur) FILTER (WHERE item = 'reinertrag') AS rein FROM kost GROUP BY year)
SELECT k.year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS, k.item_de ::CATEGORY, round(k.tsd_eur) ::BARCHART_STACKED, ' Tsd. €'::YFORMAT, 'top'::LEGEND,
       'Aufwendungen:#c03a62; Reinertrag:#127a72'::COLORS,
       round(e.ein) AS "Einnahmen" ::TOOLTIP, round(100 * e.rein / e.ein) AS "Anteil Reinertrag" ::TOOLTIP,
       '{series}: {y} Tsd. € (Einnahmen {Einnahmen} Tsd. €, Reinertrag {Anteil Reinertrag} % davon)'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       (SELECT 'Je Praxis für Allgemeinmedizin ' || getvariable('ky0') || ' → ' || getvariable('ky1') || ': Einnahmen +' ||
               round(100 * (max(ein) FILTER (WHERE year = getvariable('ky1')) / max(ein) FILTER (WHERE year = getvariable('ky0')) - 1))::INT || ' %, Reinertrag nur +' ||
               round(100 * (max(rein) FILTER (WHERE year = getvariable('ky1')) / max(rein) FILTER (WHERE year = getvariable('ky0')) - 1))::INT || ' %; sein Anteil sank von ' ||
               round(100 * max(rein / ein) FILTER (WHERE year = getvariable('ky0')))::INT || ' auf ' || round(100 * max(rein / ein) FILTER (WHERE year = getvariable('ky1')))::INT || ' %' FROM e) ::TITLE,
       'Einnahmen einer Praxis für Allgemeinmedizin aus allen Quellen (Kasse, privat, sonstige), in Tsd. € (nominal), aufgeteilt in Aufwendungen (Personal, Miete, Material, Abschreibungen, Übriges) und Reinertrag = Einnahmen − Aufwendungen. Der Reinertrag ist positiv, also kein Verlust, aber kein Gehalt: Er gilt je Praxis (im Mittel mehr als ein Inhaber) und vor Steuern, Altersvorsorge und eigener Kranken- und Pflegeversicherung. Ein Teil der höheren Aufwendungen sind Gehälter angestellter Ärztinnen und Ärzte, deren Arbeit früher Inhaber geleistet hätten. Erhoben ' || getvariable('ky0') || ', 2019 und seit 2021 jährlich. Quelle: Statistisches Bundesamt (Destatis), Kostenstrukturstatistik im medizinischen Bereich. Klick: Kassen und Haushalt, Tab Hausärzte.'::INFO
FROM kost k JOIN e USING (year) WHERE k.item IN ('aufwendungen', 'reinertrag') ORDER BY k.year, CASE k.item WHEN 'aufwendungen' THEN 1 ELSE 2 END;



-- ================================================================ 7
SELECT 'Deutschland im Vergleich' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Deutschland hat viele Ärzte, aber einen kleinen Anteil davon in der Allgemeinmedizin. Mit ' || (SELECT replace(round(phys_per_1000, 1)::VARCHAR, '.', ',') FROM oe WHERE iso3 = 'DEU') ||
       ' Ärztinnen und Ärzten je 1.000 Einwohner liegt es ' || getvariable('iy') || ' unter ' || getvariable('oe_n') || ' OECD-Staaten auf Platz ' || getvariable('oe_rank_phys') ||
       ', bei den Allgemeinärzten mit ' || (SELECT replace(round(gp_per_1000, 2)::VARCHAR, '.', ',') FROM oe WHERE iso3 = 'DEU') || ' je 1.000 auf Platz ' || getvariable('oe_rank') ||
       ' und bei ihrem Anteil an allen Ärzten (' || (SELECT round(gp_pct_physicians)::INT FROM oe WHERE iso3 = 'DEU') || ' %) auf Platz ' || getvariable('oe_rank_pct') ||
       '. Länder wie die Niederlande oder Dänemark kommen mit weniger Ärzten insgesamt, aber mehr Allgemeinärzten aus; dort führt der Weg zum Facharzt in der Regel über die Hausarztpraxis. Die Abgrenzung der „General practitioners“ ist nicht in allen Ländern gleich; der Vergleich zeigt Größenordnungen, keine Rangfolge der Versorgung.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;

SELECT 7::COL; SELECT '27vh'::HEIGHT;
SELECT round(phys_per_1000, 2) ::XAXIS, 'none'::HOVER_FOCUS, gp_per_1000 ::SCATTER, 'Ärztinnen und Ärzte je 1.000 Einwohner'::XTITLE, 'Allgemeinärzte je 1.000'::YTITLE,
       CASE WHEN iso3 = 'DEU' THEN 'Deutschland' ELSE 'Übrige OECD' END ::CATEGORY, 'Deutschland:#c03a62; Übrige OECD:#127a72'::COLORS, 'none'::LEGEND,
       country ::LABEL, 10::LABEL_TOP, gp_per_1000 ::RANK, 6::SIZE,
       country AS "Land" ::TOOLTIP, round(gp_pct_physicians, 1) AS "Anteil" ::TOOLTIP, '{Land}'::TOOLTIP_HEADER,
       '{y} Allgemeinärzte je 1.000 ({Anteil} % aller Ärzte)'::TOOLTIP_FORMAT, 'single'::TOOLTIP_MODE,
       '/gesundheitsausgaben-deutschland/d/compare?tab=Internationaler%20Vergleich'::LINK,
       'Deutschland ' || getvariable('iy') || ': Platz ' || getvariable('oe_rank_phys') || ' bei allen Ärzten, Platz ' || getvariable('oe_rank') || ' bei den Allgemeinärzten (von ' || getvariable('oe_n') || ')' ::TITLE,
       'Jeder Punkt ein OECD-Staat, ' || getvariable('iy') || ': berufstätige Ärztinnen und Ärzte je 1.000 Einwohner (aus Allgemeinärzten je 1.000 und ihrem Anteil an allen Ärzten berechnet) gegen „General practitioners“ je 1.000. Die OECD zählt für Deutschland alle Fachärzte für Allgemeinmedizin und praktischen Ärzte, auch außerhalb der Kassenversorgung; die Zahl liegt daher über der des Bundesarztregisters. Quelle: OECD Health Statistics, Physicians by categories (CC BY 4.0); eigene Berechnung. Klick: Vergleich.'::INFO
FROM oe;

SELECT 5::COL; SELECT '27vh'::HEIGHT;
SELECT country ::XAXIS, 'none'::HOVER_FOCUS, round(gp_pct_physicians, 1) ::BARCHART, 'percent'::YFORMAT, 1::FLIP,
       CASE WHEN iso3 = 'DEU' THEN 'Deutschland' ELSE 'Vergleichsländer' END ::CATEGORY, 'Deutschland:#c03a62; Vergleichsländer:#127a72'::COLORS, 'none'::LEGEND,
       (SELECT median(gp_pct_physicians) FROM oe) ::REFLINE, 'OECD-Median'::REFLINE_LABEL,
       '{y} % aller Ärzte'::TOOLTIP_FORMAT,
       'Anteil der Allgemeinärzte an allen Ärzten: Deutschland ' || (SELECT round(gp_pct_physicians)::INT FROM oe WHERE iso3 = 'DEU') || ' %, OECD-Median ' || (SELECT round(median(gp_pct_physicians))::INT FROM oe) || ' %' ::TITLE,
       'Anteil der „General practitioners“ an allen berufstätigen Ärztinnen und Ärzten (%), ' || getvariable('iy') || ', für Deutschland und europäische Nachbar- und Vergleichsländer; Linie: Median aller ' || getvariable('oe_n') || ' OECD-Staaten mit Angabe. Quelle: OECD Health Statistics (CC BY 4.0).'::INFO
FROM oe WHERE iso3 IN ('DEU', 'AUT', 'BEL', 'DNK', 'ESP', 'FRA', 'GBR', 'ITA', 'NLD', 'NOR', 'SWE')
ORDER BY gp_pct_physicians DESC;


-- ================================================================ 8
SELECT 'Szenario ' || getvariable('y1') || ': die Lücke' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Ein einfaches Rechenmodell schreibt den Altersaufbau der Hausärzte fort: Zugänge und Abgänge wie im Mittel ' || getvariable('cal_from') || '–' || getvariable('y0') ||
       ', neue Ärztinnen und Ärzte arbeiten so viel wie heute die Angestellten (' || (SELECT replace(round(value, 2)::VARCHAR, '.', ',') FROM par WHERE key = 'vza_je_kopf_neue') || ' statt ' ||
       (SELECT replace(round(value, 2)::VARCHAR, '.', ',') FROM par WHERE key = 'vza_je_kopf_bestand') || ' volle Stellen je Kopf). Dann gäbe es ' || getvariable('y1') || ' etwa gleich viele Köpfe (' ||
       (SELECT replace(format('{:,}', (round(heads / 100) * 100)::INT), ',', '.') FROM base WHERE year = getvariable('y1')) || '), aber ' ||
       (SELECT round(100 * (1 - fte / getvariable('fte_y0')))::INT FROM base WHERE year = getvariable('y1')) || ' % weniger Arztzeit, während der Bedarf durch die Alterung um ' ||
       (SELECT round(100 * (demand / getvariable('fte_y0') - 1))::INT FROM base WHERE year = getvariable('y1')) || ' % wächst. Gemessen an der Versorgung von ' || getvariable('y0') || ' fehlten rechnerisch rund **' ||
       replace(format('{:,}', (round(getvariable('gap1') / 100) * 100)::INT), ',', '.') || ' volle Hausarztstellen** (' || round(getvariable('gap1_pct'))::INT || ' % des Bedarfs). Die Zahl hängt fast ganz an der Arbeitszeit der Neuen: Arbeiteten sie so viel wie heute alle im Mittel, ' ||
       (SELECT CASE WHEN g < 500 THEN 'gäbe es kaum eine Lücke' ELSE 'wären es rund ' || replace(format('{:,}', (round(g / 100) * 100)::INT), ',', '.') END
        FROM (SELECT getvariable('gap1') - (b.heads - b.heads_old) * (max(pr.value) FILTER (WHERE pr.key = 'vza_je_kopf_bestand') - max(pr.value) FILTER (WHERE pr.key = 'vza_je_kopf_neue')) AS g
              FROM base b, par pr WHERE b.year = getvariable('y1') GROUP BY b.heads, b.heads_old)) || '. Eine volle Stelle behandelte ' || getvariable('hy') || ' im Mittel ' ||
       (SELECT round(value)::INT FROM par WHERE key = 'patienten_je_vza') || ' Patienten im Quartal (Kapitel 2); die Lücke entspricht der Versorgung von rund **' ||
       replace(round(getvariable('gap1_pat') / 1e6, 1)::VARCHAR, '.', ',') || ' Mio. Patienten**, zusätzlich zu den heute freien Hausarztzulassungen. Keine Vorhersage: Ein Rückblick-Test mit den Raten bis 2019 lag ' || getvariable('y0') || ' um ' ||
       (SELECT replace(round(abs(100 * (max(value) FILTER (WHERE key = 'backtest_modell') / max(value) FILTER (WHERE key = 'backtest_register') - 1)), 1)::VARCHAR, '.', ',') FROM par) || ' % zu niedrig, weil die Zugänge danach stiegen.'::MARKDOWN,
       'caution: Rechenszenario'::MARKDOWN_TONE;

SELECT 7::COL; SELECT '27vh'::HEIGHT;
WITH l AS (
  SELECT year, 'Angebot (Arztzeit)' AS s, fte AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi FROM fte WHERE year < getvariable('y0')
  UNION ALL
  SELECT year, 'Angebot (Arztzeit)', max(fte) FILTER (WHERE ruhestand = getvariable('d_ruhe')), min(fte), max(fte)
  FROM sc WHERE weiterbildung = getvariable('d_wb') AND delegation = getvariable('d_del') AND buerokratie = getvariable('d_bur') GROUP BY year
  UNION ALL
  SELECT year, 'Bedarf', demand, demand_lo, demand_hi FROM base)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'Vollzeitäquivalente'::YTITLE,
       round(lo) ::BAND_LOWER, round(hi) ::BAND_UPPER, 'Angebot (Arztzeit):#127a72; Bedarf:#c03a62'::COLORS, 'top'::LEGEND,
       CASE WHEN year > getvariable('y0') THEN 'flow' ELSE 'solid' END ::LINESTYLE, '{series}: {y} volle Stellen'::TOOLTIP_FORMAT,
       '/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte'::LINK,
       'Szenario ' || getvariable('y1') || ': ' || replace(format('{:,}', (round((SELECT fte FROM base WHERE year = getvariable('y1')) / 100) * 100)::INT), ',', '.') || ' volle Stellen für einen Bedarf von ' ||
         replace(format('{:,}', (round((SELECT demand FROM base WHERE year = getvariable('y1')) / 100) * 100)::INT), ',', '.') ::TITLE,
       'Vollzeitäquivalente der Hausärzte bis ' || getvariable('y0') || ' (Register), danach Szenario: Zugänge und Abgänge wie im Mittel ' || getvariable('cal_from') || '–' || getvariable('y0') || '; Band: Ruhestand ein Jahr früher bis zwei Jahre später. Bedarf: Arztzeit ' || getvariable('y0') ||
         ' × Bedarfsindex (Kapitel 4), Band: Bevölkerungsvarianten V1–V5. Der Bedarf ist am Stand ' || getvariable('y0') || ' gemessen; die heute schon freien Zulassungen sind darin nicht enthalten. Methode und Annahmen: docs/methoden.md, Abschnitt 10. Eigene Berechnung; Daten: KBV, Bundesärztekammer, Destatis, BAS.'::INFO
FROM l ORDER BY year, s;

SELECT 5::COL; SELECT '27vh'::HEIGHT;
WITH b AS (SELECT * FROM base WHERE year = getvariable('y1')),
p AS (SELECT max(value) FILTER (WHERE key = 'vza_je_kopf_bestand') AS fs, max(value) FILTER (WHERE key = 'vza_je_kopf_neue') AS fn FROM par),
w AS (
  SELECT 1 AS i, 'Abgänge bis ' || getvariable('y1') AS step, (getvariable('heads1') - b.heads_old) * p.fs AS v FROM b, p
  UNION ALL SELECT 2, 'Zugänge (heutige Arbeitszeit)', -(b.heads - b.heads_old) * p.fs FROM b, p
  UNION ALL SELECT 3, 'Neue arbeiten weniger Stunden', (b.heads - b.heads_old) * (p.fs - p.fn) FROM b, p
  UNION ALL SELECT 4, 'Mehrbedarf durch Alterung', b.demand - getvariable('fte_y0') FROM b
  UNION ALL SELECT 5, 'Lücke ' || getvariable('y1'), b.demand - b.fte FROM b)
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(v) ::BARCHART, 1::FLIP, 0::REFLINE,
       CASE WHEN i = 5 THEN 'Lücke' WHEN v >= 0 THEN 'vergrößert die Lücke' ELSE 'verkleinert die Lücke' END ::CATEGORY,
       'vergrößert die Lücke:#c03a62; verkleinert die Lücke:#2ca02c; Lücke:#111827'::COLORS, 'none'::LEGEND, '{y} volle Stellen'::TOOLTIP_FORMAT,
       'Lücke: ' || (SELECT replace(format('{:,}', (round(v / 100) * 100)::INT), ',', '.') FROM w WHERE i = 3) || ' Stellen aus kürzerer Arbeitszeit' ::TITLE,
       'Beiträge zur Lücke ' || getvariable('y1') || ' in vollen Stellen (Szenario): Abgänge = heutige Hausärzte, die bis ' || getvariable('y1') || ' ausscheiden, × ihre heutige Arbeitszeit je Kopf (' ||
         (SELECT replace(round(value, 2)::VARCHAR, '.', ',') FROM par WHERE key = 'vza_je_kopf_bestand') || '); Zugänge = Neue × dieselbe Arbeitszeit; „weniger Stunden“: Neue arbeiten wie heute die Angestellten (' ||
         (SELECT replace(round(value, 2)::VARCHAR, '.', ',') FROM par WHERE key = 'vza_je_kopf_neue') || '); Mehrbedarf: Bevölkerung und Alterung (Kapitel 4). Die Summe ist die Lücke. Eigene Berechnung (docs/methoden.md, Abschnitt 10).'::INFO
FROM w ORDER BY i;



-- ================================================================ 9
SELECT 'Was helfen könnte: vier Hebel im Szenario' ::GUIDE_STEP;

SELECT option AS h_ruhe ::BUTTONS, short ::OPTION_LABEL, is_default ::DEFAULT, 'Ruhestand'::LABEL FROM lev WHERE lever = 'ruhestand' ORDER BY o;
SELECT option AS h_wb ::BUTTONS, short ::OPTION_LABEL, is_default ::DEFAULT, 'Weiterbildung'::LABEL FROM lev WHERE lever = 'weiterbildung' ORDER BY o;
SELECT option AS h_del ::BUTTONS, short ::OPTION_LABEL, is_default ::DEFAULT, 'Delegation'::LABEL FROM lev WHERE lever = 'delegation' ORDER BY o;
SELECT option AS h_bur ::BUTTONS, short ::OPTION_LABEL, is_default ::DEFAULT, 'Bürokratie'::LABEL FROM lev WHERE lever = 'buerokratie' ORDER BY o;

SELECT 12::COL;
SELECT 'Mit den gewählten Hebeln fehlten ' || getvariable('y1') || ' rechnerisch ' ||
       CASE WHEN s.gap > 0 THEN 'rund **' || replace(format('{:,}', (round(s.gap / 100) * 100)::INT), ',', '.') || ' volle Stellen** (' || replace(round(s.gap_patients / 1e6, 1)::VARCHAR, '.', ',') || ' Mio. Patienten im Quartal)'
            ELSE '**keine Stellen** mehr, es bliebe ein Puffer von rund ' || replace(format('{:,}', (round(-s.gap / 100) * 100)::INT), ',', '.') || ' Stellen für heute freie Zulassungen' END ||
       ', ohne Hebel rund ' || replace(format('{:,}', (round(getvariable('gap1') / 100) * 100)::INT), ',', '.') || '. Mehr Weiterbildung wirkt erst ab ' || (SELECT min(from_year) FROM lev WHERE lever = 'weiterbildung') ||
       ', die anderen Hebel in wenigen Jahren. Die Stufen sind Annahmen (Belege im nächsten Kapitel); ob frei werdende Arztzeit in die Versorgung geht, ist offen.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE
FROM sel s WHERE s.year = getvariable('y1');

SELECT 7::COL; SELECT '25vh'::HEIGHT;
WITH l AS (
  SELECT year, 'Bedarf' AS s, demand AS v FROM base
  UNION ALL SELECT year, 'Angebot ohne Hebel', fte_eff FROM base
  UNION ALL SELECT year, 'Angebot mit den gewählten Hebeln', fte_eff FROM sel)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v) ::LINECHART, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 'Vollzeitäquivalente'::YTITLE,
       'Bedarf:#c03a62; Angebot ohne Hebel:#9ca3af; Angebot mit den gewählten Hebeln:#127a72'::COLORS, 'top'::LEGEND, '{series}: {y} volle Stellen'::TOOLTIP_FORMAT,
       CASE WHEN s = 'Angebot ohne Hebel' THEN 'dashed' ELSE 'solid' END ::LINESTYLE,
       (SELECT 'Lücke ' || getvariable('y1') || ': ' || CASE WHEN gap > 0 THEN replace(format('{:,}', (round(gap / 100) * 100)::INT), ',', '.') || ' volle Stellen' ELSE 'keine (Puffer ' || replace(format('{:,}', (round(-gap / 100) * 100)::INT), ',', '.') || ')' END ||
               CASE WHEN abs(gap - getvariable('gap1')) < 1 THEN ' (ohne Hebel)' ELSE ' statt ' || replace(format('{:,}', (round(getvariable('gap1') / 100) * 100)::INT), ',', '.') || ' ohne Hebel' END
        FROM sel WHERE year = getvariable('y1')) ::TITLE,
       'Szenario wie Kapitel 8, mit den oben gewählten Hebeln. Ruhestand: Ärztinnen und Ärzte über 65 bleiben im Mittel kürzer oder länger tätig als ' || getvariable('cal_from') || '–' || getvariable('y0') ||
         '. Weiterbildung: zusätzliche Facharztanerkennungen in Allgemeinmedizin je Jahr ab ' || (SELECT min(from_year) FROM lev WHERE lever = 'weiterbildung') || ', umgerechnet mit ' ||
         (SELECT replace(round(value, 2)::VARCHAR, '.', ',') FROM par WHERE key = 'zugaenge_je_anerkennung') || ' Zugängen je Anerkennung (Mittel ' || getvariable('cal_from') || '–' || getvariable('y0') || '). Delegation und Bürokratie: Anteil der Arztzeit, der frei wird und in die Versorgung geht, aufgebaut bis ' ||
         (SELECT max(full_year) FROM lev WHERE lever IN ('delegation', 'buerokratie')) || ' (Bürokratie: Anteil der Arztzeit heute ' || (SELECT round(100 * value)::INT FROM par WHERE key = 'buero_anteil') || ' %, gesenkt um die gewählte Stufe). Methode: docs/methoden.md, Abschnitt 10. Eigene Berechnung.'::INFO
FROM l ORDER BY year, s;

SELECT 5::COL; SELECT '25vh'::HEIGHT;
SELECT hebel || CASE WHEN stufe IS NOT NULL THEN ': ' || stufe ELSE '' END ::XAXIS, 'none'::HOVER_FOCUS, round(v) ::BARCHART, 1::FLIP, 0::REFLINE,
       CASE WHEN i = 6 THEN 'Lücke' WHEN i = 5 THEN 'zusammen' ELSE 'einzeln' END ::CATEGORY, 'einzeln:#5fb3a9; zusammen:#127a72; Lücke:#c03a62'::COLORS, 'none'::LEGEND,
       '{y} volle Stellen'::TOOLTIP_FORMAT,
       'Wirkung ' || getvariable('y1') || ': zusammen ' || (SELECT CASE WHEN v >= 0 THEN '+' ELSE '−' END || replace(format('{:,}', (round(abs(v) / 100) * 100)::INT), ',', '.') FROM eff WHERE i = 5) || ' volle Stellen' ::TITLE,
       'Mehr (oder weniger) Arztzeit im Jahr ' || getvariable('y1') || ' gegenüber dem Szenario ohne Hebel, je Hebel allein (die anderen auf der Grundstufe) und zusammen; zum Vergleich die Lücke ohne Hebel. Zusammen ist etwas mehr als die Summe, weil Delegation und Bürokratie auf die Arztzeit der übrigen Hebel wirken. Eigene Berechnung.'::INFO
FROM eff ORDER BY i;



-- ================================================================ 10
SELECT 'Optionen im Überblick: Belege, Zeit, Abwägungen' ::GUIDE_STEP;

SELECT 12::COL;
SELECT 'Keine Option schließt die Lücke allein und ohne Kosten. Je Option: ab wann sie wirkt, was eine Stufe im Szenario ' || getvariable('y1') || ' rechnerisch bringt (Lücke ohne Hebel: rund ' ||
       replace(format('{:,}', (round(getvariable('gap1') / 100) * 100)::INT), ',', '.') || ' volle Stellen), was belegt ist und was dagegen spricht.' || chr(10) || chr(10) ||
       string_agg('- **' || option || '** (' || wirkt_ab ||
                  CASE WHEN fx IS NOT NULL THEN '; ' || stufe || ': **' || CASE WHEN fx >= 0 THEN '+' ELSE '−' END || replace(format('{:,}', (round(abs(fx) / 100) * 100)::INT), ',', '.') || ' Stellen**' ELSE '' END ||
                  '): ' || belege || ' *Dagegen:* ' || abwaegung, chr(10) ORDER BY o) ||
       chr(10) || chr(10) || 'Die Stufen sind Annahmen in der Größenordnung der Belege, keine Empfehlung; zusammen wirken sie nicht einfach additiv.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE
FROM optfx;


-- ================================================================ 11
SELECT 'Vorbehalte und Quellen' ::GUIDE_STEP;

SELECT 12::COL;
SELECT '**Was diese Geschichte nicht sagt.** Sie misst Arztzeit mit den Gewichten der Bedarfsplanung, nicht mit tatsächlichen Stunden; ein voller Versorgungsauftrag zählt 1, auch wenn Ärzte länger oder kürzer arbeiten. Zu- und Abgänge sind aus der Altersstruktur berechnet (gleich viele je Jahrgang innerhalb einer Altersgruppe angenommen), keine gemeldeten Praxisaufgaben. Der Bedarf wächst im Szenario nur durch Zahl und Alter der Menschen, gewichtet mit den GKV-Ausgaben für alle Ärzte je Altersgruppe; ein Profil der Hausarztkontakte nach Alter ist nicht veröffentlicht. Er ist am Stand ' || getvariable('y0') ||
       ' gemessen, in dem schon Zulassungen frei sind. Neue Ärztinnen und Ärzte arbeiten im Szenario wie heute die Angestellten (' || (SELECT replace(round(value, 2)::VARCHAR, '.', ',') FROM par WHERE key = 'vza_je_kopf_neue') ||
       ' volle Stellen je Kopf); arbeiten sie wie heute alle im Mittel, ' ||
       (SELECT CASE WHEN abs(g) < 500 THEN 'gäbe es ' || getvariable('y1') || ' rechnerisch fast keine Lücke: Die Lücke entsteht vor allem aus der kürzeren Arbeitszeit je Kopf'
                    ELSE 'wäre die Lücke ' || getvariable('y1') || ' rund ' || replace(format('{:,}', (round(g / 100) * 100)::INT), ',', '.') || ' statt ' || replace(format('{:,}', (round(getvariable('gap1') / 100) * 100)::INT), ',', '.') || ' Stellen' END
        FROM (SELECT demand - heads * (SELECT value FROM par WHERE key = 'vza_je_kopf_bestand') AS g FROM base WHERE year = getvariable('y1'))) || '. Kleine Änderungen der Arbeitszeit wiegen schwer: Arbeiten alle, die bleiben, wie befragt ' ||
       (SELECT replace(v::VARCHAR, '.', ',') FROM ev WHERE key = 'bertelsmann_reduktion_stunden') || ' Stunden weniger je Woche (von ' || (SELECT round(v)::INT FROM ev WHERE key = 'bertelsmann_wochenstunden') ||
       '), fehlten rechnerisch weitere rund ' || (SELECT replace(format('{:,}', (round(b.fte * (SELECT v FROM ev WHERE key = 'bertelsmann_reduktion_stunden') / (SELECT v FROM ev WHERE key = 'bertelsmann_wochenstunden') / 100) * 100)::INT), ',', '.') FROM base b WHERE b.year = getvariable('y1')) ||
       ' Stellen. Der Rückblick-Test zeigt, wie stark Zugänge schwanken können. Die Hebel Delegation und Bürokratie setzen voraus, dass gewonnene Zeit in die Versorgung geht. Die Befragung endet ' || (SELECT max(year) FROM sv WHERE measure LIKE 'zu_wenig%' OR measure LIKE 'ha_%') ||
       '; die Entbudgetierung seit Oktober 2025 ist in den Honorardaten noch nicht zu sehen. Zusammenhänge sind zeitlich, keine Ursachen.'::MARKDOWN,
       'caution: Vorbehalte'::MARKDOWN_TONE;

SELECT 12::COL;
SELECT 'Quellen: KBV (Bundesarztregister, Honorarbericht nach § 87c SGB V, Versichertenbefragung 2006–' || (SELECT max(year) FROM sv WHERE measure LIKE 'zu_wenig%' OR measure LIKE 'ha_%') ||
       ' der Forschungsgruppe Wahlen, Terminservicestellen, Bedarfsplanung; zitiert mit Quellenangabe), Bundestag (BT-Drs. 21/1315), Bundesärztekammer (Ärztestatistik, Facharztanerkennungen), Destatis (Bevölkerung 12411/12421, Verbraucherpreise, Kostenstruktur der Arztpraxen; dl-de/by-2-0), Bundesamt für Soziale Sicherung (GKV-Altersausgabenprofile), OECD Health Statistics (CC BY 4.0), AG GGRdL (Einwohner je Land); Belege zu den Optionen: Zi, WIdO, Bertelsmann Stiftung, DHPA, MAGS NRW, KBV-Evaluationsbericht § 75a, Koalitionsvertrag 2025, GVSG und § 87a SGB V (Seiten und Abrufdaten in pipeline/hausaerzte/evidenz.csv). Szenario und Zerlegungen: eigene Berechnung, beschrieben in docs/methoden.md, Abschnitt 10. Mehr dazu: [Kassen und Haushalt, Tab Hausärzte](/gesundheitsausgaben-deutschland/d/insurance?tab=Haus%C3%A4rzte), [Daten](/gesundheitsausgaben-deutschland/d/data), [die Geschichte „Mehr als Alterung“](/gesundheitsausgaben-deutschland/geschichte/).'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
