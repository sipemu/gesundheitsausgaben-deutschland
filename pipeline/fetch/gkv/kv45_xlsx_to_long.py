"""Flatten BMG KV45 xlsx files (sheet 2 = Volumen EUR, 3 = EUR je Versicherten,
4 = Veraenderung je Versicherten in %) into one long CSV."""
import csv, glob, os, re, openpyxl
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KINDS = ['volumen_eur', 'eur_je_versicherten', 'veraenderung_je_vers_pct']
out = open(os.path.join(HERE, 'kv45_konten_long_xlsx.csv'), 'w', newline='')
w = csv.writer(out)
w.writerow(['year', 'quarters', 'measure', 'row_no', 'konto', 'label', 'unit', 'kassenart', 'value', 'stand', 'source_file'])
for f in sorted(glob.glob(os.path.join(HERE, 'kv45', '*.xlsx'))):
    fn = os.path.basename(f)
    m = re.search(r'(1(?:\.?-\d)?)\D*Quartal_(\d{4})', fn)
    quarters = m.group(1).replace('.', ''); year = int(m.group(2))
    wb = openpyxl.load_workbook(f, data_only=True, read_only=True)
    stand = ''
    for r in wb.worksheets[0].iter_rows(values_only=True):
        if r[0] and str(r[0]).startswith('Stand'): stand = str(r[0]).replace('Stand:', '').strip()
    for kind, ws in zip(KINDS, wb.worksheets[1:4]):
        rows = list(ws.iter_rows(values_only=True))
        hi = next(i for i, r in enumerate(rows) if 'BUND' in r)
        cols = {j: v for j, v in enumerate(rows[hi]) if v in ('BAS','BUND','AOK','BKK','IKK','LKK','KBS','VDEK')}
        n = 0
        for r in rows[hi + 1:]:
            label = (r[0] or '').strip() if isinstance(r[0], str) else r[0]
            if not label: continue
            n += 1
            label = re.sub(r'\s+', ' ', str(label))
            for j, ka in cols.items():
                v = r[j] if j < len(r) else None
                if v in (None, '') or not isinstance(v, (int, float)): continue
                w.writerow([year, quarters, kind, n, r[1] or '', label, r[2] or '', ka, v, stand, 'kv45/' + fn])
out.close()
