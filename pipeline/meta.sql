-- <out>/meta.json: when the data root was built, its files, and how far each source reaches.
COPY (
SELECT strftime(now() AT TIME ZONE 'UTC', '%Y-%m-%d %H:%M') AS built_at,
       (SELECT list(parse_filename(file) ORDER BY file) FROM glob(getvariable('out') || '/*.parquet')) AS files,
       (SELECT max(year) FROM read_parquet(getvariable('out') || '/gar_cube.parquet')) AS gar_last_year,
       (SELECT max(year) FROM read_parquet(getvariable('out') || '/gar_real.parquet')) AS gar_real_last_year,
       (SELECT max(year) FROM read_parquet(getvariable('out') || '/dis_costs.parquet')) AS disease_last_year,
       (SELECT max(year) FROM read_parquet(getvariable('out') || '/laender_total.parquet')) AS laender_last_year,
       (SELECT max(year) FROM read_parquet(getvariable('out') || '/bund_titel.parquet')) AS budget_last_year,
       (SELECT max(year) FROM read_parquet(getvariable('out') || '/intl_totals.parquet')) AS intl_last_year,
       (SELECT arg_max(period, period_end) FROM read_parquet(getvariable('out') || '/gkv_quarterly.parquet') WHERE statistic = 'KV45') AS gkv_last_period
) TO (getvariable('out') || '/meta.json') (FORMAT json, ARRAY false);
