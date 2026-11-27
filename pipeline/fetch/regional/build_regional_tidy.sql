-- run in .cache/raw/regional after converting rdb_*.csv (latin1) to rdb_*.utf8.csv:
--   for f in rdb_*.csv; do iconv -f latin1 -t utf8 $f > ${f%.csv}.utf8.csv; done; duckdb < build_regional_tidy.sql
create table iso(code varchar, iso varchar);
insert into iso values ('01','DE-SH'),('02','DE-HH'),('03','DE-NI'),('04','DE-HB'),('05','DE-NW'),('06','DE-HE'),('07','DE-RP'),('08','DE-BW'),
 ('09','DE-BY'),('10','DE-SL'),('11','DE-BE'),('12','DE-BB'),('13','DE-MV'),('14','DE-SN'),('15','DE-ST'),('16','DE-TH'),('DG','DE');
create table raw as
select regexp_extract(filename, 'rdb_(.*)\.utf8\.csv', 1) as rdb_table, *
from read_csv('rdb_*.utf8.csv', delim=';', header=true, all_varchar=true, union_by_name=true, filename=true, quote='');
copy (
 select rdb_table, statistics_code, cast("time" as int) as jahr,
        "1_variable_attribute_code" as land_code, "1_variable_attribute_label" as land, iso.iso as iso_3166_2,
        value_variable_code as merkmal_code, trim(value_variable_label) as merkmal,
        "2_variable_code" as dim2_code, "2_variable_attribute_code" as dim2_value_code,
        coalesce("2_variable_attribute_label", '') as dim2_value,
        value_unit as einheit, "value" as value_raw,
        case when "value" = '-' then 0 else try_cast(replace("value", ',', '.') as double) end as wert
 from raw left join iso on iso.code = raw."1_variable_attribute_code"
 order by rdb_table, merkmal_code, dim2_value_code, land_code, jahr
) to 'ggrdl_laender_tidy.csv' (header, force_quote (land, merkmal, dim2_value));
