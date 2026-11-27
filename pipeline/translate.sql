-- Translates the category values of the data root into German, from
-- pipeline/i18n_de.csv (en,de; one row per English value). Runs after the
-- build_*.sql files and before meta.sql (pipeline/build.sh). A value without
-- a row stays as it is; the German originals of the sources stay in the *_de
-- columns. Kept out of the category names: ',' and ':' (they separate the
-- entries of a ::COLORS map).
CREATE OR REPLACE TEMP TABLE i18n AS FROM read_csv(getvariable('i18n_csv'), header = true, delim = ',', quote = '"', columns = {'en': 'VARCHAR', 'de': 'VARCHAR'});


-- gar_dims: name
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/gar_dims.parquet');
UPDATE t SET name = i18n.de FROM i18n WHERE i18n.en = t.name;
COPY t TO (getvariable('out') || '/gar_dims.parquet') (FORMAT parquet);

-- icd_chapters: short
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/icd_chapters.parquet');
UPDATE t SET short = i18n.de FROM i18n WHERE i18n.en = t.short;
COPY t TO (getvariable('out') || '/icd_chapters.parquet') (FORMAT parquet);

-- dis_provider: provider
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/dis_provider.parquet');
UPDATE t SET provider = i18n.de FROM i18n WHERE i18n.en = t.provider;
COPY t TO (getvariable('out') || '/dis_provider.parquet') (FORMAT parquet);

-- dis_age_head: age, sex
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/dis_age_head.parquet');
UPDATE t SET age = i18n.de FROM i18n WHERE i18n.en = t.age;
UPDATE t SET sex = i18n.de FROM i18n WHERE i18n.en = t.sex;
COPY t TO (getvariable('out') || '/dis_age_head.parquet') (FORMAT parquet);

-- dis_age: sex
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/dis_age.parquet');
UPDATE t SET sex = i18n.de FROM i18n WHERE i18n.en = t.sex;
COPY t TO (getvariable('out') || '/dis_age.parquet') (FORMAT parquet);

-- care: care_kind
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/care.parquet');
UPDATE t SET care_kind = i18n.de FROM i18n WHERE i18n.en = t.care_kind;
COPY t TO (getvariable('out') || '/care.parquet') (FORMAT parquet);

-- cpi: name
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/cpi.parquet');
UPDATE t SET name = i18n.de FROM i18n WHERE i18n.en = t.name;
COPY t TO (getvariable('out') || '/cpi.parquet') (FORMAT parquet);

-- laender_payer: payer
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/laender_payer.parquet');
UPDATE t SET payer = i18n.de FROM i18n WHERE i18n.en = t.payer;
COPY t TO (getvariable('out') || '/laender_payer.parquet') (FORMAT parquet);

-- laender_gkv: grp, item
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/laender_gkv.parquet');
UPDATE t SET grp = i18n.de FROM i18n WHERE i18n.en = t.grp;
UPDATE t SET item = i18n.de FROM i18n WHERE i18n.en = t.item;
COPY t TO (getvariable('out') || '/laender_gkv.parquet') (FORMAT parquet);

-- intl_totals: country
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/intl_totals.parquet');
UPDATE t SET country = i18n.de FROM i18n WHERE i18n.en = t.country;
COPY t TO (getvariable('out') || '/intl_totals.parquet') (FORMAT parquet);

-- intl_function: country, func_name
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/intl_function.parquet');
UPDATE t SET country = i18n.de FROM i18n WHERE i18n.en = t.country;
UPDATE t SET func_name = i18n.de FROM i18n WHERE i18n.en = t.func_name;
COPY t TO (getvariable('out') || '/intl_function.parquet') (FORMAT parquet);

-- intl_financing: country, scheme_name
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/intl_financing.parquet');
UPDATE t SET country = i18n.de FROM i18n WHERE i18n.en = t.country;
UPDATE t SET scheme_name = i18n.de FROM i18n WHERE i18n.en = t.scheme_name;
COPY t TO (getvariable('out') || '/intl_financing.parquet') (FORMAT parquet);

-- gkv_quarterly: area
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/gkv_quarterly.parquet');
UPDATE t SET area = i18n.de FROM i18n WHERE i18n.en = t.area;
COPY t TO (getvariable('out') || '/gkv_quarterly.parquet') (FORMAT parquet);

-- gkv_finance: fund
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/gkv_finance.parquet');
UPDATE t SET fund = i18n.de FROM i18n WHERE i18n.en = t.fund;
COPY t TO (getvariable('out') || '/gkv_finance.parquet') (FORMAT parquet);

-- gkv_fonds: item
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/gkv_fonds.parquet');
UPDATE t SET item = i18n.de FROM i18n WHERE i18n.en = t.item;
COPY t TO (getvariable('out') || '/gkv_fonds.parquet') (FORMAT parquet);

-- gkv_forecast: item
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/gkv_forecast.parquet');
UPDATE t SET item = i18n.de FROM i18n WHERE i18n.en = t.item;
COPY t TO (getvariable('out') || '/gkv_forecast.parquet') (FORMAT parquet);

-- spv_years: item
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/spv_years.parquet');
UPDATE t SET item = i18n.de FROM i18n WHERE i18n.en = t.item;
COPY t TO (getvariable('out') || '/spv_years.parquet') (FORMAT parquet);

-- pkv_years: series
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/pkv_years.parquet');
UPDATE t SET series = i18n.de FROM i18n WHERE i18n.en = t.series;
COPY t TO (getvariable('out') || '/pkv_years.parquet') (FORMAT parquet);

-- bund_titel: area, kind, status
CREATE OR REPLACE TEMP TABLE t AS FROM read_parquet(getvariable('out') || '/bund_titel.parquet');
UPDATE t SET area = i18n.de FROM i18n WHERE i18n.en = t.area;
UPDATE t SET kind = i18n.de FROM i18n WHERE i18n.en = t.kind;
UPDATE t SET status = i18n.de FROM i18n WHERE i18n.en = t.status;
COPY t TO (getvariable('out') || '/bund_titel.parquet') (FORMAT parquet);
