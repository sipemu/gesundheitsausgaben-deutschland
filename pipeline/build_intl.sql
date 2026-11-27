-- International comparison.
-- In:  <raw>/intl/oecd_sha_all_totals.csv, oecd_life_expectancy.csv (OECD, CC BY 4.0),
--      eurostat_sha_tidy.csv (Eurostat hlth_sha11_hc / hlth_sha11_hf, free reuse with attribution)
-- Out: <out>/intl_totals.parquet    iso3, country, year, pct_gdp, usd_ppp_pc, status (P provisional, E estimated),
--                                   life_exp (at birth, both sexes; OECD)
--      <out>/intl_function.parquet  geo (ISO2, EU27 = EU27_2020), country, year, func, func_name, pct_che, pps_hab (Eurostat)
--      <out>/intl_financing.parquet geo, country, year, scheme, scheme_name, pct_che (Eurostat)
-- Current health expenditure (CHE): without investment, so lower than the Destatis total.
CREATE OR REPLACE TEMP TABLE o AS FROM read_csv(getvariable('raw') || '/intl/oecd_sha_all_totals.csv');
CREATE OR REPLACE TEMP TABLE le AS
SELECT REF_AREA AS iso3, TIME_PERIOD AS year, OBS_VALUE AS life_exp
FROM read_csv(getvariable('raw') || '/intl/oecd_life_expectancy.csv') WHERE AGE = 'Y0' AND SEX = '_T';

COPY (
SELECT o.REF_AREA AS iso3, any_value(o."Reference area") AS country, o.TIME_PERIOD AS year,
       any_value(o.OBS_VALUE) FILTER (WHERE o.UNIT_MEASURE = 'PT_B1GQ') AS pct_gdp,
       any_value(o.OBS_VALUE) FILTER (WHERE o.UNIT_MEASURE = 'USD_PPP_PS' AND o.PRICE_BASE = 'V') AS usd_ppp_pc,
       any_value(o.OBS_STATUS) FILTER (WHERE o.UNIT_MEASURE = 'PT_B1GQ') AS status,
       any_value(le.life_exp) AS life_exp
FROM o LEFT JOIN le ON le.iso3 = o.REF_AREA AND le.year = o.TIME_PERIOD
WHERE o.FINANCING_SCHEME = '_T' AND o.FUNCTION = '_T' AND length(o.REF_AREA) = 3
GROUP BY o.REF_AREA, o.TIME_PERIOD
HAVING pct_gdp IS NOT NULL
ORDER BY iso3, year
) TO (getvariable('out') || '/intl_totals.parquet') (FORMAT parquet);

CREATE OR REPLACE TEMP TABLE e AS
SELECT * REPLACE (CASE geo WHEN 'EU27_2020' THEN 'EU27' ELSE geo END AS geo,
                  CASE geo WHEN 'EU27_2020' THEN 'EU average (27)' ELSE geo_label END AS geo_label)
FROM read_csv(getvariable('raw') || '/intl/eurostat_sha_tidy.csv', quote = '"')
WHERE (length(geo) = 2 OR geo = 'EU27_2020') AND value IS NOT NULL;

COPY (
SELECT geo, any_value(geo_label) AS country, year, code AS func,
       CASE code WHEN 'TOT_HC' THEN 'Total' WHEN 'HC1_2' THEN 'Curative and rehabilitative care'
                 WHEN 'HC3' THEN 'Long-term care' WHEN 'HC4' THEN 'Ancillary services (lab, imaging, transport)'
                 WHEN 'HC5' THEN 'Medical goods' WHEN 'HC51' THEN 'Pharmaceuticals and other non-durables'
                 WHEN 'HC6' THEN 'Prevention' WHEN 'HC7' THEN 'Administration' END AS func_name,
       any_value(value) FILTER (WHERE unit = 'PC_CHE') AS pct_che,
       any_value(value) FILTER (WHERE unit = 'PPS_HAB') AS pps_hab,
       any_value(value) FILTER (WHERE unit = 'PC_GDP') AS pct_gdp
FROM e WHERE dim = 'function' AND code IN ('TOT_HC', 'HC1_2', 'HC3', 'HC4', 'HC5', 'HC51', 'HC6', 'HC7')
GROUP BY geo, year, code ORDER BY geo, year, func
) TO (getvariable('out') || '/intl_function.parquet') (FORMAT parquet);

COPY (
SELECT geo, any_value(geo_label) AS country, year, code AS scheme,
       CASE code WHEN 'HF11' THEN 'Government' WHEN 'HF121' THEN 'Social health insurance'
                 WHEN 'HF122' THEN 'Compulsory private insurance' WHEN 'HF2' THEN 'Voluntary (insurance, charities, employers)'
                 WHEN 'HF3' THEN 'Out of pocket' END AS scheme_name,
       any_value(value) FILTER (WHERE unit = 'PC_CHE') AS pct_che
FROM e WHERE dim = 'financing_scheme' AND code IN ('HF11', 'HF121', 'HF122', 'HF2', 'HF3')
GROUP BY geo, year, code ORDER BY geo, year, scheme
) TO (getvariable('out') || '/intl_financing.parquet') (FORMAT parquet);
