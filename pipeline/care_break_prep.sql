-- Pflege vorher/nachher (Pflegestärkungsgesetz II, 1.1.2017), Schritt 1: altersstandardisierte Pflegequote
-- (direkte Standardisierung, Bevölkerung 31.12.2015 als Standard) und die Daten für den Trend vor der Reform.
-- In:  <out>/care_quote.parquet (pipeline/build_care.sql)
-- Out: <work>/care_std.csv   year, t, log_q, quote_std, recipients, pop, recipients_at_2015_rates  (alle Jahre)
--      <work>/care_fit.csv   year, t, log_q  (1999–2015, Fit des Trends vor der Reform)
--      <work>/care_pred.csv  year, t         (2017 … letztes Jahr, Fortschreibung)
-- quote_std_t = Σ_a q_a,t · pop_a,2015 / Σ_a pop_a,2015 (%); t = Jahr − 2015; log_q = ln(quote_std).
-- recipients_at_2015_rates = Σ_a q_a,2015 · pop_a,t (nur Demografie).
CREATE OR REPLACE TEMP TABLE q AS FROM read_parquet(getvariable('out') || '/care_quote.parquet');
CREATE OR REPLACE TEMP TABLE s AS
SELECT a.year, a.year - 2015 AS t,
       sum(a.quote * b.pop) / sum(b.pop) AS quote_std,
       sum(a.recipients) AS recipients, sum(a.pop) AS pop,
       sum(b.quote / 100 * a.pop) AS recipients_at_2015_rates
FROM q a JOIN q b ON b.age_from = a.age_from AND b.year = 2015
GROUP BY a.year;
COPY (SELECT year, t, ln(quote_std) AS log_q, quote_std, recipients, pop, recipients_at_2015_rates FROM s ORDER BY year)
  TO (getvariable('work') || '/care_std.csv') (HEADER);
COPY (SELECT year, t, ln(quote_std) AS log_q FROM s WHERE year <= 2015 ORDER BY year) TO (getvariable('work') || '/care_fit.csv') (HEADER);
COPY (SELECT year, t FROM s WHERE year > 2015 ORDER BY year) TO (getvariable('work') || '/care_pred.csv') (HEADER);

-- Szenario „Trends von 1999–2015 fortgesetzt“ (ohne PSG II): Daten für die Ausgaben je Pflegebedürftigem und die Jahre.
-- Out: <work>/cf_eur_fit.csv   year, t, log_e  (1999–2015, Stichtagsjahre; e = SPV-Leistungsausgaben / Pflegebedürftige
--                              der Pflegestatistik, in Preisen von 2015 mit dem VPI insgesamt)
--      <work>/cf_years.csv     year, t, rec15 (Pflegebedürftige bei Quoten 2015 und Bevölkerung 31.12. des Jahres),
--                              cpi_f (VPI_t / VPI_2015), actual_bn  — jedes Jahr ab 2016, soweit SPV-Daten reichen
--      <work>/cf_pred.csv      year, t  (dieselben Jahre, für credentia predict)
CREATE OR REPLACE TEMP TABLE popy AS
SELECT year(time::DATE) AS year,
       least(5 * (coalesce(try_cast(regexp_extract("2_variable_attribute_code", 'ALT(\d{3})', 1) AS INT), 85) // 5), 85) AS age_from,
       sum(try_cast(value AS BIGINT)) AS pop
FROM read_csv(getvariable('raw') || '/destatis/12411-0005.csv', delim = ';', all_varchar = true)
WHERE value_variable_code = 'BEVSTD' AND "2_variable_attribute_code" IS NOT NULL
GROUP BY ALL;
CREATE OR REPLACE TEMP TABLE cpi AS SELECT year, index_2020 / (SELECT index_2020 FROM read_parquet(getvariable('out') || '/cpi.parquet') WHERE coicop = 'ALL' AND year = 2015) AS cpi_f
  FROM read_parquet(getvariable('out') || '/cpi.parquet') WHERE coicop = 'ALL';
CREATE OR REPLACE TEMP TABLE spv AS SELECT year, bn FROM read_parquet(getvariable('out') || '/spv_years.parquet') WHERE item_de = 'Leistungsausgaben';
COPY (SELECT s.year, s.t, ln(1e9 * spv.bn / s.recipients / cpi.cpi_f) AS log_e FROM s JOIN spv USING (year) JOIN cpi USING (year) WHERE s.year <= 2015 ORDER BY year)
  TO (getvariable('work') || '/cf_eur_fit.csv') (HEADER);
CREATE OR REPLACE TEMP TABLE cy AS
SELECT p.year, p.year - 2015 AS t, sum(b.quote / 100 * p.pop) AS rec15, any_value(cpi.cpi_f) AS cpi_f, any_value(spv.bn) AS actual_bn
FROM popy p JOIN q b ON b.age_from = p.age_from AND b.year = 2015 JOIN cpi ON cpi.year = p.year JOIN spv ON spv.year = p.year
WHERE p.year >= 2016 GROUP BY p.year;
COPY (FROM cy ORDER BY year) TO (getvariable('work') || '/cf_years.csv') (HEADER);
COPY (SELECT year, t FROM cy ORDER BY year) TO (getvariable('work') || '/cf_pred.csv') (HEADER);
