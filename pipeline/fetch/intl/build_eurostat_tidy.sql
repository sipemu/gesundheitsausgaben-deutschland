-- run in .cache/raw/intl:  duckdb < build_eurostat_tidy.sql
create table lab as select regexp_extract(filename,'codelist_(.*)\.tsv',1) cl, column0 code, rtrim(column1, chr(13)) lbl
  from read_csv('eurostat_codelist_*.tsv', delim='\t', header=false, quote='', filename=true, columns={'column0':'VARCHAR','column1':'VARCHAR'});
copy (
 select 'hlth_sha11_hf' dataset, h.unit, u.lbl unit_label, 'financing_scheme' dim, h.icha11_hf code, c.lbl code_label, h.geo, g.lbl geo_label, h.TIME_PERIOD "year", h.OBS_VALUE "value", h.OBS_FLAG flag
 from 'eurostat_hlth_sha11_hf.csv' h left join lab u on u.cl='UNIT' and u.code=h.unit left join lab c on c.cl='ICHA11_HF' and c.code=h.icha11_hf left join lab g on g.cl='GEO' and g.code=h.geo
 union all
 select 'hlth_sha11_hc', h.unit, u.lbl, 'function', h.icha11_hc, c.lbl, h.geo, g.lbl, h.TIME_PERIOD, h.OBS_VALUE, h.OBS_FLAG
 from 'eurostat_hlth_sha11_hc.csv' h left join lab u on u.cl='UNIT' and u.code=h.unit left join lab c on c.cl='ICHA11_HC' and c.code=h.icha11_hc left join lab g on g.cl='GEO' and g.code=h.geo
) to 'eurostat_sha_tidy.csv' (header, force_quote (unit_label, code_label, geo_label));
