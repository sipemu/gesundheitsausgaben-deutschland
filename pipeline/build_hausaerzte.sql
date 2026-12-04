-- Hausärzte: GKV-Honorar (KBV-Honorarbericht), Kostenstruktur der Praxen (Destatis), Zahl und Alter
-- (KBV, Bundesarztregister) und die hausarztzentrierte Versorgung (BMG, KJ1, Konto 04080).
-- Runs after build_destatis.sql and build_gkv.sql (needs <out>/macro.parquet for the population).
--
-- In:  <raw>/kbv/honorar_bund.csv, honorar_kv.csv, <raw>/kbv/bar_bund.csv           (pipeline/fetch/kbv/kbv_to_csv.py)
--      <raw>/destatis/kostenstruktur/kostenstruktur_long.csv        (pipeline/fetch/destatis/kostenstruktur_to_csv.py)
--      <raw>/gkv/kj1_konten_long.csv                                (pipeline/fetch/gkv, KJ1 2023–2025)
-- Out: <out>/ha_honorar.parquet  one row per quarter and Abrechnungsgruppe (Bund), values as published:
--        year, q, quarter_end, gruppe (hausaerzte | kinder | hausaerztlich | fachaerzte (incl. Psychotherapeuten) | sonstige | alle),
--        gruppe_de, honorar_eur, aerzte (Köpfe), aerzte_tu (nach Teilnahmeumfang), faelle, je_arzt_eur, je_fall_eur,
--        faelle_je_arzt, auszahlungsquote_pct (× 100 of the published share)
--      <out>/ha_honorar_kv.parquet  the same per KV-Region (17 KVs + kv 'Bund'), gruppe hausaerzte | kinder | hausaerztlich:
--        year, q, quarter_end, gruppe, gruppe_de, kv, kv_de, land_code, aerzte, aerzte_tu, faelle, faelle_je_arzt (published),
--        honorar_eur, faelle_je_vza (Fälle / Ärzte nach Teilnahmeumfang, derived)
--      <out>/ha_kosten.parquet   Kostenstruktur je Praxis: year, fach (allgemeinmedizin | arztpraxen), item, item_de,
--        kind ('summe' | 'einnahmen' | 'aufwendungen' | 'reinertrag' | 'struktur'), tsd_eur (1 000 € je Praxis), pct
--        (% der Einnahmen), value (counts), derived (TRUE when computed here: tsd_eur = pct × Einnahmen; „übrige“ = Rest)
--      <out>/ha_aerzte.parquet   Bundesarztregister, Stand 31.12.: year, gruppe (hausaerzte | kinder | aerzte), tabelle, measure,
--        value; plus measure 'je_100000' = insgesamt / Bevölkerung (Jahresdurchschnitt, macro) × 100 000
--      <out>/ha_hzv.parquet      KJ1: year, hzv_mio (Konto 04080 Leistungen nach § 73b SGB V), hzv_eur_je_vers,
--        hzv_chg_pct (je Versicherten), aerzte_mio („Summe ärztliche Behandlung“)

-- ---------------------------------------------------------------- KBV Honorarbericht
CREATE OR REPLACE TEMP TABLE hb AS
FROM read_csv(getvariable('raw') || '/kbv/honorar_bund.csv', header = true,
              columns = {'gruppe': 'VARCHAR', 'kennzahl': 'VARCHAR', 'quartal': 'VARCHAR', 'year': 'INT', 'q': 'INT', 'value': 'DOUBLE'});

CREATE OR REPLACE TEMP TABLE gm AS SELECT * FROM (VALUES
  ('Allgemeinmediziner/hausärztliche Internisten', 'hausaerzte', 'Hausärzte (Allgemeinmedizin, hausärztliche Internisten)', 1),
  ('Kinder- und Jugendmedizin', 'kinder', 'Kinder- und Jugendmedizin', 2),
  ('Summe Hausärztlicher Versorgungsbereich', 'hausaerztlich', 'Hausärztlicher Versorgungsbereich', 3),
  ('Summe Fachärztlicher Versorgungsbereich', 'fachaerzte', 'Fachärztlicher Versorgungsbereich', 4),
  ('Summe Sonstiger Versorgungsbereich', 'sonstige', 'Sonstiger Versorgungsbereich', 6),
  ('Summe alle Ärzte/Psychotherapeuten', 'alle', 'Alle Ärzte und Psychotherapeuten', 7)) t(label, gruppe, gruppe_de, sort);

CREATE OR REPLACE TEMP TABLE ha_honorar AS
SELECT h.year, h.q, last_day(make_date(h.year, 3 * h.q, 1)) AS quarter_end, gm.gruppe, gm.gruppe_de, gm.sort,
       max(value) FILTER (WHERE kennzahl = 'Honorarumsatz in Euro') AS honorar_eur,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Ärzte') AS aerzte,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Ärzte (nach Teilnahmeumfang)') AS aerzte_tu,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Behandlungsfälle') AS faelle,
       max(value) FILTER (WHERE kennzahl = 'Honorarumsatz je Arzt in Euro') AS je_arzt_eur,
       max(value) FILTER (WHERE kennzahl = 'Honorarumsatz je Behandlungsfall in Euro') AS je_fall_eur,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Behandlungsfälle je Arzt') AS faelle_je_arzt,
       100 * max(value) FILTER (WHERE kennzahl = 'Auszahlungsquote in Prozent') AS auszahlungsquote_pct
FROM hb h JOIN gm ON gm.label = h.gruppe
GROUP BY ALL;

-- checks: every group in every quarter; je Arzt = Honorar / Köpfe; je Fall = Honorar / Fälle; the three
-- Versorgungsbereiche (haus-, fachärztlich incl. Psychotherapeuten, sonstige) add up to „alle“
SELECT CASE WHEN count(DISTINCT (year, q)) * 6 = count(*) AND count(*) FILTER (WHERE honorar_eur IS NULL) = 0
            THEN 'ok' ELSE error('ha_honorar: missing quarters or groups') END FROM ha_honorar;
SELECT CASE WHEN max(abs(honorar_eur / aerzte / je_arzt_eur - 1)) < 1e-6 AND max(abs(honorar_eur / faelle / je_fall_eur - 1)) < 1e-6
            THEN 'ok' ELSE error('ha_honorar: je Arzt / je Fall inconsistent') END FROM ha_honorar;
SELECT CASE WHEN max(abs(s / a - 1)) < 0.001 THEN 'ok: Bereiche = alle (max. Abweichung ' || round(100 * max(abs(s / a - 1)), 2) || ' %)'
            ELSE error('ha_honorar: Versorgungsbereiche do not add up') END
FROM (SELECT year, q, sum(honorar_eur) FILTER (WHERE gruppe IN ('hausaerztlich', 'fachaerzte', 'sonstige')) AS s,
             max(honorar_eur) FILTER (WHERE gruppe = 'alle') AS a FROM ha_honorar GROUP BY ALL);
-- the published Bund numbers of the PDF report 3/2024 (Allgemeinmediziner/hausärztliche Internisten)
SELECT CASE WHEN round(honorar_eur) = 3426944112 AND aerzte = 54817 AND round(je_arzt_eur) = 62516 AND round(je_fall_eur, 2) = 72.78
            THEN 'ok: Q3 2024 = Honorarbericht' ELSE error('ha_honorar: Q3 2024 differs from the PDF') END
FROM ha_honorar WHERE gruppe = 'hausaerzte' AND year = 2024 AND q = 3;

COPY (FROM ha_honorar ORDER BY sort, year, q) TO (getvariable('out') || '/ha_honorar.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- KBV Honorarbericht je KV-Region
-- The same table, its 17 KV columns (honorar_kv.csv, kbv_to_csv.py): Ärzte (Köpfe), Ärzte nach Teilnahmeumfang,
-- Behandlungsfälle and the published Fälle je Arzt per quarter, for the hausärztliche groups. faelle_je_vza =
-- Fälle / Ärzte nach Teilnahmeumfang is our own division. KV Nordrhein and Westfalen-Lippe are both DE-NW.
CREATE OR REPLACE TEMP TABLE hk AS
FROM read_csv(getvariable('raw') || '/kbv/honorar_kv.csv', header = true,
              columns = {'gruppe': 'VARCHAR', 'kennzahl': 'VARCHAR', 'quartal': 'VARCHAR', 'year': 'INT', 'q': 'INT', 'kv': 'VARCHAR', 'value': 'DOUBLE'});
CREATE OR REPLACE TEMP TABLE kvm AS SELECT * FROM (VALUES
  ('Schleswig-Holstein', 'DE-SH', 'Schleswig-Holstein'), ('Hamburg', 'DE-HH', 'Hamburg'), ('Bremen', 'DE-HB', 'Bremen'),
  ('Niedersachsen', 'DE-NI', 'Niedersachsen'), ('Westfalen-Lippe', 'DE-NW', 'Westfalen-Lippe'), ('Nordrhein', 'DE-NW', 'Nordrhein'),
  ('Hessen', 'DE-HE', 'Hessen'), ('Rheinland-Pfalz', 'DE-RP', 'Rheinland-Pfalz'), ('Baden-Württemberg', 'DE-BW', 'Baden-Württemberg'),
  ('Bayern', 'DE-BY', 'Bayern'), ('Berlin', 'DE-BE', 'Berlin'), ('Saarland', 'DE-SL', 'Saarland'),
  ('Mecklenburg-Vorpommern', 'DE-MV', 'Mecklenburg-Vorpommern'), ('Brandenburg', 'DE-BB', 'Brandenburg'),
  ('Sachsen-Anhalt', 'DE-ST', 'Sachsen-Anhalt'), ('Thüringen', 'DE-TH', 'Thüringen'), ('Sachsen', 'DE-SN', 'Sachsen'),
  ('Bund', NULL, 'Deutschland')) t(kv, land_code, kv_de);
CREATE OR REPLACE TEMP TABLE ha_honorar_kv AS
SELECT h.year, h.q, last_day(make_date(h.year, 3 * h.q, 1)) AS quarter_end, gm.gruppe, gm.gruppe_de, h.kv, kvm.kv_de, kvm.land_code,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Ärzte') AS aerzte,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Ärzte (nach Teilnahmeumfang)') AS aerzte_tu,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Behandlungsfälle') AS faelle,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Behandlungsfälle je Arzt') AS faelle_je_arzt,
       max(value) FILTER (WHERE kennzahl = 'Honorarumsatz in Euro') AS honorar_eur,
       max(value) FILTER (WHERE kennzahl = 'Anzahl Behandlungsfälle') / max(value) FILTER (WHERE kennzahl = 'Anzahl Ärzte (nach Teilnahmeumfang)') AS faelle_je_vza
FROM hk h JOIN gm ON gm.label = h.gruppe JOIN kvm USING (kv)
GROUP BY ALL;
-- checks: 18 columns × 3 groups in every quarter, no gaps; the 17 KVs add up to the Bund column (Fälle, Ärzte nach
-- Teilnahmeumfang exactly; heads: the KV sum is up to 0.4 % larger, a doctor billing in two KVs counts once in the Bund);
-- the published Fälle je Arzt = Fälle / Köpfe; the Bund column equals ha_honorar
SELECT CASE WHEN count(*) = count(DISTINCT (year, q)) * 54 AND count(*) FILTER (WHERE faelle IS NULL OR aerzte_tu IS NULL OR aerzte IS NULL) = 0
            THEN 'ok: ha_honorar_kv ' || count(DISTINCT (year, q)) || ' Quartale × 17 KVs + Bund' ELSE error('ha_honorar_kv: gaps') END FROM ha_honorar_kv;
SELECT CASE WHEN max(abs(sf / bf - 1)) < 1e-9 AND min(sa / ba) >= 1 AND max(sa / ba) < 1.005 AND max(abs(st / bt - 1)) < 1e-6
            THEN 'ok: Summe der KVs = Bund (Köpfe bis +' || round(100 * max(sa / ba - 1), 2) || ' %)' ELSE error('ha_honorar_kv: KVs do not add up') END
FROM (SELECT year, q, gruppe, sum(faelle) FILTER (WHERE kv <> 'Bund') sf, max(faelle) FILTER (WHERE kv = 'Bund') bf,
             sum(aerzte) FILTER (WHERE kv <> 'Bund') sa, max(aerzte) FILTER (WHERE kv = 'Bund') ba,
             sum(aerzte_tu) FILTER (WHERE kv <> 'Bund') st, max(aerzte_tu) FILTER (WHERE kv = 'Bund') bt FROM ha_honorar_kv GROUP BY ALL);
SELECT CASE WHEN max(abs(faelle / aerzte / faelle_je_arzt - 1)) < 1e-6 THEN 'ok: Fälle je Arzt = Fälle / Köpfe' ELSE error('ha_honorar_kv: je Arzt') END FROM ha_honorar_kv;
SELECT CASE WHEN count(*) = (SELECT count(*) FROM ha_honorar WHERE gruppe IN ('hausaerzte', 'kinder', 'hausaerztlich'))
             AND max(abs(k.faelle - h.faelle)) = 0 AND max(abs(k.aerzte_tu - h.aerzte_tu)) = 0
            THEN 'ok: Bund-Spalte = ha_honorar' ELSE error('ha_honorar_kv: Bund differs') END
FROM ha_honorar_kv k JOIN ha_honorar h USING (year, q, gruppe) WHERE k.kv = 'Bund';

COPY (FROM ha_honorar_kv ORDER BY gruppe, kv, year, q) TO (getvariable('out') || '/ha_honorar_kv.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- Destatis Kostenstruktur
CREATE OR REPLACE TEMP TABLE kl AS
FROM read_csv(getvariable('raw') || '/destatis/kostenstruktur/kostenstruktur_long.csv', header = true,
              columns = {'report': 'INT', 'sheet': 'VARCHAR', 'year': 'INT', 'fachgebiet': 'VARCHAR', 'variable': 'VARCHAR', 'value': 'DOUBLE'});
-- the latest report for every year; Allgemeinmedizin (2022: „Praxen für Allgemeinmedizin“) and all practices without
-- fachübergreifende BAG und MVZ (the frame of the Fachgebiet tables)
CREATE OR REPLACE TEMP TABLE k AS
SELECT year, CASE WHEN fachgebiet IN ('Praxen des Fachgebietes Allgemeinmedizin', 'Praxen für Allgemeinmedizin') THEN 'allgemeinmedizin' ELSE 'arztpraxen' END AS fach,
       variable, value
FROM kl
WHERE fachgebiet IN ('Praxen des Fachgebietes Allgemeinmedizin', 'Praxen für Allgemeinmedizin',
                     'Arztpraxen ohne fachübergreifende BAG und MVZ', 'Arztpraxen ohne fachübergreifende BAG und MVZ insgesamt')
QUALIFY report = max(report) OVER (PARTITION BY year, fachgebiet, variable);

CREATE OR REPLACE TEMP TABLE kw AS
PIVOT (SELECT year, fach, variable, value FROM k) ON variable USING max(value) GROUP BY year, fach;

CREATE OR REPLACE TEMP TABLE ha_kosten AS
-- Einnahmen, Aufwendungen, Reinertrag je Praxis, every year of the time comparison (2015, 2019, 2021–)
SELECT year, fach, item, item_de, 'summe' AS kind, v AS tsd_eur, NULL::DOUBLE AS pct, NULL::DOUBLE AS value, FALSE AS derived
FROM (SELECT year, fach, 'einnahmen' AS item, 'Einnahmen' AS item_de, Einnahmen_je_Praxis_in_1000_Euro AS v FROM kw
      UNION ALL SELECT year, fach, 'aufwendungen', 'Aufwendungen', Aufwendungen_je_Praxis_in_1000_Euro FROM kw
      UNION ALL SELECT year, fach, 'reinertrag', 'Reinertrag', Reinertrag_je_Praxis_in_1000_Euro FROM kw)
WHERE v IS NOT NULL
UNION ALL
-- Einnahmen nach Herkunft (% der Einnahmen aus selbstständiger ärztlicher Tätigkeit), years with the detail tables
SELECT year, fach, item, item_de, 'einnahmen', round(pct * e / 100, 1), pct, NULL, TRUE
FROM (SELECT year, fach, Einnahmen_je_Praxis_in_1000_Euro AS e,
             unnest([{'item': 'kasse', 'item_de': 'Kassenabrechnung', 'pct': Einnahmen_aus_Kassenabrechnung_in_Prozent},
                     {'item': 'privat', 'item_de': 'Privatabrechnung', 'pct': Einnahmen_aus_Privatabrechnung_in_Prozent},
                     {'item': 'sonstige', 'item_de': 'Sonstige (Rest)', 'pct': 100 - Einnahmen_aus_Kassenabrechnung_in_Prozent - Einnahmen_aus_Privatabrechnung_in_Prozent}], recursive := true)
      FROM kw WHERE Einnahmen_aus_Kassenabrechnung_in_Prozent IS NOT NULL)
UNION ALL
-- Aufwendungen nach Art und Reinertrag (% der Einnahmen); „Übrige Aufwendungen“ = Aufwendungen insgesamt − die gezeigten Arten
SELECT year, fach, item, item_de, CASE WHEN item = 'reinertrag' THEN 'reinertrag' ELSE 'aufwendungen' END, round(pct * e / 100, 1), pct, NULL, TRUE
FROM (SELECT year, fach, Einnahmen_je_Praxis_in_1000_Euro AS e,
             unnest([{'item': 'personal', 'item_de': 'Personal', 'pct': Personalaufwendungen_insgesamt_in_Prozent_der_Einnahmen},
                     {'item': 'miete', 'item_de': 'Miete und Leasing', 'pct': Aufwendungen_fuer_Miete_Leasing_insgesamt_in_Prozent_der_Einnahmen},
                     {'item': 'material', 'item_de': 'Material und Fremdlabor', 'pct': Aufwendungen_fuer_Material_Fremdlaboratorien_und_Nutzung_externer_Infrastruktur_insgesamt_in_Prozent_der_Einnahmen},
                     {'item': 'abschreibungen', 'item_de': 'Abschreibungen', 'pct': Absetzbare_Abschreibungen_auf_die_Praxiseinrichtung_in_Prozent_der_Einnahmen},
                     {'item': 'uebrige', 'item_de': 'Übrige Aufwendungen', 'pct': Aufwendungen_insgesamt_in_Prozent_der_Einnahmen - Personalaufwendungen_insgesamt_in_Prozent_der_Einnahmen
                         - Aufwendungen_fuer_Miete_Leasing_insgesamt_in_Prozent_der_Einnahmen - Aufwendungen_fuer_Material_Fremdlaboratorien_und_Nutzung_externer_Infrastruktur_insgesamt_in_Prozent_der_Einnahmen
                         - Absetzbare_Abschreibungen_auf_die_Praxiseinrichtung_in_Prozent_der_Einnahmen},
                     {'item': 'reinertrag', 'item_de': 'Reinertrag', 'pct': Reinertrag_in_Prozent_der_Einnahmen}], recursive := true)
      FROM kw WHERE Personalaufwendungen_insgesamt_in_Prozent_der_Einnahmen IS NOT NULL)
UNION ALL
-- Praxen, Inhaber, tätige Personen (Anzahl; je Praxis)
SELECT year, fach, item, item_de, 'struktur', NULL, NULL, v, FALSE
FROM (SELECT year, fach, unnest([
        {'item': 'praxen', 'item_de': 'Praxen (hochgerechnet)', 'v': Anzahl_der_Praxen},
        {'item': 'inhaber', 'item_de': 'Praxisinhaberinnen und -inhaber (hochgerechnet)', 'v': Anzahl_der_Praxisinhaberinnen_und_Praxisinhaber},
        {'item': 'taetige_je_praxis', 'item_de': 'Tätige Personen je Praxis', 'v': Anzahl_der_Taetigen_Personen_je_Praxis},
        {'item': 'mfa_je_praxis', 'item_de': 'Medizinische Fachangestellte u. Ä. je Praxis', 'v': Anzahl_der_Technischen_Assistenten_Krankenschwestern_Medizin_Fachangestellte_u_dgl_je_Praxis},
        {'item': 'angest_aerzte_je_praxis', 'item_de': 'Angestellte Ärztinnen und Ärzte je Praxis', 'v': Anzahl_der_angestellten_Aerztinnen_und_Aerzte_je_Praxis}], recursive := true)
      FROM kw)
WHERE v IS NOT NULL;

-- checks: Aufwendungen + Reinertrag = Einnahmen (je Praxis, ±2 Tsd. € Rundung); Anteile ergeben 100 % (±0,5)
SELECT CASE WHEN max(abs(e - a - r)) <= 2 THEN 'ok: Einnahmen = Aufwendungen + Reinertrag' ELSE error('ha_kosten: sums') END
FROM (SELECT year, fach, max(tsd_eur) FILTER (WHERE item = 'einnahmen') e, max(tsd_eur) FILTER (WHERE item = 'aufwendungen') a,
             max(tsd_eur) FILTER (WHERE item = 'reinertrag') r FROM ha_kosten WHERE kind = 'summe' GROUP BY ALL);
SELECT CASE WHEN max(abs(s - 100)) <= 0.5 AND min(m) >= -0.3 THEN 'ok: Aufwandsarten + Reinertrag = 100 %' ELSE error('ha_kosten: shares') END
FROM (SELECT year, fach, sum(pct) s, min(pct) m FROM ha_kosten WHERE kind IN ('aufwendungen', 'reinertrag') GROUP BY ALL);
SELECT CASE WHEN count(*) = 0 THEN 'ok: Kostenstruktur 2024 Allgemeinmedizin = 583 / 273' ELSE error('ha_kosten: 2024 differs') END
FROM ha_kosten WHERE year = 2024 AND fach = 'allgemeinmedizin' AND kind = 'summe'
  AND NOT ((item = 'einnahmen' AND tsd_eur = 583) OR (item = 'reinertrag' AND tsd_eur = 273) OR (item = 'aufwendungen' AND tsd_eur = 310));

COPY (FROM ha_kosten ORDER BY fach, year, kind, item) TO (getvariable('out') || '/ha_kosten.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- Bundesarztregister
CREATE OR REPLACE TEMP TABLE bar AS
FROM read_csv(getvariable('raw') || '/kbv/bar_bund.csv', header = true,
              columns = {'year': 'INT', 'gruppe': 'VARCHAR', 'tabelle': 'VARCHAR', 'measure': 'VARCHAR', 'value': 'DOUBLE'});
-- checks: Teilnahmestatus and age groups add up to the total
SELECT CASE WHEN count(*) = 0 THEN 'ok: BAR Teilnahmestatus und Altersgruppen = insgesamt' ELSE error('bar: sums differ') END
FROM (SELECT year, gruppe, max(value) FILTER (WHERE measure = 'insgesamt') AS t,
             sum(value) FILTER (WHERE tabelle = '1.0' AND measure <> 'insgesamt') AS s10,
             sum(value) FILTER (WHERE tabelle = '3') AS s3
      FROM bar GROUP BY ALL) WHERE t <> s10 OR t <> s3;

CREATE OR REPLACE TEMP TABLE ha_aerzte AS
SELECT year, gruppe, tabelle, measure, value FROM bar
UNION ALL
SELECT b.year, b.gruppe, NULL, 'je_100000', 100000 * b.value / m.population
FROM bar b JOIN read_parquet(getvariable('out') || '/macro.parquet') m USING (year)
WHERE b.measure = 'insgesamt';
COPY (FROM ha_aerzte ORDER BY gruppe, year, measure) TO (getvariable('out') || '/ha_aerzte.parquet') (FORMAT parquet);

-- ---------------------------------------------------------------- KJ1: hausarztzentrierte Versorgung (§ 73b SGB V)
CREATE OR REPLACE TEMP TABLE kj AS
FROM read_csv(getvariable('raw') || '/gkv/kj1_konten_long.csv', header = true, all_varchar = true)
WHERE kassenart = 'BUND';
COPY (
  SELECT year::INT AS year,
         max(value::DOUBLE) FILTER (WHERE konto = '04080' AND measure = 'volumen_eur') / 1e6 AS hzv_mio,
         max(value::DOUBLE) FILTER (WHERE konto = '04080' AND measure = 'eur_je_versicherten') AS hzv_eur_je_vers,
         max(value::DOUBLE) FILTER (WHERE konto = '04080' AND measure = 'veraenderung_je_vers_pct') AS hzv_chg_pct,
         max(value::DOUBLE) FILTER (WHERE label = 'Summe ärztliche Behandlung' AND measure = 'volumen_eur') / 1e6 AS aerzte_mio
  FROM kj GROUP BY ALL HAVING hzv_mio IS NOT NULL ORDER BY year
) TO (getvariable('out') || '/ha_hzv.parquet') (FORMAT parquet);
