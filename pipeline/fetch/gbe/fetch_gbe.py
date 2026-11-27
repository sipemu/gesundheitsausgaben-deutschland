#!/usr/bin/env python3
"""Fetch the GBE-Bund table "Gesundheitsausgaben, preisbereinigt" (Destatis, Gesundheitsausgabenrechnung)
with every value selected, and write it flat.

    python3 fetch_gbe.py [OUTDIR]      (default: the directory of this script)

Writes  gbe-1037.csv       the CSV download of www.gbe-bund.de exactly as served (ISO-8859-1, ';')
        gbe-1037.tidy.csv  the same numbers flat (UTF-8): line, depth, label, measure, year, value
                           (value as printed: '.' thousands separator, ',' decimal, '-' = no value)

GBE tables are OLAP views: the default view shows only the top rows and 13 of 33 years. The script
opens a guest session (p_aid), posts the value selection with every checkbox ticked
(!isgbe.indikatoren_set_dim_values), then downloads the CSV of the resulting view (p_version=2,
p_ansnr of the table). See NOTES.md.
"""
import csv, io, os, re, sys, urllib.parse, urllib.request, http.cookiejar

B = 'https://www.gbe-bund.de/gbe/'
IND, ANS = '1037', '41018670'
THEMA = 'p_thema_id=32686&p_thema_id2=19200&p_thema_id3=19300&p_thema_id4=19310'

def main(out):
    op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    op.addheaders = [('User-Agent', 'Mozilla/5.0')]
    get = lambda u, data=None: op.open(u, data, timeout=120).read()
    aid = re.search(rb'p_aid=(\d+)', get(B + 'isgbe.startseite?p_uid=gast&p_sprache=D')).group(1).decode()
    q = f'p_uid=gast&p_aid={aid}&p_sprache=D&p_indnr={IND}&p_ansnr={ANS}&p_version=1&{THEMA}'
    get(B + f'isgbe.information?p_uid=gast&p_aid={aid}&p_sprache=D&{THEMA}')
    sel = get(B + 'pkg_olap_tables.prc_generate_selection?' + q + '&p_workspace=IS15_i').decode('utf-8', 'replace')
    form = re.findall(r'<input type="hidden" name="([^"]+)" value="([^"]*)"', sel)
    form += [(d + '_values', v) for d, v in re.findall(r'name="(D\.\d+)_values" value="(\d+)"', sel)]
    form.append(('_aktion', '1'))  # selected values including their parents
    get(B + '!isgbe.indikatoren_set_dim_values', urllib.parse.urlencode(form).encode())
    raw = get(B + f'/pkg_olap_to_csv.prc_download_csv?p_uid=gast&p_aid={aid}&p_ansnr={ANS}&p_sprache=D'
              f'&p_indnr={IND}&p_version=2&p_indsp=0&p_standort=i')
    open(os.path.join(out, 'gbe-1037.csv'), 'wb').write(raw)
    rows = list(csv.reader(io.StringIO(raw.decode('latin-1').replace('\r\n', '\n').replace('\r', '\n')), delimiter=';'))
    head = next(i for i, r in enumerate(rows) if len(r) > 3 and r[0] == '' and r[1] == '' and r[2].isdigit())
    years = rows[head][2:]
    tidy, label, depth = [], None, None
    for i, r in enumerate(rows[head + 1:], start=head + 2):
        if len(r) < 3 or not r[1]:
            if label is not None and (not r or not r[0].strip()):
                break  # end of the table (blank line before the footnotes)
            continue
        if r[0].strip():
            label, depth = r[0].strip(), (len(r[0]) - len(r[0].lstrip(' '))) // 2
        for y, v in zip(years, r[2:]):
            if y.strip():
                tidy.append((i, depth, label, r[1], y, v))
    with open(os.path.join(out, 'gbe-1037.tidy.csv'), 'w', newline='', encoding='utf-8') as f:
        w = csv.writer(f)
        w.writerow(['line', 'depth', 'label', 'measure', 'year', 'value'])
        w.writerows(tidy)
    print(f'gbe-1037: {len(raw)} bytes, {len(tidy)} values, {len(set(t[2] for t in tidy))} rows, years {min(years[:-1] or years)}..{max(years)}')

if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__)))
