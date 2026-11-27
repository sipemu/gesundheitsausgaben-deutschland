"""Parse the GKV-Spitzenverband 'Krankenkassenliste' PDF (current Zusatzbeitragssätze per Kasse,
§ 242 Abs. 5 SGB V) into CSV. Usage: krankenkassenliste_to_csv.py IN.pdf OUT.csv"""
import csv, re, sys, pdfplumber
src, out = sys.argv[1], sys.argv[2]
pdf = pdfplumber.open(src)
stand = re.search(r'\d{2}\.\d{2}\.\d{4}', pdf.pages[0].extract_text()).group(0)
rows, cur = [], None
for pg in pdf.pages:
    words = pg.extract_words()
    hdr = {w['text']: w['x0'] for w in words if w['text'] in ('Krankenkassenname', 'Homepage', 'Zusatzbeitrag', 'geöﬀnet', 'geöffnet')}
    if 'Homepage' in hdr: xs = (hdr['Homepage'] - 2, hdr['Zusatzbeitrag'] - 2, hdr.get('geöﬀnet', hdr.get('geöffnet')) - 2)
    top_hdr = min((w['top'] for w in words if w['text'] == 'Homepage'), default=0)
    lines = {}
    for w in sorted(words, key=lambda d: d['top']):
        if w['top'] <= top_hdr + 2: continue
        k = next((k for k in lines if abs(k - w['top']) < 2.5), w['top'])
        lines.setdefault(k, []).append(w)
    for k in sorted(lines):
        cells = ['', '', '', '']
        for w in sorted(lines[k], key=lambda d: d['x0']):
            i = 0 if w['x0'] < xs[0] else 1 if w['x0'] < xs[1] else 2 if w['x0'] < xs[2] else 3
            cells[i] = (cells[i] + ' ' + w['text']).strip()
        if re.search(r'\d,\d+\s*%', cells[2]) or (cells[2].startswith('wird') and cells[0]):
            cur = cells; rows.append(cur)
        elif cur:
            for i in range(4):
                if cells[i]: cur[i] = (cur[i] + ('' if i == 1 else ' ') + cells[i]).strip()
with open(out, 'w', newline='') as fh:
    w = csv.writer(fh)
    w.writerow(['stand', 'krankenkasse', 'homepage', 'zusatzbeitrag_pct', 'geoeffnet_in', 'bemerkung', 'source_file'])
    for r in rows:
        w.writerow([stand, r[0], r[1].replace(' ', ''), (float(r[2].replace('%', '').replace(',', '.').strip()) if '%' in r[2] else ''), r[3], ('' if '%' in r[2] else r[2]), 'zusatzbeitrag/' + src.split('/')[-1]])
print(len(rows), 'Kassen')
