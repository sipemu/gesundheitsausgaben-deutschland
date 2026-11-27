"""Flatten BMG 'Finanzentwicklung der sozialen Pflegeversicherung' xlsx (annual Ist-Ergebnisse, Mrd EUR,
one sheet per year range) into long CSV: year, item, parent, value_mrd_eur."""
import csv, os, openpyxl
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
f = os.path.join(HERE, 'spv', '03-Finanzentwicklung-der-sozialen-Pflegeversicherung__2025.xlsx')
wb = openpyxl.load_workbook(f, data_only=True)
fh = open(os.path.join(HERE, 'spv_finanzentwicklung_jahre.csv'), 'w', newline=''); w = csv.writer(fh)
w.writerow(['year', 'section', 'item', 'is_davon', 'value', 'unit', 'source_file'])
for ws in wb.worksheets:
    rows = list(ws.iter_rows(values_only=True))
    hi = next(i for i, r in enumerate(rows) if sum(isinstance(v, int) and 1990 < v < 2100 for v in r) >= 3)
    years = {j: v for j, v in enumerate(rows[hi]) if isinstance(v, int)}
    section = ''
    for r in rows[hi + 1:]:
        lab = r[0]
        if not isinstance(lab, str) or not lab.strip(): continue
        if lab.strip() in ('Einnahmen', 'Ausgaben', 'Liquidität'): section = lab.strip(); continue
        if lab.strip() == 'davon' or lab.strip().startswith(('1)', '2)', '*', 'Quelle')): continue
        item = ' '.join(lab.split())
        unit = 'monatsausgaben' if item.startswith('in Monatsausgaben') else 'mrd_eur'
        for j, y in years.items():
            v = r[j] if j < len(r) else None
            if isinstance(v, (int, float)):
                w.writerow([y, section, item, lab.startswith('     '), v, unit, 'spv/' + os.path.basename(f)])
            elif isinstance(v, str) and v.strip().strip('-') == '' and v.strip():
                pass  # '---' = not applicable
            elif isinstance(v, str) and v.strip().startswith('+'):
                w.writerow([y, section, item, lab.startswith('     '), float(v.strip().replace(',', '.')), unit, 'spv/' + os.path.basename(f)])
fh.close()
