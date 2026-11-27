"""Parse BMG press-release annexes 'Anlage_Finanzentwicklung_der_GKV_im_*.pdf' (pdftotext -layout)
into one long CSV: Leistungsbereich change rates by Kassenart, Kassen revenue/spending, Gesundheitsfonds
revenue/spending (incl. Bundeszuschuss) and Anlage 2 (Leistungsbereich Mio EUR, prev/current year)."""
import csv, glob, os, re, subprocess
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NUM = re.compile(r'^-?\d{1,3}(\.\d{3})*(,\d+)?$|^-?\d+(,\d+)?$')
COLS = {'veraenderung_pct': ['GKV_absolut', 'GKV_je_Vers', 'AOK', 'BKK', 'IKK', 'KBS', 'EK', 'LKV'],
        'kassen_mio_eur': ['GKV', 'AOK', 'BKK', 'IKK', 'KBS', 'EK', 'LKV'],
        'gesundheitsfonds': ['mio_eur', 'chg_pct'],
        'anlage2_mio_eur': ['prev_year_mio_eur', 'current_mio_eur', 'diff_mio_eur']}
def period(fn):
    y = int(re.search(r'(20\d\d)', fn).group(1))
    if '_Hj_' in fn: return y, '1-2'
    m = re.search(r'im_1\.(?:-(\d)\.)?_Qu', fn)
    return y, ('1' if not m.group(1) else '1-' + m.group(1))
def num(s): return float(s.replace('.', '').replace(',', '.'))
w = csv.writer(open(os.path.join(HERE, 'bmg_finanzentwicklung_anlagen.csv'), 'w', newline=''))
w.writerow(['year', 'quarters', 'tabelle', 'row_no', 'item', 'spalte', 'value', 'unit', 'source_file'])
for f in sorted(glob.glob(os.path.join(HERE, 'press', 'Anlage_Finanzentwicklung_der_GKV_im_*.pdf'))):
    fn = os.path.basename(f); year, q = period(fn)
    txt = subprocess.run(['pdftotext', '-layout', f, '-'], capture_output=True, text=True).stdout
    table, pending, n, pend_nums = None, '', 0, None
    for line in txt.splitlines():
        s = line.strip()
        if not s: continue
        if 'Veränderungsraten' in s: table = 'veraenderung_pct'; continue
        if s.startswith('Einnahmen und Ausgaben der Krankenkassen'): table = 'kassen_mio_eur'; continue
        if s.startswith('Einnahmen und Ausgaben des Gesundheitsfonds'): table = 'gesundheitsfonds'; continue
        if s.startswith('Anlage 2') or s.startswith('Ausgaben der gesetzlichen Krankenversicherung'):
            table = 'anlage2_mio_eur'; continue
        if s.startswith('Anteile an den Ausgaben'): table = None; continue
        if re.match(r'^\d\s+\S', line) or table is None: continue   # footnotes start at column 0 with a digit
        parts = re.split(r'\s{2,}', s)
        nums = [p for p in parts if NUM.match(p)]
        lab = ' '.join(p for p in parts if not NUM.match(p) and not re.fullmatch(r'[a-zäöü:]{1,8}', p)).strip()
        if not nums and pend_nums and lab and not lab.startswith('davon'):
            nums, pend_nums = pend_nums, None   # values printed one line above their label
        elif not nums:
            if lab and not lab.startswith(('Leistungsbereich', 'Ausgaben/Einnahmen', 'GKV', 'absolut', 'je', 'in ', 'Vers', 'Vorjahres', 'aktueller', 'Abs.', 'davon', '1.', 'Veränderung')):
                pending = (pending + ' ' + lab).strip()
            continue
        if not lab and not pending:
            pend_nums = nums; continue
        if pend_nums and lab:   # value one line above, change rate on the label line
            nums, pend_nums = pend_nums + nums, None
        if not lab: lab = pending
        elif pending and table == 'anlage2_mio_eur' and lab[0].islower(): lab = pending + ' ' + lab
        pending = ''
        if not lab: continue
        if not lab.endswith('COVID19'): lab = re.sub(r'(?<=[A-Za-zäöüß)])\s?\d$', '', lab)
        cols = COLS[table]
        if table == 'veraenderung_pct' and len(nums) != 8: print('WARN', fn, s)
        n += 1
        for c, v in zip(cols, nums):
            unit = 'pct' if (table == 'veraenderung_pct' or c == 'chg_pct') else 'mio_eur'
            w.writerow([year, q, table, n, lab, c, num(v), unit, 'press/' + fn])
