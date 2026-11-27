"""Extract BMG KV45 PDF tables (only for periods without xlsx) into the same long
layout as kv45_xlsx_to_long.py, using pdfplumber word x-positions to map numbers
to Kassenart columns.  Usage: kv45_pdf_to_long.py OUT.csv file1.pdf [file2.pdf ...]"""
import csv, os, re, sys, pdfplumber
HEAD = ('BAS','BUND','AOK','BKK','IKK','LKK','KBS','VDEK')
NUM = re.compile(r'^-?\d{1,3}(\.\d{3})*(,\d+)?$|^-?\d+(,\d+)?$')
def num(s):
    return float(s.replace('.', '').replace(',', '.'))
def kind_of(text):
    if 'Veränder' in text: return 'veraenderung_je_vers_pct'
    if 'je Versicherte' in text: return 'eur_je_versicherten'
    if 'Volumen' in text or 'Rechnungsergebnisse' in text: return 'volumen_eur'
    return None
out, files = sys.argv[1], sys.argv[2:]
w = csv.writer(open(out, 'w', newline=''))
w.writerow(['year','quarters','measure','row_no','konto','label','unit','kassenart','value','stand','source_file'])
for f in files:
    fn = os.path.basename(f)
    if fn.upper().startswith('KJ1'):  # annual final results: same layout as KV45
        quarters, year = 'KJ1', int(re.search(r'20\d\d', fn).group(0))
    else:
        m = re.search(r'(1(?:\.?[-_]\d)?)\D*Q(?:uartal)?_?(\d{4})', fn.replace('.-', '-'))
        quarters = m.group(1).replace('.', '').replace('_', '-'); year = int(m.group(2))
    pdf = pdfplumber.open(f)
    first = pdf.pages[0].extract_text() or ''
    sm = re.search(r'Stand:?\s*([^\n]+)', first); stand = sm.group(1).strip() if sm else ''
    counters = {}; kind = None
    for pg in pdf.pages:
        words = pg.extract_words(keep_blank_chars=False, use_text_flow=False)
        lines, cur, ref = {}, -1, -99.0
        for wd in sorted(words, key=lambda d: d['top']):
            if wd['top'] - ref > 2.5:
                cur += 1; ref = wd['top']
            lines.setdefault(cur, []).append(wd)
        keys = sorted(lines)
        heads, pending = None, []
        for k in keys:
            ln = sorted(lines[k], key=lambda d: d['x0'])
            txt = ' '.join(d['text'] for d in ln)
            if heads is None:
                kk = kind_of(txt)
                if kk: kind = kk
                hs = [d for d in ln if d['text'] in HEAD]
                if len(hs) >= 6:
                    heads = [(d['text'], d['x1']) for d in hs]
                continue
            if txt.startswith('Datenquelle') or 'Seite' in txt and 'von' in txt: break
            x_first = heads[0][1]
            for d in ln:  # label glued to account number, e.g. '-06392'
                if re.fullmatch(r'-0\d{4}', d['text']): d['text'] = d['text'][1:]
            extra = []
            for d in ln:  # label glued to account number, e.g. '198905420' (KVLG 1989 + 05420)
                mm = re.fullmatch(r'(.+?)(0\d{4})', d['text'])
                if mm and len(d['text']) > 5 and x_first - 90 < d['x1'] <= x_first + 30 and ',' not in d['text'] and '.' not in mm.group(1)[-1:]:
                    extra.append(dict(d, text=mm.group(1), x1=d['x0'])); d['text'] = mm.group(2); d['x0'] = d['x1'] - 20
            ln = sorted(ln + extra, key=lambda d: d['x0'])
            nums = [d for d in ln if NUM.match(d['text']) and d['x1'] > x_first + 5 and not (re.fullmatch(r'0\d{4}', d['text']) and d['x0'] < x_first - 10)]
            konto = [d for d in ln if re.fullmatch(r'0\d{4}', d['text']) and d['x1'] <= x_first + 30 and d['x0'] < x_first - 10]
            labw = [d['text'] for d in ln if d not in nums and d not in konto and d['text'] not in ('Z€', 'I')]
            if not nums:
                # a total row printed without values (e.g. 'Ausgaben insgesamt' in 1. Quartal 2024) must not
                # be glued onto the next label
                if labw and ' '.join(labw) not in ('Ausgaben insgesamt', 'Einnahmen insgesamt'): pending.append(' '.join(labw))
                continue
            label = re.sub(r'\s+', ' ', ' '.join(pending + labw)).strip(); pending = []
            if not label: continue
            counters[kind] = counters.get(kind, 0) + 1
            for d in nums:
                col = min(heads, key=lambda h: abs(d['x1'] - h[1] - 20))[0]
                w.writerow([year, quarters, kind, counters[kind], konto[0]['text'] if konto else '', label, ('I' if konto and konto[0]['text'] in ('09861','09862','09863','09981','09982','09983','09984','09996') else 'Z€') if konto else '', col, num(d['text']), stand, os.path.basename(os.path.dirname(os.path.abspath(f))) + '/' + fn])
