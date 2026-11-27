"""Flatten BMG KM1 monthly member statistics xlsx (one sheet per month, Stichtag 1st of month)
into long CSV: stichtag, konto, label, geschlecht (Mä/Fr/Zu), kassenart, value."""
import csv, datetime, glob, os, re, openpyxl
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MON = {m: i + 1 for i, m in enumerate(['Januar','Februar','März','April','Mai','Juni','Juli','August','September','Oktober','November','Dezember'])}
fh = open(os.path.join(HERE, 'km1_mitglieder_versicherte_long.csv'), 'w', newline=''); w = csv.writer(fh)
w.writerow(['stichtag', 'konto', 'label', 'geschlecht', 'kassenart', 'value', 'source_file'])
for f in sorted(glob.glob(os.path.join(HERE, 'km', 'KM1_Januar_bis_*.xlsx'))):
    year = int(re.search(r'(20\d\d)', f).group(1))
    wb = openpyxl.load_workbook(f, data_only=True, read_only=True)
    for ws in wb.worksheets:
        if ws.title not in MON: continue
        day = datetime.date(year, MON[ws.title], 1)
        cols, konto, label = None, None, None
        for r in ws.iter_rows(values_only=True):
            if cols is None or 'AOK' in r:
                if 'AOK' in r:
                    cols = {j: str(v).strip() for j, v in enumerate(r) if isinstance(v, str) and v.strip() in ('Insgesamt','AOK','BKK','IKK','LKK','KBS','vdek','VDEK','vdeK')}
                continue
            if r[1] not in (None, ''):
                konto, label = str(r[1]).strip(), re.sub(r'\s+', ' ', str(r[0] or '')).strip()
            sex = r[2]
            if sex not in ('Mä', 'Fr', 'Zu') or konto is None: continue
            for j, ka in cols.items():
                v = r[j] if j < len(r) else None
                if isinstance(v, (int, float)):
                    w.writerow([day, konto, label, sex, ka.upper() if ka != 'Insgesamt' else 'GKV', v, 'km/' + os.path.basename(f)])
fh.close()
