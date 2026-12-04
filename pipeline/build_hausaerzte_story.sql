-- Hausärzte-Geschichte (hausaerzte/hausaerzte.sql): Arztzeit, Zu- und Abgänge, Nachfrage durch Alterung und ein
-- Szenario Angebot gegen Bedarf 2025 → 2035 mit Hebeln. Runs after build_hausaerzte.sql (ha_aerzte, ha_honorar)
-- and build_destatis.sql (macro). Method and assumptions: docs/methoden.md, Abschnitt 10.
--
-- In:  <out>/ha_aerzte.parquet, ha_honorar.parquet, macro.parquet
--      <raw>/destatis/12411-0005.csv (Bevölkerung 31.12. nach Altersjahren), 12421-0002.csv (Vorausberechnung V1–V5)
--      <raw>/intl/oecd_gp.csv (OECD, Ärzte nach Kategorie; pipeline/fetch/intl/NOTES.md)
--      <raw>/baek/anerkennungen.csv (Bundesärztekammer, Ärztestatistik, Tabelle 9; pipeline/fetch/baek/)
--      <raw>/kbv/versichertenbefragung/vb_long.csv, tss/tss_bund.csv (KBV-Versichertenbefragung 2006–2021,
--        Terminservicestellen), <raw>/kbv/bedarfsplanung/bp_kv.csv, bp_bund.csv (freie Hausarztzulassungen =
--        Niederlassungsmöglichkeiten, Mittelbereiche); all from pipeline/fetch/kbv/vb_bp_to_csv.py, see pipeline/fetch/kbv/NOTES.md
--      <raw>/kbv/bedarfsplanung/pb_geometrie_2025.csv, mb_hausaerzte_2025.csv, wfs_vg_ha_25_mittelbereiche.json,
--        <raw>/kbv/regional/kreis_hausaerzte.csv (Karte der Planungsbereiche, Alter je Kreis; regional_to_csv.py, NOTES section 5)
--      <out>/laender_total.parquet (Einwohner je Land)
--      <hdir>/*.csv  hand-typed figures with source, URL and page per row (pipeline/hausaerzte/):
--        evidenz.csv         zitierte Fakten zu den Optionen (Delegation, Bürokratie, Weiterbildung, …)
--        alter.csv           GKV-Ausgaben für ärztliche Versorgung je Versichertenjahr nach Alter (BAS; Gewichte der Nachfrage)
--        hebel.csv           die Stufen der Hebel im Szenario, mit Quelle der Spanne
--        optionen.csv        die Optionen im Überblick: Text mit Platzhaltern {key} für Werte aus evidenz.csv
-- Out: <out>/hag_fte.parquet       year, heads, fte (Bedarfsplanungs-Gewichte), fte_per_head, je 100 000 Einwohner,
--                                  angestellt / Teilzeit, Fälle (KBV) je Arzt nach Teilnahmeumfang
--      <out>/hag_flows.parquet     year, net entries (Zugänge, netto) and exits (Abgänge) from the age table
--      <out>/hag_backtest.parquet  Rückblick-Test: the group model with the rates 2014–2019, run 2019 → y0, against the register
--      <out>/hag_demand.parquet    year, variant, Bedarfsindex (2025 = 1) from population × age weights
--      <out>/hag_scenario.parquet  year, lever settings, supply_fte, demand_fte (V2, V1–V5 range), gap
--      <out>/hag_cohort.parquet    heads by age group in every Ruhestand × Weiterbildung run, y0 … y1
--      <out>/hag_levers.parquet    the lever settings (hebel.csv); hag_agew: the age weights of the demand
--      <out>/hag_survey.parquet, hag_regional.parquet, hag_regional_bund.parquet, hag_intl.parquet, hag_evidence.parquet,
--           hag_options.parquet, hag_nachwuchs.parquet
--      <out>/hag_params.parquet    key, value, note: every calibrated number the story cites
--      <out>/hag_pb.parquet        985 hausärztliche Planungsbereiche: Versorgungsgrad, Klasse, festgestellte (drohende)
--                                  Unterversorgung, Einwohner, freie Zulassungen (Schätzung), Kreis (≥ 90 %) mit Alter, WKT
--      <out>/hag_kreis.parquet     Hausärzte je Kreis und KV 2019–2025 (KBV I.1.1.8): über 65, Durchschnittsalter, je 100 000
-- Variables: raw, out, hdir (pipeline/hausaerzte), i18n_csv (pipeline/i18n_de.csv; German country names)

-- ---------------------------------------------------------------- parameters of the scenario (docs/methoden.md, 10)
SET VARIABLE y0 = (SELECT max(year) FROM read_parquet(getvariable('out') || '/ha_aerzte.parquet'));   -- base year: the latest register (31.12.)
SET VARIABLE y1 = 2035;                                                                                 -- horizon
SET VARIABLE cal_last = 5;   -- years of the register behind the entry level (the last five flows)
-- Bedarfsplanungs-Gewichte (Anrechnungsfaktoren) of Tabelle 8: voller Versorgungsauftrag / Anstellung über 30 h = 1,
-- dreiviertel / 20–30 h = 0,75, hälftig / 10–20 h = 0,5, bis 10 h = 0,25
CREATE OR REPLACE TEMP TABLE w8 AS SELECT * FROM (VALUES
  ('zulassung_voll', 1.0), ('zulassung_dreiviertel', 0.75), ('zulassung_haelftig', 0.5),
  ('angestellt_ueber30h', 1.0), ('angestellt_20_30h', 0.75), ('angestellt_10_20h', 0.5), ('angestellt_bis10h', 0.25)) t(measure, w);

-- ---------------------------------------------------------------- 1 Köpfe und Arztzeit (hag_fte)
CREATE OR REPLACE TEMP TABLE bar AS SELECT * FROM read_parquet(getvariable('out') || '/ha_aerzte.parquet') WHERE gruppe = 'hausaerzte';
CREATE OR REPLACE TEMP TABLE hon AS
SELECT year, sum(faelle) AS faelle, avg(aerzte) AS aerzte, avg(aerzte_tu) AS aerzte_tu, count(*) AS nq
FROM read_parquet(getvariable('out') || '/ha_honorar.parquet') WHERE gruppe = 'hausaerzte' GROUP BY year;
CREATE OR REPLACE TEMP TABLE hag_fte AS
WITH t AS (
  SELECT b.year,
         max(value) FILTER (WHERE measure = 'insgesamt') AS heads,
         sum(value) FILTER (WHERE tabelle = '8') AS heads8,
         sum(value * w) FILTER (WHERE tabelle = '8') AS fte8,
         sum(value * w) FILTER (WHERE tabelle = '8' AND measure LIKE 'angestellt%') / sum(value) FILTER (WHERE tabelle = '8' AND measure LIKE 'angestellt%') AS fph_angestellt,
         sum(value * w) FILTER (WHERE tabelle = '8' AND measure LIKE 'zulassung%') / sum(value) FILTER (WHERE tabelle = '8' AND measure LIKE 'zulassung%') AS fph_zugelassen,
         sum(value) FILTER (WHERE measure IN ('angestellt_einrichtung', 'angestellt_praxis')) AS angestellt,
         sum(value) FILTER (WHERE tabelle = '8' AND w < 1) AS teilzeit,
         sum(value) FILTER (WHERE measure IN ('alter_60_65', 'alter_ueber65')) AS ab60
  FROM bar b LEFT JOIN w8 USING (measure) GROUP BY b.year)
SELECT t.year, t.heads, t.fte8 / t.heads8 AS fte_per_head, t.heads * t.fte8 / t.heads8 AS fte,
       t.fph_angestellt, t.fph_zugelassen,
       100000 * t.heads / m.population AS heads_100k, 100000 * t.heads * t.fte8 / t.heads8 / m.population AS fte_100k,
       100 * t.angestellt / t.heads AS angestellt_pct, 100 * t.teilzeit / t.heads8 AS teilzeit_pct, 100 * t.ab60 / t.heads AS ab60_pct,
       m.population,
       h.faelle, h.aerzte_tu, CASE WHEN h.nq = 4 THEN h.faelle / h.aerzte_tu END AS faelle_je_vza,
       CASE WHEN h.nq = 4 THEN 100000 * h.faelle / m.population END AS faelle_je_100k
FROM t JOIN read_parquet(getvariable('out') || '/macro.parquet') m USING (year)
LEFT JOIN hon h USING (year)
ORDER BY year;
-- FTE = heads × (Σ Tabelle 8 × Gewicht / Σ Tabelle 8): Tabelle 8 lacks Jobsharing partners, so it is scaled to all heads
SELECT CASE WHEN count(*) = (SELECT count(DISTINCT year) FROM bar) AND min(fte_per_head) > 0.8 AND max(fte_per_head) <= 1
            THEN 'ok: hag_fte ' || min(year) || '–' || max(year) || ', VZÄ je Kopf ' || round(max(fte_per_head) FILTER (WHERE year = (SELECT min(year) FROM bar)), 3) || ' → ' || round(max(fte_per_head) FILTER (WHERE year = getvariable('y0')), 3)
            ELSE error('hag_fte: years missing or FTE per head out of range') END FROM hag_fte;
COPY (FROM hag_fte) TO (getvariable('out') || '/hag_fte.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- 2 Zu- und Abgänge aus der Altersstruktur (hag_flows)
-- Altersgruppen des Bundesarztregisters (Tabelle 3) mit ihrer Breite in Jahren; unter 35 ab 30, über 65 offen.
-- Annahme: innerhalb einer Gruppe gleich viele je Altersjahr. Dann wechseln je Jahr n_g / Breite_g Ärzte in die nächste
-- Gruppe, und Zugänge (netto) minus Abgänge einer Gruppe = Δn_g − Zufluss + Abfluss.
-- Gruppen unter 60: der Saldo ist positiv (Facharztabschluss, Wechsel aus der Klinik) = Zugänge, netto;
-- 60 und älter: negativ = Abgänge (Ruhestand, Tod, Wechsel), als Rate je Kopf (Abgangsrate).
CREATE OR REPLACE TEMP TABLE ag AS SELECT * FROM (VALUES
  ('alter_bis34', 1, 30, 34, 'unter 35'), ('alter_35_39', 2, 35, 39, '35–39'), ('alter_40_49', 3, 40, 49, '40–49'),
  ('alter_50_59', 4, 50, 59, '50–59'), ('alter_60_65', 5, 60, 65, '60–65'), ('alter_ueber65', 6, 66, NULL, 'über 65')) t(measure, g, a0, a1, ag_de);
CREATE OR REPLACE TEMP TABLE agn AS
SELECT b.year, ag.g, ag.a0, ag.a1, ag.ag_de, b.value AS n, ag.a1 - ag.a0 + 1 AS width
FROM bar b JOIN ag USING (measure);
CREATE OR REPLACE TEMP TABLE flow_g AS
SELECT c.year, c.g, c.ag_de, p.n AS n0, c.n AS n1,
       coalesce(pp.n / pp.width, 0) AS inflow, coalesce(p.n / c.width, 0) AS outflow,
       (c.n - p.n) - coalesce(pp.n / pp.width, 0) + coalesce(p.n / c.width, 0) AS saldo
FROM agn c JOIN agn p ON p.g = c.g AND p.year = c.year - 1
LEFT JOIN agn pp ON pp.g = c.g - 1 AND pp.year = c.year - 1;
CREATE OR REPLACE TEMP TABLE hag_flows AS
SELECT year, sum(saldo) FILTER (WHERE g <= 4) AS zugaenge, -sum(saldo) FILTER (WHERE g >= 5) AS abgaenge,
       sum(n1) - sum(n0) AS saldo
FROM flow_g GROUP BY year ORDER BY year;
-- check: Zugänge − Abgänge = Veränderung der Köpfe (exakt, die Durchflüsse heben sich auf)
SELECT CASE WHEN max(abs(zugaenge - abgaenge - saldo)) < 1e-6 THEN 'ok: Zugänge − Abgänge = Veränderung' ELSE error('hag_flows: flows do not add up') END FROM hag_flows;

-- Gruppenmodell: n_g(t+1) = n_g(t) − n_g(t)/Breite_g + n_{g−1}(t)/Breite_{g−1} + Z_g + r_g · n_g(t)
--   Z_g  Zugänge (netto) je Jahr in den Gruppen unter 50 (Mittel), r_g Saldo je Kopf ab 50 (negativ = Abgänge).
-- Die Parameter sind Mittel über ein Fenster von Jahren; so gibt das Modell im Mittel die Bewegung dieser Jahre wieder.
CREATE OR REPLACE TEMP TABLE gpar AS
WITH w AS (SELECT * FROM (VALUES ('scen', getvariable('y0') - getvariable('cal_last') + 1, getvariable('y0')),
                                 ('fit2019', (SELECT min(year) FROM flow_g), 2019)) t(win, f, l))
SELECT w.win, c.g, any_value(c.ag_de) AS ag_de, any_value(a.width) AS width,
       CASE WHEN c.g <= 3 THEN avg(c.saldo) END AS z,
       CASE WHEN c.g >= 4 THEN sum(c.saldo) / sum(c.n0) END AS r
FROM w JOIN flow_g c ON c.year BETWEEN w.f AND w.l
JOIN (SELECT DISTINCT g, width FROM agn) a ON a.g = c.g
GROUP BY w.win, c.g;
SET VARIABLE e_base = (SELECT sum(z) FROM gpar WHERE win = 'scen');
SET VARIABLE h66 = (SELECT -r FROM gpar WHERE win = 'scen' AND g = 6);
SELECT CASE WHEN getvariable('e_base') > 0 AND getvariable('h66') BETWEEN 0.05 AND 0.5
            THEN 'ok: Zugänge unter 50 ' || round(getvariable('e_base')) || ' je Jahr, Abgangsrate über 65: ' || round(100 * getvariable('h66'), 1) || ' %'
            ELSE error('gpar') END;

-- ---------------------------------------------------------------- 4 Nachfrage: Bevölkerung × Altersgewicht (hag_demand)
-- Bevölkerung im Jahresmittel nach 5-Jahres-Gruppen (wie pipeline/demography/prepare.sql): bis y0 Fortschreibung
-- (12411-0005), danach die Varianten V1–V5 der 16. koordinierten Bevölkerungsvorausberechnung (12421-0002).
-- Gewicht je Altersgruppe: GKV-Ausgaben für ärztliche Versorgung je Versichertenjahr (BAS, Altersausgabenprofile,
-- alle Ärzte; <hdir>/alter.csv), ab 15 Jahren (Kinder behandeln vor allem Kinder- und Jugendärzte, die hier nicht
-- zu den Hausärzten zählen). 85+: Mittel der BAS-Werte 85–89, 90–94, 95+ gewichtet mit der Bevölkerung y0 + 1 (V2).
CREATE OR REPLACE TEMP TABLE hist_end AS
SELECT year(time::DATE) AS year,
       least(5 * (coalesce(try_cast(regexp_extract("2_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), 85) // 5), 85) AS age_from,
       sum(try_cast(value AS BIGINT)) AS pop
FROM read_csv(getvariable('raw') || '/destatis/12411-0005.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'BEVSTD' AND "2_variable_attribute_code" IS NOT NULL
GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE proj1 AS
SELECT year(time::DATE) AS year, "2_variable_attribute_code" AS vcode,
       coalesce(try_cast(regexp_extract("4_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), 100) AS age,
       sum(try_cast(replace(value, ',', '.') AS DOUBLE) * 1000) AS pop
FROM read_csv(getvariable('raw') || '/destatis/12421-0002.csv', delim = ';', all_varchar = true)
WHERE "3_variable_attribute_code" IS NULL AND "4_variable_attribute_code" IS NOT NULL
  AND "4_variable_attribute_code" NOT LIKE '%INSG%'
  AND "2_variable_attribute_code" IN ('BEV-VARIANTE-01', 'BEV-VARIANTE-02', 'BEV-VARIANTE-03', 'BEV-VARIANTE-04', 'BEV-VARIANTE-05')
GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE proj_end AS SELECT year, vcode, least(5 * (age // 5), 85) AS age_from, sum(pop) AS pop FROM proj1 GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE popv AS
WITH h AS (SELECT a.year, 'Ist' AS variant, a.age_from, (a.pop + b.pop) / 2.0 AS pop
           FROM hist_end a JOIN hist_end b ON b.year = a.year - 1 AND b.age_from = a.age_from),
p AS (SELECT a.year, CASE a.vcode WHEN 'BEV-VARIANTE-01' THEN 'V1' WHEN 'BEV-VARIANTE-02' THEN 'V2' WHEN 'BEV-VARIANTE-03' THEN 'V3'
                                  WHEN 'BEV-VARIANTE-04' THEN 'V4' ELSE 'V5' END AS variant, a.age_from,
             (a.pop + coalesce(b.pop, (SELECT h2.pop FROM hist_end h2 WHERE h2.year = a.year - 1 AND h2.age_from = a.age_from))) / 2.0 AS pop
      FROM proj_end a LEFT JOIN proj_end b ON b.vcode = a.vcode AND b.year = a.year - 1 AND b.age_from = a.age_from
      WHERE a.year > getvariable('y0'))
SELECT * FROM h UNION ALL SELECT * FROM p;

CREATE OR REPLACE TEMP TABLE alter_raw AS
FROM read_csv(getvariable('hdir') || '/alter.csv', header = true, quote = '"', columns = {'age_from': 'INT', 'age_to': 'INT', 'sex': 'VARCHAR', 'value': 'DOUBLE', 'unit': 'VARCHAR', 'year': 'VARCHAR', 'source': 'VARCHAR', 'source_url': 'VARCHAR', 'page': 'VARCHAR'})
WHERE source LIKE 'BAS%' AND sex = 'both';
CREATE OR REPLACE TEMP TABLE agew AS
WITH p85 AS (SELECT CASE WHEN age < 90 THEN 85 WHEN age < 95 THEN 90 ELSE 95 END AS a, sum(pop) AS pop
             FROM proj1 WHERE vcode = 'BEV-VARIANTE-02' AND year = getvariable('y0') + 1 AND age >= 85 GROUP BY 1)
SELECT age_from, CASE WHEN age_from < 15 THEN 0 ELSE value END AS w, value AS eur FROM alter_raw WHERE age_from < 85
UNION ALL
SELECT 85, sum(r.value * p.pop) / sum(p.pop), sum(r.value * p.pop) / sum(p.pop) FROM alter_raw r JOIN p85 p ON p.a = r.age_from;
SELECT CASE WHEN count(*) = 18 AND count(*) FILTER (WHERE w IS NULL) = 0 THEN 'ok: 18 Altersgewichte (BAS)' ELSE error('agew: 18 age groups expected') END FROM agew;

CREATE OR REPLACE TEMP TABLE hag_demand AS
WITH b AS (SELECT sum(p.pop * a.w) AS dw, sum(p.pop) FILTER (WHERE p.age_from >= 15) AS n15 FROM popv p JOIN agew a USING (age_from)
           WHERE p.variant = 'Ist' AND p.year = getvariable('y0')),
v AS (SELECT variant, year, sum(p.pop * a.w) AS dw, sum(p.pop) FILTER (WHERE p.age_from >= 15) AS n15,
             sum(p.pop) FILTER (WHERE p.age_from >= 65) / sum(p.pop) AS share65
      FROM popv p JOIN agew a USING (age_from) WHERE p.year >= getvariable('y0') - 12 GROUP BY ALL)
SELECT v.variant, v.year, v.dw / b.dw AS demand_ix, v.n15 / b.n15 AS pop15_ix, 100 * v.share65 AS share65
FROM v, b ORDER BY variant, year;
SELECT CASE WHEN abs(demand_ix - 1) < 1e-12 THEN 'ok: Bedarfsindex ' || getvariable('y0') || ' = 1' ELSE error('hag_demand base') END
FROM hag_demand WHERE variant = 'Ist' AND year = getvariable('y0');
COPY (FROM hag_demand) TO (getvariable('out') || '/hag_demand.parquet') (FORMAT parquet);
COPY (SELECT age_from, CASE WHEN age_from = 85 THEN '85+' ELSE age_from || '–' || (age_from + 4) END AS age, w, eur, (SELECT max(year)::INT FROM alter_raw) AS year FROM agew ORDER BY age_from)
TO (getvariable('out') || '/hag_agew.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- 5 Nachwuchs: Facharztanerkennungen (hag_nachwuchs)
CREATE OR REPLACE TEMP TABLE anerk AS
FROM read_csv(getvariable('raw') || '/baek/anerkennungen.csv', header = true, quote = '"', all_varchar = true);
CREATE OR REPLACE TEMP TABLE hag_nachwuchs AS
SELECT f.year, f.zugaenge, f.abgaenge, f.saldo,
       (SELECT sum(a.value::DOUBLE) FROM anerk a WHERE a.year::INT = f.year AND a.fach = 'Allgemeinmedizin') AS anerkennungen
FROM hag_flows f ORDER BY year;
-- Köpfe (netto, unter 50) je Anerkennung Allgemeinmedizin, Mittel des Fensters: übersetzt zusätzliche Anerkennungen in Zugänge
SET VARIABLE per_anerk = (SELECT getvariable('e_base') / avg(anerkennungen) FROM hag_nachwuchs
                          WHERE year > getvariable('y0') - getvariable('cal_last') AND anerkennungen IS NOT NULL);
SELECT CASE WHEN getvariable('per_anerk') BETWEEN 0.3 AND 2 THEN 'ok: ' || round(getvariable('per_anerk'), 2) || ' Zugänge je Anerkennung Allgemeinmedizin'
            ELSE error('per_anerk out of range: ' || getvariable('per_anerk')) END;
COPY (FROM hag_nachwuchs) TO (getvariable('out') || '/hag_nachwuchs.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- 6 Szenario 2025 → 2035 mit Hebeln (hag_scenario)
CREATE OR REPLACE TEMP TABLE hebel AS
FROM read_csv(getvariable('hdir') || '/hebel.csv', header = true, quote = '"',
              columns = {'lever': 'VARCHAR', 'o': 'INT', 'option': 'VARCHAR', 'short': 'VARCHAR', 'value': 'DOUBLE', 'from_year': 'INT', 'full_year': 'INT', 'is_default': 'BOOLEAN', 'note': 'VARCHAR'});
SELECT CASE WHEN count(*) FILTER (WHERE is_default) = 4 AND count(DISTINCT lever) = 4 THEN 'ok: vier Hebel mit je einer Grundeinstellung' ELSE error('hebel.csv') END FROM hebel;
COPY (FROM hebel ORDER BY lever, o) TO (getvariable('out') || '/hag_levers.parquet') (FORMAT parquet);

-- runs: Rückblick-Test (Parameter 2014–2019, gerechnet 2019 → y0) and every Ruhestand × Weiterbildung setting
CREATE OR REPLACE TEMP TABLE runs AS
SELECT 'backtest' AS run, 'fit2019' AS win, 2019 AS y_start, getvariable('y0') AS y_end, 0::DOUBLE AS k, 0::DOUBLE AS extra, NULL::INT AS extra_from,
       NULL::VARCHAR AS ruhestand, NULL::VARCHAR AS weiterbildung
UNION ALL
SELECT r.option || ' / ' || w.option, 'scen', getvariable('y0'), getvariable('y1'), r.value, w.value * getvariable('per_anerk'), w.from_year,
       r.option, w.option
FROM hebel r, hebel w WHERE r.lever = 'ruhestand' AND w.lever = 'weiterbildung';

-- the recursion: one row per (run, year) with the six groups as a list (n: alle, o: nur der Bestand des Startjahres);
-- über 65: Abgangsrate 1 / (1 / h + k), also im Mittel k Jahre länger tätig; zusätzliche Zugänge verteilt wie Z_g
CREATE OR REPLACE TEMP TABLE rp AS
SELECT r.run, any_value(r.y_end) AS y_end, any_value(r.extra) AS extra, any_value(r.extra_from) AS extra_from,
       list(p.width ORDER BY p.g) AS w, list(coalesce(p.z, 0) ORDER BY p.g) AS z, list(coalesce(p.r, 0) ORDER BY p.g) AS rr,
       1 / (1 / -max(p.r) FILTER (WHERE p.g = 6) + any_value(r.k)) AS h6, sum(p.z) AS zsum
FROM runs r JOIN gpar p ON p.win = r.win GROUP BY r.run;
CREATE OR REPLACE TEMP TABLE gstate AS
WITH RECURSIVE m(run, year, n, o) AS (
  SELECT r.run, r.y_start, list(a.n::DOUBLE ORDER BY a.g), list(a.n::DOUBLE ORDER BY a.g) FROM runs r JOIN agn a ON a.year = r.y_start GROUP BY ALL
  UNION ALL
  SELECT m.run, m.year + 1,
         list_transform(range(1, 7), lambda g:
             m.n[g] - CASE WHEN g <= 5 THEN m.n[g] / r.w[g] ELSE 0 END
                    + CASE WHEN g > 1 THEN m.n[g - 1] / r.w[g - 1] ELSE 0 END
                    + r.z[g] * (1 + CASE WHEN r.extra_from IS NOT NULL AND m.year + 1 >= r.extra_from THEN r.extra / r.zsum ELSE 0 END)
                    + CASE WHEN g = 6 THEN -r.h6 * m.n[g] ELSE r.rr[g] * m.n[g] END),
         list_transform(range(1, 7), lambda g:
             m.o[g] - CASE WHEN g <= 5 THEN m.o[g] / r.w[g] ELSE 0 END
                    + CASE WHEN g > 1 THEN m.o[g - 1] / r.w[g - 1] ELSE 0 END
                    + CASE WHEN g = 6 THEN -r.h6 * m.o[g] WHEN g >= 4 THEN least(r.rr[g], 0) * m.o[g] ELSE 0 END)
  FROM m JOIN rp r ON r.run = m.run
  WHERE m.year < r.y_end)
SELECT m.run, r.ruhestand, r.weiterbildung, m.year, m.n, m.o, list_sum(m.n) AS heads, list_sum(m.o) AS heads_old
FROM m JOIN runs r USING (run);

-- Köpfe je Altersgruppe in jedem Lauf (Altersaufbau im Szenario)
COPY (
SELECT s.ruhestand, s.weiterbildung, s.year, a.g, a.ag_de, s.n[a.g] AS n, s.o[a.g] AS n_old
FROM gstate s, (SELECT DISTINCT g, ag_de FROM agn) a WHERE s.run <> 'backtest' ORDER BY ALL
) TO (getvariable('out') || '/hag_cohort.parquet') (FORMAT parquet);

-- Rückblick-Test: Köpfe y0 im Modell (Parameter bis 2019) gegen das Register
CREATE OR REPLACE TEMP TABLE hag_backtest AS
SELECT s.year, a.g, a.ag_de, s.n[a.g] AS model, a.n AS register
FROM gstate s JOIN agn a ON a.year = s.year WHERE s.run = 'backtest' ORDER BY year, g;
COPY (FROM hag_backtest) TO (getvariable('out') || '/hag_backtest.parquet') (FORMAT parquet);
SELECT 'Rückblick-Test ' || getvariable('y0') || ': Modell ' || round(sum(model)) || ' / Register ' || sum(register) || ' Köpfe (' || round(100 * (sum(model) / sum(register) - 1), 1) || ' %)'
FROM hag_backtest WHERE year = getvariable('y0');

-- Vollzeitäquivalente: Bestand des Startjahres × VZÄ je Kopf y0, Zugänge danach × VZÄ je Kopf der angestellten
-- Hausärzte y0 (Annahme: Neue arbeiten im Umfang wie heute die Angestellten). Hebel Delegation d und Bürokratie z
-- (Anteil b der Arztzeit für Bürokratie, evidenz.csv): die frei werdende Arztzeit geht in die Versorgung,
-- wirksame VZÄ = VZÄ / (1 − d − b · z), linear aufgebaut von from_year bis full_year.
SET VARIABLE f_stock = (SELECT fte_per_head FROM hag_fte WHERE year = getvariable('y0'));
SET VARIABLE f_new = (SELECT fph_angestellt FROM hag_fte WHERE year = getvariable('y0'));
SET VARIABLE fte0 = (SELECT fte FROM hag_fte WHERE year = getvariable('y0'));
SET VARIABLE pat_per_fte = (SELECT faelle_je_vza / 4 FROM hag_fte WHERE faelle_je_vza IS NOT NULL ORDER BY year DESC LIMIT 1);
-- Anteil der Arztzeit für Bürokratie: Praxismanagement / Wochenarbeitszeit der Praxisinhaber im hausärztlichen Bereich (Zi-Praxis-Panel)
CREATE OR REPLACE TEMP TABLE evid AS
FROM read_csv(getvariable('hdir') || '/evidenz.csv', header = true, quote = '"', all_varchar = true);
SET VARIABLE buero_share = (SELECT max(value::DOUBLE) FILTER (WHERE key = 'zipp_praxismanagement_ha') / max(value::DOUBLE) FILTER (WHERE key = 'zipp_wochenstunden_ha') FROM evid);
SELECT CASE WHEN getvariable('buero_share') BETWEEN 0.05 AND 0.5 THEN 'ok: Bürokratie ' || round(100 * getvariable('buero_share'), 1) || ' % der Arztzeit' ELSE error('buero_share') END;
-- the Stufe „KBV-Vorschläge“ of hebel.csv = 8 of 61 Arbeitstage (evidenz.csv)
SELECT CASE WHEN abs(h.value - e.v) < 0.005 THEN 'ok: Stufe KBV-Vorschläge = ' || round(e.v, 3) ELSE error('hebel.csv: KBV-Vorschläge ' || h.value || ' differs from evidenz.csv ' || e.v) END
FROM hebel h, (SELECT max(value::DOUBLE) FILTER (WHERE key = 'kbv_buerokratie_entlastung') / max(value::DOUBLE) FILTER (WHERE key = 'kbv_buerokratie_tage') AS v FROM evid) e
WHERE h.lever = 'buerokratie' AND h.option = 'KBV-Vorschläge';
CREATE OR REPLACE TEMP TABLE ramp AS
SELECT h.lever, h.option, h.o, h.value, y.year,
       h.value * greatest(0, least(1, (y.year - h.from_year + 1) / (h.full_year - h.from_year + 1))) AS eff
FROM hebel h, (SELECT unnest(range(getvariable('y0'), getvariable('y1') + 1)) AS year) y
WHERE h.lever IN ('delegation', 'buerokratie');
CREATE OR REPLACE TEMP TABLE dem AS
SELECT year, max(demand_ix) FILTER (WHERE variant IN ('V2', 'Ist')) AS d, min(demand_ix) AS d_lo, max(demand_ix) AS d_hi
FROM hag_demand WHERE variant <> 'Ist' OR year <= getvariable('y0') GROUP BY year;
CREATE OR REPLACE TEMP TABLE hag_scenario AS
SELECT s.ruhestand, s.weiterbildung, d.option AS delegation, b.option AS buerokratie, s.year,
       s.heads, s.heads_old,
       s.heads_old * getvariable('f_stock') + (s.heads - s.heads_old) * getvariable('f_new') AS fte,
       (s.heads_old * getvariable('f_stock') + (s.heads - s.heads_old) * getvariable('f_new')) / (1 - d.eff - getvariable('buero_share') * b.eff) AS fte_eff,
       getvariable('fte0') * dm.d AS demand, getvariable('fte0') * dm.d_lo AS demand_lo, getvariable('fte0') * dm.d_hi AS demand_hi
FROM gstate s
JOIN ramp d ON d.lever = 'delegation' AND d.year = s.year
JOIN ramp b ON b.lever = 'buerokratie' AND b.year = s.year
JOIN dem dm ON dm.year = s.year
WHERE s.run <> 'backtest';
-- checks: base year = register FTE in every setting; 81 settings × years
SELECT CASE WHEN max(abs(fte_eff - getvariable('fte0'))) < 1e-6 AND max(abs(demand - getvariable('fte0'))) < 1e-6
            THEN 'ok: Basisjahr ' || getvariable('y0') || ' = ' || round(getvariable('fte0')) || ' VZÄ (Register), Bedarf = Angebot' ELSE error('hag_scenario: base year') END
FROM hag_scenario WHERE year = getvariable('y0');
SELECT CASE WHEN count(DISTINCT (ruhestand, weiterbildung, delegation, buerokratie)) = 81 THEN 'ok: 81 Einstellungen' ELSE error('hag_scenario: settings') END FROM hag_scenario;
COPY (SELECT *, demand - fte_eff AS gap, (demand - fte_eff) * getvariable('pat_per_fte') AS gap_patients FROM hag_scenario ORDER BY ALL)
TO (getvariable('out') || '/hag_scenario.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- 7 Internationaler Vergleich (hag_intl, OECD, CC BY 4.0)
-- General practitioners (EMPLGENP) je 1 000 Einwohner und in % aller Ärzte; das jüngste Jahr je Land seit y0 − 3;
-- nur OECD-Mitglieder (Liste wie geschichte/geschichte.sql)
COPY (
WITH o AS (FROM read_csv(getvariable('raw') || '/intl/oecd_gp.csv')
           WHERE HEALTH_PROF = 'EMPLGENP' AND OBS_VALUE IS NOT NULL
             AND REF_AREA IN ('AUS','AUT','BEL','CAN','CHE','CHL','COL','CRI','CZE','DEU','DNK','ESP','EST','FIN','FRA','GBR','GRC','HUN','IRL','ISL','ISR','ITA','JPN','KOR','LTU','LUX','LVA','MEX','NLD','NOR','NZL','POL','PRT','SVK','SVN','SWE','TUR','USA')),
w AS (SELECT REF_AREA AS iso3, any_value("Reference area") AS country, TIME_PERIOD AS year,
             max(OBS_VALUE) FILTER (WHERE UNIT_MEASURE = '10P3HB') AS gp_per_1000,
             max(OBS_VALUE) FILTER (WHERE UNIT_MEASURE = 'PT_WR_PRF_HLTH') AS gp_pct_physicians,
             max(OBS_VALUE) FILTER (WHERE UNIT_MEASURE = 'PS') AS gp_persons
      FROM o GROUP BY ALL)
SELECT w.* REPLACE (coalesce(i.de, w.country) AS country) FROM w
LEFT JOIN read_csv(getvariable('i18n_csv'), header = true, delim = ',', quote = '"', columns = {'en': 'VARCHAR', 'de': 'VARCHAR'}) i ON i.en = w.country
WHERE gp_per_1000 IS NOT NULL ORDER BY iso3, year
) TO (getvariable('out') || '/hag_intl.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- 8 die Kennzahlen, die die Geschichte nennt (hag_params)
COPY (
SELECT * FROM (VALUES
  ('y0', getvariable('y0')::DOUBLE, 'Basisjahr: jüngstes Bundesarztregister (31.12.)'),
  ('y1', getvariable('y1')::DOUBLE, 'Horizont des Szenarios'),
  ('cal_from', (getvariable('y0') - getvariable('cal_last') + 1)::DOUBLE, 'erstes Jahr des Parameterfensters (Zugänge, Abgangsraten)'),
  ('zugaenge_je_jahr', getvariable('e_base'), 'Zugänge (netto) in die Gruppen unter 50 je Jahr, Mittel des Fensters'),
  ('abgangsrate_ueber65', getvariable('h66'), 'Abgangsrate je Kopf und Jahr über 65, Mittel des Fensters'),
  ('jahre_nach_65', 1 / getvariable('h66'), 'mittlere Verweildauer über 65 (1 / Abgangsrate), Jahre'),
  ('zugaenge_je_anerkennung', getvariable('per_anerk'), 'Zugänge (netto, unter 50) je Facharztanerkennung Allgemeinmedizin, Mittel des Fensters'),
  ('vza_je_kopf_bestand', getvariable('f_stock'), 'VZÄ je Kopf y0 (alle Hausärzte, Bedarfsplanungsgewichte)'),
  ('vza_je_kopf_neue', getvariable('f_new'), 'VZÄ je Kopf y0 der angestellten Hausärzte: Annahme für alle Zugänge'),
  ('vza_basis', getvariable('fte0'), 'VZÄ y0 = Angebot = Bedarf im Basisjahr'),
  ('patienten_je_vza', getvariable('pat_per_fte'), 'Behandlungsfälle je Quartal je Arzt nach Teilnahmeumfang (KBV, letztes volles Jahr)'),
  ('buero_anteil', getvariable('buero_share'), 'Anteil der Arztzeit für Bürokratie (evidenz.csv)'),
  ('backtest_modell', (SELECT sum(model) FROM hag_backtest WHERE year = getvariable('y0')), 'Rückblick-Test: Köpfe y0 im Modell (Parameter 2014–2019)'),
  ('backtest_register', (SELECT sum(register) FROM hag_backtest WHERE year = getvariable('y0')), 'Rückblick-Test: Köpfe y0 im Register')
) t(key, value, note)
) TO (getvariable('out') || '/hag_params.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- 9 zitierte Zahlen: Befragung, Belege, Optionen
-- KBV-Versichertenbefragung (Forschungsgruppe Wahlen) und Terminservicestellen: nur die Anteile und Zahlen, die die
-- Geschichte zitiert, je Jahr mit Frage, Basis und Seite (zitiert, die Berichte selbst werden nicht weitergegeben)
COPY (
SELECT year::INT AS year, measure, measure_de, value::DOUBLE AS value, unit, base, question, source_url, page
FROM read_csv(getvariable('raw') || '/kbv/versichertenbefragung/vb_long.csv', header = true, quote = '"', all_varchar = true)
WHERE measure IN ('zu_wenig_hausaerzte_wohnort', 'probleme_hausarzt_finden', 'probleme_hausarzt_finden_alle', 'ha_termin_keine_wartezeit', 'ha_termin_ueber_3_tage')
  AND NOT (measure = 'ha_termin_keine_wartezeit' AND year::INT < 2008)   -- 2006: andere Basis (nur beim Hausarzt gewesen)
UNION ALL
SELECT year::INT, measure, 'Terminservicestellen (116117): vermittelte Termine', value::DOUBLE, unit, NULL, NULL, source_url, page
FROM read_csv(getvariable('raw') || '/kbv/versichertenbefragung/tss/tss_bund.csv', header = true, quote = '"', all_varchar = true)
WHERE measure IN ('tss_hausaerzte', 'tss_alle_arztgruppen')
ORDER BY measure, year
) TO (getvariable('out') || '/hag_survey.parquet') (FORMAT parquet);
COPY (FROM evid ORDER BY topic, key) TO (getvariable('out') || '/hag_evidence.parquet') (FORMAT parquet);

-- Optionen (optionen.csv): {key} → Wert aus evidenz.csv, {key@year} → dessen Jahr, {p:name} → eine Kennzahl hier
CREATE OR REPLACE TEMP TABLE fmt AS
SELECT key, CASE WHEN unit ILIKE '%jahr%' AND unit NOT ILIKE '%/jahr%' AND unit NOT ILIKE '%je %' AND value::DOUBLE BETWEEN 1900 AND 2100 THEN value::DOUBLE::INT::VARCHAR   -- a year
                 WHEN value::DOUBLE = round(value::DOUBLE) THEN replace(format('{:,}', value::DOUBLE::BIGINT), ',', '.') ELSE replace(value, '.', ',') END AS txt, year
FROM evid WHERE try_cast(value AS DOUBLE) IS NOT NULL;
CREATE OR REPLACE TEMP TABLE pfmt AS SELECT * FROM (VALUES
  ('jahre_nach_65', round(1 / getvariable('h66'))::INT::VARCHAR),
  ('faelle_mio', (SELECT round(faelle / 1e6)::INT::VARCHAR FROM hag_fte WHERE faelle_je_vza IS NOT NULL ORDER BY year DESC LIMIT 1)),
  -- hausärztliche Videosprechstunden je 100 Behandlungsfälle: Videosprechstunden × hausärztlicher Anteil / Fälle (KBV)
  ('video_je_100_faelle', (SELECT replace(round(100 * 1e6 * max(value::DOUBLE) FILTER (WHERE key = 'zi_video_2024') * max(value::DOUBLE) FILTER (WHERE key = 'zi_video_anteil_ha') / 100
                                              / (SELECT faelle FROM hag_fte WHERE faelle_je_vza IS NOT NULL ORDER BY year DESC LIMIT 1), 1)::VARCHAR, '.', ',') FROM evid)),
  ('auszahlungsquote', (SELECT replace(round(avg(auszahlungsquote_pct), 1)::VARCHAR, '.', ',') FROM read_parquet(getvariable('out') || '/ha_honorar.parquet')
                         WHERE gruppe = 'hausaerzte' AND year = (SELECT max(year) FROM hag_fte WHERE faelle_je_vza IS NOT NULL)))) t(key, txt);
CREATE OR REPLACE TEMP TABLE subst AS
SELECT '{' || key || '}' AS k, txt AS v FROM fmt UNION ALL SELECT '{' || key || '@year}', year FROM evid UNION ALL SELECT '{p:' || key || '}', txt FROM pfmt;
CREATE OR REPLACE TEMP TABLE opt AS
FROM read_csv(getvariable('hdir') || '/optionen.csv', header = true, quote = '"', all_varchar = true);
CREATE OR REPLACE TEMP TABLE hag_options AS
WITH m AS (SELECT map(list(k), list(v)) AS m FROM subst)
SELECT o.o::INT AS o, o.option, o.lever, o.stufe, o.wirkt_ab, o.abwaegung,
       list_reduce(list_prepend(o.belege, regexp_extract_all(o.belege, '\{[^}]+\}')), lambda acc, k: replace(acc, k, coalesce(m.m[k], '??' || k))) AS belege
FROM opt o, m;
SELECT CASE WHEN count(*) FILTER (WHERE belege LIKE '%??%' OR belege LIKE '%{%') = 0 THEN 'ok: Optionen, alle Platzhalter ersetzt'
            ELSE error('optionen.csv: unknown placeholder in ' || string_agg(option, ', ') FILTER (WHERE belege LIKE '%??%' OR belege LIKE '%{%')) END FROM hag_options;
COPY (FROM hag_options ORDER BY o) TO (getvariable('out') || '/hag_options.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- 10 Bedarfsplanung: freie Hausarztzulassungen je KV und Land (hag_regional, hag_regional_bund)
-- bp_kv.csv: KBV-Auswertung der Meldungen der KVen (Niederlassungsmöglichkeiten, Messgröße offene_sitze) und Mittelbereiche nach Versorgungsgrad (KBV-Gesundheitsdaten);
-- KV Nordrhein und Westfalen-Lippe zusammen = Nordrhein-Westfalen. Einwohner je Land: Gesundheitsausgaben / je Einwohner (laender_total).
CREATE OR REPLACE TEMP TABLE bpk AS
FROM read_csv(getvariable('raw') || '/kbv/bedarfsplanung/bp_kv.csv', header = true, quote = '"', all_varchar = true);
COPY (
WITH l AS (SELECT iso, land, total_mio * 1e6 / per_head_eur AS pop FROM read_parquet(getvariable('out') || '/laender_total.parquet')
           WHERE year = (SELECT max(year) FROM read_parquet(getvariable('out') || '/laender_total.parquet')) AND iso <> 'DE'),
k AS (SELECT stand::DATE AS stand, land_code AS iso, measure, sum(value::DOUBLE) AS value, string_agg(DISTINCT kv, ', ') AS kv FROM bpk GROUP BY ALL)
SELECT k.stand, year(k.stand) AS year, k.iso, l.land, k.kv, k.measure, k.value, l.pop,
       CASE WHEN k.measure = 'offene_sitze' THEN 100000 * k.value / l.pop END AS je_100k
FROM k JOIN l USING (iso) ORDER BY measure, stand, iso
) TO (getvariable('out') || '/hag_regional.parquet') (FORMAT parquet);
COPY (
SELECT stand::DATE AS stand, measure, value::DOUBLE AS value, source_url, note
FROM read_csv(getvariable('raw') || '/kbv/bedarfsplanung/bp_bund.csv', header = true, quote = '"', all_varchar = true) WHERE stand IS NOT NULL ORDER BY measure, stand
) TO (getvariable('out') || '/hag_regional_bund.parquet') (FORMAT parquet);
-- check: KV-Summe = Bundeswert der freien Zulassungen je Stichtag (±10, Rundung der KV-Meldungen)
SELECT CASE WHEN max(abs(k.s - b.v)) <= 10 THEN 'ok: freie Zulassungen, Summe der KVen = Bund (max. Abweichung ' || round(max(abs(k.s - b.v)), 2) || ')' ELSE error('freie Zulassungen: KVen ≠ Bund') END
FROM (SELECT stand, sum(value::DOUBLE) AS s FROM bpk WHERE measure = 'offene_sitze' GROUP BY stand) k
JOIN (SELECT stand, value::DOUBLE AS v FROM read_csv(getvariable('raw') || '/kbv/bedarfsplanung/bp_bund.csv', header = true, quote = '"', all_varchar = true) WHERE measure = 'offene_sitze_hausaerzte') b USING (stand);

-- ---------------------------------------------------------------- 11 Karte: Versorgungsgrad je Planungsbereich, Alter der Hausärzte je Kreis (hag_pb, hag_kreis)
-- pb_geometrie_2025.csv and kreis_hausaerzte.csv from pipeline/fetch/kbv/regional_to_csv.py (NOTES section 5):
-- geometry = BKG VG250 Gemeinden (Berlin: Bezirke) dissolved per hausärztlichem Planungsbereich, simplified (WGS84 WKT).
-- Versorgungsgrad and the flags: KBV WFS layer of the Planungsbereiche 31.12.2025 (mb_hausaerzte_2025.csv: + KV).
-- Freie Zulassungen je Planungsbereich: the KBV publishes them only per KV; here an estimate from the Versorgungsgrad,
-- the Einwohner je Arzt of the layer (ewa_ha_25: Versorgungsgrad × ewa / 100 = 1 609, the Verhältniszahl, in the
-- median) and the BBSR population: Ärzte (Ist) = Einwohner / ewa; frei = Ist × (110 / Versorgungsgrad − 1), at least
-- 0, rounded down to quarter mandates. Berlin: no population per Planungsbereich, no estimate.
-- Alter je Kreis: KBV I.1.1.8 (Hausärztliche Fachgruppen); joined to a Planungsbereich only when ≥ 90 % of its
-- population lives in that one Kreis (krs_share), never spread over several Kreise.
CREATE OR REPLACE TEMP TABLE kreis AS
FROM read_csv(getvariable('raw') || '/kbv/regional/kreis_hausaerzte.csv', header = true, types = {'key': 'VARCHAR', 'ew': 'BIGINT'});
SET VARIABLE kr_y = (SELECT max(year) FROM kreis);
CREATE OR REPLACE TEMP TABLE pbw AS
SELECT (f.properties->>'ogc_fid')::INT AS kbv_id, (f.properties->>'ewa_ha_25')::DOUBLE AS ewa
FROM (SELECT unnest(features) AS f FROM read_json(getvariable('raw') || '/kbv/bedarfsplanung/wfs_vg_ha_25_mittelbereiche.json'));
CREATE OR REPLACE TEMP TABLE hag_pb AS
WITH g AS (FROM read_csv(getvariable('raw') || '/kbv/bedarfsplanung/pb_geometrie_2025.csv', header = true, types = {'krs_ags': 'VARCHAR', 'ew': 'BIGINT'})),
m AS (FROM read_csv(getvariable('raw') || '/kbv/bedarfsplanung/mb_hausaerzte_2025.csv', header = true)),
lc AS (SELECT DISTINCT kv, land_code FROM bpk)
SELECT g.kbv_id, g.pb_name AS pb, m.kv, lc.land_code AS iso, m.versorgungsgrad_pct AS vg,
       CASE WHEN vg < 75 THEN 'unter 75 %' WHEN vg < 90 THEN '75 bis 90 %' WHEN vg < 100 THEN '90 bis 100 %' WHEN vg < 110 THEN '100 bis 110 %' ELSE '110 % und mehr' END AS klasse,
       CASE WHEN vg < 75 THEN 1 WHEN vg < 90 THEN 2 WHEN vg < 100 THEN 3 WHEN vg < 110 THEN 4 ELSE 5 END AS klasse_o,
       m.unterversorgung::BOOLEAN AS uv, m.drohende_unterversorgung::BOOLEAN AS duv, m.zusaetzlicher_lokaler_bedarf::BOOLEAN AS lvb,
       g.ew, g.ew / w.ewa AS aerzte, w.ewa,
       CASE WHEN g.ew IS NOT NULL THEN greatest(0, floor(4 * (g.ew / w.ewa) * (110 / m.versorgungsgrad_pct - 1)) / 4) END AS frei,
       g.n_gemeinden, g.krs_ags, g.krs_name, g.krs_share,
       CASE WHEN g.krs_share >= 0.9 THEN k.ueber65_pct END AS k_ueber65_pct, CASE WHEN g.krs_share >= 0.9 THEN k.alter_mean END AS k_alter,
       CASE WHEN g.krs_share >= 0.9 THEN k.je_100k END AS k_je_100k,
       g.wkt
FROM g JOIN m ON m.ogc_fid = g.kbv_id JOIN pbw w USING (kbv_id) JOIN lc USING (kv)
LEFT JOIN kreis k ON k.typ = 'kreis' AND k.year = getvariable('kr_y') AND k.key = g.krs_ags;
SELECT CASE WHEN count(*) = 985 AND count(wkt) = 985 AND count(vg) = 985 THEN 'ok: 985 Planungsbereiche mit Geometrie und Versorgungsgrad' ELSE error('hag_pb: ' || count(*) || ' rows') END FROM hag_pb;
-- check: estimated freie Zulassungen against the KBV value per KV (without Berlin); a report, not a stop
SELECT 'freie Zulassungen geschätzt ' || round(sum(e)) || ' gegen KBV ' || round(sum(o)) || ' (ohne Berlin, ' || round(100 * (sum(e) / sum(o) - 1), 1) || ' %)'
FROM (SELECT p.kv, sum(p.frei) AS e, any_value(b.value::DOUBLE) AS o FROM hag_pb p JOIN bpk b ON b.kv = p.kv AND b.measure = 'offene_sitze' AND year(b.stand::DATE) = 2025
      WHERE p.kv <> 'Berlin' GROUP BY p.kv);
COPY (FROM hag_pb ORDER BY kbv_id) TO (getvariable('out') || '/hag_pb.parquet') (FORMAT parquet, COMPRESSION zstd);
COPY (
SELECT k.year, k.typ, k.key, CASE WHEN k.typ = 'kreis' THEN k.key END AS ags, k.name, k.weiblich_pct, k.ueber65_pct, k.alter_mean, k.angestellte_pct, k.je_100k, k.ew,
       p.n_pb, p.n_pb_u100, p.n_pb_u90, p.n_pb_u75, p.vg_min
FROM kreis k
LEFT JOIN (SELECT krs_ags, count(*) AS n_pb, count(*) FILTER (WHERE vg < 100) AS n_pb_u100, count(*) FILTER (WHERE vg < 90) AS n_pb_u90,
                  count(*) FILTER (WHERE vg < 75) AS n_pb_u75, min(vg) AS vg_min
           FROM hag_pb WHERE krs_share >= 0.9 GROUP BY krs_ags) p ON k.typ = 'kreis' AND k.year = getvariable('kr_y') AND p.krs_ags = k.key
ORDER BY k.year, k.typ, k.key
) TO (getvariable('out') || '/hag_kreis.parquet') (FORMAT parquet);
