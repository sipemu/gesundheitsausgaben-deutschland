"""Parse the BAS (layout of the Oct-2026 tableau: Basisjahr + 2 Schätzjahre; the 2025 tableaus have more columns and are NOT handled)
 GKV-Schätzerkreis 'Schätztableau' PDF (pdftotext -layout) into a tidy CSV.
Numbers are mapped to (year, measure) columns by the character end-position of the header tokens."""
import csv, re, subprocess, sys
src, out = sys.argv[1], sys.argv[2]
lines = subprocess.run(['pdftotext', '-layout', src, '-'], capture_output=True, text=True).stdout.splitlines()
hdr_years = next(l for l in lines if re.search(r'20\d\d\s+20\d\d\s+20\d\d', l))
years = re.findall(r'20\d\d', hdr_years)[-3:]
hdr = next(l for l in lines if '€ in Mio.' in l)
ends = []
for m in re.finditer(r'€ in Mio\.|Δ abs|VR %', hdr):
    ends.append((m.end(), m.group(0)))
cols = [(e, years[i // 3], {'€ in Mio.': 'value', 'Δ abs': 'delta_abs', 'VR %': 'change_pct'}[t]) for i, (e, t) in enumerate(ends)]
TOK = re.compile(r'[+-]?\d{1,3}(?:\.\d{3})*(?:,\d+)?%?')
fh = open(out, 'w', newline=''); w = csv.writer(fh)
w.writerow(['stand', 'pos', 'item', 'year', 'measure', 'value', 'unit', 'source_file'])
stand = re.search(r'Stand der Schätzung:\s*([\d.]+)', '\n'.join(lines)).group(1)
pos, pending = '', ''
start = lines.index(hdr) + 1
for l in lines[start:]:
    if not l.strip(): continue
    first_num = None
    for m in TOK.finditer(l):
        # numbers belong to the table only right of the label area
        if m.start() > 95: first_num = m.start(); break
    label = (l[:first_num] if first_num else l).strip()
    mm = re.match(r'^(\d)\s+(.*)', label)
    if mm: pos, label = mm.group(1), mm.group(2)
    mm = re.match(r'^([a-i])\s+(.*)', label)
    sub = ''
    if mm: sub, label = mm.group(1), mm.group(2)
    if first_num is None:
        pending = (pending + ' ' + label).strip(); continue
    item = (pending + ' ' + label).strip() if pending and not sub else label
    pending = ''
    for m in TOK.finditer(l, first_num):
        e = m.end()
        c = min(cols, key=lambda c: abs(c[0] - e))
        txt = m.group(0)
        v = float(txt.replace('%', '').replace('.', '').replace(',', '.'))
        unit = 'pct' if (txt.endswith('%') or c[2] == 'change_pct') else ('pct_points' if 'Beitragssatz' in item else ('eur' if '€' in item else ('tsd' if 'Tsd' in item else 'mio_eur')))
        w.writerow([stand, pos + sub, item, c[1], c[2] if not txt.endswith('%') else 'change_pct', v, unit, 'schaetzerkreis/' + src.split('/')[-1]])

fh.close()
# tidy up labels that pdftotext wraps across lines
import pathlib
FIX = [(r'^Aufwendungen des Gesundheitsfonds.*', 'Aufwendungen des Gesundheitsfonds (Prüfungs-, Beratungs-, Verwaltungskosten, sonstige Vergütungen)'),
       (r'^Zuweisungen aus dem Gesundheitsfonds Zuweisungen.*', 'Zuweisungen aus dem Gesundheitsfonds (Fixierung Bekanntmachung) (Pos. 6a - 6b)'),
       (r'^Liquiditätsreserve.*', 'Liquiditätsreserve (Stand zum 15. Januar bzw. nächstfolgenden Bankarbeitstag des Folgejahres)'),
       (r'^Bankarbeitstag des Folgejahres\) Ergebnisse Krankenkassen ', 'Ergebnisse Krankenkassen: ')]
p = pathlib.Path(out); rows = list(csv.reader(p.open()))
for r in rows[1:]:
    for pat, rep in FIX:
        r[2] = re.sub(pat, rep, r[2])
    if r[2].startswith('Zuweisungen aus dem Gesundheitsfonds (Fixierung'): r[1] = '6c'
csv.writer(p.open('w', newline='')).writerows(rows)
