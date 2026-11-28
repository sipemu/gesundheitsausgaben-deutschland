"""BMG, soziale Pflegeversicherung: Leistungsempfänger und Anträge rund um das Pflegestärkungsgesetz II (2017)
as tidy CSVs (for pipeline/build_care_reform.sql).

Run from the gkv raw folder's scripts/ (like the other scripts here) or pass the gkv raw folder:
    python3 scripts/spv_empfaenger_to_long.py [<raw>/gkv]

In (spv/ and spv/reform/, see NOTES.md section 5a):
  spv/reform/Leistungsarten_2016.pdf, Leistungsarten-und-Pflegegraden_2017.pdf,
  Leistungsempfaenger-nach-Leistungsarten-und-Pflegegraden.pdf (= 2018)   Jahresdurchschnitt, Leistungsart x Stufe/Grad
  spv/reform/04-Leistungsempfaenger-der-sozialen-PV-nach-Pflegestufen-und-Pflegegraden-bis-2025.xlsx  Jahresende
  spv/reform/05-Leistungsempfaenger-der-sozialen-PV-nach-Altersgruppen-bis-2025.xlsx                Jahresende, Alter
  spv/reform/01-Erledigung-der-Antraege-auf-Feststellung-der-Pflegebeduerftigkeit-SPV-2025.xlsx       Anträge
Out (top level of the gkv raw folder):
  spv_empfaenger_leistungsart.csv  year, leistungsart, klasse, recipients, source_file
       klasse: 2016 '0','I','I+','II','II+','III','H' (I+ / II+ = "erhöhter Betrag", i.e. with erheblich
       eingeschränkter Alltagskompetenz; H = Härtefälle); 2017/2018 'PG1' … 'PG5'
  spv_empfaenger_jahresende.csv    year, setting (ambulant|stationaer|behinderteneinrichtung), klasse, recipients,
                                   ueberleitung (true = "darunter Überleitungsfälle"), source_file
  spv_empfaenger_alter.csv         year, age_group, age_from, age_to, recipients, source_file
  spv_antraege.csv                 year, gestellt, erledigt, bewilligt, abgelehnt, sonstig, bewilligungsquote, source_file
Checks: the Stufen/Grade of each Jahresdurchschnitt row add up to the published "Insgesamt" (rounding ±2).
"""
import csv, os, re, subprocess, sys
import openpyxl

RAW = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = os.path.join(RAW, 'spv', 'reform')


def num(v):
    if v is None: return None
    if isinstance(v, (int, float)): return v
    s = str(v).strip().replace(' ', '').replace(' ', '')
    if s in ('', '-', '–'): return None
    return float(s.replace('.', '').replace(',', '.')) if re.fullmatch(r'[\d.,]+', s) else None


def year_of(v):
    m = re.match(r'\s*(\d{4})', str(v)) if v is not None else None
    return int(m.group(1)) if m else None


# ---- Jahresdurchschnitt by Leistungsart x Stufe / Grad (PDF, pdftotext -layout)
ROWS = {'Pflegesachleistung': 'Pflegesachleistung', 'Pflegegeld': 'Pflegegeld',
        'Kombination von Pflegegeld und Pflegesachleistung': 'Kombinationsleistung',
        'Tages- und Nachtpflege': 'Tages- und Nachtpflege',
        'Häusliche Pflege bei Verhinderung der Pflegeperson': 'Verhinderungspflege',
        'Stundenweise Verhinderungspflege': 'Verhinderungspflege stundenweise',
        'Kurzzeitpflege': 'Kurzzeitpflege', 'Vollstationäre Pflege': 'Vollstationäre Pflege',
        'Vollstationäre Pflege in Behindertenheimen': 'Pflege in Behindertenheimen'}
PDFS = [(2016, 'Leistungsarten_2016.pdf', ['0', 'I', 'I+', 'II', 'II+', 'III', 'H']),
        (2017, 'Leistungsarten-und-Pflegegraden_2017.pdf', ['PG1', 'PG2', 'PG3', 'PG4', 'PG5']),
        (2018, 'Leistungsempfaenger-nach-Leistungsarten-und-Pflegegraden.pdf', ['PG1', 'PG2', 'PG3', 'PG4', 'PG5'])]
out = []
for year, fn, cls in PDFS:
    txt = subprocess.run(['pdftotext', '-layout', os.path.join(R, fn), '-'], capture_output=True, text=True, check=True).stdout
    assert f'Jahresdurchschnitt {year}' in txt, fn
    seen = set()
    for line in txt.splitlines():
        if 'Struktur der errechneten' in line: break          # only the first block (counts, not %)
        m = re.match(r'\s*(.+?)\s{2,}([\d.,\s]+)$', line)
        if not m or m.group(1).strip() not in ROWS: continue
        la = ROWS[m.group(1).strip()]
        vals = [num(x) for x in m.group(2).split()]
        total, parts = vals[-1], vals[:-1]
        # empty cells (Pflegegrad 1 in ambulant rows) are blank: right-align onto the classes
        parts = [0.0] * (len(cls) - len(parts)) + parts
        assert len(parts) == len(cls), (fn, la, vals)
        assert abs(sum(parts) - total) <= 2, (fn, la, sum(parts), total)
        for k, v in zip(cls, parts):
            out.append([year, la, k, int(v), 'spv/reform/' + fn])
        seen.add(la)
    assert len(seen) >= 8, (fn, seen)
with open(os.path.join(RAW, 'spv_empfaenger_leistungsart.csv'), 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['year', 'leistungsart', 'klasse', 'recipients', 'source_file']); w.writerows(out)

# ---- Jahresende by Pflegestufe (bis 2016) / Pflegegrad (ab 2017), incl. "darunter Überleitungsfälle"
fn = '04-Leistungsempfaenger-der-sozialen-PV-nach-Pflegestufen-und-Pflegegraden-bis-2025.xlsx'
wb = openpyxl.load_workbook(os.path.join(R, fn), data_only=True)
out = []
for ws in wb.worksheets:
    rows = [r for r in ws.iter_rows(values_only=True)]
    grade = 'Pflegegrad' in ws.title
    settings = ['ambulant'] * 6 + ['stationaer'] * 6 + ['behinderteneinrichtung'] * 6 if grade else ['ambulant'] * 4 + ['stationaer'] * 4
    cls = (['PG1', 'PG2', 'PG3', 'PG4', 'PG5', 'zusammen'] * 3) if grade else (['I', 'II', 'III', 'zusammen'] * 2)
    ueb = False
    for r in rows:
        if isinstance(r[0], str) and 'Überleitungsfälle' in r[0]: ueb = True
        y = year_of(r[0])
        if not y or y < 1995: continue
        for j, (s, k) in enumerate(zip(settings, cls)):
            v = num(r[j + 1])
            if v is not None:
                out.append([y, s, k, int(v), ueb, 'spv/reform/' + fn])
with open(os.path.join(RAW, 'spv_empfaenger_jahresende.csv'), 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['year', 'setting', 'klasse', 'recipients', 'ueberleitung', 'source_file']); w.writerows(out)

# ---- Jahresende by age group
fn = '05-Leistungsempfaenger-der-sozialen-PV-nach-Altersgruppen-bis-2025.xlsx'
ws = openpyxl.load_workbook(os.path.join(R, fn), data_only=True).worksheets[0]
rows = list(ws.iter_rows(values_only=True))
hi = next(i for i, r in enumerate(rows) if r[0] == 'Jahr')
hdr = rows[hi]
ages = []
for j, h in enumerate(hdr[1:9], start=1):
    nums = [int(x) for x in re.findall(r'\d+', h)]
    a0 = 0 if h.startswith('bis') else nums[0]
    a1 = nums[0] - 1 if h.startswith('bis') else (nums[1] - 1 if len(nums) > 1 else None)
    ages.append((j, h, a0, a1))
out = []
for r in rows[hi + 1:]:
    y = year_of(r[0])
    if not y: continue
    for j, h, a0, a1 in ages:
        v = num(r[j])
        if v is not None: out.append([y, h, a0, a1, int(v), 'spv/reform/' + fn])
with open(os.path.join(RAW, 'spv_empfaenger_alter.csv'), 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['year', 'age_group', 'age_from', 'age_to', 'recipients', 'source_file']); w.writerows(out)

# ---- Anträge auf Feststellung der Pflegebedürftigkeit
fn = '01-Erledigung-der-Antraege-auf-Feststellung-der-Pflegebeduerftigkeit-SPV-2025.xlsx'
ws = openpyxl.load_workbook(os.path.join(R, fn), data_only=True).worksheets[0]
out = []
for r in ws.iter_rows(values_only=True):
    y = year_of(r[0]) if isinstance(r[0], int) else None
    if not y: continue
    clean = lambda v: v if isinstance(v, (int, float)) else (num(re.sub(r'^\*\)', '', str(v)).strip()) if v is not None else None)
    out.append([y, clean(r[2]), clean(r[3]), clean(r[4]), clean(r[5]), clean(r[6]), clean(r[8]), 'spv/reform/' + fn])
with open(os.path.join(RAW, 'spv_antraege.csv'), 'w', newline='') as fh:
    w = csv.writer(fh); w.writerow(['year', 'gestellt', 'erledigt', 'bewilligt', 'abgelehnt', 'sonstig', 'bewilligungsquote', 'source_file']); w.writerows(out)
print('ok')
