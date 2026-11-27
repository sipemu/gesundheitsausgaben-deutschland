-- Destatis, Gesundheitsausgabenrechnung: preisbereinigte Gesundheitsausgaben (erstmals Juli 2026,
-- PD26_259), nur im Informationssystem der Gesundheitsberichterstattung des Bundes (GBE-Bund,
-- Tabelle „Gesundheitsausgaben, preisbereinigt“, Indikator 1037), nicht in GENESIS-Online.
-- Fetched by .cache/raw/gbe/fetch_gbe.py (copy in pipeline/fetch/gbe/, see NOTES.md there).
-- Licence: GBE-Bund terms (Impressum, "Copyright"): © Statistisches Bundesamt (Destatis); reproduction and
-- distribution with source note allowed, also commercially; changes must be marked (see NOTES.md).
--
-- In:  <raw>/gbe/gbe-1037.tidy.csv (line, depth, label, measure, year, value; value as printed:
--      '.' thousands separator, ',' decimal comma, '-' = no value)
-- Out: <out>/gar_real.parquet
--        year, dim ('total', 'payer', 'service', 'provider'), code (the codes of gar_cube / gar_dims;
--        'CURRENT' = laufende Ausgaben, the root of the service and provider breakdowns),
--        nominal_mio (jeweilige Preise, Mio. €), real_mio (preisbereinigt, Mio. €, Referenzjahr 2020),
--        deflator (Preisindex, 2020 = 100) = 100 · nominal / real
-- Notes: real values are chain-linked (Referenzjahr 2020), so parts do not add up exactly to their
-- total outside 2020. By Einrichtung and Leistungsart only laufende Ausgaben (without Investitionen).

CREATE OR REPLACE TEMP TABLE r AS
SELECT line, label, measure, year::INT AS year,
       try_cast(replace(replace(value, '.', ''), ',', '.') AS DOUBLE) AS v
FROM read_csv(getvariable('raw') || '/gbe/gbe-1037.tidy.csv', header = true, all_varchar = true);

CREATE OR REPLACE TEMP TABLE m AS
SELECT * FROM (VALUES
  ('Gesundheitsausgaben nach Ausgabenträger', 'total', 'TOTAL'),
  ('Öffentliche Haushalte', 'payer', 'HAUSHALTEOEFF01'),
  ('Gesetzliche Krankenversicherung', 'payer', 'VSIKRANKGES01'),
  ('Soziale Pflegeversicherung', 'payer', 'VSISOZPFLEGE01'),
  ('Gesetzliche Rentenversicherung', 'payer', 'VSIGESETZRENT01'),
  ('Gesetzliche Unfallversicherung', 'payer', 'VSIUNFALLGES01'),
  ('Private Krankenversicherung', 'payer', 'KRKPRIVAT01'),
  ('Arbeitgeber', 'payer', 'ARBEITGEBER01'),
  ('Private Haushalte/Private Organisationen ohne Erwerbszweck', 'payer', 'HAUSHALTEPRIV01'),
  ('Laufende Gesundheitsausgaben nach Art der Leistung', 'service', 'CURRENT'),
  ('Prävention/Gesundheitsschutz', 'service', 'GESUNDHSTAT003'),
  ('Allgemeiner Gesundheitsschutz', 'service', 'GESUNDHSTAT004'),
  ('Gesundheitsförderung', 'service', 'GESUNDHSTAT005'),
  ('Früherkennung von Krankheiten', 'service', 'GESUNDHSTAT006'),
  ('Gutachten/Koordination', 'service', 'GESUNDHSTAT007'),
  ('Ärztliche Leistungen', 'service', 'GESUNDHSTAT008'),
  ('Grundleistungen', 'service', 'GESUNDHSTAT009'),
  ('Sonderleistungen', 'service', 'GESUNDHSTAT010'),
  ('Laborleistungen', 'service', 'GESUNDHSTAT011'),
  ('Strahlendiagnostische Leistungen', 'service', 'GESUNDHSTAT012'),
  ('Pflegerische/therapeutische Leistungen', 'service', 'GESUNDHSTAT013'),
  ('Pflegerische Leistungen', 'service', 'GESUNDHSTAT014'),
  ('Therapeutische Leistungen', 'service', 'GESUNDHSTAT015'),
  ('Mutterschaftsleistungen', 'service', 'GESUNDHSTAT016'),
  ('Unterkunft/Verpflegung', 'service', 'GESUNDHSTAT017'),
  ('Waren', 'service', 'GESUNDHSTAT018'),
  ('Arzneimittel', 'service', 'GESUNDHSTAT019'),
  ('Hilfsmittel', 'service', 'GESUNDHSTAT020'),
  ('Zahnersatz (Material-/Laborkosten)', 'service', 'GESUNDHSTAT021'),
  ('Sonstiger medizinischer Bedarf', 'service', 'GESUNDHSTAT022'),
  ('Transporte', 'service', 'GESUNDHSTAT023'),
  ('Verwaltungsleistungen', 'service', 'LSTVERWALT01'),
  ('Laufende Gesundheitsausgaben nach Art der Einrichtung', 'provider', 'CURRENT'),
  ('Gesundheitsschutz', 'provider', 'GESUNDHSTAT024'),
  ('Ambulante Einrichtungen', 'provider', 'GESUNDHSTAT025'),
  ('Arztpraxen', 'provider', 'GESUNDHSTAT026'),
  ('Zahnarztpraxen', 'provider', 'GESUNDHSTAT027'),
  ('Praxen sonstiger medizinische Berufe', 'provider', 'GESUNDHSTAT028'),
  ('Apotheken', 'provider', 'GESUNDHSTAT029'),
  ('Gesundheitshandwerk/-einzelhandel', 'provider', 'GESUNDHSTAT030'),
  ('Ambulante Pflege', 'provider', 'GESUNDHSTAT031'),
  ('Stationäre/teilstationäre Einrichtungen', 'provider', 'GESUNDHSTAT033'),
  ('Krankenhäuser', 'provider', 'EINRICHT01'),
  ('Vorsorge-/Rehabilitationseinrichtungen', 'provider', 'GESUNDHSTAT034'),
  ('Stationäre/teilstationäre Pflege', 'provider', 'GESUNDHSTAT035'),
  ('Rettungsdienste', 'provider', 'GESUNDHSTAT036'),
  ('Verwaltung', 'provider', 'AFGA21'),
  ('Sonstige Einrichtungen/private Haushalte', 'provider', 'SEINPRHH01'),
  ('Ausland', 'provider', 'GESUNDHSTAT037')) t(label, dim, code);

-- every label must be mapped (the two other section totals equal the payer total and are dropped)
CREATE OR REPLACE TEMP TABLE chk AS SELECT CASE WHEN count(*) > 0 THEN error('build_gbe: unmapped GBE rows: ' || string_agg(DISTINCT label, '; ')) END
FROM r WHERE label NOT IN (SELECT label FROM m) AND label NOT IN ('Gesundheitsausgaben nach Art der Leistung', 'Gesundheitsausgaben nach Art der Einrichtung');

COPY (
  SELECT r.year, m.dim, m.code,
         max(v) FILTER (WHERE measure LIKE 'In jeweiligen Preisen%') AS nominal_mio,
         max(v) FILTER (WHERE measure LIKE 'Preisbereinigt%') AS real_mio,
         100 * nominal_mio / real_mio AS deflator
  FROM r JOIN m USING (label)
  GROUP BY ALL ORDER BY dim, code, year
) TO (getvariable('out') || '/gar_real.parquet') (FORMAT parquet);
