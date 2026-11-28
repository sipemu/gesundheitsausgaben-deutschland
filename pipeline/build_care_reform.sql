-- Pflegestärkungsgesetz II (1.1.2017): der Sprung der Leistungsausgaben der sozialen Pflegeversicherung
-- 2016 → 2018, rechnerisch zerlegt in Demografie, Überleitung des Bestands, neue Empfänger (Pflegegrad 1 und 2–5),
-- Ausgaben je Empfänger, erweiterte Leistungen (Entlastungsbetrag, Rentenbeiträge) und übrige Leistungen.
-- Eine arithmetische Zerlegung, kein Kausalnachweis. Methode: docs/methoden.md, Abschnitt 7a.
--
-- In:  <raw>/gkv/spv_empfaenger_leistungsart.csv  Jahresdurchschnitt nach Leistungsart × Stufe (2016) / Grad (2017, 2018)
--      <raw>/gkv/spv_empfaenger_jahresende.csv     Jahresende nach Stufe / Grad, darunter Überleitungsfälle
--      <raw>/gkv/spv_empfaenger_alter.csv          Jahresende nach Altersgruppen
--      <raw>/gkv/spv_antraege.csv                  Anträge auf Feststellung der Pflegebedürftigkeit
--      (alle aus pipeline/fetch/gkv/spv_empfaenger_to_long.py, BMG)
--      <raw>/destatis/12411-0005.csv               Bevölkerung nach Altersjahren, 31.12.
--      getvariable('betraege_csv')                 pipeline/spv_leistungsbetraege.csv: Leistungsbeträge je Stufe / Grad (SGB XI)
--      <out>/spv_years.parquet                     Leistungsausgaben nach Leistungsart (BMG)
-- Out: <out>/care_reform.parquet         i, step, bn, kind ('total' | 'step'): die Brücke 2016 → 2018 (Mrd. €)
--      <out>/care_reform_detail.parquet  line, grp, step, bn: dieselben Schritte je Leistungsart
--      <out>/care_reform_grades.parquet  year, klasse, setting, recipients, ueberleitung: Empfänger am Jahresende
--                                        nach Pflegestufe (bis 2016) / Pflegegrad (ab 2017)
--      <out>/care_reform_params.parquet  name, value, note: Annahmen und Prüfgrößen (Demografie-Faktor, Anteile mit
--                                        eingeschränkter Alltagskompetenz, Ausschöpfung, Anträge, Vergleichswerte)
--
-- Leistungsausgaben E = Σ_Leistungsart E_k. Für die vier Hauptleistungen mit Beträgen je Stufe / Grad (Pflegegeld,
-- Pflegesachleistung, Tages- und Nachtpflege, vollstationäre Pflege) gilt E_k,t = c_k,t · A_k,t mit dem gesetzlichen
-- Anspruchsvolumen A_k,t = Σ_s R_k,s,t · 12 · B_k,s,t (R = Empfänger im Jahresdurchschnitt, B = Monatsbetrag) und der
-- Ausschöpfung c_k,t. Kombinationsleistung: je zur Hälfte Pflegegeld und Sachleistung.
-- Schritte, in dieser Reihenfolge (die Summe ist exakt E_2018 − E_2016):
--   Demografie   (D − 1) · E_2016, D = Σ_a q_a,2016 · pop_a,2018 / Σ_a q_a,2016 · pop_a,2016 (SPV-Empfänger am
--                Jahresende 2016 je Altersgruppe / Bevölkerung 31.12.2016), für alle Leistungsarten
--   Überleitung  c_2016 · D · (A^Ü − A_2016), A^Ü = die Empfänger 2016 nach § 140 SGB XI in Pflegegrade übergeleitet
--                und mit den Beträgen ab 2017 bewertet (gleiche Menschen, gleicher Bedarf, neuer Grad, neue Beträge)
--   Neu PG1      c_2016 · A_2018,PG1 (vollstationär) + Anteil Pflegegrad 1 am Entlastungsbetrag 2018
--   Neu PG2–5    c_2016 · (A_2018,PG2–5 − D · A^Ü): mehr Empfänger als der gealterte, übergeleitete Bestand und ihr Gradmix
--   Je Empfänger E_2018 − c_2016 · A_2018 = (c_2018 − c_2016) · A_2018: Ausschöpfung, Leistungsmix, Besitzstand (§ 141)
--   Erweitert    Entlastungsleistungen (ohne Pflegegrad 1) und Rentenbeiträge für Pflegepersonen: E_2018 − D · E_2016
--   Übrige       alle anderen Leistungsarten: E_2018 − D · E_2016
-- Überleitung § 140 Abs. 2 SGB XI: Stufe 0 (nur eingeschränkte Alltagskompetenz) → PG2, I → PG2, I + eA → PG3,
-- II → PG3, II + eA → PG4, III → PG4, III + eA → PG5, Härtefall → PG5. Wo die Statistik 2016 eA nicht ausweist
-- (Stufe III überall; Tages- und Nachtpflege; vollstationär), wird der eA-Anteil geschätzt (siehe unten).

SET VARIABLE g = getvariable('raw') || '/gkv/';
SET VARIABLE y0 = 2016;
SET VARIABLE y1 = 2018;

CREATE OR REPLACE TEMP TABLE la AS FROM read_csv(getvariable('g') || 'spv_empfaenger_leistungsart.csv');
CREATE OR REPLACE TEMP TABLE je AS FROM read_csv(getvariable('g') || 'spv_empfaenger_jahresende.csv');
CREATE OR REPLACE TEMP TABLE al AS FROM read_csv(getvariable('g') || 'spv_empfaenger_alter.csv');
CREATE OR REPLACE TEMP TABLE ap AS FROM read_csv(getvariable('g') || 'spv_antraege.csv');
CREATE OR REPLACE TEMP TABLE bt AS
SELECT leistung, klasse, year(gilt_ab::DATE) AS ab, eur_monat::DOUBLE AS eur FROM read_csv(getvariable('betraege_csv'), all_varchar = true);
CREATE OR REPLACE TEMP TABLE spv AS
SELECT year, item, bn FROM read_parquet(getvariable('out') || '/spv_years.parquet')
WHERE section = 'Ausgaben' AND (is_part OR item = 'Leistungsausgaben insgesamt') AND year IN (getvariable('y0'), getvariable('y1'));

-- ---------------------------------------------------------------- Demografie
CREATE OR REPLACE TEMP TABLE pop AS
SELECT year(time::DATE) AS year,
       CASE WHEN a < 20 THEN 0 WHEN a < 65 THEN 20 WHEN a >= 85 THEN 85 ELSE 5 * (a // 5) END AS age_from,
       sum(try_cast(value AS BIGINT)) AS pop
FROM (SELECT *, try_cast(regexp_extract("2_variable_attribute_code", 'ALT(\d{3})', 1) AS INT) AS a
      FROM read_csv(getvariable('raw') || '/destatis/12411-0005.csv', delim = ';', all_varchar = true)
      WHERE value_variable_code = 'BEVSTD' AND "2_variable_attribute_code" IS NOT NULL)
WHERE year(time::DATE) IN (getvariable('y0'), getvariable('y1'))
GROUP BY ALL;
-- BMG-Altersgruppen; 85–90 und 90+ zusammengefasst, weil die Fortschreibung bei 85+ endet
CREATE OR REPLACE TEMP TABLE rq AS
SELECT least(age_from, 85) AS age_from, sum(recipients) AS r FROM al WHERE year = getvariable('y0') GROUP BY 1;
SET VARIABLE fn = (SELECT sum(pop) FILTER (WHERE year = getvariable('y1')) / sum(pop) FILTER (WHERE year = getvariable('y0')) FROM pop);
SET VARIABLE dem = (SELECT sum(rq.r / p0.pop * p1.pop) / sum(rq.r) FROM rq
                    JOIN pop p0 ON p0.age_from = rq.age_from AND p0.year = getvariable('y0')
                    JOIN pop p1 ON p1.age_from = rq.age_from AND p1.year = getvariable('y1'));

-- ---------------------------------------------------------------- Anteile mit eingeschränkter Alltagskompetenz (eA)
-- ambulant, Stufe I und II: aus den Spalten „erhöhter Betrag“ (Pflegegeld, Sachleistung, Kombination), Jahresdurchschnitt 2016
SET VARIABLE a1_amb = (SELECT sum(recipients) FILTER (WHERE klasse = 'I+') / sum(recipients) FILTER (WHERE klasse IN ('I', 'I+'))
                       FROM la WHERE year = getvariable('y0') AND leistungsart IN ('Pflegegeld', 'Pflegesachleistung', 'Kombinationsleistung'));
SET VARIABLE a2_amb = (SELECT sum(recipients) FILTER (WHERE klasse = 'II+') / sum(recipients) FILTER (WHERE klasse IN ('II', 'II+'))
                       FROM la WHERE year = getvariable('y0') AND leistungsart IN ('Pflegegeld', 'Pflegesachleistung', 'Kombinationsleistung'));
-- Härtefall-Anteil an Stufe III (Jahresdurchschnitt), um den Jahresendbestand „III“ zu teilen
SET VARIABLE h_amb = (SELECT sum(recipients) FILTER (WHERE klasse = 'H') / sum(recipients) FILTER (WHERE klasse IN ('III', 'H'))
                      FROM la WHERE year = getvariable('y0') AND leistungsart IN ('Pflegegeld', 'Pflegesachleistung', 'Kombinationsleistung'));
SET VARIABLE h_st = (SELECT sum(recipients) FILTER (WHERE klasse = 'H') / sum(recipients) FILTER (WHERE klasse IN ('III', 'H'))
                     FROM la WHERE year = getvariable('y0') AND leistungsart = 'Vollstationäre Pflege');
-- Bestand Ende 2016 (N) und Überleitungsfälle Ende 2017 (U), je Stufe / Grad
CREATE OR REPLACE TEMP TABLE nu AS
SELECT setting,
       max(recipients) FILTER (WHERE year = getvariable('y0') AND klasse = 'I') AS n1,
       max(recipients) FILTER (WHERE year = getvariable('y0') AND klasse = 'II') AS n2,
       max(recipients) FILTER (WHERE year = getvariable('y0') AND klasse = 'III') AS n3,
       max(recipients) FILTER (WHERE year = 2017 AND ueberleitung AND klasse = 'PG2') AS u2,
       max(recipients) FILTER (WHERE year = 2017 AND ueberleitung AND klasse = 'PG3') AS u3,
       max(recipients) FILTER (WHERE year = 2017 AND ueberleitung AND klasse = 'PG4') AS u4,
       max(recipients) FILTER (WHERE year = 2017 AND ueberleitung AND klasse = 'PG5') AS u5
FROM je WHERE setting IN ('ambulant', 'stationaer') GROUP BY setting;
-- ambulant, Stufe III: aus dem Verhältnis ρ = U5 / U4 der Überleitungsfälle (gleiche Sterblichkeit in PG4 und PG5 angenommen):
--   ρ = (N3 (1−h) a + N3 h) / (N2 a2 + N3 (1−h)(1−a))
SET VARIABLE a3_amb = (SELECT (u5 / u4 * n2 * getvariable('a2_amb') + u5 / u4 * n3 * (1 - getvariable('h_amb')) - n3 * getvariable('h_amb'))
                              / (n3 * (1 - getvariable('h_amb')) * (1 + u5 / u4)) FROM nu WHERE setting = 'ambulant');
-- stationär (die Statistik 2016 weist eA nicht aus): Überleitungsfälle Ende 2017 = f · übergeleiteter Bestand Ende 2016,
-- mit einem gemeinsamen Verbleibsfaktor f (gleiche Sterblichkeit und Neubegutachtung in allen Graden angenommen)
SET VARIABLE f_st = (SELECT (u2 + u3 + u4 + u5) / (n1 + n2 + n3) FROM nu WHERE setting = 'stationaer');
SET VARIABLE a1_st = (SELECT 1 - u2 / getvariable('f_st') / n1 FROM nu WHERE setting = 'stationaer');
SET VARIABLE a2_st = (SELECT 1 - (u3 / getvariable('f_st') - n1 * getvariable('a1_st')) / n2 FROM nu WHERE setting = 'stationaer');
SET VARIABLE a3_st = (SELECT (u5 / getvariable('f_st') - n3 * getvariable('h_st')) / (n3 * (1 - getvariable('h_st'))) FROM nu WHERE setting = 'stationaer');

-- ---------------------------------------------------------------- Hauptleistungen: Einheiten je Leistung und Stufe / Grad
CREATE OR REPLACE TEMP TABLE u AS
SELECT year, line, klasse, sum(units) AS units FROM (
  SELECT year, CASE leistungsart WHEN 'Kombinationsleistung' THEN l.line ELSE leistungsart END AS line, klasse,
         recipients * CASE WHEN leistungsart = 'Kombinationsleistung' THEN 0.5 ELSE 1 END AS units,
         leistungsart
  FROM la
  LEFT JOIN (VALUES ('Pflegegeld'), ('Pflegesachleistung')) l(line) ON la.leistungsart = 'Kombinationsleistung'
  WHERE leistungsart IN ('Pflegegeld', 'Pflegesachleistung', 'Kombinationsleistung', 'Tages- und Nachtpflege', 'Vollstationäre Pflege'))
GROUP BY ALL;
-- Überleitung je Zelle: (Stufe 2016) → (Grad, Gewicht)
CREATE OR REPLACE TEMP TABLE ueb AS
WITH c AS (SELECT *, line = 'Vollstationäre Pflege' AS st, line IN ('Pflegegeld', 'Pflegesachleistung') AS flagged
           FROM u WHERE year = getvariable('y0'))
SELECT line, klasse, grade, units * w AS units FROM c,
LATERAL (
  SELECT * FROM (VALUES
    ('0', 'PG2', 1.0), ('I+', 'PG3', 1.0), ('II+', 'PG4', 1.0), ('H', 'PG5', 1.0),
    ('I', 'PG2', CASE WHEN flagged THEN 1 ELSE 1 - CASE WHEN st THEN getvariable('a1_st') ELSE getvariable('a1_amb') END END),
    ('I', 'PG3', CASE WHEN flagged THEN 0 ELSE CASE WHEN st THEN getvariable('a1_st') ELSE getvariable('a1_amb') END END),
    ('II', 'PG3', CASE WHEN flagged THEN 1 ELSE 1 - CASE WHEN st THEN getvariable('a2_st') ELSE getvariable('a2_amb') END END),
    ('II', 'PG4', CASE WHEN flagged THEN 0 ELSE CASE WHEN st THEN getvariable('a2_st') ELSE getvariable('a2_amb') END END),
    ('III', 'PG4', 1 - CASE WHEN st THEN getvariable('a3_st') ELSE getvariable('a3_amb') END),
    ('III', 'PG5', CASE WHEN st THEN getvariable('a3_st') ELSE getvariable('a3_amb') END)) m(k, grade, w)
  WHERE m.k = c.klasse);
CREATE OR REPLACE TEMP TABLE amain AS
WITH a0 AS (SELECT u.line, sum(u.units * 12 * b.eur) / 1e9 AS a FROM u JOIN bt b ON b.leistung = u.line AND b.klasse = u.klasse AND b.ab = 2015
            WHERE u.year = getvariable('y0') GROUP BY 1),
atr AS (SELECT x.line, sum(x.units * 12 * b.eur) / 1e9 AS a FROM ueb x JOIN bt b ON b.leistung = x.line AND b.klasse = x.grade AND b.ab = 2017 GROUP BY 1),
a1 AS (SELECT u.line, sum(u.units * 12 * b.eur) FILTER (WHERE u.klasse = 'PG1') / 1e9 AS a_pg1,
              sum(u.units * 12 * b.eur) FILTER (WHERE u.klasse <> 'PG1') / 1e9 AS a_pg25
       FROM u JOIN bt b ON b.leistung = u.line AND b.klasse = u.klasse AND b.ab = 2017 WHERE u.year = getvariable('y1') GROUP BY 1),
e AS (SELECT item AS line, max(bn) FILTER (WHERE year = getvariable('y0')) AS e0, max(bn) FILTER (WHERE year = getvariable('y1')) AS e1 FROM spv GROUP BY 1)
SELECT line, e.e0, e.e1, a0.a AS a0, atr.a AS atr, coalesce(a1.a_pg1, 0) AS a_pg1, a1.a_pg25, e.e0 / a0.a AS c0, e.e1 / (coalesce(a1.a_pg1, 0) + a1.a_pg25) AS c1
FROM a0 JOIN atr USING (line) JOIN a1 USING (line) JOIN e USING (line);

-- Empfindlichkeit: Überleitung, wenn alle geschätzten Zellen (eA nicht ausgewiesen) einfach (lo) bzw. doppelt (hi) springen
CREATE OR REPLACE TEMP TABLE ueb_bounds AS
WITH c AS (SELECT *, line IN ('Pflegegeld', 'Pflegesachleistung') AS flagged FROM u WHERE year = getvariable('y0')),
m AS (
  SELECT line, klasse, units,
         CASE klasse WHEN '0' THEN 'PG2' WHEN 'I' THEN 'PG2' WHEN 'I+' THEN 'PG3' WHEN 'II' THEN 'PG3' WHEN 'II+' THEN 'PG4' WHEN 'III' THEN 'PG4' ELSE 'PG5' END AS g_lo,
         CASE klasse WHEN '0' THEN 'PG2' WHEN 'I' THEN CASE WHEN flagged THEN 'PG2' ELSE 'PG3' END WHEN 'I+' THEN 'PG3'
                     WHEN 'II' THEN CASE WHEN flagged THEN 'PG3' ELSE 'PG4' END WHEN 'II+' THEN 'PG4' WHEN 'III' THEN 'PG5' ELSE 'PG5' END AS g_hi
  FROM c)
SELECT m.line, sum(m.units * 12 * blo.eur) / 1e9 AS atr_lo, sum(m.units * 12 * bhi.eur) / 1e9 AS atr_hi
FROM m JOIN bt blo ON blo.leistung = m.line AND blo.klasse = m.g_lo AND blo.ab = 2017
       JOIN bt bhi ON bhi.leistung = m.line AND bhi.klasse = m.g_hi AND bhi.ab = 2017
GROUP BY 1;
SET VARIABLE ueb_lo = (SELECT sum(a.c0 * getvariable('dem') * (b.atr_lo - a.a0)) FROM amain a JOIN ueb_bounds b USING (line));
SET VARIABLE ueb_hi = (SELECT sum(a.c0 * getvariable('dem') * (b.atr_hi - a.a0)) FROM amain a JOIN ueb_bounds b USING (line));

-- ---------------------------------------------------------------- Schritte je Leistungsart
SET VARIABLE pg1_share_entl = (
  SELECT avg(recipients) FILTER (WHERE klasse = 'PG1') / avg(recipients) FILTER (WHERE klasse = 'zusammen')
  FROM je WHERE setting = 'ambulant' AND NOT ueberleitung AND year IN (getvariable('y1') - 1, getvariable('y1')));
CREATE OR REPLACE TEMP TABLE det AS
WITH e AS (SELECT item AS line, max(bn) FILTER (WHERE year = getvariable('y0')) AS e0, max(bn) FILTER (WHERE year = getvariable('y1')) AS e1
           FROM spv WHERE item <> 'Leistungsausgaben insgesamt' GROUP BY 1),
tot AS (SELECT max(bn) FILTER (WHERE year = getvariable('y0')) AS e0, max(bn) FILTER (WHERE year = getvariable('y1')) AS e1
        FROM spv WHERE item = 'Leistungsausgaben insgesamt'),
-- Rundungsdifferenz der veröffentlichten Positionen zur Summe: zu „übrige“
other AS (
  SELECT line, coalesce(e0, 0) AS e0, coalesce(e1, 0) AS e1 FROM e
  WHERE line NOT IN (SELECT line FROM amain) AND line NOT IN ('Entlastungsleistungen', 'Rentenbeiträge Pflegepersonen')
  UNION ALL
  SELECT 'Rundung', tot.e0 - (SELECT sum(coalesce(e0, 0)) FROM e), tot.e1 - (SELECT sum(coalesce(e1, 0)) FROM e) FROM tot),
s AS (
  SELECT line, 'Hauptleistung' AS grp, e0, e1,
         (getvariable('dem') - 1) * e0 AS s_demo,
         c0 * getvariable('dem') * (atr - a0) AS s_ueb,
         c0 * a_pg1 AS s_new1,
         c0 * (a_pg25 - getvariable('dem') * atr) AS s_new25,
         e1 - c0 * (a_pg1 + a_pg25) AS s_case,
         0.0 AS s_ext, 0.0 AS s_other
  FROM amain
  UNION ALL
  SELECT line, 'Erweitert', e0, e1, (getvariable('dem') - 1) * e0, 0, CASE WHEN line = 'Entlastungsleistungen' THEN e1 * getvariable('pg1_share_entl') ELSE 0 END, 0, 0,
         e1 - getvariable('dem') * e0 - CASE WHEN line = 'Entlastungsleistungen' THEN e1 * getvariable('pg1_share_entl') ELSE 0 END, 0
  FROM e WHERE line IN ('Entlastungsleistungen', 'Rentenbeiträge Pflegepersonen')
  UNION ALL
  SELECT line, 'Übrige', e0, e1, (getvariable('dem') - 1) * e0, 0, 0, 0, 0, 0, e1 - getvariable('dem') * e0 FROM other)
FROM s;
-- Probe: jede Zeile summiert sich exakt auf ihre Veränderung
SELECT CASE WHEN max(abs(s_demo + s_ueb + s_new1 + s_new25 + s_case + s_ext + s_other - (e1 - e0))) > 1e-9
            THEN error('care_reform: Schritte summieren sich nicht zur Veränderung') END FROM det;

CREATE OR REPLACE TEMP TABLE steps AS
SELECT * FROM (VALUES (2, 'Demografie', 's_demo'), (3, 'Überleitung', 's_ueb'), (4, 'Neu: Pflegegrad 1', 's_new1'),
                      (5, 'Neu: Pflegegrad 2–5', 's_new25'), (6, 'Je Empfänger', 's_case'),
                      (7, 'Entlastung, Rente', 's_ext'), (8, 'Übrige Leistungen', 's_other')) t(i, step, col);
CREATE OR REPLACE TEMP TABLE detl AS
SELECT line, grp, i, step, bn FROM (UNPIVOT det ON s_demo, s_ueb, s_new1, s_new25, s_case, s_ext, s_other INTO NAME col VALUE bn)
JOIN steps USING (col);

COPY (
  SELECT 1 AS i, getvariable('y0')::VARCHAR AS step, (SELECT sum(e0) FROM det) AS bn, 'total' AS kind
  UNION ALL SELECT i, step, sum(bn), 'step' FROM detl GROUP BY i, step
  UNION ALL SELECT 9, getvariable('y1')::VARCHAR, (SELECT sum(e1) FROM det), 'total'
  ORDER BY i
) TO (getvariable('out') || '/care_reform.parquet') (FORMAT parquet);
COPY (
  SELECT line, grp, 0 AS i, getvariable('y0')::VARCHAR AS step, e0 AS bn FROM det
  UNION ALL SELECT line, grp, i, step, bn FROM detl
  UNION ALL SELECT line, grp, 9, getvariable('y1')::VARCHAR, e1 FROM det
  ORDER BY grp, line, i
) TO (getvariable('out') || '/care_reform_detail.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- Empfänger am Jahresende nach Stufe / Grad
COPY (
  SELECT year, CASE WHEN klasse LIKE 'PG%' THEN 'Pflegegrad ' || right(klasse, 1) ELSE 'Pflegestufe ' || klasse END AS klasse,
         setting, recipients, ueberleitung
  FROM je WHERE klasse <> 'zusammen' AND year >= 2010
  ORDER BY year, klasse, setting, ueberleitung
) TO (getvariable('out') || '/care_reform_grades.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- Annahmen und Prüfgrößen
COPY (
  SELECT * FROM (VALUES
    ('dem', getvariable('dem'), 'Demografie-Faktor 2016 → 2018: SPV-Empfänger je Altersgruppe Ende 2016 / Bevölkerung 31.12.2016, mal Bevölkerung 31.12.2018'),
    ('fn', getvariable('fn'), 'Bevölkerung 31.12.2018 / 31.12.2016'),
    ('a1_amb', getvariable('a1_amb'), 'Anteil mit eingeschränkter Alltagskompetenz, ambulant, Stufe I (Jahresdurchschnitt 2016, ausgewiesen)'),
    ('a2_amb', getvariable('a2_amb'), 'dto., ambulant, Stufe II (ausgewiesen)'),
    ('a3_amb', getvariable('a3_amb'), 'dto., ambulant, Stufe III (geschätzt aus den Überleitungsfällen Ende 2017, PG5 / PG4)'),
    ('a1_st', getvariable('a1_st'), 'dto., stationär, Stufe I (geschätzt aus den Überleitungsfällen Ende 2017)'),
    ('a2_st', getvariable('a2_st'), 'dto., stationär, Stufe II (geschätzt)'),
    ('a3_st', getvariable('a3_st'), 'dto., stationär, Stufe III (geschätzt)'),
    ('f_st', getvariable('f_st'), 'stationär: Überleitungsfälle Ende 2017 / Bestand Ende 2016'),
    ('ueb_lo', getvariable('ueb_lo'), 'Empfindlichkeit: Überleitung (Mrd. €), wenn alle Zellen ohne ausgewiesene eA nur einfach springen (Neu: Pflegegrad 2–5 entsprechend höher)'),
    ('ueb_hi', getvariable('ueb_hi'), 'Empfindlichkeit: Überleitung (Mrd. €), wenn alle Zellen ohne ausgewiesene eA doppelt springen'),
    ('pg1_share_entl', getvariable('pg1_share_entl'), 'Anteil Pflegegrad 1 an den ambulanten Empfängern 2018 (Mittel der Jahresenden 2017 und 2018), für den Entlastungsbetrag'),
    ('ueb_units_2016', (SELECT sum(units) FROM ueb WHERE line IN ('Pflegegeld', 'Pflegesachleistung', 'Vollstationäre Pflege')), 'Empfänger von Pflegegeld, Sachleistung, Kombination und Heim 2016 (Jahresdurchschnitt)'),
    ('ueb_end2017', (SELECT sum(recipients) FROM je WHERE year = 2017 AND ueberleitung AND klasse = 'zusammen'), 'Überleitungsfälle Ende 2017 (BMG)'),
    ('ueb_end2018', (SELECT sum(recipients) FROM je WHERE year = 2018 AND ueberleitung AND klasse = 'zusammen'), 'Überleitungsfälle Ende 2018 (BMG)'),
    ('pg1_end2018', (SELECT sum(recipients) FROM je WHERE year = 2018 AND NOT ueberleitung AND klasse = 'PG1'), 'Pflegegrad 1 Ende 2018 (BMG)'),
    ('stock_end2016', (SELECT sum(recipients) FROM je WHERE year = 2016 AND klasse = 'zusammen'), 'Empfänger Ende 2016 (Stufe I–III, BMG)'),
    ('stock_end2018', (SELECT sum(recipients) FROM je WHERE year = 2018 AND NOT ueberleitung AND klasse = 'zusammen'), 'Empfänger Ende 2018 (Pflegegrad 1–5, BMG)'),
    ('approved_2016', (SELECT bewilligt FROM ap WHERE year = 2016), 'bewilligte Anträge 2016 (BMG)'),
    ('approved_2017', (SELECT bewilligt FROM ap WHERE year = 2017), 'bewilligte Anträge 2017 (BMG)'),
    ('approved_2018', (SELECT bewilligt FROM ap WHERE year = 2018), 'bewilligte Anträge 2018 (BMG)'),
    ('approval_rate_2016', (SELECT bewilligungsquote FROM ap WHERE year = 2016), 'Bewilligungsquote 2016, % (BMG)'),
    ('approval_rate_2018', (SELECT bewilligungsquote FROM ap WHERE year = 2018), 'Bewilligungsquote 2018, % (BMG)'),
    ('socium_demo_2017', 0.29, 'Vergleich: demografiebedingter Anstieg 2017, Mrd. € (Evaluation § 18c SGB XI, Zusammenfassung 2020, S. 50, nach Socium 2019)'),
    ('socium_demo_2018', 0.36, 'dto. 2018'),
    ('socium_rise_2017', 7.25, 'Vergleich: Anstieg der Leistungsausgaben 2017, Mrd. €, größtenteils PSG II (ebd.)'),
    ('socium_rise_2018', 2.7, 'dto. 2018'))
  t(name, value, note)
  UNION ALL SELECT 'c0_' || line, c0, 'Ausschöpfung 2016 (Ausgaben / gesetzliches Anspruchsvolumen): ' || line FROM amain
  UNION ALL SELECT 'c1_' || line, c1, 'Ausschöpfung 2018: ' || line FROM amain
) TO (getvariable('out') || '/care_reform_params.parquet') (FORMAT parquet);
