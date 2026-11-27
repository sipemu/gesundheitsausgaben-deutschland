-- Build combined + summary KV45 CSVs. Run from .cache/raw/gkv:  duckdb -c ".read scripts/build_kv45.sql"
.read scripts/bereich_map.sql
create or replace table t as
  select *, 'xlsx' as extraction from read_csv('kv45_konten_long_xlsx.csv', types={'quarters':'VARCHAR','konto':'VARCHAR','stand':'VARCHAR'})
  union all by name
  select *, 'pdf' as extraction from read_csv('kv45_konten_long_pdf.csv', types={'quarters':'VARCHAR','konto':'VARCHAR','stand':'VARCHAR'})
  union all by name
  select *, 'pdf' as extraction from read_csv('kj1_konten_long.csv', types={'quarters':'VARCHAR','konto':'VARCHAR','stand':'VARCHAR'});
copy (select year, quarters, measure, row_no, konto, label, unit, kassenart, value, stand, extraction, source_file
      from t where quarters <> 'KJ1' order by year, quarters, measure, row_no, kassenart) to 'kv45_konten_long.csv' (header);

create or replace table lb as
with base as (
  -- published Leistungsbereich sums (Abgrenzung § 305b SGB V)
  select year, quarters, measure, kassenart, bereich(label) as leistungsbereich, value, 'published Summe row: '||label as derivation, source_file, stand
  from t where konto is null and bereich(label) is not null and bereich(label) <> 'Behandlung im Ausland'
  union all
  -- 2025 Q1 has no Fahrkosten Summe row: sum of Kontengruppe 049 (identical to the published sum in other periods)
  select year, quarters, measure, kassenart, 'Fahrkosten', sum(value), 'derived: sum Konten 049xx', any_value(source_file), any_value(stand)
  from t where year=2025 and quarters='1' and konto like '049%' and measure in ('volumen_eur','eur_je_versicherten') group by all
  union all
  select year, quarters, measure, kassenart, 'Behandlungspflege und häusliche Krankenpflege (inkl. Intensivpflege)', sum(value),
         'derived: sum Konten 05630,05637,05670-05677,05681-05686', any_value(source_file), any_value(stand)
  from t where (konto in ('05630','05637') or konto between '05670' and '05677' or konto between '05681' and '05686')
    and measure in ('volumen_eur','eur_je_versicherten') group by all
  union all
  select year, quarters, measure, kassenart,
         case konto when '05999' then 'Leistungsausgaben insgesamt' when '07999' then 'Netto-Verwaltungskosten' when '09980' then 'Saldo Einnahmen minus Ausgaben' end,
         value, 'published Konto '||konto, source_file, stand
  from t where konto in ('05999','07999','09980')
  union all
  select year, quarters, measure, kassenart, label, value, 'published row: '||label, source_file, stand
  from t where konto is null and label in ('Ausgaben insgesamt','Einnahmen insgesamt')
  union all
  -- Ausgaben insgesamt is blank in a few PDFs: = Kontenklasse 4/5 + Kontenklasse 6 + Netto-Verwaltungskosten
  select year, quarters, measure, kassenart, 'Ausgaben insgesamt', sum(value), 'derived: Konten 05999+06999+07999', any_value(source_file), any_value(stand)
  from t x where konto in ('05999','06999','07999') and measure='volumen_eur'
    and not exists (select 1 from t y where y.year=x.year and y.quarters=x.quarters and y.measure=x.measure and y.kassenart=x.kassenart and y.label='Ausgaben insgesamt')
  group by all having count(*)=3
)
select * from base;

copy (
  with w as (
    select year, quarters, leistungsbereich,
      max(value) filter (measure='volumen_eur') / 1e6 as eur_mio,
      max(value) filter (measure='eur_je_versicherten') as eur_je_versicherten,
      max(value) filter (measure='veraenderung_je_vers_pct') as chg_je_vers_pct_published,
      string_agg(distinct derivation, '; ') as derivation, any_value(source_file) as source_file, any_value(stand) as stand
    from lb where kassenart='BUND' group by all)
  select case when w.quarters='KJ1' then 'KJ1 endgueltig' else 'KV45 vorlaeufig' end as statistik, w.year, w.quarters,
    cast(make_date(w.year, case when w.quarters='KJ1' then 12 else 3*cast(right(w.quarters,1) as int) end, 1) + interval 1 month - interval 1 day as date) as period_end,
    w.leistungsbereich, round(w.eur_mio, 3) as eur_mio, round(w.eur_je_versicherten, 4) as eur_je_versicherten,
    round(w.chg_je_vers_pct_published, 4) as chg_je_vers_pct_published,
    round(p.eur_mio, 3) as eur_mio_prev_year,
    case when w.leistungsbereich like 'Saldo%' then null else round(100*(w.eur_mio/p.eur_mio - 1), 4) end as chg_volume_pct_computed,
    -- single quarter (not cumulative) = cumulative minus previous cumulative of the same year (KV45 only)
    case when w.quarters = '1' then round(w.eur_mio, 3)
         when w.quarters like '1-%' then round(w.eur_mio - c.eur_mio, 3) end as eur_mio_single_quarter,
    w.derivation, w.stand, w.source_file
  from w left join w p on p.year = w.year-1 and p.quarters = w.quarters and p.leistungsbereich = w.leistungsbereich
         left join w c on c.year = w.year and c.leistungsbereich = w.leistungsbereich and w.quarters like '1-%'
                      and c.quarters = case right(w.quarters,1) when '2' then '1' when '3' then '1-2' when '4' then '1-3' end
  order by statistik, w.year, w.quarters, w.eur_mio desc nulls last
) to 'kv45_leistungsbereiche.csv' (header);

-- Eckdaten per Kassenart incl. Gesundheitsfonds (BAS column)
copy (
  select year, quarters, kassenart,
    round(max(value) filter (label='Einnahmen insgesamt' and konto is null and measure='volumen_eur')/1e6,3) as einnahmen_mio,
    round(max(value) filter (konto='05999' and measure='volumen_eur')/1e6,3) as leistungsausgaben_mio,
    round(max(value) filter (konto='07999' and measure='volumen_eur')/1e6,3) as netto_verwaltungskosten_mio,
    round((select max(value) from lb where lb.year=t.year and lb.quarters=t.quarters and lb.kassenart=t.kassenart and lb.measure='volumen_eur' and lb.leistungsbereich='Ausgaben insgesamt')/1e6,3) as ausgaben_mio,
    round(max(value) filter (konto='09980' and measure='volumen_eur')/1e6,3) as saldo_mio,
    max(value) filter (konto='09981' and measure='volumen_eur') as mitglieder,
    max(value) filter (konto='09983' and measure='volumen_eur') as versicherte,
    any_value(stand) as stand, any_value(source_file) as source_file
  from t group by year, quarters, kassenart order by (quarters='KJ1'), year, quarters, kassenart
) to 'kv45_eckdaten_kassenart.csv' (header);
