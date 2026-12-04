-- @title Warum wachsen die Ausgaben, und welche Szenarien gibt es bis 2035?
-- @nav Treiber und Ausblick
-- @order 5
-- @group Gesundheitsausgaben Deutschland
-- @tags Gesundheit, Gesundheitsausgaben, Wachstum, Alterung, Inflation, Krankenhäuser, Langzeitpflege, Demografie, Prognose
-- @description Alterung, Preise, Krankenhäuser, Pflege und Personal als Treiber; die Ausgaben altersbereinigt und ein Ausblick bis 2035 mit credentia.
--
-- Pinned to anofox-visualization v2026.11.27 (blueprint.json)
--
-- Reads <anofox_data>/dis_age_head.parquet, cpi.parquet, gar_cube.parquet, macro.parquet,
-- hospitals.parquet, care.parquet, staff.parquet (Destatis, pipeline/build_destatis.sql).
--   * The growth split uses disease costs (= current health spending) by six
--     age groups; the population of each group is costs / costs per head.
--     Steps, in this order: population size, age structure (costs per head
--     of each age held at the first year), general inflation (consumer price
--     index, all items), and the rest: spending per person of the same age
--     above general inflation (more care, and health prices relative to the
--     CPI; health prices rose slower than the CPI, so the volume is larger).
--     Coarse age groups understate the ageing step a little.
--   * Prices: two deflators. f_cpi = consumer price index, all items
--     (purchasing power); f_ges = Destatis' price index of health spending
--     (gar_real, per provider / service, since July 2026; what is left is
--     volume). Tab „Preise“ shows the CPI health component (COICOP 06): what
--     households pay (co-payments, glasses, drugs, private bills), not a
--     deflator of all health spending.
--   * Outlook model: ga ~ 1 + pi with pass-through b < 1, so the intercept
--     („mehr Versorgung je Person“, ~2 % p.a.) is growth at zero inflation,
--     not growth above the CPI (that is a − (1 − b) · pi, ~1,2 % p.a.).
--   * Category values are German (pipeline/i18n_de.csv): sex 'Insgesamt',
--     care_kind 'Insgesamt', 'Zu Hause durch Angehörige' …
--
-- Demografie und Ausblick (die ersten beiden Tabs):
-- Liest <anofox_data>/demo_profile, demo_index, demo_history, demo_forecast, demo_facts
-- (pipeline/demography/run.sh) und estimates (Destatis-Projektion 2025).
--   * Altersprofil: credentia fit 'log_c ~ 1 + age + (1 | year)' über die Krankheitskosten je
--     Kopf nach 18 Altersgruppen (2015, 2020, 2023, 2024); r = Kosten je Kopf der Gruppe
--     relativ zum Bevölkerungsmittel des Bezugsjahres (base_year, 2017), mit 90-%-Intervall aus
--     2000 Posterior-Draws.
--   * Altersstruktur-Index d_t = Σ pop_a,t r_a / Σ pop_a,t (Bezugsjahr = 1): der Versorgungsbedarf je
--     Einwohner bei gleichen Kosten je Altersgruppe. Bedarfsgewichtete Bevölkerung = n · d.
--   * Altersbereinigt = Ausgaben / (n · d): Ausgaben je bedarfsgewichtetem Einwohner, in
--     laufenden Preisen; „bei Altersstruktur <Bezugsjahr>“ = Ausgaben / d. Preisbereinigt: in Preisen des
--     Bezugsjahres (VPI insgesamt). Das Bezugsjahr steht in base_year (unten) und in
--     pipeline/demography/run.sh (BASE_YEAR); beide müssen gleich sein.
--   * Ausblick: credentia forecast report schreibt ln(altersbereinigte Ausgaben je Kopf)
--     1992–2024 fort (Struktur-, ETS- und ARIMA-Kandidaten, Gewichte nach Backtest), mal die
--     bedarfsgewichtete Bevölkerung der Variante (16. koordinierte Bevölkerungsvorausberechnung).
--     Nominal: Preis- und Lohnentwicklung stecken im Trend. Keine Politikänderungen.
--   * Szenarien (sim_paths, sim_decomp, sim_*_steep: Spalten variant, inflation, versorgung):
--     credentia fit 'ga ~ 1 + pi', 2000 Pfade je Bevölkerungsvariante × Inflation × „mehr Versorgung
--     je Person“ ('0 % je Jahr', '1 % je Jahr', '2 % je Jahr': der Achsenabschnitt fest, Durchreichung
--     und Zufall aus den Draws; 'Trend 1994–2024 fortgesetzt': der geschätzte Achsenabschnitt).
--     sim_backtest: dasselbe Modell bis 2014 geschätzt, 2015–2024 simuliert.

SELECT 'de-DE'::LOCALE;   -- German number format with EUR
SELECT 'Treiber und Ausblick: warum die Ausgaben wachsen, Szenarien bis 2035'::DASHBOARD_TITLE;

SET VARIABLE root = getvariable('anofox_data');
-- Bezugsjahr der bereinigten Werte: Altersstruktur, Bevölkerung und Preise (wie BASE_YEAR der Pipeline)
SET VARIABLE base_year = 2017;
CREATE OR REPLACE TEMP VIEW cpi AS FROM read_parquet(getvariable('root') || '/cpi.parquet');
CREATE OR REPLACE TEMP VIEW macro AS FROM read_parquet(getvariable('root') || '/macro.parquet');

-- Tables and views of every tab, created up front: the browser runs a tab's
-- CREATEs only when the tab opens, but the SET VARIABLEs that read them at load.
-- @materialize
CREATE OR REPLACE TEMP TABLE ah AS
SELECT year, age, age_from, mio, eur_per_head, mio * 1e6 / eur_per_head AS pop
FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE sex = 'Insgesamt' AND age_from >= 0;

CREATE OR REPLACE TEMP VIEW decomp AS
WITH a AS (
  SELECT x.age_from, x.pop AS p0, x.eur_per_head AS c0, y.pop AS p1, y.eur_per_head AS c1
  FROM ah x JOIN ah y ON y.age_from = x.age_from AND y.year = getvariable('y1') WHERE x.year = getvariable('y0')),
t AS (
  SELECT sum(p0 * c0) / 1e9 AS cost0, sum(p1 * c1) / 1e9 AS cost1,
         sum(p1) / sum(p0) AS pop_factor,
         sum(p1 * c0) / 1e9 AS cost_age,           -- the new population at the old costs per head
         (SELECT max(index_2020) FILTER (WHERE year = getvariable('y1')) / max(index_2020) FILTER (WHERE year = getvariable('y0')) FROM cpi WHERE coicop = 'ALL') AS infl
  FROM a)
SELECT cost0, cost1,
       cost0 * pop_factor - cost0 AS d_pop,
       cost_age - cost0 * pop_factor AS d_age,
       cost_age * (infl - 1) AS d_infl,
       cost1 - cost_age * infl AS d_rest,
       infl
FROM t;

CREATE OR REPLACE TEMP VIEW h AS FROM read_parquet(getvariable('root') || '/hospitals.parquet');

CREATE OR REPLACE TEMP VIEW care AS FROM read_parquet(getvariable('root') || '/care.parquet');

CREATE OR REPLACE TEMP VIEW st AS FROM read_parquet(getvariable('root') || '/staff.parquet');

-- Demografie und Ausblick
-- @materialize
CREATE OR REPLACE TEMP TABLE hist AS FROM read_parquet(getvariable('root') || '/demo_history.parquet');
CREATE OR REPLACE TEMP TABLE icd AS FROM read_parquet(getvariable('root') || '/icd_chapters.parquet');
-- @materialize
CREATE OR REPLACE TEMP TABLE ix AS FROM read_parquet(getvariable('root') || '/demo_index.parquet');
-- @materialize
CREATE OR REPLACE TEMP TABLE fc AS FROM read_parquet(getvariable('root') || '/demo_forecast.parquet');
CREATE OR REPLACE TEMP TABLE prof AS FROM read_parquet(getvariable('root') || '/demo_profile.parquet');
CREATE OR REPLACE TEMP TABLE facts AS FROM read_parquet(getvariable('root') || '/demo_facts.parquet');
-- @materialize
CREATE OR REPLACE TEMP TABLE sp AS FROM read_parquet(getvariable('root') || '/sim_paths.parquet');
CREATE OR REPLACE TEMP TABLE sd AS FROM read_parquet(getvariable('root') || '/sim_decomp.parquet');
CREATE OR REPLACE TEMP TABLE sc AS FROM read_parquet(getvariable('root') || '/sim_coef.parquet');
CREATE OR REPLACE TEMP TABLE sbt AS FROM read_parquet(getvariable('root') || '/sim_backtest.parquet');
CREATE OR REPLACE TEMP VIEW est AS FROM read_parquet(getvariable('root') || '/estimates.parquet');
-- Preisfaktoren auf das Bezugsjahr b: f_cpi = VPI_b / VPI_t (Verbraucherpreise insgesamt),
-- f_ges = D_b / D_t (Destatis-Preisindex der Gesundheitsausgaben, gar_real, je Einrichtung bzw.
-- Leistungsart; ohne eigenen Index, etwa Investitionen, der Index der Gesundheitsausgaben insgesamt).
-- dim 'provider'/'service', code wie gar_cube; 'CURRENT' = laufende Ausgaben (für die Krankheitskosten).
-- @materialize
CREATE OR REPLACE TEMP TABLE pdefl AS
WITH gr AS (FROM read_parquet(getvariable('root') || '/gar_real.parquet')),
d AS (
  SELECT t.year, c.dim, c.code, coalesce(g.deflator, t.deflator) AS dfl
  FROM (SELECT year, deflator FROM gr WHERE dim = 'total') t
  CROSS JOIN (SELECT dim, code FROM read_parquet(getvariable('root') || '/gar_dims.parquet') WHERE dim IN ('service', 'provider')
              UNION SELECT dim, code FROM gr WHERE code = 'CURRENT') c
  LEFT JOIN gr g ON g.dim = c.dim AND g.code = c.code AND g.year = t.year)
SELECT d.year, d.dim, d.code,
       (SELECT index_2020 FROM cpi WHERE coicop = 'ALL' AND year = getvariable('base_year')) / c.index_2020 AS f_cpi,
       b.dfl / d.dfl AS f_ges
FROM d JOIN d b ON b.dim = d.dim AND b.code = d.code AND b.year = getvariable('base_year')
JOIN cpi c ON c.year = d.year AND c.coicop = 'ALL';

SET VARIABLE dy0 = (SELECT min(year) FROM hist);
SET VARIABLE dy1 = (SELECT max(year) FROM hist);
SET VARIABLE yh = (SELECT max(year) FROM fc);


-- Zahlen der Titel
SET VARIABLE d0 = (SELECT d FROM hist WHERE year = getvariable('dy0'));
SET VARIABLE d1 = (SELECT d FROM hist WHERE year = getvariable('dy1'));
SET VARIABLE age_share = (SELECT sum(g_age) / (sum(g_pop) + sum(g_age) + sum(g_rest)) FROM hist WHERE year > getvariable('dy0'));


-- ================================================================ Demografie-Korrektur
SELECT 'Demografie-Korrektur'::TAB;

SELECT p AS dk_preis ::BUTTONS, p = 'Verbraucherpreise' AS d ::DEFAULT, 'Preisbereinigung'::LABEL,
       'Womit die grüne Linie preisbereinigt wird: mit dem Verbraucherpreisindex insgesamt (Kaufkraft) oder mit dem Preisindex der Gesundheitsausgaben von Destatis (Preise für Gesundheitsleistungen und -waren). Mit Gesundheitspreisen bleibt nur die Menge.'::HINT
FROM (VALUES ('Verbraucherpreise', 1), ('Gesundheitspreise', 2)) t(p, n) ORDER BY n;
SET VARIABLE dkp = coalesce(getvariable('dk_preis'), 'Verbraucherpreise');

SELECT 12::COL;
SELECT '**Was heißt „je Einwohner“ und „altersbereinigt“?** *Ausgaben je Einwohner* sind alle Gesundheitsausgaben eines Jahres geteilt durch die Einwohnerzahl (2024: ' ||
       (SELECT round(per_head)::INT FROM hist WHERE year = getvariable('dy1')) || ' €). Der Wert steigt aus drei Gründen: **(1) Alterung** – ältere Menschen brauchen mehr Versorgung (ab 85 fast das Fünffache des Durchschnitts), und es gibt mehr von ihnen; **(2) Preise und Löhne** – Pflegekräfte, Ärzte und Arzneimittel werden teurer; **(3) mehr Versorgung je Person** – neue Medikamente und Verfahren, mehr Leistungen (etwa die Pflegereform 2017). *Altersbereinigt* rechnet (1) heraus: als hätte die Bevölkerung jedes Jahr die Altersstruktur von ' || getvariable('base_year') || '. Was dann noch wächst, sind (2) und (3).'::MARKDOWN,
       'info: Begriffe'::MARKDOWN_TONE;

SELECT 'Alterung ' || getvariable('dy0') || '–' || getvariable('dy1') ::GROUP;
SELECT round(100 * (getvariable('d1') / getvariable('d0') - 1)) ::PERCENT,
       'mehr Versorgungsbedarf je Einwohner als ' || getvariable('dy0') ::LABEL,
       'Altersstruktur-Index ' || getvariable('dy1') || ' gegenüber ' || getvariable('dy0') || ': So viel mehr würde ein Einwohner heute im Mittel kosten, allein weil die Bevölkerung älter ist, bei gleichen Kosten je Altersgruppe.'::INFO;
SELECT round(avg(g_age), 2) ::METRIC, 'Prozentpunkte Wachstum je Jahr durch Alterung (Mittel)'::LABEL,
       'Mittlerer Beitrag der Altersstruktur zum jährlichen Ausgabenwachstum, ' || getvariable('dy0') || '–' || getvariable('dy1') || ' (log-Punkte in %).'::INFO
FROM hist WHERE year > getvariable('dy0');
SELECT round(100 * getvariable('age_share')) ::PERCENT, 'des Ausgabenwachstums durch Alterung'::LABEL,
       'Anteil der Alterung am Wachstum der Gesundheitsausgaben seit ' || getvariable('dy0') || ' (logarithmische Zerlegung: Bevölkerungszahl, Altersstruktur, Rest).'::INFO;
SELECT round(r, 1) ::METRIC, '-mal so teuer: ein Mensch ab 85 wie der Durchschnitt'::LABEL,
       'Kosten je Kopf der Altersgruppe 85+ relativ zum Bevölkerungsmittel ' || getvariable('base_year') || ' (credentia, 90 %: ' || replace(round(r_lo, 1)::VARCHAR, '.', ',') || '–' || replace(round(r_hi, 1)::VARCHAR, '.', ',') || ').'::INFO
FROM prof WHERE kind LIKE 'Modell%' AND age_from = 85;
SELECT 1::ENDGROUP;

-- das Altersprofil: Modell mit Intervall und die beobachteten Jahre
SELECT 6::COL; SELECT 360::HEIGHT;
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, kind ::CATEGORY, round(r, 2) ::LINECHART, 'none'::POINTS,
       round(r_lo, 2) ::YMIN, round(r_hi, 2) ::YMAX, 1::REFLINE, 'Kosten je Kopf (Mittel ' || getvariable('base_year') || ' = 1)' ::YTITLE,
       'Modell (credentia):#111827; beobachtet 2015:#cfe6e2; beobachtet 2020:#9fd6cf; beobachtet 2023:#3bb3a6; beobachtet 2024:#0b5d5e'::COLORS, 'bottom'::LEGEND,
       '{series}: {y}'::TOOLTIP_FORMAT,
       'Das Altersprofil: ab 60 steigen die Kosten je Kopf steil, mit 85+ auf das ' ||
         (SELECT replace(round(r, 1)::VARCHAR, '.', ',') FROM prof WHERE kind LIKE 'Modell%' AND age_from = 85) || '-Fache des Mittels' ::TITLE,
       'Krankheitskosten je Kopf jeder Altersgruppe, relativ zum Bevölkerungsmittel (Modell: Bevölkerung ' || getvariable('base_year') || ' = 1; beobachtete Jahre: jeweils das eigene Jahr = 1). Linien: die vier beobachteten Jahre; schwarz: das credentia-Modell (log-Kosten = Altersgruppe + Jahreseffekt) mit 90-%-Intervall. Das Profil ist über die Jahre stabil; das rechtfertigt, es für Vergangenheit und Zukunft zu verwenden. Quelle: Destatis, Krankheitskostenrechnung, Bevölkerungsfortschreibung; eigene Berechnung (credentia).'::INFO
FROM prof ORDER BY kind, age_from;

-- der Altersstruktur-Index: Vergangenheit und Varianten
SELECT 6::COL; SELECT 360::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS,
       CASE variant WHEN 'Ist' THEN 'Ist' ELSE variant END ::CATEGORY,
       round(d, 4) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 1::REFLINE,
       'Index (' || getvariable('base_year') || ' = 1)' ::YTITLE,
       round(share65, 1) AS "Anteil 65+" ::TOOLTIP, '{series}: {y} (65+: {Anteil 65+} %)'::TOOLTIP_FORMAT,
       'Ist:#111827; Mittel (V2):#127a72; Älter (V4):#c03a62; Jünger (V5):#2ca02c; Wenig Zuwanderung (V1):#c27a1a; Viel Zuwanderung (V3):#5a6fc0'::COLORS,
       'bottom'::LEGEND,
       'Der Versorgungsbedarf je Einwohner steigt weiter: +' ||
         (SELECT replace(round(100 * (d / getvariable('d1') - 1), 1)::VARCHAR, '.', ',') FROM ix WHERE variant = 'Mittel (V2)' AND year = 2035) || ' % von ' || getvariable('dy1') || ' bis 2035 (Variante V2)' ::TITLE,
       'Altersstruktur-Index (' || getvariable('base_year') || ' = 1): der Bedarf je Einwohner bei festen relativen Kosten je Altersgruppe (Altersprofil links), 1992–2024 aus der Bevölkerungsfortschreibung, ab 2026 aus der 16. koordinierten Bevölkerungsvorausberechnung, fünf Varianten: V2 mittlere Geburtenrate, Lebenserwartung und Zuwanderung; V1/V3 wenig/viel Zuwanderung; V4 relativ alte, V5 relativ junge Bevölkerung. Quelle: Destatis 12411-0005, 12421-0002; eigene Berechnung.'::INFO
FROM ix WHERE year >= getvariable('dy0') AND year <= 2045
ORDER BY year, 3;

-- Ausgaben je Einwohner und altersbereinigt
SELECT 6::COL; SELECT 340::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, '€'::YFORMAT,
       make_date(getvariable('base_year'), 7, 1) ::XLINE, 'Bezugsjahr ' || getvariable('base_year') ::XLINE_LABEL,
       'Je Einwohner:#c03a62; Altersbereinigt (Altersstruktur ' || getvariable('base_year') || '):#127a72; Alters- und preisbereinigt (' || getvariable('base_year') || '):#2ca02c' ::COLORS, 'top'::LEGEND,
       'Je Kopf: nominal +' ||
         (SELECT replace(round(100 * (power(max(per_head) FILTER (WHERE year = getvariable('dy1')) / max(per_head) FILTER (WHERE year = getvariable('dy0')), 1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1), 1)::VARCHAR, '.', ',') FROM hist) ||
         ' % im Jahr, altersbereinigt +' ||
         (SELECT replace(round(100 * (power(max(std_per_head) FILTER (WHERE year = getvariable('dy1')) / max(std_per_head) FILTER (WHERE year = getvariable('dy0')), 1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1), 1)::VARCHAR, '.', ',') FROM hist) ||
         ' %, zusätzlich preisbereinigt (' || getvariable('dkp') || ') +' ||
         (SELECT replace(round(100 * (power(max(std_per_head) FILTER (WHERE year = getvariable('dy1')) / max(std_per_head) FILTER (WHERE year = getvariable('dy0'))
                 * (SELECT max(CASE WHEN getvariable('dkp') = 'Gesundheitspreise' THEN f_ges ELSE f_cpi END) FILTER (WHERE year = getvariable('dy1'))
                         / max(CASE WHEN getvariable('dkp') = 'Gesundheitspreise' THEN f_ges ELSE f_cpi END) FILTER (WHERE year = getvariable('dy0'))
                    FROM pdefl WHERE dim = 'provider' AND code = 'TOTAL'),
                 1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1), 1)::VARCHAR, '.', ',') FROM hist) || ' %' ::TITLE,
       'Rot: Gesundheitsausgaben je Einwohner (laufende Preise). Blau: je bedarfsgewichtetem Einwohner, also so, als hätte die Bevölkerung jedes Jahr die Altersstruktur von ' || getvariable('base_year') || '; ' || getvariable('base_year') || ' sind Rot und Blau gleich, der Abstand danach ist der Teil, den die Alterung seit ' || getvariable('base_year') || ' erklärt (davor umgekehrt: die Bevölkerung war jünger). Grün: zusätzlich in Preisen von ' || getvariable('base_year') || ' (Schalter oben; Verbraucherpreise: Verbraucherpreisindex insgesamt, was danach bleibt, ist der Zuwachs je Person gleichen Alters über die allgemeine Teuerung hinaus, also Menge und Gesundheitspreise relativ zu den Verbraucherpreisen; Gesundheitspreise: Preisindex der Gesundheitsausgaben von Destatis, was danach bleibt, ist rechnerisch die Menge je Person gleichen Alters). Die senkrechte Linie markiert das Bezugsjahr: dort treffen sich die drei Linien. Die Wachstumsraten im Titel hängen nicht vom Bezugsjahr ab, nur die Euro-Niveaus. Nicht zu verwechseln mit „mehr Versorgung je Person“ im Ausblick: Dort ist es der Achsenabschnitt des Treibermodells (' ||
         (SELECT replace(round(mean, 1)::VARCHAR, '.', ',') FROM sc WHERE term = 'Intercept') || ' % je Jahr), das Wachstum bei null Inflation. Das Modell reicht nur einen Teil der Inflation durch (' ||
         (SELECT replace(round(mean, 2)::VARCHAR, '.', ',') FROM sc WHERE term = 'pi') || '); über die Verbraucherpreise hinaus bleiben deshalb bei der mittleren Inflation 1994–' || getvariable('dy1') || ' rund ' ||
         (SELECT replace(round(max(mean) FILTER (WHERE term = 'Intercept') - (1 - max(mean) FILTER (WHERE term = 'pi')) * (SELECT avg(100 * ln(c1.index_2020 / c0.index_2020)) FROM cpi c1 JOIN cpi c0 ON c0.coicop = c1.coicop AND c0.year = c1.year - 1 WHERE c1.coicop = 'ALL' AND c1.year BETWEEN 1994 AND getvariable('dy1')), 1)::VARCHAR, '.', ',') FROM sc) ||
         ' % je Jahr, nahe am Wert mit Verbraucherpreisen hier.'::INFO
FROM hist
JOIN (SELECT year, CASE WHEN getvariable('dkp') = 'Gesundheitspreise' THEN f_ges ELSE f_cpi END AS f FROM pdefl WHERE dim = 'provider' AND code = 'TOTAL') pf USING (year),
LATERAL (VALUES ('Je Einwohner', per_head), ('Altersbereinigt (Altersstruktur ' || getvariable('base_year') || ')', std_per_head), ('Alters- und preisbereinigt (' || getvariable('base_year') || ')', std_per_head * pf.f)) t(s, v)
ORDER BY year, s;

-- Zerlegung des jährlichen Wachstums
SELECT 6::COL; SELECT 340::HEIGHT;
SELECT year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS, part ::CATEGORY, round(v, 2) ::BARCHART_STACKED, 'percent'::YFORMAT, 0::REFLINE,
       'Bevölkerungszahl:#9ca3af; Alterung:#c03a62; Ausgaben je Einwohner (altersbereinigt):#127a72'::COLORS, 'top'::LEGEND,
       '{series}: {y} %'::TOOLTIP_FORMAT,
       'Alterung: im Mittel ' || (SELECT replace(round(avg(g_age), 1)::VARCHAR, '.', ',') FROM hist WHERE year > getvariable('dy0')) ||
         ' Punkte des jährlichen Wachstums' ::TITLE,
       'Wachstum der Gesundheitsausgaben je Jahr, zerlegt (logarithmisch): Veränderung der Bevölkerungszahl, der Altersstruktur (Index) und der Ausgaben je bedarfsgewichtetem Einwohner (Preise, Löhne, mehr und neue Leistungen). Die Teile addieren sich zum Wachstum (log-Punkte).'::INFO
FROM hist, LATERAL (VALUES ('Bevölkerungszahl', g_pop, 1), ('Alterung', g_age, 2), ('Ausgaben je Einwohner (altersbereinigt)', g_rest, 3)) t(part, v, o)
WHERE year > getvariable('dy0')
ORDER BY year, o;


-- ================================================================ Ausblick
SELECT 'Mehr Versorgung'::TAB;

SELECT p AS mv_preis ::BUTTONS, p = 'Verbraucherpreise' AS d ::DEFAULT, 'Preisbereinigung'::LABEL,
       'Verbraucherpreise: Verbraucherpreisindex insgesamt; was bleibt, ist der Zuwachs über die allgemeine Teuerung hinaus (Menge und Gesundheitspreise relativ zu den Verbraucherpreisen). Gesundheitspreise: Preisindex der Gesundheitsausgaben von Destatis je Einrichtung bzw. Leistungsart; was bleibt, ist rechnerisch die Menge.'::HINT
FROM (VALUES ('Verbraucherpreise', 1), ('Gesundheitspreise', 2)) t(p, n) ORDER BY n;
SET VARIABLE mvp = coalesce(getvariable('mv_preis'), 'Verbraucherpreise');
SET VARIABLE mvp_txt = CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN 'Gesundheitspreisen' ELSE 'Verbraucherpreisen' END;

SELECT 12::COL;
SELECT '**Woraus besteht „mehr Versorgung je Person“?** Alle Werte hier sind *alters- und preisbereinigt*: in Preisen von ' || getvariable('base_year') || ' und bei Bevölkerung und Altersstruktur von ' || getvariable('base_year') || '. Was dann zwischen 2015 und 2024 noch wächst, ist ' ||
       CASE WHEN getvariable('mvp') = 'Gesundheitspreise'
            THEN 'rechnerisch die Menge an Versorgung je Person gleichen Alters: mehr, neue oder bessere Leistungen, soweit der Preisindex sie nicht als Preis zählt'
            ELSE 'der Zuwachs je Person gleichen Alters über die allgemeine Teuerung hinaus: mehr Versorgung, verrechnet mit dem Abstand der Gesundheitspreise zu den Verbraucherpreisen' END ||
       '. Die Diagramme teilen dieses Plus nach Leistungsart, Einrichtung, Altersgruppe und Krankheit auf und zeigen für Krankenhäuser Fälle gegen Kosten je Fall. ' ||
       '**Preisbereinigung (Schalter oben):** mit *Verbraucherpreisen* (was die Ausgaben an allgemeiner Kaufkraft binden) oder mit *Gesundheitspreisen* (Preisindex der Gesundheitsausgaben, den Destatis seit Juli 2026 veröffentlicht). ' ||
       (SELECT 'Die Gesundheitspreise stiegen 2015 → 2024 um ' || round(100 * (g - 1))::INT || ' %, die Verbraucherpreise um ' || round(100 * (c - 1))::INT || ' %; ' ||
               CASE WHEN g < c THEN 'in Gesundheitspreisen ist das Plus deshalb größer.' ELSE 'in Gesundheitspreisen ist das Plus deshalb kleiner.' END
        FROM (SELECT max(f_ges) FILTER (WHERE year = 2015) / max(f_ges) FILTER (WHERE year = 2024) AS g,
                     max(f_cpi) FILTER (WHERE year = 2015) / max(f_cpi) FILTER (WHERE year = 2024) AS c
              FROM pdefl WHERE dim = 'provider' AND code = 'TOTAL')) ||
       ' Andere Tabs nennen andere Zahlen für dieselbe Idee: „Warum sie wachsen“ bewertet das Plus der Krankheitskosten in Preisen und mit der Bevölkerung von 2024 (daher ein größerer Betrag), der Ausblick meint mit „mehr Versorgung je Person“ den Achsenabschnitt des Treibermodells (Wachstum bei null Inflation, kein Plus in Euro). Alle Aufteilungen sind rechnerisch, keine Ursachen.'::MARKDOWN,
       'info: So lesen'::MARKDOWN_TONE;

-- 1 nach Leistungsart (Gesundheitsausgabenrechnung, jährlich): Ausgaben in Preisen des Bezugsjahres b bei
--   Bevölkerung und Altersstruktur von b = S · P_b / P_t · (n d)_b / (n d)_t, P = VPI oder Gesundheits-Preisindex der Leistungsart
SELECT 6::COL; SELECT 380::HEIGHT;
WITH f AS (
  SELECT h.year, (SELECT n * d FROM hist WHERE year = getvariable('base_year')) / (h.n * h.d) AS a FROM hist h),
s AS (
  SELECT d.name, c.year, sum(c.mio * f.a * CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN p.f_ges ELSE p.f_cpi END) / 1000 AS bn
  FROM read_parquet(getvariable('root') || '/gar_cube.parquet') c
  JOIN read_parquet(getvariable('root') || '/gar_dims.parquet') d ON d.dim = 'service' AND d.code = c.service AND (d.level = 2 OR d.code = 'GESUNDHSTAT001')
  JOIN f ON f.year = c.year
  JOIN pdefl p ON p.dim = 'service' AND p.code = c.service AND p.year = c.year
  WHERE c.payer = 'TOTAL' AND c.provider = 'TOTAL' AND c.year IN (2015, 2024)
  GROUP BY ALL),
dd AS (SELECT name, max(bn) FILTER (WHERE year = 2024) - max(bn) FILTER (WHERE year = 2015) AS d FROM s GROUP BY name)
SELECT name ::XAXIS, 'none'::HOVER_FOCUS, round(d, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP, 0::REFLINE,
       CASE WHEN d >= 0 THEN 'mehr' ELSE 'weniger' END ::CATEGORY, 'mehr:#c03a62; weniger:#2ca02c'::COLORS, 'none'::LEGEND,
       '{y} Mrd. €'::TOOLTIP_FORMAT,
       (SELECT 'Plus ' || replace(round(sum(d), 1)::VARCHAR, '.', ',') || ' Mrd. € (' || getvariable('mvp') || '): davon ' || round(100 * max(d) FILTER (WHERE name = 'Pflege und Therapie') / sum(d))::INT || ' % Pflege und Therapie' FROM dd) ::TITLE,
       'Wie viel jede Leistungsart zum alters- und preisbereinigten Plus 2015 → 2024 beiträgt (Mrd. €, in ' || getvariable('mvp_txt') || ' von ' || getvariable('base_year') || ', Bevölkerung und Altersstruktur ' || getvariable('base_year') || '; zusammen ' ||
         (SELECT replace(round(sum(d), 1)::VARCHAR, '.', ',') FROM dd) || ' Mrd. €). Gesundheitspreise: Preisindex der Leistungsart (Investitionen: Index insgesamt); weil die Aufteilung nach Einrichtung mit den Indizes der Einrichtungen rechnet, weicht ihre Summe mit Gesundheitspreisen leicht ab (in Verbraucherpreisen sind beide gleich). Näherung: alle Leistungsarten mit demselben Altersstruktur-Index bereinigt. Quelle: Destatis, Gesundheitsausgabenrechnung (auch preisbereinigt, über GBE-Bund); eigene Berechnung.'::INFO
FROM dd ORDER BY d DESC;

-- 1b nach Einrichtung: dieselbe Rechnung über die Einrichtungen (Blätter des Baums: die Einrichtungen unter
--    „Ambulante“ und „(Teil-)stationäre Einrichtungen“ und die übrigen Gruppen der obersten Ebene)
SELECT 6::COL; SELECT 380::HEIGHT;
WITH f AS (
  SELECT h.year, (SELECT n * d FROM hist WHERE year = getvariable('base_year')) / (h.n * h.d) AS a FROM hist h),
s AS (
  SELECT d.name, c.year, sum(c.mio * f.a * CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN p.f_ges ELSE p.f_cpi END) / 1000 AS bn
  FROM read_parquet(getvariable('root') || '/gar_cube.parquet') c
  JOIN read_parquet(getvariable('root') || '/gar_dims.parquet') d ON d.dim = 'provider' AND d.code = c.provider
       AND (d.parent IN ('GESUNDHSTAT025', 'GESUNDHSTAT033') OR (d.level = 1 AND d.code NOT IN ('GESUNDHSTAT025', 'GESUNDHSTAT033')))
  JOIN f ON f.year = c.year
  JOIN pdefl p ON p.dim = 'provider' AND p.code = c.provider AND p.year = c.year
  WHERE c.payer = 'TOTAL' AND c.service = 'TOTAL' AND c.year IN (2015, 2024)
  GROUP BY ALL),
dd AS (SELECT name, max(bn) FILTER (WHERE year = 2024) - max(bn) FILTER (WHERE year = 2015) AS d FROM s GROUP BY name)
SELECT name ::XAXIS, 'none'::HOVER_FOCUS, round(d, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP, 0::REFLINE,
       CASE WHEN d >= 0 THEN 'mehr' ELSE 'weniger' END ::CATEGORY, 'mehr:#c03a62; weniger:#2ca02c'::COLORS, 'none'::LEGEND,
       round(100 * d / (SELECT sum(d) FROM dd)) AS "Anteil" ::TOOLTIP,
       '{y} Mrd. € ({Anteil} % des Plus)'::TOOLTIP_FORMAT,
       (SELECT 'Nach Einrichtung: ' || string_agg(name || ' ' || round(100 * d / (SELECT sum(d) FROM dd))::INT || ' %', ', ' ORDER BY d DESC) || ' des Plus'
        FROM (SELECT * FROM dd ORDER BY d DESC LIMIT 3)) ::TITLE,
       'Wie viel jede Einrichtung zum alters- und preisbereinigten Plus 2015 → 2024 beiträgt (Mrd. €, in ' || getvariable('mvp_txt') || ' von ' || getvariable('base_year') || ', Bevölkerung und Altersstruktur ' || getvariable('base_year') || '; zusammen ' ||
         (SELECT replace(round(sum(d), 1)::VARCHAR, '.', ',') FROM dd) || ' Mrd. €). „Sonstige und private Haushalte“ enthält vor allem das Pflegegeld für die Pflege durch Angehörige. Gesundheitspreise: Preisindex der Einrichtung (Investitionen: Index insgesamt). Näherung: ein gemeinsamer Altersstruktur-Index für alle Einrichtungen (unterschätzt den Altersanteil bei der Pflege, überschätzt ihn etwa bei Zahnarztpraxen). Quelle: Destatis, Gesundheitsausgabenrechnung (auch preisbereinigt, über GBE-Bund); eigene Berechnung.'::INFO
FROM dd ORDER BY d DESC;

-- 1c Menge gegen gesundheitsspezifische Preise je Einrichtung: das Plus in Verbraucherpreisen R =
--    Menge V (in Gesundheitspreisen) + Rest R − V (Gesundheitspreise relativ zu den Verbraucherpreisen)
SELECT 12::COL; SELECT 400::HEIGHT;
WITH f AS (
  SELECT h.year, (SELECT n * d FROM hist WHERE year = getvariable('base_year')) / (h.n * h.d) AS a FROM hist h),
s AS (
  SELECT d.name, c.year, sum(c.mio * f.a * p.f_cpi) / 1000 AS r, sum(c.mio * f.a * p.f_ges) / 1000 AS v
  FROM read_parquet(getvariable('root') || '/gar_cube.parquet') c
  JOIN read_parquet(getvariable('root') || '/gar_dims.parquet') d ON d.dim = 'provider' AND d.code = c.provider
       AND (d.parent IN ('GESUNDHSTAT025', 'GESUNDHSTAT033') OR (d.level = 1 AND d.code NOT IN ('GESUNDHSTAT025', 'GESUNDHSTAT033')))
  JOIN f ON f.year = c.year
  JOIN pdefl p ON p.dim = 'provider' AND p.code = c.provider AND p.year = c.year
  WHERE c.payer = 'TOTAL' AND c.service = 'TOTAL' AND c.year IN (2015, 2024)
  GROUP BY ALL),
dd AS (SELECT name, max(r) FILTER (WHERE year = 2024) - max(r) FILTER (WHERE year = 2015) AS r,
              max(v) FILTER (WHERE year = 2024) - max(v) FILTER (WHERE year = 2015) AS v FROM s GROUP BY name)
SELECT name ::XAXIS, 'none'::HOVER_FOCUS, part ::CATEGORY, round(x, 1) ::BARCHART_STACKED, ' Mrd.'::YFORMAT, 1::FLIP, 0::REFLINE,
       'Menge (in Gesundheitspreisen):#127a72; Gesundheitspreise gegenüber Verbraucherpreisen:#e6a23c'::COLORS, 'top'::LEGEND,
       round(r, 1) AS "in Verbraucherpreisen" ::TOOLTIP,
       '{series}: {y} Mrd. € (zusammen in Verbraucherpreisen {in Verbraucherpreisen} Mrd. €)'::TOOLTIP_FORMAT,
       (SELECT 'Plus in Verbraucherpreisen ' || replace(round(sum(r), 1)::VARCHAR, '.', ',') || ' Mrd. € = Menge ' || replace(round(sum(v), 1)::VARCHAR, '.', ',') || ' Mrd. € ' ||
               CASE WHEN sum(r) >= sum(v) THEN '+ ' ELSE '− ' END || replace(round(abs(sum(r) - sum(v)), 1)::VARCHAR, '.', ',') || ' Mrd. € ' ||
               CASE WHEN sum(r) >= sum(v) THEN 'schneller' ELSE 'langsamer' END || ' gestiegene Gesundheitspreise' FROM dd) ::TITLE,
       'Das alters- und preisbereinigte Plus 2015 → 2024 je Einrichtung (in Verbraucherpreisen, wie links mit dem Schalter auf „Verbraucherpreise“), aufgeteilt in die Menge (dasselbe Plus in Gesundheitspreisen der Einrichtung) und den Rest: wie viel schneller (positiv) oder langsamer (negativ) die Preise der Einrichtung als die Verbraucherpreise stiegen. Gesundheitspreise: Preisindex der Gesundheitsausgaben von Destatis (verkettet, 2020 = 100; erstmals Juli 2026). Die Indizes der Einrichtungen liegen nah beieinander (2024: ' ||
         (SELECT replace(round(min(deflator), 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(max(deflator), 1)::VARCHAR, '.', ',')
          FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'provider' AND year = 2024) ||
         '); die Aufteilung zeigt deshalb vor allem den gemeinsamen Abstand der Gesundheitspreise zu den Verbraucherpreisen. Menge heißt hier: Ausgaben in konstanten Gesundheitspreisen, also auch bessere Qualität und neue Leistungen, soweit die Preisindizes sie nicht als Preis erfassen. Die Menge hier (mit den Indizes der Einrichtungen) weicht leicht vom Plus nach Leistungsart mit Gesundheitspreisen ab, das mit den Indizes der Leistungsarten rechnet. Rechnerische Aufteilung, keine Ursachen. Quelle: Destatis, Gesundheitsausgabenrechnung (über GBE-Bund), Verbraucherpreisindex; eigene Berechnung.'::INFO
FROM dd, LATERAL (VALUES ('Menge (in Gesundheitspreisen)', v, 1), ('Gesundheitspreise gegenüber Verbraucherpreisen', r - v, 2)) t(part, x, o)
ORDER BY r DESC, o;

-- 2 nach Altersgruppe (Krankheitskostenrechnung): Δ = pop_b · (c_2024 · P_b / P_2024 − c_2015 · P_b / P_2015), b = base_year
SELECT 6::COL; SELECT 380::HEIGHT;
-- @lint_allow design/unsorted-bars   (Altersgruppen in Altersfolge)
WITH k AS (SELECT max(CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN f_ges ELSE f_cpi END) FILTER (WHERE year = 2015) AS f15,
                  max(CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN f_ges ELSE f_cpi END) FILTER (WHERE year = 2024) AS f24
           FROM pdefl WHERE dim = 'provider' AND code = 'CURRENT'),
a AS (
  SELECT age, age_from,
         max(eur_per_head) FILTER (WHERE year = 2024) AS c24, max(eur_per_head) FILTER (WHERE year = 2015) AS c15
  FROM read_parquet(getvariable('root') || '/dis_age_head.parquet') WHERE sex = 'Insgesamt' AND age_from >= 0 GROUP BY ALL),
pbg AS (SELECT CASE WHEN age_from < 15 THEN 0 WHEN age_from < 30 THEN 15 WHEN age_from < 45 THEN 30 WHEN age_from < 65 THEN 45 WHEN age_from < 85 THEN 65 ELSE 85 END AS g, sum(pop) AS pop
        FROM read_parquet(getvariable('root') || '/demo_pop.parquet') WHERE year = getvariable('base_year') GROUP BY 1),
x AS (SELECT age, age_from, popb * (c24 * (SELECT f24 FROM k) - c15 * (SELECT f15 FROM k)) / 1e9 AS d,
             100 * (c24 * (SELECT f24 FROM k) / (c15 * (SELECT f15 FROM k)) - 1) AS real_pct, popb,
             popb * c24 * (SELECT f24 FROM k) AS w24, popb * c15 * (SELECT f15 FROM k) AS w15
      FROM (SELECT a.*, pbg.pop AS popb FROM a JOIN pbg ON pbg.g = a.age_from) a)
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, round(d, 1) ::BARCHART, ' Mrd.'::YFORMAT,
       round(real_pct) AS "real je Kopf" ::TOOLTIP, round(popb / 1e6, 1) AS "Mio. Menschen" ::TOOLTIP,
       '{y} Mrd. € (je Kopf real {real je Kopf} %, {Mio. Menschen} Mio. Menschen ' || getvariable('base_year') || ')' ::TOOLTIP_FORMAT,
       (SELECT 'Die ab 65-Jährigen tragen ' || round(100 * sum(d) FILTER (WHERE age_from >= 65) / sum(d))::INT || ' % des Plus, bei ' ||
               round(100 * sum(popb) FILTER (WHERE age_from >= 65) / sum(popb))::INT || ' % der Bevölkerung ' || getvariable('base_year') FROM x) ::TITLE,
       'Plus der Krankheitskosten 2015 → 2024 je Altersgruppe, alters- und preisbereinigt: Bevölkerung der Gruppe ' || getvariable('base_year') || ' × (Kosten je Kopf 2024 − Kosten je Kopf 2015, beide in ' || getvariable('mvp_txt') || ' von ' || getvariable('base_year') || '). Je Kopf wuchsen die Kosten (in ' || getvariable('mvp_txt') || ') bei den ab 65-Jährigen um ' ||
         (SELECT round(100 * (sum(w24) FILTER (WHERE age_from >= 65) / sum(w15) FILTER (WHERE age_from >= 65) - 1))::INT || ' %, bei den unter 65-Jährigen um ' ||
                 round(100 * (sum(w24) FILTER (WHERE age_from < 65) / sum(w15) FILTER (WHERE age_from < 65) - 1))::INT || ' %' FROM x) ||
         ' (je Gruppe im Tooltip; Gruppen mit der Bevölkerung ' || getvariable('base_year') || ' gewichtet). Quelle: Destatis, Krankheitskostenrechnung.'::INFO
FROM x ORDER BY age_from;

-- 3 nach Krankheitskapitel, exakt altersbereinigt über Kapitel × Altersgruppe
SELECT 6::COL; SELECT 420::HEIGHT;
WITH k AS (SELECT max(CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN f_ges ELSE f_cpi END) FILTER (WHERE year = 2015) AS f15,
                  max(CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN f_ges ELSE f_cpi END) FILTER (WHERE year = 2024) AS f24
           FROM pdefl WHERE dim = 'provider' AND code = 'CURRENT'),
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
SELECT coalesce(ch.short, x.chapter) ::XAXIS, 'none'::HOVER_FOCUS, round(x.d, 1) ::BARCHART, ' Mrd.'::YFORMAT, 1::FLIP, 0::REFLINE,
       CASE WHEN x.d >= 0 THEN 'mehr' ELSE 'weniger' END ::CATEGORY, 'mehr:#c03a62; weniger:#2ca02c'::COLORS, 'none'::LEGEND,
       '{y} Mrd. €'::TOOLTIP_FORMAT,
       (SELECT 'Am meisten mehr Versorgung: ' || string_agg(coalesce(ch2.short, x2.chapter), ', ' ORDER BY x2.d DESC) FROM (SELECT * FROM x ORDER BY d DESC LIMIT 3) x2 LEFT JOIN icd ch2 ON ch2.chapter = x2.chapter) ::TITLE,
       'Plus der Krankheitskosten 2015 → 2024 je ICD-10-Kapitel, exakt alters- und preisbereinigt: in jeder Altersgruppe die Kosten je Kopf 2024 gegen die von 2015, beide in ' || getvariable('mvp_txt') || ' von ' || getvariable('base_year') || ', gewichtet mit der Bevölkerung ' || getvariable('base_year') || '. Negativ: real weniger je Person gleichen Alters. Quelle: Destatis, Krankheitskostenrechnung (23631-0005).'::INFO
FROM x LEFT JOIN icd ch ON ch.chapter = x.chapter
ORDER BY x.d DESC;

-- 4 Krankenhäuser: Menge gegen Preis
SELECT 6::COL; SELECT 420::HEIGHT;
WITH b AS (
  SELECT hs.year, hs.cases / (h.n * h.d) AS vol,
         hs.cost_per_case_eur * CASE WHEN getvariable('mvp') = 'Gesundheitspreise' THEN p.f_ges ELSE p.f_cpi END AS price
  FROM read_parquet(getvariable('root') || '/hospitals.parquet') hs JOIN hist h ON h.year = hs.year JOIN pdefl p ON p.year = hs.year AND p.dim = 'provider' AND p.code = 'EINRICHT01'
  WHERE hs.year >= 2005)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, m ::CATEGORY, round(v, 1) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 100::REFLINE,
       'Index (2015 = 100)'::YTITLE, 'Fälle je bedarfsgew. Einwohner:#127a72; Reale Kosten je Fall:#c03a62'::COLORS, 'top'::LEGEND,
       (SELECT 'Krankenhaus 2015 → 2024: Fälle je bedarfsgewichtetem Einwohner ' || CASE WHEN round(v24 - 100) < 0 THEN '−' ELSE '+' END || abs(round(v24 - 100))::INT || ' %, reale Kosten je Fall ' ||
               CASE WHEN round(p24 - 100) < 0 THEN '−' ELSE '+' END || abs(round(p24 - 100))::INT || ' %'
        FROM (SELECT 100 * max(vol) FILTER (WHERE year = 2024) / max(vol) FILTER (WHERE year = 2015) AS v24,
                     100 * max(price) FILTER (WHERE year = 2024) / max(price) FILTER (WHERE year = 2015) AS p24 FROM b)) ::TITLE,
       'Krankenhausbehandlung zerlegt in Fälle (stationäre Fälle je bedarfsgewichtetem Einwohner, also altersbereinigt) und reale Kosten je Fall (bereinigte Kosten je Fall in ' || getvariable('mvp_txt') || ' von ' || getvariable('base_year') || '). ' ||
         CASE WHEN getvariable('mvp') = 'Gesundheitspreise'
              THEN 'Bereinigt mit dem Preisindex der Krankenhäuser heißt ein Plus der realen Kosten je Fall: mehr Leistung je Fall (mehr Personal und Technik, aufwendigere Fälle), nicht höhere Preise. '
              ELSE 'Bereinigt mit den Verbraucherpreisen enthält das Plus der Kosten je Fall auch den Abstand der Krankenhauspreise zu den Verbraucherpreisen (Schalter oben: Gesundheitspreise zeigen die Menge je Fall). ' END ||
         'Das Plus kommt aus den Kosten je Fall, nicht aus mehr Fällen. Ein Teil des Sprungs 2020 ist rechnerisch: 2019 → 2020 sanken die Fälle um ' ||
         (SELECT round(100 * (1 - max(cases) FILTER (WHERE year = 2020) / max(cases) FILTER (WHERE year = 2019)))::INT || ' %, die bereinigten Kosten insgesamt stiegen nominal um ' ||
                 round(100 * (max(costs_mio) FILTER (WHERE year = 2020) / max(costs_mio) FILTER (WHERE year = 2019) - 1))::INT || ' %; feste Kosten (Personal, Gebäude, Geräte) verteilten sich auf weniger Fälle, die Kosten je Fall stiegen nominal um ' ||
                 round(100 * (max(cost_per_case_eur) FILTER (WHERE year = 2020) / max(cost_per_case_eur) FILTER (WHERE year = 2019) - 1))::INT || ' %'
          FROM read_parquet(getvariable('root') || '/hospitals.parquet')) ||
         '. Quelle: Destatis, Grunddaten und Kostennachweis der Krankenhäuser.'::INFO
FROM b, LATERAL (VALUES ('Fälle je bedarfsgew. Einwohner', 100 * vol / (SELECT vol FROM b WHERE year = 2015)),
                         ('Reale Kosten je Fall', 100 * price / (SELECT price FROM b WHERE year = 2015))) t(m, v)
ORDER BY year, m;


SELECT 'Ausblick bis ' || getvariable('yh') ::TAB;

SELECT v AS dm_var ::DROPDOWN, v = 'Mittel (V2)' AS d ::DEFAULT, 'Bevölkerung'::LABEL
FROM (SELECT DISTINCT variant AS v FROM sp) ORDER BY CASE WHEN v LIKE 'Mittel%' THEN 0 ELSE 1 END, v;
SELECT i AS dm_infl ::BUTTONS, i LIKE '%Basis%' AS d ::DEFAULT, 'Inflation'::LABEL
FROM (SELECT DISTINCT inflation AS i FROM sp) ORDER BY CASE WHEN i LIKE '%niedrig%' THEN 1 WHEN i LIKE '%Basis%' THEN 2 ELSE 3 END;
SELECT m AS dm_vers ::BUTTONS, m = '1 % je Jahr' AS d ::DEFAULT, 'Mehr Versorgung je Person'::LABEL,
       'Der Achsenabschnitt des Treibermodells (% je Jahr): Wachstum der Ausgaben je Person über die Alterung und den durchgereichten Teil der Inflation hinaus, also bei null Inflation. Nicht das Wachstum über die Verbraucherpreise, das liegt niedriger (Kasten unten). „Trend 1994–2024 fortgesetzt“: der geschätzte Achsenabschnitt 1994–2024 (' ||
         (SELECT replace(round(mean, 1)::VARCHAR, '.', ',') FROM sc WHERE term = 'Intercept') || ' % je Jahr), mit seiner Unsicherheit.'::HINT
FROM (SELECT DISTINCT versorgung AS m FROM sp) ORDER BY CASE WHEN m LIKE 'Trend%' THEN 9 ELSE 0 END, m;
SET VARIABLE var = coalesce(getvariable('dm_var'), 'Mittel (V2)');
SET VARIABLE infl = coalesce(getvariable('dm_infl'), 'Inflation 2 % (Basis)');
SET VARIABLE vers = coalesce(getvariable('dm_vers'), '1 % je Jahr');
SET VARIABLE vname = CASE WHEN getvariable('vers') LIKE 'Trend%' THEN 'Trend 1994–2024 fortgesetzt' ELSE 'mehr Versorgung ' || getvariable('vers') END;

-- die Schwachstelle, offen benannt
SELECT 12::COL;
WITH v AS (SELECT versorgung, bn FROM sp WHERE year = getvariable('yh') AND variant = 'Mittel (V2)' AND inflation = 'Inflation 2 % (Basis)'),
b AS (SELECT count(*) FILTER (WHERE inside AND year > 2014) AS n_in, count(*) FILTER (WHERE year > 2014) AS n,
             max(actual) FILTER (WHERE year = 2024) AS act, max(bn) FILTER (WHERE year = 2024) AS med, max(q95) FILTER (WHERE year = 2024) AS hi,
             max(a_mean) AS a, max(ga_actual) AS ga FROM sbt),
-- Achsenabschnitt, Durchreichung und mittlere Inflation 1994–dy1 (log-Punkte wie im Modell)
m AS (SELECT max(mean) FILTER (WHERE term = 'Intercept') AS a0, max(mean) FILTER (WHERE term = 'pi') AS bp,
             (SELECT avg(100 * ln(c1.index_2020 / c0.index_2020)) FROM cpi c1 JOIN cpi c0 ON c0.coicop = c1.coicop AND c0.year = c1.year - 1
              WHERE c1.coicop = 'ALL' AND c1.year BETWEEN 1994 AND getvariable('dy1')) AS pim
      FROM sc),
-- Wachstum je Kopf alters- und preisbereinigt (VPI) dy0–dy1 wie im Tab Demografie-Korrektur; Preisindizes dy0 → dy1
k AS (SELECT 100 * (power(max(h.std_per_head * p.f_cpi) FILTER (WHERE h.year = getvariable('dy1')) / max(h.std_per_head * p.f_cpi) FILTER (WHERE h.year = getvariable('dy0')),
                          1.0 / (getvariable('dy1') - getvariable('dy0'))) - 1) AS g_cpi,
             100 * (max(p.f_ges) FILTER (WHERE h.year = getvariable('dy0')) / max(p.f_ges) FILTER (WHERE h.year = getvariable('dy1')) - 1) AS dp_ges,
             100 * (max(p.f_cpi) FILTER (WHERE h.year = getvariable('dy0')) / max(p.f_cpi) FILTER (WHERE h.year = getvariable('dy1')) - 1) AS dp_cpi
      FROM hist h JOIN pdefl p ON p.year = h.year AND p.dim = 'provider' AND p.code = 'TOTAL')
SELECT '**Die schwächste Annahme: „mehr Versorgung je Person“.** Wie hoch die Ausgaben ' || getvariable('yh') || ' ausfallen, hängt vor allem an einer Größe: dem Wachstum je Person über Alterung und Preisterm hinaus. Das Modell erklärt es nicht, es bleibt als Rest übrig (der Achsenabschnitt des Treibermodells, im Mittel 1994–' || getvariable('dy1') || ' rund ' ||
       (SELECT replace(round(mean, 1)::VARCHAR, '.', ',') || ' % je Jahr, 90 %: ' || replace(round(q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(q95, 1)::VARCHAR, '.', ',') FROM sc WHERE term = 'Intercept') ||
       '). **Was die Zahl bedeutet:** Das Modell bereinigt nicht mit den Verbraucherpreisen, sondern schätzt, wie viel der Inflation in die Ausgaben durchgereicht wird (' ||
       (SELECT replace(round(bp, 2)::VARCHAR, '.', ',') FROM m) || ' statt 1). Der Achsenabschnitt ist das Wachstum bei null Inflation; der nicht durchgereichte Teil der Teuerung ist in ihm verrechnet. Über die Verbraucherpreise hinaus bleiben bei der mittleren Inflation 1994–' || getvariable('dy1') || ' (' ||
       (SELECT replace(round(pim, 1)::VARCHAR, '.', ',') || ' %) rund ' || replace(round(a0 - (1 - bp) * pim, 1)::VARCHAR, '.', ',') FROM m) ||
       ' % je Jahr, ähnlich den ' || (SELECT replace(round(g_cpi, 1)::VARCHAR, '.', ',') FROM k) || ' % alters- und preisbereinigt im Tab „Demografie-Korrektur“. Ebenso heißt ein fester Wert (0, 1, 2 % je Jahr) bei 2 % Inflation rund ' ||
       (SELECT replace(round(2 * (1 - bp), 1)::VARCHAR, '.', ',') || ' Prozentpunkte weniger Wachstum über die Verbraucherpreise (1 % je Jahr also rund ' ||
               CASE WHEN round(1 - 2 * (1 - bp), 1) < 0 THEN '−' ELSE '' END || replace(abs(round(1 - 2 * (1 - bp), 1))::VARCHAR, '.', ',') || ' %). ' FROM m) ||
       'Dieser Rest ist kein Mechanismus: Er enthält einmalige Sprünge, etwa die Pflegereform 2017 (Pflegestärkungsgesetz II), das Pflegebudget ab 2020 und die Pandemiejahre. ' ||
       (SELECT CASE WHEN dp_ges < dp_cpi THEN 'Schneller als die Verbraucherpreise steigende Gesundheitspreise erklären ihn nicht: ' ELSE 'Ein Teil können schneller als die Verbraucherpreise steigende Gesundheitspreise sein: ' END ||
               'Der Preisindex der Gesundheitsausgaben von Destatis stieg ' || getvariable('dy0') || '–' || getvariable('dy1') || ' um ' || round(dp_ges)::INT || ' %, die Verbraucherpreise um ' || round(dp_cpi)::INT || ' %' FROM k) ||
       '. Über elf Jahre fortgeschrieben, wird aus diesem Rest eine starke Annahme. Deshalb zeigt dieser Tab **Szenarien, keine Vorhersage**: 0, 1 oder 2 % je Jahr oder der geschätzte Trend 1994–2024. Zwischen 0 % und „Trend 1994–2024 fortgesetzt“ liegen ' || getvariable('yh') || ' rund ' ||
       (SELECT round(max(bn) FILTER (WHERE versorgung LIKE 'Trend%') - max(bn) FILTER (WHERE versorgung = '0 % je Jahr'))::INT FROM v) ||
       ' Mrd. € (V2, Inflation 2 %); im gewählten Szenario „' || getvariable('vname') || '“ zwischen den Bevölkerungsvarianten ' ||
       (SELECT round(max(bn) - min(bn))::INT FROM sp WHERE year = getvariable('yh') AND inflation = getvariable('infl') AND versorgung = getvariable('vers')) ||
       ' (' || getvariable('infl') || '), zwischen Inflation 1,5 % und 3 % ' ||
       (SELECT round(max(bn) - min(bn))::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND versorgung = getvariable('vers')) || ' Mrd. € (' || getvariable('var') || ').

**Rückblick-Test.** Mit den Daten bis 2014 geschätzt, lag dieser Rest bei ' || replace(round(a, 1)::VARCHAR, '.', ',') || ' % je Jahr; tatsächlich wuchsen die Ausgaben je Person 2015–2024 über die Alterung hinaus um ' || replace(round(ga, 1)::VARCHAR, '.', ',') ||
       ' % je Jahr (nominal). Simuliert für 2015–2024 (mit der tatsächlichen Inflation) lagen die Ausgaben nur in ' || n_in || ' von ' || n || ' Jahren im 90-%-Bereich, 2017–2022 darüber; ' ||
       '2024 lag der Median mit ' || round(med)::INT || ' Mrd. € ' || round(100 * (1 - med / act))::INT || ' % unter dem Ist (' || round(act)::INT || ' Mrd. €). Der Rest war selbst nicht stabil; die Bereiche unten sind daher eher zu schmal.'::MARKDOWN,
       'caution: Grenzen dieses Ausblicks'::MARKDOWN_TONE
FROM b;

SELECT 'Szenario „' || getvariable('vname') || '“ · ' || getvariable('yh') || ' · ' || getvariable('var') || ' · ' || getvariable('infl') ::GROUP;
SELECT round(bn) ::METRIC, 'Mrd. € im Jahr ' || year || ' (Median, Szenario)'::LABEL,
       '90 % der 2000 simulierten Pfade dieses Szenarios liegen zwischen ' || round(q05)::INT || ' und ' || round(q95)::INT || ' Mrd. € (nominal). Ein Wenn-dann: wenn die Annahmen zutreffen, nicht eine Vorhersage.'::INFO
FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers');
SELECT round(q05)::INT || '–' || round(q95)::INT ::TEXT_LARGE, '90-%-Bereich ' || year || ', Mrd. €'::LABEL
FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers');
SELECT round(100 * (power(bn / (SELECT spend_bn FROM hist WHERE year = getvariable('dy1')), 1.0 / (year - getvariable('dy1'))) - 1), 1) ::PERCENT,
       'Wachstum je Jahr bis ' || year || ' (Median)'::LABEL
FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers');
SELECT round(s.bn) ::METRIC, 'Mrd. € 2025 simuliert · Destatis-Projektion ' || replace(round(e.value / 1000, 1)::VARCHAR, '.', ',') ::LABEL,
       CASE WHEN e.value / 1000 BETWEEN s.q05 AND s.q95 THEN 'good' ELSE 'warn' END ::THRESHOLDS,
       'Test außerhalb der Stichprobe: Das Modell kennt die Ausgaben bis ' || getvariable('dy1') || '. Simuliert für 2025 (90 %: ' || round(s.q05)::INT || '–' || round(s.q95)::INT ||
         ' Mrd. €) gegen die Destatis-Projektion vom April 2026' || CASE WHEN e.value / 1000 BETWEEN s.q05 AND s.q95 THEN ': im 90-%-Bereich.' ELSE ': außerhalb des 90-%-Bereichs.' END::INFO
FROM sp s JOIN est e ON e.year = s.year AND e.key = 'health_spending_total'
WHERE s.year = 2025 AND s.variant = getvariable('var') AND s.inflation = getvariable('infl') AND s.versorgung = getvariable('vers');
SELECT 1::ENDGROUP;

-- der Fächer
SELECT 12::COL; SELECT 400::HEIGHT;
WITH s AS (
  SELECT year, 'Ist' AS s, spend_bn AS v, NULL::DOUBLE AS l90, NULL::DOUBLE AS h90, NULL::DOUBLE AS l50, NULL::DOUBLE AS h50 FROM hist WHERE year >= 2005
  UNION ALL
  SELECT getvariable('dy1'), 'Szenario (Median)', spend_bn, spend_bn, spend_bn, spend_bn, spend_bn FROM hist WHERE year = getvariable('dy1')
  UNION ALL
  SELECT year, 'Szenario (Median)', bn, q05, q95, q25, q75 FROM sp WHERE variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers')
  UNION ALL
  SELECT year, 'Trendfortschreibung (ETS)', bn, NULL, NULL, NULL, NULL FROM fc WHERE variant = getvariable('var') AND model = 'Mit Demografie-Korrektur'
  UNION ALL
  SELECT e.year, 'Destatis-Projektion', e.value / 1000, NULL, NULL, NULL, NULL FROM est e WHERE e.key = 'health_spending_total')
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(l90, 1) ::BAND_LOWER, round(h90, 1) ::BAND_UPPER, round(l50, 1) ::BAND_LOWER, round(h50, 1) ::BAND_UPPER,
       'Ist:#111827; Szenario (Median):#127a72; Trendfortschreibung (ETS):#9ca3af; Destatis-Projektion:#c27a1a'::COLORS, 'top'::LEGEND,
       CASE WHEN year > getvariable('dy1') AND s <> 'Destatis-Projektion' THEN 'flow' ELSE 'solid' END ::LINESTYLE,
       make_date(getvariable('dy1'), 12, 31) ::XLINE, 'Szenario ab hier'::XLINE_LABEL,
       'Szenario „' || getvariable('vname') || '“: bis ' || getvariable('yh') || ' rund ' || (SELECT round(bn)::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers')) ||
         ' Mrd. € (90 %: ' || (SELECT round(q05)::INT || '–' || round(q95)::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers')) || ')' ::TITLE,
       'Gesundheitsausgaben insgesamt (Mrd. €, nominal). Grün: Median der 2000 simulierten Pfade mit 50- und 90-%-Band für die gewählte Bevölkerungsvariante, Inflation und mehr Versorgung je Person. Das Band zeigt die Unsicherheit innerhalb des Szenarios, nicht die über die Annahmen. Grau: die reine Trendfortschreibung (credentia forecast, ETS) zum Vergleich. Orange: die Destatis-Projektion 2025.'::INFO
FROM s ORDER BY year, s;

-- wie stark das Ergebnis an der Annahme hängt
SELECT 6::COL; SELECT 360::HEIGHT;
SELECT inflation ::XAXIS, versorgung ::YAXIS, round(bn) ::HEATMAP, ' Mrd.'::YFORMAT, 'center 11'::DATALABELS,
       round(q05) AS "von" ::TOOLTIP, round(q95) AS "bis" ::TOOLTIP, '{y} Mrd. € (90 %: {von}–{bis})'::TOOLTIP_FORMAT,
       getvariable('yh') || ': mehr Versorgung je Person verschiebt ' ||
         (SELECT round(max(bn) - min(bn))::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND inflation = getvariable('infl')) || ' Mrd. €, die Inflation ' ||
         (SELECT round(max(bn) - min(bn))::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND versorgung = getvariable('vers')) || ' Mrd. € (Versorgung: ' || getvariable('vers') || ')' ::TITLE,
       'Median der Gesundheitsausgaben ' || getvariable('yh') || ' (Mrd. €, nominal) je Annahme zu mehr Versorgung je Person und Inflation, für die gewählte Bevölkerungsvariante (' || getvariable('var') || '); im Tooltip der 90-%-Bereich. Titel: die Spanne über die Versorgungsannahmen bei der gewählten Inflation (' || getvariable('infl') || '), die Spanne über die Inflation bei der gewählten Versorgungsannahme. Feste Werte (0, 1, 2 % je Jahr): nur der Achsenabschnitt des Treibermodells ist ersetzt, die Durchreichung der Preise und die Zufallsschwankung bleiben unsicher wie geschätzt. „Trend 1994–2024 fortgesetzt“ und 2 % liegen fast gleich, weil der Achsenabschnitt im Mittel 2,0 % je Jahr ist; „Trend 1994–2024 fortgesetzt“ hat zusätzlich dessen Unsicherheit.'::INFO
FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var')
ORDER BY CASE WHEN inflation LIKE '%niedrig%' THEN 1 WHEN inflation LIKE '%Basis%' THEN 2 ELSE 3 END, CASE WHEN versorgung LIKE 'Trend%' THEN 9 ELSE 0 END DESC, versorgung DESC;

-- Rückblick-Test
SELECT 6::COL; SELECT 360::HEIGHT;
WITH s AS (
  SELECT year, 'Ist' AS s, spend_bn AS v, NULL::DOUBLE AS l90, NULL::DOUBLE AS h90 FROM hist WHERE year BETWEEN 2008 AND 2024
  UNION ALL
  SELECT year, 'Simulation ab 2014 (Median)', bn, q05, q95 FROM sbt)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(l90, 1) ::BAND_LOWER, round(h90, 1) ::BAND_UPPER,
       'Ist:#111827; Simulation ab 2014 (Median):#7c3aed'::COLORS, 'top'::LEGEND,
       CASE WHEN s <> 'Ist' THEN 'flow' ELSE 'solid' END ::LINESTYLE,
       make_date(2014, 12, 31) ::XLINE, 'Schätzung bis hier'::XLINE_LABEL,
       'Rückblick-Test: bis 2014 geschätzt, im 90-%-Bereich in ' || (SELECT count(*) FILTER (WHERE inside AND year > 2014) || ' von ' || count(*) FILTER (WHERE year > 2014) FROM sbt) || ' Jahren' ::TITLE,
       'Dasselbe Treibermodell nur mit den Jahren 1994–2014 geschätzt (Achsenabschnitt ' ||
         (SELECT replace(round(max(a_mean), 1)::VARCHAR, '.', ',') || ' % je Jahr, 90 %: ' || replace(round(max(a_q05), 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(max(a_q95), 1)::VARCHAR, '.', ',') || '; Durchreichung ' || replace(round(max(b_mean), 2)::VARCHAR, '.', ',') FROM sbt) ||
         '), dann 2015–2024 simuliert wie oben: 2000 Pfade ab den Ausgaben 2014, mit der tatsächlichen Bevölkerung, Alterung und Inflation (die Simulation kennt hier die Preise, ein Ausblick muss sie annehmen). Linie = Median, Band = 90 % der Pfade. Die Ausgaben wuchsen nach 2014 deutlich schneller als der Rest der Jahre davor; erst der Preisschub 2022–2024 bringt die Pfade wieder in die Nähe.'::INFO
FROM s ORDER BY year, s;

-- Snippet für dashboards/drivers.sql, Tab „Ausblick bis 2035“: die Versteilerung des Altersprofils.
-- Einfügen nach der Zerlegung („Woher die … Mrd. € mehr kommen“), vor „alle Szenarien“.
-- Braucht die Variablen des Tabs: getvariable('var'), getvariable('infl'), getvariable('yh'),
-- getvariable('dy1'), getvariable('root'). Keine CREATE nötig; die Tabellen werden inline gelesen.
-- (Wer sie lieber oben bei den anderen Tabellen anlegt:
--   CREATE OR REPLACE TEMP TABLE stp AS FROM read_parquet(getvariable('root') || '/steep_profile.parquet');
--   CREATE OR REPLACE TEMP TABLE ste AS FROM read_parquet(getvariable('root') || '/sim_steep_effect.parquet');
--   CREATE OR REPLACE TEMP TABLE sds AS FROM read_parquet(getvariable('root') || '/sim_decomp_steep.parquet');
--   CREATE OR REPLACE TEMP TABLE sps AS FROM read_parquet(getvariable('root') || '/sim_paths_steep.parquet');)
-- Daten: pipeline/demography/steep.sql.

-- relative Steigung je Altersgruppe (β_a - β̄) mit 90-%-Bereich
SELECT 6::COL; SELECT 380::HEIGHT;
SELECT age ::DUMBBELL, round(q05, 2) AS "5 %" ::XMIN, round(q95, 2) AS "95 %" ::XMAX, ' %'::YFORMAT,
       replace(round(slope, 2)::VARCHAR, '.', ',') ::LABEL,
       (SELECT 'Kosten der Älteren wachsen schneller · ab 70 Jahren ' || replace(round(avg(slope), 1)::VARCHAR, '.', ',') ||
               ' Prozentpunkte je Jahr über dem Mittel (90-%-Bereich bei ' || count(*) FILTER (WHERE q05 > 0) || ' von ' || count(*) || ' Gruppen über null)'
        FROM read_parquet(getvariable('root') || '/steep_profile.parquet') WHERE age_from >= 70) ::TITLE,
       'Wachstum der Krankheitskosten je Kopf einer Altersgruppe 2015–2024 gegenüber dem Bevölkerungsmittel (Prozentpunkte je Jahr; Punkte = 90-%-Bereich, Zahl = Median). Modell (credentia): log(Kosten je Kopf) = Altersgruppe + gemeinsamer Trend + Trend je Altersgruppe + Jahreseffekt; die Trends je Gruppe sind zum gemeinsamen Trend hin geschrumpft. Nominal wuchsen die Kosten je Kopf im Mittel der Gruppen um ' ||
         (SELECT replace(round(avg(nom), 1)::VARCHAR, '.', ',') FROM read_parquet(getvariable('root') || '/steep_profile.parquet')) ||
         ' % je Jahr. Nur vier Jahre (2015, 2020, 2023, 2024): die Bereiche der mittleren Altersgruppen schließen null ein.'::INFO
FROM read_parquet(getvariable('root') || '/steep_profile.parquet')
ORDER BY age_from;

-- Mehrausgaben durch die Versteilerung je Jahr (Median und 90 % der Pfade)
SELECT 6::COL; SELECT 380::HEIGHT;
WITH e AS (
  SELECT year, d_bn, d_q05, d_q95 FROM read_parquet(getvariable('root') || '/sim_steep_effect.parquet')
  WHERE variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers')),
a AS (
  SELECT s.bn AS bn1, p.bn AS bn0 FROM read_parquet(getvariable('root') || '/sim_paths_steep.parquet') s
  JOIN read_parquet(getvariable('root') || '/sim_paths.parquet') p USING (variant, inflation, versorgung, year)
  WHERE s.variant = getvariable('var') AND s.inflation = getvariable('infl') AND s.versorgung = getvariable('vers') AND s.year = getvariable('yh'))
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, 'Mehrausgaben (Median)' ::CATEGORY, round(d_bn, 2) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(d_q05, 2) ::BAND_LOWER, round(d_q95, 2) ::BAND_UPPER, 'Mehrausgaben (Median):#c2410c'::COLORS, 'none'::LEGEND,
       'Mit Versteilerung ' || (SELECT round(bn1)::INT FROM a) || ' statt ' || (SELECT round(bn0)::INT FROM a) || ' Mrd. € im Jahr ' || getvariable('yh') ||
         ' · +' || (SELECT replace(round(d_bn, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || replace(round(d_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(d_q95, 1)::VARCHAR, '.', ',') || ')'
                    FROM e WHERE year = getvariable('yh')) ::TITLE,
       'Wie viel mehr die Pfade kosten, wenn die Kosten je Kopf der Altersgruppen weiter so auseinanderlaufen wie 2015–2024 (Mrd. €, nominal; Linie = Median, Band = 90 % der 2000 Pfade). Je Pfad: Ausgaben × d*/d, d* = Altersstruktur-Index mit dem fortgeschriebenen relativen Trend je Altersgruppe, d = mit festem Profil. Den gemeinsamen Trend enthält schon „Mehr Versorgung“; nur der Unterschied zwischen den Gruppen ist neu.'::INFO
FROM e ORDER BY year;

-- Zerlegung mit der Versteilerung
SELECT 12::COL; SELECT 360::HEIGHT;
WITH d AS (
  SELECT i, step, bn FROM read_parquet(getvariable('root') || '/sim_decomp_steep.parquet')
  WHERE variant = getvariable('var') AND inflation = getvariable('infl') AND versorgung = getvariable('vers'))
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::WATERFALL, CASE WHEN i IN (1, 8) THEN 'total' END ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       'Die Versteilerung legt ' || (SELECT replace(round(max(bn) FILTER (WHERE step = 'Versteilerung'), 1)::VARCHAR, '.', ',') FROM d) ||
         ' Mrd. € auf die Alterung von ' || (SELECT round(max(bn) FILTER (WHERE step = 'Alterung'))::INT FROM d) || ' Mrd. € (+' ||
         (SELECT round(100 * max(bn) FILTER (WHERE step = 'Versteilerung') / max(bn) FILTER (WHERE step = 'Alterung'))::INT FROM d) || ' %)' ::TITLE,
       'Zerlegung ' || getvariable('dy1') || ' → ' || getvariable('yh') || ' im gewählten Szenario: Bevölkerungszahl, Alterung, Preise (Durchreichung × Preisdruck), mehr Versorgung je Person (die Annahme oben), Zufall, mit dem zusätzlichen Schritt „Versteilerung“: die mittleren Mehrausgaben im Jahr ' || getvariable('yh') ||
         ', wenn die Kosten der Älteren weiter schneller wachsen als die der Jüngeren. Die übrigen Schritte bleiben unverändert; der Endwert ist das Mittel der Pfade mit Versteilerung.'::INFO
FROM d ORDER BY i;

-- alle Szenarien
SELECT 6::COL; SELECT 360::HEIGHT;
SELECT inflation ::XAXIS, variant ::YAXIS, round(bn) ::HEATMAP, ' Mrd.'::YFORMAT, 'center 11'::DATALABELS,
       round(q05) AS "von" ::TOOLTIP, round(q95) AS "bis" ::TOOLTIP, '{y} Mrd. € (90 %: {von}–{bis})'::TOOLTIP_FORMAT,
       'Bevölkerung × Inflation ' || getvariable('yh') || ': die Inflation verschiebt ' ||
         (SELECT round(max(bn) - min(bn))::INT FROM sp WHERE year = getvariable('yh') AND variant = getvariable('var') AND versorgung = getvariable('vers')) || ' Mrd. €, die Bevölkerungsvariante ' ||
         (SELECT round(max(bn) - min(bn))::INT FROM sp WHERE year = getvariable('yh') AND inflation = getvariable('infl') AND versorgung = getvariable('vers')) || ' Mrd. € (Versorgung: ' || getvariable('vers') || ')' ::TITLE,
       'Median der Gesundheitsausgaben ' || getvariable('yh') || ' (Mrd. €) je Bevölkerungsvariante und Inflationsannahme, bei mehr Versorgung je Person „' || getvariable('vers') || '“; im Tooltip der 90-%-Bereich. Titel: die Spanne über die Inflation für ' || getvariable('var') || ', die über die Bevölkerungsvarianten bei ' || getvariable('infl') || '. Die Unsicherheit innerhalb eines Szenarios ist größer als der Abstand zwischen Bevölkerung und Inflation, aber kleiner als der zwischen den Annahmen zur Versorgung.'::INFO
FROM sp WHERE year = getvariable('yh') AND versorgung = getvariable('vers')
ORDER BY CASE WHEN inflation LIKE '%niedrig%' THEN 1 WHEN inflation LIKE '%Basis%' THEN 2 ELSE 3 END, variant;

-- das Modell
SELECT 12::COL; SELECT 200::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
SELECT CASE term WHEN 'Intercept' THEN 'Mehr Versorgung je Person (% je Jahr, bei Preisdruck 0)'
                 WHEN 'pi' THEN 'Durchreichung der Inflation (1 = voll)'
                 WHEN 'residual' THEN 'Zufallsschwankung je Jahr (Prozentpunkte)' END AS "Parameter" ::TABLE,
       replace(round(mean, 2)::VARCHAR, '.', ',') AS "Schätzung",
       replace(round(q05, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(q95, 2)::VARCHAR, '.', ',') AS "90 %",
       CASE term WHEN 'pi' THEN 'Normal(1; 0,3)' ELSE 'schwach informativ' END AS "Prior",
       'Das Treibermodell (credentia): die Daten drücken die Durchreichung auf ' || (SELECT replace(round(mean, 2)::VARCHAR, '.', ',') FROM sc WHERE term = 'pi') ::TITLE,
       'Bayes-Regression des altersbereinigten Wachstums der Ausgaben je Einwohner (1994–2024) auf den Preisdruck (Mittel der Inflation dieses und des Vorjahres; verhandelte Preise folgen verzögert). Prior der Durchreichung: Normal(1; 0,3), volle Durchreichung als ökonomische Annahme (Löhne sind der größte Kostenblock); die Daten allein bestimmen sie kaum (0,14, 90 %: −0,33 bis 0,61). Die Alterung geht mit Elastizität 1 ein (aus dem Altersprofil). Das reale BIP je Einwohner zeigte keinen Zusammenhang und ist nicht im Modell.'::INFO
FROM sc ORDER BY CASE term WHEN 'Intercept' THEN 1 WHEN 'pi' THEN 2 ELSE 3 END;

SELECT 12::COL;
SELECT '**Altersprofil.** credentia schätzt aus den Krankheitskosten je Kopf von 18 Altersgruppen in vier Jahren (2015, 2020, 2023, 2024) das Modell *log(Kosten je Kopf) = Altersgruppe + Jahreseffekt* und zieht 2000 Posterior-Draws des Profils; seine Unsicherheit im Index ist klein (±0,1 %).

**Treibermodell.** Wachstum der Ausgaben je Einwohner = Alterung (Index, Elastizität 1) + Durchreichung × Preisdruck + mehr Versorgung je Person + Zufall. credentia schätzt Durchreichung, Versorgungstrend und Zufallsschwankung als Bayes-Regression (variational, Prior der Durchreichung Normal(1; 0,3)).

**Simulation.** Für jedes der 15 Szenarien aus Bevölkerung und Inflation (fünf Varianten der 16. koordinierten Bevölkerungsvorausberechnung × Inflation 1,5 %, 2 %, 3 %; 2025 mit der beobachteten Inflation) zieht `credentia predict` 2000 Pfade: je Pfad ein Satz Parameter aus dem Posterior und eine Zufallsschwankung je Jahr. Die Pfade werden über die Jahre aufsummiert.

**Mehr Versorgung je Person.** Je Pfad und Jahr ist das Wachstum = Achsenabschnitt + Durchreichung × Preisdruck + Zufall (credentia predict gibt jeden Teil je Draw aus). „Trend 1994–2024 fortgesetzt“ nimmt den Achsenabschnitt aus dem Posterior. Die Szenarien 0, 1 und 2 % je Jahr ersetzen nur ihn durch den festen Wert; Durchreichung und Zufallsschwankung bleiben dieselben Draws. „Real“ heißt hier: über den Preisterm des Modells hinaus.

**Grenzen.** Nominal; keine Reformen, Krisen oder Preisschocks über die Inflationsannahme hinaus; mehr Versorgung je Person als feste Annahme oder als Rest der Vergangenheit fortgeschrieben (siehe oben). Die Trendfortschreibung (credentia forecast: Struktur-, ETS- und ARIMA-Kandidaten, gewichtet nach Backtest, gewählt ETS(A,A,N)) dient als Vergleich ohne Treiber.'::MARKDOWN,
       'details: Methode und Grenzen'::MARKDOWN_TONE;


-- ================================================================ Why it grows
SELECT 'Warum sie wachsen'::TAB;

SET VARIABLE y0 = (SELECT min(year) FROM ah);
SET VARIABLE y1 = (SELECT max(year) FROM ah);


SELECT 'Krankheitskosten ' || getvariable('y0') || ' → ' || getvariable('y1') ::GROUP;
SELECT round(cost1 - cost0) ::METRIC, ' Mrd. €'::YFORMAT, 'Mrd. € mehr in ' || getvariable('y1') || ' als in ' || getvariable('y0') ::LABEL,
       'Laufende Gesundheitsausgaben (Krankheitskosten): ' || round(cost0)::INT || ' Mrd. € im Jahr ' || getvariable('y0') || ', ' || round(cost1)::INT || ' Mrd. € im Jahr ' || getvariable('y1') || '.'::INFO FROM decomp;
SELECT round(100 * (d_pop + d_age) / (cost1 - cost0)) ::PERCENT, 'durch mehr und ältere Menschen'::LABEL,
       'Bevölkerungswachstum und Verschiebung zu älteren Altersgruppen, zu den Kosten je Kopf von ' || getvariable('y0') || '.'::INFO FROM decomp;
SELECT round(100 * d_infl / (cost1 - cost0)) ::PERCENT, 'allgemeine Inflation'::LABEL,
       'Die Verbraucherpreise (insgesamt) stiegen von ' || getvariable('y0') || ' bis ' || getvariable('y1') || ' um ' || round(100 * (infl - 1))::INT || ' %.'::INFO FROM decomp;
SELECT round(100 * d_rest / (cost1 - cost0)) ::PERCENT, 'mehr Versorgung je Person, über der Inflation'::LABEL,
       'Der Rest: höhere Kosten je Person gleichen Alters über die allgemeine Inflation hinaus: mehr Behandlungen, neue Arzneimittel und Methoden, mehr Pflege (Pflegereform 2017). ' ||
         (SELECT CASE WHEN g < infl THEN 'Höhere Preise im Gesundheitswesen sind es nicht: ' ELSE 'Ein Teil können Preise im Gesundheitswesen sein, die schneller stiegen als die Verbraucherpreise: ' END ||
                 'Der Preisindex der laufenden Gesundheitsausgaben von Destatis stieg ' || getvariable('y0') || '–' || getvariable('y1') || ' um ' || round(100 * (g - 1))::INT ||
                 ' %, die Verbraucherpreise um ' || round(100 * (infl - 1))::INT || ' %.' ||
                 CASE WHEN g < infl THEN ' In Gesundheitspreisen gemessen ist die Menge also noch größer (Tab „Mehr Versorgung“).' ELSE '' END
          FROM (SELECT max(f_ges) FILTER (WHERE year = getvariable('y0')) / max(f_ges) FILTER (WHERE year = getvariable('y1')) AS g
                FROM pdefl WHERE dim = 'provider' AND code = 'CURRENT')) ::INFO FROM decomp;
SELECT 1::ENDGROUP;

SELECT 7::COL; SELECT 380::HEIGHT;
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(v, 1) ::WATERFALL, kind ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       'Von +' || (SELECT round(cost1 - cost0)::INT FROM decomp) || ' Mrd. € seit ' || getvariable('y0') || ' sind ' ||
         (SELECT round(100 * d_rest / (cost1 - cost0))::INT FROM decomp) || ' % mehr Versorgung je Person über der Inflation, ' ||
         (SELECT round(100 * (d_pop + d_age) / (cost1 - cost0))::INT FROM decomp) || ' % mehr und ältere Menschen' ::TITLE,
       'Von den Krankheitskosten ' || getvariable('y0') || ' zu ' || getvariable('y1') || ' (Mrd. €) in vier Schritten: Bevölkerungszahl, Altersstruktur (sechs Altersgruppen, Kosten je Kopf auf dem Stand von ' || getvariable('y0') || '), allgemeine Inflation (Verbraucherpreise insgesamt) und der Rest. Die Reihenfolge der Schritte verändert ihre Größe etwas. Der Rest „Mehr Versorgung je Person“ (' ||
         (SELECT round(d_rest)::INT FROM decomp) || ' Mrd. €) ist in Preisen und mit der Bevölkerung von ' || getvariable('y1') || ' bewertet. Der Tab „Mehr Versorgung“ bewertet dasselbe Plus in Preisen und mit Bevölkerung und Altersstruktur von ' || getvariable('base_year') ||
         '; umgerechnet wären das hier rund ' ||
         (SELECT round(d_rest * (SELECT max(index_2020) FILTER (WHERE year = getvariable('base_year')) / max(index_2020) FILTER (WHERE year = getvariable('y1')) FROM cpi WHERE coicop = 'ALL')
                       * (SELECT max(n * d) FILTER (WHERE year = getvariable('base_year')) / max(n * d) FILTER (WHERE year = getvariable('y1')) FROM hist))::INT FROM decomp) ||
         ' Mrd. €, nahe an den Werten dort mit Verbraucherpreisen (mit Gesundheitspreisen größer). Quelle: Destatis, Krankheitskostenrechnung, Verbraucherpreisindex.'::INFO
FROM (
  SELECT 1 AS i, getvariable('y0')::VARCHAR AS step, cost0 AS v, NULL AS kind FROM decomp
  UNION ALL SELECT 2, 'Mehr Menschen', d_pop, NULL FROM decomp
  UNION ALL SELECT 3, 'Ältere Menschen', d_age, NULL FROM decomp
  UNION ALL SELECT 4, 'Allgemeine Inflation', d_infl, NULL FROM decomp
  UNION ALL SELECT 5, 'Mehr Versorgung je Person', d_rest, NULL FROM decomp
  UNION ALL SELECT 6, getvariable('y1')::VARCHAR, cost1, 'total' FROM decomp)
ORDER BY i;

-- costs per head by age, then and now
SELECT 5::COL; SELECT 380::HEIGHT;
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, year::VARCHAR ::CATEGORY, eur_per_head ::BARCHART, '€'::YFORMAT, 'top'::LEGEND,
       getvariable('y0') || ':#9ca3af; ' || getvariable('y1') || ':#127a72' ::COLORS,
       round(pop / 1e6, 1) AS "Einwohner" ::TOOLTIP, '{series}: {y} € je Person ({Einwohner} Mio. Menschen)'::TOOLTIP_FORMAT,
       'Die Kosten je Kopf stiegen in jeder Altersgruppe, um ' || (SELECT round(100 * (min(b.eur_per_head / a.eur_per_head) - 1))::INT || '–' || round(100 * (max(b.eur_per_head / a.eur_per_head) - 1))::INT
         FROM ah a JOIN ah b ON b.age_from = a.age_from AND b.year = getvariable('y1') WHERE a.year = getvariable('y0')) || ' %' ::TITLE,
       'Krankheitskosten je Einwohner nach Altersgruppe, ' || getvariable('y0') || ' und ' || getvariable('y1') || '. Fahren Sie mit der Maus über einen Balken, um die Zahl der Menschen in der Gruppe zu sehen.'::INFO
FROM ah WHERE year IN (getvariable('y0'), getvariable('y1'))
ORDER BY age_from, year;


-- ================================================================ Prices
SELECT 'Preise'::TAB;

-- Verbraucherpreise (insgesamt, Gesundheit COICOP 06) und der Preisindex der Gesundheitsausgaben (Destatis, gar_real)
SELECT 6::COL; SELECT 380::HEIGHT;
WITH l AS (
  SELECT year, CASE coicop WHEN 'ALL' THEN 'Verbraucherpreise insgesamt' ELSE 'Verbraucherpreise für Gesundheit' END AS name, index_2020 AS v
  FROM cpi WHERE coicop IN ('ALL', 'CC13-06') AND year >= 2005
  UNION ALL
  SELECT year, 'Preisindex der Gesundheitsausgaben', deflator FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'total' AND year >= 2005)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, name ::CATEGORY, round(v, 1) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       100::REFLINE, 'Index (2020 = 100)'::YTITLE,
       'Verbraucherpreise insgesamt:#111827; Verbraucherpreise für Gesundheit:#127a72; Preisindex der Gesundheitsausgaben:#c27a1a'::COLORS, 'top'::LEGEND,
       (SELECT 'Gesundheit wurde langsamer teurer: seit 2015 Verbraucherpreise für Gesundheit +' ||
               round(100 * (max(index_2020) FILTER (WHERE coicop = 'CC13-06' AND year = 2025) / max(index_2020) FILTER (WHERE coicop = 'CC13-06' AND year = 2015) - 1))::INT || ' %, alle Verbraucherpreise +' ||
               round(100 * (max(index_2020) FILTER (WHERE coicop = 'ALL' AND year = 2025) / max(index_2020) FILTER (WHERE coicop = 'ALL' AND year = 2015) - 1))::INT || ' % (bis 2025)' FROM cpi) ::TITLE,
       'Verbraucherpreisindex (2020 = 100): insgesamt und Gesundheit (COICOP 06: Arzneimittel, Geräte, ärztliche, zahnärztliche und Krankenhausleistungen, so wie Haushalte sie bezahlen: Zuzahlungen, Brillen, Privatrechnungen). Die Preise, die Krankenkassen und andere Ausgabenträger zahlen (Gebührenordnungen, Fallpauschalen, Verhandlungen), enthält dieser Index kaum. Sie misst der Preisindex der Gesundheitsausgaben, den Destatis seit Juli 2026 veröffentlicht (orange, alle Gesundheitsausgaben, bis ' ||
         (SELECT max(year) FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'total') || '; 2015–' ||
         (SELECT max(year) FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'total') || ' +' ||
         (SELECT round(100 * (max(deflator) FILTER (WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'total')) / max(deflator) FILTER (WHERE year = 2015) - 1))::INT
          FROM read_parquet(getvariable('root') || '/gar_real.parquet') WHERE dim = 'total') ||
         ' %). Mit ihm rechnen die Tabs „Demografie-Korrektur“ und „Mehr Versorgung“, wenn dort Gesundheitspreise gewählt sind. Quelle: Destatis, Verbraucherpreisindex (61111-0001, -0003), Gesundheitsausgabenrechnung preisbereinigt (über GBE-Bund).'::INFO
FROM l ORDER BY year, name;

SELECT 6::COL; SELECT 380::HEIGHT;
SELECT name ::XAXIS, 'none'::HOVER_FOCUS, round(100 * (max(index_2020) FILTER (WHERE year = (SELECT max(year) FROM cpi)) / max(index_2020) FILTER (WHERE year = 2015) - 1), 1) ::BARCHART,
       'percent'::YFORMAT, 1::FLIP,
       'Krankenhausleistungen verteuerten sich am stärksten: Preise 2015–' || (SELECT max(year) FROM cpi) ::TITLE,
       'Veränderung jedes Verbraucherpreisindex nach Art der Gesundheitsleistung von 2015 bis ' || (SELECT max(year) FROM cpi) || '. Krankenhausleistungen sind hier, was Patientinnen und Patienten selbst zahlen (Zuzahlung je Tag, Wahlleistungen); ärztliche Honorare sind größtenteils durch Gebührenordnungen festgelegt.'::INFO
FROM cpi WHERE coicop <> 'ALL' AND coicop <> 'CC13-06'
GROUP BY name ORDER BY 3 DESC;


-- ================================================================ Hospitals
SELECT 'Krankenhäuser'::TAB;

SET VARIABLE h_last = (SELECT max(year) FROM h);

SELECT 'Krankenhäuser ' || getvariable('h_last') ::GROUP;
SELECT hospitals ::METRIC, 'Krankenhäuser'::LABEL,
       (SELECT hospitals FROM h WHERE year = 1991) ::DELTA, 'gegenüber 1991'::DELTA_LABEL FROM h WHERE year = getvariable('h_last');
SELECT round(cases / 1e6, 1) ::METRIC, 'Mio. Fälle'::LABEL,
       (SELECT round(cases / 1e6, 1) FROM h WHERE year = 2019) ::DELTA, 'gegenüber 2019'::DELTA_LABEL,
       'Stationäre Fälle. Sie sanken in der Pandemie und haben das Niveau von 2019 nicht wieder erreicht.'::INFO FROM h WHERE year = getvariable('h_last');
SELECT avg_stay_days ::METRIC, 'Tage durchschnittliche Verweildauer'::LABEL,
       (SELECT avg_stay_days FROM h WHERE year = 1991) ::DELTA_LOWER_GOOD, 'gegenüber 1991'::DELTA_LABEL FROM h WHERE year = getvariable('h_last');
SELECT cost_per_case_eur ::MONEY, 'Kosten je Fall'::LABEL,
       (SELECT cost_per_case_eur FROM h WHERE year = 2019) ::DELTA_LOWER_GOOD, 'gegenüber 2019'::DELTA_LABEL,
       'Bereinigte Kosten (ohne Forschung, Lehre und ambulante Leistungen) je stationärem Fall.'::INFO FROM h WHERE year = getvariable('h_last');
SELECT occupancy_pct ::PERCENT, 'der Betten belegt'::LABEL FROM h WHERE year = getvariable('h_last');
SELECT 1::ENDGROUP;

SELECT 12::COL; SELECT 360::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, m ::CATEGORY, round(v, 1) ::LINECHART, 'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       100::REFLINE, 'Index (1991 = 100)'::YTITLE, 'end'::LEGEND,
       'Kosten:#c03a62; Kosten je Fall:#c27a1a; Fälle:#127a72; Betten:#6b7280; Verweildauer:#9ca3af'::COLORS,
       'Seit 1991 stiegen die Krankenhauskosten auf das ' || (SELECT replace(round(costs_mio / (SELECT costs_mio FROM h WHERE year = 1991), 1)::VARCHAR, '.', ',') FROM h WHERE year = getvariable('h_last')) || '-Fache, während die Betten um ' ||
         (SELECT round(100 * (1 - beds / (SELECT beds FROM h WHERE year = 1991)))::INT FROM h WHERE year = getvariable('h_last')) || ' % abnahmen und sich die Verweildauer halbierte' ::TITLE,
       'Krankenhaus-Kennzahlen als Index (1991 = 100): bereinigte Kosten (in jeweiligen Preisen), Kosten je Fall, stationäre Fälle, Betten, durchschnittliche Verweildauer. Quelle: Destatis, Grunddaten der Krankenhäuser (23111-0001), Kostennachweis (23121-0001).'::INFO
FROM h, LATERAL (VALUES ('Kosten', 100 * costs_mio / (SELECT costs_mio FROM h WHERE year = 1991)),
                        ('Kosten je Fall', 100 * cost_per_case_eur / (SELECT cost_per_case_eur FROM h WHERE year = 1991)),
                        ('Fälle', 100 * cases / (SELECT cases FROM h WHERE year = 1991)),
                        ('Betten', 100 * beds / (SELECT beds FROM h WHERE year = 1991)),
                        ('Verweildauer', 100 * avg_stay_days / (SELECT avg_stay_days FROM h WHERE year = 1991))) t(m, v)
ORDER BY year, m;


-- ================================================================ Long-term care
SELECT 'Pflege'::TAB;

-- Pflege: Zerlegung der Leistungsausgaben der SPV (pipeline/build_care.sql)
SELECT 6::COL; SELECT 380::HEIGHT;
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 1) ::WATERFALL, CASE WHEN i IN (1, 7) THEN 'total' END ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       (SELECT 'Pflegeversicherung ' || any_value(y0) || ' → ' || any_value(y1) || ': ' || round(100 * max(bn) FILTER (WHERE i = 4) / (max(bn) FILTER (WHERE i = 7) - max(bn) FILTER (WHERE i = 1)))::INT ||
               ' % des Anstiegs aus der höheren Pflegequote, ' || round(100 * max(bn) FILTER (WHERE i = 3) / (max(bn) FILTER (WHERE i = 7) - max(bn) FILTER (WHERE i = 1)))::INT || ' % aus der Alterung'
        FROM read_parquet(getvariable('root') || '/care_decomp.parquet')) ::TITLE,
       'Leistungsausgaben der sozialen Pflegeversicherung (Mrd. €) = Bevölkerung × Pflegequote je Altersgruppe × Ausgaben je Pflegebedürftigem. Schritte: Bevölkerungszahl; Alterung (die Bevölkerung des Endjahres mit den Pflegequoten des Anfangsjahres); höhere Pflegequote je Altersgruppe (Reform 2017: Pflegegrade, Demenz eingeschlossen, mehr Anerkennung); Preise (Verbraucherpreise); reale Ausgaben je Pflegebedürftigem (negativ: viele neue Pflegebedürftige mit niedrigen Pflegegraden). Quelle: Destatis, Pflegestatistik, Bevölkerungsfortschreibung; BMG; eigene Berechnung.'::INFO
FROM read_parquet(getvariable('root') || '/care_decomp.parquet') ORDER BY i;

SELECT 6::COL; SELECT 380::HEIGHT;
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, year::VARCHAR ::CATEGORY, round(quote, 1) ::BARCHART, 'percent'::YFORMAT, 'top'::LEGEND,
       '2015:#9ca3af; 2023:#127a72'::COLORS,
       (SELECT 'Pflegequote verdoppelt: bei den 75- bis 79-Jährigen von ' || replace(round(max(quote) FILTER (WHERE year = 2015), 1)::VARCHAR, '.', ',') || ' % auf ' ||
               replace(round(max(quote) FILTER (WHERE year = 2023), 1)::VARCHAR, '.', ',') || ' %'
        FROM read_parquet(getvariable('root') || '/care_quote.parquet') WHERE age_from = 75) ::TITLE,
       'Anteil der Pflegebedürftigen an der Bevölkerung je Altersgruppe (Dezember 2015 und 2023; Pflegebedürftige / Bevölkerung am 31.12., 85+ zusammengefasst). Quelle: Destatis, Pflegestatistik 22421-0001, Bevölkerungsfortschreibung 12411-0005; eigene Berechnung.'::INFO
FROM read_parquet(getvariable('root') || '/care_quote.parquet') WHERE year IN (2015, 2023) AND age_from >= 50
ORDER BY age_from, year;

SET VARIABLE c_last = (SELECT max(year) FROM care);

SELECT 7::COL; SELECT 380::HEIGHT;
SELECT year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS,
       CASE WHEN care_kind LIKE 'Pflegegrad 1%' THEN 'Pflegegrad 1 (sonstige)' ELSE care_kind END ::CATEGORY,
       round(sum(people) / 1e6, 2) ::BARCHART_STACKED, ' Mio.'::YFORMAT, 'bottom'::LEGEND,
       'Zu Hause durch Angehörige:#127a72; Zu Hause mit Pflegedienst:#5fb3a9; Im Pflegeheim:#c03a62; Pflegegrad 1 (sonstige):#c7c7c7'::COLORS,
       'Pflegebedürftige: ' || (SELECT replace(round(people / 1e6, 1)::VARCHAR, '.', ',') FROM care WHERE year = getvariable('c_last') AND care_kind = 'Insgesamt') || ' Mio. im Jahr ' || getvariable('c_last') || ', ' ||
         (SELECT round(100 * max(people) FILTER (WHERE care_kind = 'Zu Hause durch Angehörige') / max(people) FILTER (WHERE care_kind = 'Insgesamt'))::INT FROM care WHERE year = getvariable('c_last')) || ' % allein durch Angehörige versorgt' ::TITLE,
       'Empfängerinnen und Empfänger von Leistungen der Pflegeversicherung nach Art der Versorgung (alle zwei Jahre, Dezember). Die Reform 2017 (fünf Pflegegrade, Demenz einbezogen) hat den Kreis der Berechtigten erweitert. Quelle: Destatis, Pflegestatistik (22421-0001).'::INFO
FROM care WHERE care_kind <> 'Insgesamt' AND people IS NOT NULL
GROUP BY ALL ORDER BY 1, 3;

SELECT 5::COL; SELECT 380::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
SELECT care_kind AS "Art der Versorgung" ::TABLE,
       round(max(people) FILTER (WHERE year = 2015) / 1e3) AS "2015, Tsd.",
       round(max(people) FILTER (WHERE year = getvariable('c_last')) / 1e3) AS "Zuletzt, Tsd.",
       round(100 * (max(people) FILTER (WHERE year = getvariable('c_last')) / max(people) FILTER (WHERE year = 2015) - 1)) AS "Veränderung, %",
       'Das Wachstum seit 2015 findet zu Hause statt, nicht im Pflegeheim' ::TITLE,
       'Pflegebedürftige nach Art der Versorgung, 2015 und ' || getvariable('c_last') || ' (Tsd.).'::INFO
FROM care GROUP BY care_kind
ORDER BY max(people) FILTER (WHERE year = getvariable('c_last')) DESC NULLS LAST;

-- Pflegereform 2017 (Pflegestärkungsgesetz II): der Sprung 2016 → 2018 rechnerisch zerlegt
-- Daten: pipeline/build_care_reform.sql (care_reform*.parquet, inline gelesen, keine CREATE); Methode: docs/methoden.md, Abschnitt 7a.
SELECT 7::COL; SELECT 420::HEIGHT;
WITH w AS (FROM read_parquet(getvariable('root') || '/care_reform.parquet')),
p AS (SELECT map_from_entries(list((name, value))) AS m FROM read_parquet(getvariable('root') || '/care_reform_params.parquet'))
SELECT step ::XAXIS, 'none'::HOVER_FOCUS, round(bn, 2) ::WATERFALL, CASE WHEN kind = 'total' THEN 'total' END ::CATEGORY, ' Mrd.'::YFORMAT, 1::LOWER_GOOD,
       (SELECT 'Pflegeversicherung 2016 → 2018: +' || replace(round(max(bn) FILTER (WHERE i = 9) - max(bn) FILTER (WHERE i = 1), 1)::VARCHAR, '.', ',') ||
               ' Mrd. €, davon ' || replace(round(max(bn) FILTER (WHERE i = 3), 1)::VARCHAR, '.', ',') || ' aus der Überleitung des Bestands, ' ||
               replace(round(max(bn) FILTER (WHERE i = 2), 1)::VARCHAR, '.', ',') || ' aus der Demografie' FROM w) ::TITLE,
       (SELECT 'Leistungsausgaben der sozialen Pflegeversicherung (Mrd. €, nominal) von ' || replace(round(max(bn) FILTER (WHERE i = 1), 2)::VARCHAR, '.', ',') || ' (2016) auf ' ||
               replace(round(max(bn) FILTER (WHERE i = 9), 2)::VARCHAR, '.', ',') || ' Mrd. € (2018), in Schritten, die sich genau zur Veränderung addieren. ' ||
               '**Rechnung:** Ausgaben je Leistungsart = Empfänger (Jahresdurchschnitt, nach Pflegestufe bzw. Pflegegrad) × gesetzlicher Monatsbetrag × 12 × Ausschöpfung (Ausgaben / Anspruch, 2016 aus den Daten). ' ||
               '**Demografie:** alle Leistungen × ' || replace(round(100 * (any_value(m['dem']) - 1), 1)::VARCHAR, '.', ',') || ' % (Empfänger je Altersgruppe Ende 2016 mit der Bevölkerung 2018; davon Bevölkerungszahl ' ||
               replace(round(100 * (any_value(m['fn']) - 1), 1)::VARCHAR, '.', ',') || ' %). ' ||
               '**Überleitung:** die Empfänger von 2016 nach § 140 SGB XI in Pflegegrade übergeleitet (Stufe → Grad +1, mit eingeschränkter Alltagskompetenz +2) und mit den Beträgen ab 2017 bewertet: gleiche Menschen, gleicher Bedarf, höhere Beträge. ' ||
               'Wo die Statistik 2016 die eingeschränkte Alltagskompetenz nicht ausweist (Stufe III, Pflegeheim, Tagespflege), ist ihr Anteil aus den Überleitungsfällen Ende 2017 geschätzt (Heim: Stufe I ' ||
               round(100 * any_value(m['a1_st']))::INT || ' %, II ' || round(100 * any_value(m['a2_st']))::INT || ' %, III ' || round(100 * any_value(m['a3_st']))::INT || ' %; ambulant III ' || round(100 * any_value(m['a3_amb']))::INT ||
               ' %). Alle diese Fälle einfach bzw. doppelt übergeleitet ergäbe ' || replace(round(any_value(m['ueb_lo']), 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(any_value(m['ueb_hi']), 1)::VARCHAR, '.', ',') ||
               ' Mrd. € (der Schritt „Neu: Pflegegrad 2–5“ ändert sich gegenläufig). ' ||
               '**Neu:** Pflegegrad 1 (Heimzuschuss 125 €, Anteil am Entlastungsbetrag; Ende 2018 ' || replace(round(any_value(m['pg1_end2018']) / 1e3)::INT::VARCHAR, '.', ',') || ' Tsd. Menschen) und Pflegegrad 2–5 über den gealterten, übergeleiteten Bestand hinaus, mit ihrem Gradmix (im Heim negativ: Neue werden niedriger eingestuft als die Übergeleiteten). Bewilligte Anträge ' ||
               replace(format('{:,d}', any_value(m['approved_2016'])::INT), ',', '.') || ' (2016) → ' || replace(format('{:,d}', any_value(m['approved_2018'])::INT), ',', '.') || ' (2018), Bewilligungsquote ' ||
               replace(any_value(m['approval_rate_2016'])::VARCHAR, '.', ',') || ' → ' || replace(any_value(m['approval_rate_2018'])::VARCHAR, '.', ',') || ' %. ' ||
               '**Je Empfänger:** Rest bei den Hauptleistungen; negativ, weil die höheren Budgets der Sachleistung und Tagespflege nicht ausgeschöpft werden (Sachleistung ' ||
               round(100 * any_value(m['c0_Pflegesachleistung']))::INT || ' % → ' || round(100 * any_value(m['c1_Pflegesachleistung']))::INT || ' % des Anspruchs); enthält im Heim den Besitzstandsschutz (§ 141). ' ||
               '**Entlastung, Rente:** Entlastungsbetrag 125 € für alle (ohne Pflegegrad 1) und Rentenbeiträge für mehr Pflegepersonen (10 statt 14 Stunden je Woche), nach Demografie. **Übrige:** Verhinderungs- und Kurzzeitpflege, Hilfsmittel, Behindertenheime, Zuschläge, Beratung. ' ||
               'Zum Vergleich: die Evaluation nach § 18c SGB XI (2020) nennt 0,29 + 0,36 Mrd. € Demografie in 2017 und 2018. ' ||
               'Eine Rechnung, kein Kausalnachweis: Überleitung, neue Empfänger und Ausschöpfung hängen zusammen; die Reihenfolge der Schritte bestimmt die Aufteilung. Der einrichtungseinheitliche Eigenanteil entlastet die Heimbewohner, ist aber keine eigene Ausgabe der Pflegeversicherung. ' ||
               'Quelle: BMG (Finanzentwicklung, Leistungsempfänger nach Leistungsarten und Pflegestufen/-graden, nach Alter, Antragsstatistik), SGB XI (Leistungsbeträge 2015 und 2017), Destatis 12411-0005; eigene Berechnung.'
        FROM w, p) ::INFO
FROM read_parquet(getvariable('root') || '/care_reform.parquet') ORDER BY i;

SELECT 5::COL; SELECT 420::HEIGHT;
-- @lint_allow design/many-series   (3 Pflegestufen bis 2016, 5 Pflegegrade ab 2017; nie mehr als 5 in einem Jahr)
WITH g AS (SELECT year, CASE WHEN klasse LIKE 'Pflegestufe%' THEN replace(klasse, 'Pflegestufe', 'Stufe') ELSE replace(klasse, 'Pflegegrad', 'Grad') END AS k, sum(recipients) AS r
           FROM read_parquet(getvariable('root') || '/care_reform_grades.parquet') WHERE NOT ueberleitung AND year >= 2012 GROUP BY ALL)
SELECT year::VARCHAR ::XAXIS, 'none'::HOVER_FOCUS, k ::CATEGORY, round(r / 1e6, 2) ::BARCHART_STACKED, ' Mio.'::YFORMAT, 'bottom'::LEGEND,
       'Stufe I:#d1d5db; Stufe II:#9ca3af; Stufe III:#4b5563; Grad 1:#cfe8e4; Grad 2:#8fcbc2; Grad 3:#5fb3a9; Grad 4:#127a72; Grad 5:#0b4f4a'::COLORS,
       (SELECT 'Empfänger: ' || replace(round(sum(r) FILTER (WHERE year = 2016) / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. Ende 2016, ' ||
               replace(round(sum(r) FILTER (WHERE year = 2018) / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. Ende 2018' FROM g) ::TITLE,
       (SELECT 'Leistungsempfänger der sozialen Pflegeversicherung am Jahresende nach Pflegestufe (bis 2016, ohne „Stufe 0“) und Pflegegrad (ab 2017), ambulant und stationär (ab 2019 auch Behinderteneinrichtungen gesondert). ' ||
               'Darunter Überleitungsfälle (Grad aus der Überleitung, noch nicht neu begutachtet): ' || replace(round(sum(recipients) FILTER (WHERE year = 2017) / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. Ende 2017, ' ||
               replace(round(sum(recipients) FILTER (WHERE year = 2018) / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. Ende 2018, ' ||
               replace(round(sum(recipients) FILTER (WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_reform_grades.parquet'))) / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. ' ||
               (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_reform_grades.parquet')) || '. Quelle: BMG, Geschäftsstatistik der Pflegekassen.'
        FROM read_parquet(getvariable('root') || '/care_reform_grades.parquet') WHERE ueberleitung) ::INFO
FROM g ORDER BY year, k;

SELECT 12::COL; SELECT 330::HEIGHT;
SELECT 'none'::TOOLBAR;
SELECT 'none'::TOTALS;
WITH d AS (
  SELECT CASE WHEN grp = 'Übrige' THEN 'Übrige Leistungen' ELSE line END AS line, CASE grp WHEN 'Hauptleistung' THEN 1 WHEN 'Erweitert' THEN 2 ELSE 3 END AS o, i, sum(bn) AS bn
  FROM read_parquet(getvariable('root') || '/care_reform_detail.parquet') GROUP BY ALL)
SELECT line AS "Leistungsart" ::TABLE,
       round(max(bn) FILTER (WHERE i = 0), 2) AS "Ausgaben 2016",
       round(max(bn) FILTER (WHERE i = 2), 2) AS "Demografie",
       round(max(bn) FILTER (WHERE i = 3), 2) AS "Überleitung",
       round(max(bn) FILTER (WHERE i = 4), 2) AS "Neu: Grad 1",
       round(max(bn) FILTER (WHERE i = 5), 2) AS "Neu: Grad 2–5",
       round(max(bn) FILTER (WHERE i = 6), 2) AS "Je Empfänger",
       round(max(bn) FILTER (WHERE i IN (7, 8)), 2) AS "Erweitert, übrige",
       round(max(bn) FILTER (WHERE i = 9), 2) AS "Ausgaben 2018",
       'Wohin der Sprung ging, je Leistungsart (Mrd. €)' ::TITLE,
       'Dieselben Schritte wie in der Brücke links oben, je Leistungsart der Finanzstatistik. Pflegegeld und Sachleistung enthalten je die Hälfte der Kombinationsleistung. „Übrige Leistungen“: Verhinderungs- und Kurzzeitpflege, Hilfsmittel und Wohnumfeld, Pflege in Behindertenheimen, Vergütungszuschläge, Pflegeberatung, Sonstige (Rundungsdifferenz der Positionen zur Summe eingeschlossen). Quelle: BMG; eigene Berechnung.'::INFO
FROM d GROUP BY line, o ORDER BY o, max(bn) FILTER (WHERE i = 9) DESC;


-- Snippet für dashboards/drivers.sql, Tab „Pflege“: die Pflegequote vor und nach dem Pflegestärkungsgesetz II
-- (1.1.2017, Pflegegrade 1–5 statt Pflegestufen 0–3, neue Begutachtung einschließlich kognitiver Einschränkungen).
-- Einfügen am Ende des Tabs „Pflege“ (nach der Tabelle „Art der Versorgung“), vor dem Tab „Personal“.
-- Braucht nur getvariable('root'); keine CREATE nötig, die Tabellen werden inline gelesen.
-- (Wer sie lieber oben bei den anderen Tabellen anlegt:
--   CREATE OR REPLACE TEMP TABLE cstd AS FROM read_parquet(getvariable('root') || '/care_std.parquet');
--   CREATE OR REPLACE TEMP TABLE cbage AS FROM read_parquet(getvariable('root') || '/care_break_age.parquet');
--   CREATE OR REPLACE TEMP TABLE cbfit AS FROM read_parquet(getvariable('root') || '/care_break_fit.parquet');)
-- Daten: pipeline/care_break.sh (care_break_prep.sql, credentia, care_break.sql); Methode: docs/methoden.md, Abschnitt 7.

-- (a) altersstandardisierte Pflegequote mit dem fortgeschriebenen Trend 1999–2015
SELECT 12::COL; SELECT 400::HEIGHT;
WITH s AS (FROM read_parquet(getvariable('root') || '/care_std.parquet')),
f AS (SELECT max(mean) FILTER (WHERE term = 'Intercept') AS a, max(mean) FILTER (WHERE term = 't') AS b
      FROM read_parquet(getvariable('root') || '/care_break_fit.parquet')),
l AS (
  SELECT year, 'Altersstandardisiert' AS s, quote_std AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi FROM s
  UNION ALL
  SELECT year, 'Ohne Pflegegrad 1 ohne Leistungen', quote_std_x, NULL, NULL FROM s WHERE year >= 2015 AND quote_std_x IS NOT NULL
  UNION ALL
  SELECT year, 'Trend 1999–2015 fortgeschrieben', exp(f.a + f.b * (year - 2015)), exp(f.a + f.b * (year - 2015)), exp(f.a + f.b * (year - 2015)) FROM s, f WHERE year <= 2015
  UNION ALL
  SELECT year, 'Trend 1999–2015 fortgeschrieben', expected_q, expected_q_q05, expected_q_q95 FROM s WHERE year > 2015)
SELECT make_date(year, 12, 31) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 2) ::LINECHART, ' %'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(lo, 2) ::BAND_LOWER, round(hi, 2) ::BAND_UPPER, 'top'::LEGEND,
       'Altersstandardisiert:#111827; Ohne Pflegegrad 1 ohne Leistungen:#6aa9d8; Trend 1999–2015 fortgeschrieben:#9ca3af'::COLORS,
       CASE WHEN s = 'Trend 1999–2015 fortgeschrieben' AND year > 2015 THEN 'flow' ELSE 'solid' END ::LINESTYLE,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       (SELECT 'Altersstandardisierte Pflegequote ' || replace(round(max(quote_std) FILTER (WHERE year = 2015), 1)::VARCHAR, '.', ',') || ' % (2015) → ' ||
               replace(round(max(quote_std) FILTER (WHERE year = (SELECT max(year) FROM s)), 1)::VARCHAR, '.', ',') || ' % (' || max(year) || '); mit dem Trend davor wären es etwa ' ||
               replace(round(max(expected_q) FILTER (WHERE year = (SELECT max(year) FROM s)), 1)::VARCHAR, '.', ',') || ' %'
        FROM s) ::TITLE,
       'Anteil der Pflegebedürftigen an der Bevölkerung (Dezember, alle zwei Jahre), direkt altersstandardisiert mit der Bevölkerung vom 31.12.2015: als hätte die Bevölkerung in jedem Jahr die Altersstruktur von 2015. So zeigt die Linie nur Veränderungen der Quote je Altersgruppe, nicht die Alterung. Grau: der Trend 1999–2015 (credentia, ln(Quote) = a + b · Jahr, ' ||
         (SELECT replace(round(100 * (exp(mean) - 1), 1)::VARCHAR, '.', ',') || ' % je Jahr' FROM read_parquet(getvariable('root') || '/care_break_fit.parquet') WHERE term = 't') ||
         '), fortgeschrieben mit 90-%-Bereich. Hellblau: ohne die Kategorie „Pflegegrad 1 mit ausschließlich landesrechtlichen oder ohne Leistungen der Pflegedienste und -heime“ (2017 nicht ausgewiesen, ab 2019). Der Abstand zum Trend fällt zeitlich mit der Reform 2017 zusammen; die Reform hat aber auch geändert, wer gezählt wird (neuer Pflegegrad 1). Ob dahinter mehr Bedarf oder eine breitere Anerkennung steht, lässt sich mit diesen Daten nicht trennen. Schon 2013–2015 (Pflege-Neuausrichtungsgesetz, Pflegestärkungsgesetz I) lag die Quote über dem Trend. Quelle: Destatis, Pflegestatistik 22421-0001, Bevölkerungsfortschreibung 12411-0005 (ab 2011 auf Basis des Zensus 2011); eigene Berechnung.'::INFO
FROM l ORDER BY s, year;

-- (b) Veränderung der Pflegequote je Altersgruppe, vorher und nachher
SELECT 7::COL; SELECT 460::HEIGHT;
WITH a AS (FROM read_parquet(getvariable('root') || '/care_break_age.parquet'))
SELECT age ::XAXIS, 'none'::HOVER_FOCUS, p ::CATEGORY, round(v, 1) ::BARCHART, ' %'::YFORMAT, 1::FLIP, 0::REFLINE, 'top'::LEGEND,
       '1999–2015:#9ca3af; 2015–2023:#1f6fb2'::COLORS,
       (SELECT 'Vor 2015 kaum Veränderung je Altersgruppe · seither ' || replace(round(min(chg_after), 1)::VARCHAR, '.', ',') || ' bis ' ||
               replace(round(max(chg_after), 1)::VARCHAR, '.', ',') || ' % mehr je Jahr' FROM a) ::TITLE,
       'Durchschnittliche jährliche Veränderung der Pflegequote je Altersgruppe (% je Jahr, geometrisch): 1999–2015 (vor der Reform) und 2015–2023 (zwei Stichtage vor bis sechs Jahre nach der Reform). In Prozentpunkten wuchs die Quote bei den 85-Jährigen und Älteren nachher um ' ||
         (SELECT replace(round(pp_after, 1)::VARCHAR, '.', ',') || ' Punkte je Jahr (vorher ' || replace(round(pp_before, 2)::VARCHAR, '.', ',') || ')' FROM a WHERE age_from = 85) ||
         '. Bei Kindern und Jüngeren ist der relative Anstieg am größten, die Zahl der Betroffenen aber klein. Zeitliches Zusammentreffen mit der Reform, kein Nachweis einer Ursache. Quelle: Destatis, Pflegestatistik, Bevölkerungsfortschreibung; eigene Berechnung.'::INFO
FROM a, LATERAL (VALUES ('1999–2015', chg_before), ('2015–2023', chg_after)) t(p, v)
ORDER BY age_from, p;

-- (c) Abstand zum Trend im letzten Jahr: Personen und grobe Ausgaben
SELECT 5::COL; SELECT 140::HEIGHT;
WITH s AS (SELECT * FROM read_parquet(getvariable('root') || '/care_std.parquet') WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_std.parquet')))
SELECT round(gap / 1e6, 2) ::METRIC, ' Mio.'::YFORMAT,
       'Mehr Pflegebedürftige als mit dem Trend 1999–2015, ' || year ::LABEL,
       'Pflegebedürftige im Dezember ' || year || ': ' || replace(round(recipients / 1e6, 2)::VARCHAR, '.', ',') || ' Mio.; mit den Pflegequoten je Altersgruppe auf dem Trend 1999–2015 und der tatsächlichen Bevölkerung wären es etwa ' ||
         replace(round(expected / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. (90 %: ' || replace(round(expected_q05 / 1e6, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(expected_q95 / 1e6, 2)::VARCHAR, '.', ',') ||
         '). Abstand ' || replace(round(gap / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. (90 %: ' || replace(round(gap_q05 / 1e6, 2)::VARCHAR, '.', ',') || ' bis ' || replace(round(gap_q95 / 1e6, 2)::VARCHAR, '.', ',') ||
         '). Davon ' || replace(round(gr1_only / 1e6, 2)::VARCHAR, '.', ',') || ' Mio. in der Kategorie „Pflegegrad 1 ohne Leistungen der Pflegedienste und -heime“. Bei Quoten von 2015 (nur Demografie) wären es ' ||
         replace(round(recipients_at_2015_rates / 1e6, 2)::VARCHAR, '.', ',') || ' Mio.'::INFO
FROM s;
SELECT 5::COL; SELECT 140::HEIGHT;
WITH s AS (SELECT * FROM read_parquet(getvariable('root') || '/care_std.parquet') WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_std.parquet')))
SELECT round(gap_bn, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Grob gerechnet: Leistungsausgaben für den Abstand, ' || year ::LABEL,
       'Überschlag, keine Schätzung der Reformkosten: Abstand (Personen) × Leistungsausgaben der sozialen Pflegeversicherung je Pflegebedürftigem ' || year || ' (' ||
         round(eur_per_recipient)::INT || ' €) = ' || replace(round(gap_bn, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || replace(round(gap_bn_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(gap_bn_q95, 1)::VARCHAR, '.', ',') ||
         '). Eher zu hoch: viele der zusätzlichen Pflegebedürftigen haben niedrige Pflegegrade und erhalten weniger als der Durchschnitt. Ohne Eigenanteile, Sozialhilfe und private Pflegeversicherung.'::INFO
FROM s;

-- Snippet für dashboards/drivers.sql, Tab „Pflege“: Szenario „Trend 1999–2015 fortgesetzt“ (Trends vor dem Pflegestärkungsgesetz II von 2017; kein Ergebnis „ohne Reform“)
-- für die Leistungsausgaben der sozialen Pflegeversicherung. Einfügen nach pflege_vorher_nachher.sql (oder ans Ende des Tabs „Pflege“).
-- Braucht nur getvariable('root'); keine CREATE nötig, die Tabellen werden inline gelesen.
-- (Wer sie lieber oben bei den anderen Tabellen anlegt:
--   CREATE OR REPLACE TEMP TABLE ccf AS FROM read_parquet(getvariable('root') || '/care_cf.parquet');
--   CREATE OR REPLACE TEMP TABLE ccff AS FROM read_parquet(getvariable('root') || '/care_cf_fit.parquet');)
-- Daten: pipeline/care_break.sh (care_cf.sql); Methode: docs/methoden.md, Abschnitt 7.

-- tatsächliche Leistungsausgaben gegen das Szenario
SELECT 8::COL; SELECT 400::HEIGHT;
WITH c AS (FROM read_parquet(getvariable('root') || '/care_cf.parquet')),
l AS (
  SELECT year, 'Tatsächlich' AS s, bn AS v, NULL::DOUBLE AS lo, NULL::DOUBLE AS hi
  FROM read_parquet(getvariable('root') || '/spv_years.parquet') WHERE item_de = 'Leistungsausgaben' AND year >= 1999 AND year <= (SELECT max(year) FROM c)
  UNION ALL
  SELECT year, 'Trend 1999–2015 fortgesetzt (Median)', cf_bn, cf_q05, cf_q95 FROM c)
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, s ::CATEGORY, round(v, 1) ::LINECHART, ' Mrd.'::YFORMAT, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER,
       round(lo, 1) ::BAND_LOWER, round(hi, 1) ::BAND_UPPER, 'top'::LEGEND,
       'Tatsächlich:#111827; Trend 1999–2015 fortgesetzt (Median):#9ca3af'::COLORS,
       CASE WHEN s = 'Tatsächlich' THEN 'solid' ELSE 'flow' END ::LINESTYLE,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       (SELECT 'Szenario „Trend 1999–2015 fortgesetzt“ · ' || year || ' etwa ' || round(cf_bn)::INT || ' statt ' || round(actual_bn)::INT || ' Mrd. € Leistungsausgaben'
        FROM c WHERE year = (SELECT max(year) FROM c)) ::TITLE,
       'Leistungsausgaben der sozialen Pflegeversicherung (Mrd. €, nominal). Grau: ein Rechenszenario, kein Ergebnis „ohne Reform“. Szenario = Pflegebedürftige × Ausgaben je Pflegebedürftigem × Preisniveau: die altersstandardisierte Pflegequote auf ihrem Trend 1999–2015 (' ||
         (SELECT replace(round(100 * (exp(mean) - 1), 2)::VARCHAR, '.', ',') FROM read_parquet(getvariable('root') || '/care_cf_fit.parquet') WHERE model = 'Pflegequote' AND term = 't') ||
         ' % je Jahr) mit der tatsächlichen Bevölkerung und Altersstruktur des Jahres; die realen Ausgaben je Pflegebedürftigem auf ihrem Trend 1999–2015 (' ||
         (SELECT replace(round(100 * (exp(mean) - 1), 2)::VARCHAR, '.', ',') FROM read_parquet(getvariable('root') || '/care_cf_fit.parquet') WHERE model = 'Ausgaben je Pflegebedürftigem' AND term = 't') ||
         ' % je Jahr, Preise 2015) mal Verbraucherpreise des Jahres. Band: 90-%-Bereich (zwei credentia-Modelle, als unabhängig kombiniert). Annahmen: keine Reaktionen von Verhalten und Angebot; die Reformen 2013 und 2015 stecken zum Teil im Trend, und 2015 lagen beide Größen schon darüber (2016 Abstand ' ||
         (SELECT replace(round(diff_bn, 1)::VARCHAR, '.', ',') FROM c WHERE year = 2016) ||
         ' Mrd. €); seit 2017 zählt auch Pflegegrad 1; nur soziale Pflegeversicherung, ohne Eigenanteile, Sozialhilfe und private Pflegeversicherung. Der Abstand fällt zeitlich mit der Reform zusammen und ist kein Nachweis ihrer Wirkung. Quelle: Destatis (Pflegestatistik, Bevölkerung, VPI), BMG; eigene Berechnung (credentia).'::INFO
FROM l ORDER BY s, year;

-- Differenz im letzten Jahr und kumuliert
SELECT 4::COL; SELECT 190::HEIGHT;
WITH c AS (SELECT * EXCLUDE (part_count, part_case, actual_eur, cf_eur) FROM read_parquet(getvariable('root') || '/care_cf.parquet') WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_cf.parquet'))),
-- die Aufteilung nach Zahl und Ausgaben je Fall gibt es nur in den Stichtagsjahren der Pflegestatistik
p AS (SELECT year AS py, part_count, part_case, actual_eur, cf_eur FROM read_parquet(getvariable('root') || '/care_cf.parquet')
      WHERE year = (SELECT max(year) FROM read_parquet(getvariable('root') || '/care_cf.parquet') WHERE part_count IS NOT NULL))
SELECT round(diff_bn, 1) ::METRIC, ' Mrd. €'::YFORMAT,
       'Mehr als im Szenario, ' || year ::LABEL,
       'Tatsächliche Leistungsausgaben ' || year || ' (' || replace(round(actual_bn, 1)::VARCHAR, '.', ',') || ' Mrd. €) minus Szenario „Trend 1999–2015 fortgesetzt“ (' ||
         replace(round(cf_bn, 1)::VARCHAR, '.', ',') || ' Mrd. €, 90 %: ' || replace(round(cf_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(cf_q95, 1)::VARCHAR, '.', ',') ||
         ') = ' || replace(round(diff_bn, 1)::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || replace(round(diff_q05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_q95, 1)::VARCHAR, '.', ',') ||
         '). ' || CASE WHEN py = year THEN 'Rechnerisch' ELSE 'Im letzten Jahr der Pflegestatistik (' || py || ') rechnerisch' END || ' aus der Zahl der Pflegebedürftigen ' || replace(round(part_count, 1)::VARCHAR, '.', ',') || ' Mrd. €, aus den Ausgaben je Pflegebedürftigem ' ||
         CASE WHEN round(part_case, 1) < 0 THEN '−' ELSE '' END || replace(abs(round(part_case, 1))::VARCHAR, '.', ',') || ' Mrd. € (' ||
         replace(format('{:,d}', round(actual_eur)::INT), ',', '.') || ' statt ' || replace(format('{:,d}', round(cf_eur)::INT), ',', '.') || ' € je Fall). Kumuliert 2017–' || year || ': ' ||
         replace(round(cum_diff)::INT::VARCHAR, '.', ',') || ' Mrd. € (90 %: ' || round(cum_q05)::INT || ' bis ' || round(cum_q95)::INT || '). Zeitliches Zusammentreffen, keine Kausalaussage.'::INFO
FROM c, p;


-- Snippet für dashboards/drivers.sql, Tab „Pflege“ (oder „Warum sie wachsen“): das Szenario „Trend 1999–2015 fortgesetzt“
-- (Trends vor dem Pflegestärkungsgesetz II von 2017; kein Ergebnis „ohne Reform“), übertragen auf die gesamten Gesundheitsausgaben. Einfügen nach pflege_szenario.sql.
-- Braucht nur getvariable('root'); keine CREATE nötig, die Tabellen werden inline gelesen.
-- (Wer sie lieber oben anlegt:
--   CREATE OR REPLACE TEMP TABLE cct AS FROM read_parquet(getvariable('root') || '/care_cf_total.parquet');)
-- Daten: pipeline/care_break.sh (care_cf.sql); Methode: docs/methoden.md, Abschnitt 7.

-- Gesamtausgaben tatsächlich und im Szenario, zwei Annahmen zur Substitution
SELECT 8::COL; SELECT 400::HEIGHT;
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
       'Tatsächlich:#111827; Szenario ohne Substitution:#9ca3af; Szenario mit halber Substitution:#5fb3a9'::COLORS,
       CASE WHEN s = 'Tatsächlich' THEN 'solid' ELSE 'flow' END ::LINESTYLE,
       make_date(2017, 1, 1) ::XLINE, 'Pflegestärkungsgesetz II (2017)'::XLINE_LABEL,
       (SELECT 'Szenario „Trend 1999–2015 fortgesetzt“ · Gesundheitsausgaben ' || year || ' um ' || round(diff_bn_s05)::INT || ' bis ' || round(diff_bn_s1)::INT ||
               ' Mrd. € niedriger (' || replace(round(diff_pct_s05, 1)::VARCHAR, '.', ',') || ' bis ' || replace(round(diff_pct_s1, 1)::VARCHAR, '.', ',') || ' %)'
        FROM c WHERE year = (SELECT max(year) FROM c WHERE year IN (SELECT year FROM read_parquet(getvariable('root') || '/gar_cube.parquet')))) ::TITLE,
       'Gesundheitsausgaben aller Ausgabenträger (Mrd. €, nominal; ' || (SELECT max(year) FROM c) || ' Projektion von Destatis). Szenario = tatsächlich − s × Differenz der Leistungsausgaben der sozialen Pflegeversicherung zum Szenario „Trend 1999–2015 fortgesetzt“ (Grafik oben). s = Anteil des Abstands, der bei fortgesetzten Trends wirklich weggefallen wäre; den Rest hätten private Haushalte, Sozialhilfe oder andere getragen. Grau: s = 1 (keine Substitution, Obergrenze); hellblau: s = 0,5 (Annahme, kein geschätzter Wert). Bänder: 90 % der Modellunsicherheit, nicht der Unsicherheit über s. Nur der Weg über SPV-Leistungen ist gerechnet; Wirkungen auf andere Ausgabenträger und Leistungen sind nicht modelliert. Seit 2017 zählt auch Pflegegrad 1; die Reformen 2013 und 2015 stecken teils im Abstand. Ein Rechenszenario: der Abstand fällt zeitlich mit der Reform zusammen und ist kein Nachweis ihrer Wirkung. Quelle: Destatis (Gesundheitsausgaben, Pflegestatistik, Bevölkerung, VPI), BMG; eigene Berechnung (credentia).'::INFO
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


-- ================================================================ Staff
SELECT 'Personal'::TAB;

SET VARIABLE s_last = (SELECT max(year) FROM st);

SELECT 6::COL; SELECT 400::HEIGHT;
SELECT CASE code WHEN 'EINRICHT01' THEN 'Krankenhäuser' WHEN 'GESUNDHSTAT035' THEN 'Pflegeheime' WHEN 'GESUNDHSTAT031' THEN 'Ambulante Pflege'
                 WHEN 'GESUNDHSTAT026' THEN 'Arztpraxen' WHEN 'GESUNDHSTAT027' THEN 'Zahnarztpraxen' WHEN 'GESUNDHSTAT028' THEN 'Therapiepraxen'
                 WHEN 'GESUNDHSTAT029' THEN 'Apotheken' WHEN 'GESUNDHSTAT034' THEN 'Reha-Kliniken' WHEN 'AFGA21' THEN 'Verwaltung'
                 WHEN 'IND-PHARMA-01' THEN 'Pharmaindustrie' WHEN 'GESUNDHSTAT024' THEN 'Öffentlicher Gesundheitsdienst' WHEN 'GESUNDHSTAT036' THEN 'Rettungsdienste' END ::XAXIS, 'none'::HOVER_FOCUS,
       round(max(fte_thousand) FILTER (WHERE year = getvariable('s_last'))) ::BARCHART, ' Tsd.'::YFORMAT, 1::FLIP,
       round(100 * (max(fte_thousand) FILTER (WHERE year = getvariable('s_last')) / max(fte_thousand) FILTER (WHERE year = 2012) - 1)) AS "Seit 2012" ::TOOLTIP,
       '{y} Tsd. Vollzeitäquivalente ({Seit 2012} % seit 2012)'::TOOLTIP_FORMAT,
       (SELECT replace(round(fte_thousand / 1000, 1)::VARCHAR, '.', ',') FROM st WHERE code = 'TOTAL' AND year = getvariable('s_last')) || ' Mio. Vollzeitstellen im Gesundheitswesen, ' || getvariable('s_last') || ': die meisten in Krankenhäusern' ::TITLE,
       'Gesundheitspersonal in Vollzeitäquivalenten (Tsd.) nach Arbeitgeber, ' || getvariable('s_last') || '. Quelle: Destatis, Gesundheitspersonalrechnung (23621-0006).'::INFO
FROM st
WHERE code IN ('EINRICHT01', 'GESUNDHSTAT035', 'GESUNDHSTAT031', 'GESUNDHSTAT026', 'GESUNDHSTAT027', 'GESUNDHSTAT028', 'GESUNDHSTAT029', 'GESUNDHSTAT034', 'AFGA21', 'IND-PHARMA-01', 'GESUNDHSTAT024', 'GESUNDHSTAT036')
GROUP BY code ORDER BY 3 DESC;

SELECT 6::COL; SELECT 400::HEIGHT;
SELECT make_date(year, 7, 1) ::XAXIS, 'none'::HOVER_FOCUS, CASE code WHEN 'EINRICHT01' THEN 'Krankenhäuser' WHEN 'GESUNDHSTAT035' THEN 'Pflegeheime'
                 WHEN 'GESUNDHSTAT031' THEN 'Ambulante Pflege' WHEN 'GESUNDHSTAT026' THEN 'Arztpraxen' ELSE 'Insgesamt' END ::CATEGORY,
       round(100 * fte_thousand / first_value(fte_thousand) OVER (PARTITION BY code ORDER BY year), 1) ::LINECHART,
       'none'::POINTS, '%Y'::XFORMAT, '{x:%Y}'::TOOLTIP_HEADER, 100::REFLINE, 'Index (2012 = 100)'::YTITLE, 'end'::LEGEND,
       'Insgesamt:#111827; Krankenhäuser:#c03a62; Pflegeheime:#127a72; Ambulante Pflege:#5fb3a9; Arztpraxen:#2ca02c'::COLORS,
       (SELECT 'Von den vier gezeigten Bereichen wuchs das Personal ' ||
               CASE arg_max(code, g) WHEN 'EINRICHT01' THEN 'der Krankenhäuser' WHEN 'GESUNDHSTAT035' THEN 'der Pflegeheime' WHEN 'GESUNDHSTAT031' THEN 'der ambulanten Pflege' ELSE 'der Arztpraxen' END ||
               ' am stärksten: +' || round(100 * (max(g) - 1))::INT || ' % seit 2012'
        FROM (SELECT code, max(fte_thousand) FILTER (WHERE year = getvariable('s_last')) / max(fte_thousand) FILTER (WHERE year = 2012) AS g
              FROM st WHERE code IN ('EINRICHT01', 'GESUNDHSTAT035', 'GESUNDHSTAT031', 'GESUNDHSTAT026') GROUP BY code)) ::TITLE,
       'Vollzeitäquivalente als Index (2012 = 100): insgesamt sowie Krankenhäuser, Pflegeheime, ambulante Pflege und Arztpraxen. Über alle Arbeitgeber im Diagramm links (Tooltip) wuchs ' ||
         (SELECT CASE arg_max(code, g) WHEN 'EINRICHT01' THEN 'das Personal der Krankenhäuser' WHEN 'GESUNDHSTAT035' THEN 'das Personal der Pflegeheime' WHEN 'GESUNDHSTAT031' THEN 'das Personal der ambulanten Pflege'
                 WHEN 'GESUNDHSTAT026' THEN 'das Personal der Arztpraxen' WHEN 'GESUNDHSTAT027' THEN 'das Personal der Zahnarztpraxen' WHEN 'GESUNDHSTAT028' THEN 'das Personal der Therapiepraxen'
                 WHEN 'GESUNDHSTAT029' THEN 'das Personal der Apotheken' WHEN 'GESUNDHSTAT034' THEN 'das Personal der Reha-Kliniken' WHEN 'AFGA21' THEN 'das Personal der Verwaltung'
                 WHEN 'IND-PHARMA-01' THEN 'das Personal der Pharmaindustrie' WHEN 'GESUNDHSTAT024' THEN 'das Personal des Öffentlichen Gesundheitsdienstes' WHEN 'GESUNDHSTAT036' THEN 'das Personal der Rettungsdienste' END ||
                 ' am stärksten (+' || round(100 * (max(g) - 1))::INT || ' %)'
          FROM (SELECT code, max(fte_thousand) FILTER (WHERE year = getvariable('s_last')) / max(fte_thousand) FILTER (WHERE year = 2012) AS g
                FROM st WHERE code IN ('EINRICHT01', 'GESUNDHSTAT035', 'GESUNDHSTAT031', 'GESUNDHSTAT026', 'GESUNDHSTAT027', 'GESUNDHSTAT028', 'GESUNDHSTAT029', 'GESUNDHSTAT034', 'AFGA21', 'IND-PHARMA-01', 'GESUNDHSTAT024', 'GESUNDHSTAT036')
                GROUP BY code)) ||
         '. Quelle: Destatis, Gesundheitspersonalrechnung (23621-0006).'::INFO
FROM st WHERE code IN ('TOTAL', 'EINRICHT01', 'GESUNDHSTAT035', 'GESUNDHSTAT031', 'GESUNDHSTAT026')
ORDER BY year, 3;


SELECT 12::COL;
SELECT 'Quelle: Statistisches Bundesamt (Destatis): Krankheitskostenrechnung, Verbraucherpreisindex, Grunddaten und Kostennachweis der Krankenhäuser, Pflegestatistik, Gesundheitspersonalrechnung, Bevölkerungsfortschreibung 12411-0005, 16. koordinierte Bevölkerungsvorausberechnung 12421-0002 (GENESIS-Online), Datenlizenz Deutschland – Namensnennung 2.0. Demografie-Korrektur und Prognose: eigene Berechnung mit credentia 0.15.'::MARKDOWN,
       'plain'::MARKDOWN_STYLE;
