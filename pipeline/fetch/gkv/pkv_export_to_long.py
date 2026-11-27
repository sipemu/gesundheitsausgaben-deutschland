"""Tidy the PKV-Zahlenportal CSV export (wide: Jahr x series, Mio EUR) into long CSV.
Quirk: values of the latest (provisional) year use German format '38.251,50', the others '901.7'."""
import csv, os, re
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(HERE, 'pkv', 'pkv_zahlenportal_versicherungsleistungen_2015-2025_export.csv')
lines = open(src, encoding='utf-8-sig').read().splitlines()
hdr = next(csv.reader([lines[0]], delimiter=';'))
notes = [l.strip('"') for l in lines if l.startswith('"Spalte')]
w = csv.writer(open(os.path.join(HERE, 'pkv_versicherungsleistungen.csv'), 'w', newline=''))
w.writerow(['year', 'series', 'mio_eur', 'vorlaeufig', 'source_file'])
for row in csv.reader(lines[1:], delimiter=';'):
    if not row or not re.fullmatch(r'\d{4}', row[0]): continue
    for name, v in zip(hdr[1:], row[1:]):
        v = v.strip()
        if v in ('', '-'): continue
        val = float(v.replace('.', '').replace(',', '.')) if ',' in v else float(v)
        series = re.sub(r'\s+', ' ', name.replace('(a)', '')).strip()
        w.writerow([int(row[0]), series, val, row[0] == '2025', 'pkv/' + os.path.basename(src)])
