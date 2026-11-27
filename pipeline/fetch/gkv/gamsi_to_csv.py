"""Extract Tabelle 1+2 (Bund) of a GKV-GAmSi Bundesbericht PDF into CSV.
Usage: gamsi_to_csv.py IN.pdf OUT.csv  (appends nothing; writes one file per report)"""
import csv, re, subprocess, sys
src, out = sys.argv[1], sys.argv[2]
txt = subprocess.run(['pdftotext', '-layout', src, '-'], capture_output=True, text=True).stdout
period = re.search(r'(Januar bis \w+ \d{4}|Januar \d{4})', txt).group(1)
stand = re.search(r'Datenstand:\s*([\d.]+)', txt).group(1)
NUM = r'(-?[\d.]+(?:,\d+)?)'
pat = re.compile(r'^\s*(.+?)\s{2,}' + NUM + r'\s+([+-])\s*' + NUM + r'%\s+' + NUM + r'(?:\s*€)?\s+([+-])\s*' + NUM + r'%')
w = csv.writer(open(out, 'w', newline=''))
w.writerow(['period', 'datenstand', 'tabelle', 'markt', 'kennzahl', 'unit_abs', 'value_abs', 'change_pct', 'value_je_versicherten', 'change_je_vers_pct', 'source_file'])
f = lambda s: float(s.replace('.', '').replace(',', '.'))
tab, markt = None, ''
for line in txt.splitlines():
    if line.startswith('Tabelle 1'): tab, markt = 'T1 Umsätze im Gesamtmarkt', 'Gesamtmarkt'
    elif line.startswith('Tabelle 2'): tab = 'T2 Kennzahlen zum Verordnungsgeschehen'
    elif line.startswith('Tabelle 3'): tab = None
    if tab and line.strip() in ('Gesamtmarkt:', 'Fertigarzneimittelmarkt:'): markt = line.strip(':').strip()
    m = pat.match(line) if tab else None
    if m:
        lab = m.group(1).strip()
        unit = 'mio_eur' if (tab.startswith('T1') or 'in €' in lab) else 'mio'
        w.writerow([period, stand, tab, markt, lab.replace(' in €', ''), unit, f(m.group(2)),
                    f(m.group(4)) * (1 if m.group(3) == '+' else -1), f(m.group(5)),
                    f(m.group(7)) * (1 if m.group(6) == '+' else -1), 'gamsi/' + src.split('/')[-1]])
