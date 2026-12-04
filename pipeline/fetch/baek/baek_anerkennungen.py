"""Parse Tabelle 9 'Anerkennung von Facharztbezeichnungen' from the BÄK Ärztestatistik PDFs
in .cache/raw/baek -> anerkennungen.csv (year,fach,value,source_url,page) and anerkennungen_all.csv
(every report/year, for revision checks). Needs pdftotext (poppler)."""
import csv, re, subprocess, pathlib

RAW = pathlib.Path(__file__).resolve().parents[3] / ".cache/raw/baek"
B = "https://www.bundesaerztekammer.de/fileadmin/user_upload/"
FILES = {  # local file -> (report year, URL)
    "aerztestatistik_2025.pdf": (2025, B + "BAEK/Ueber_uns/Statistik/AErztestatistik_2025.pdf"),
    "aerztestatistik_2024.pdf": (2024, B + "BAEK/Ueber_uns/Statistik/AErztestatistik_2024.pdf"),
    "aerztestatistik_2023.pdf": (2023, B + "BAEK/Ueber_uns/Statistik/AErztestatistik_2023_Update_Juni_2024.pdf"),
    "aerztestatistik_2022.pdf": (2022, B + "BAEK/Ueber_uns/Statistik/AErztestatistik_2022_09062023.pdf"),
    "aerztestatistik_2021.pdf": (2021, B + "BAEK/Ueber_uns/Statistik/2021/2021_Statistik.pdf"),
    "aerztestatistik_2020.pdf": (2020, B + "_old-files/downloads/pdf-Ordner/Statistik_2020/2020-Statistik.pdf"),
    "aerztestatistik_2019.pdf": (2019, B + "_old-files/downloads/pdf-Ordner/Statistik2019/WEBStatistik_2019_k.pdf"),
    "aerztestatistik_2018_abbtab.pdf": (2018, B + "_old-files/downloads/pdf-Ordner/Statistik2018/Stat18AbbTab.pdf"),
    "aerztestatistik_2017_abbtab.pdf": (2017, B + "_old-files/downloads/pdf-Ordner/Statistik2017/Stat17AbbTab.pdf"),
    "aerztestatistik_2016_abbtab.pdf": (2016, B + "_old-files/downloads/pdf-Ordner/Statistik2016/Stat16AbbTab.pdf"),
    "aerztestatistik_2015_abbtab.pdf": (2015, B + "_old-files/downloads/pdf-Ordner/Statistik2015/Stat15AbbTab.pdf"),
    "aerztestatistik_2014_abbtab.pdf": (2014, B + "_old-files/downloads/pdf-Ordner/Statistik2014/Stat14AbbTab.pdf"),
    "aerztestatistik_2013_abbtab.pdf": (2013, B + "_old-files/downloads/Stat13AbbTab.pdf"),
    "aerztestatistik_2012_abb.pdf": (2012, B + "_old-files/downloads/Stat12Abbildungsteil.pdf"),
    "aerztestatistik_2011_abb.pdf": (2011, B + "_old-files/downloads/Stat11Abbildungsteil1.pdf"),
    "aerztestatistik_2010_abb.pdf": (2010, B + "_old-files/specialdownloads/Stat10Abbildungsteil.pdf"),
    "aerztestatistik_2009_abb.pdf": (2009, B + "_old-files/downloads/Stat09Abbildungsteil.pdf"),
}
ROWS = {  # row label in the table -> fach
    "Allgemeinmedizin": "Allgemeinmedizin",
    "Innere und Allgemeinmedizin (Hausarzt)": "Innere und Allgemeinmedizin (Hausarzt)",
    "Innere Medizin": "Innere Medizin",
    "Insgesamt": "Insgesamt",
}
NUM = r"(\d{1,3}(?:[ .]\d{3})+|\d+)"

def num(s): return int(s.replace(".", "").replace(" ", ""))

def main():
    out = []
    for f, (rep, url) in FILES.items():
        txt = subprocess.run(["pdftotext", "-layout", str(RAW / f), "-"], capture_output=True, text=True).stdout
        intable, years, done = False, None, set()
        for pno, page in enumerate(txt.split("\f"), start=1):
            for line in page.splitlines():
                if re.search(r"Anerkennung von Facharztbezeichnungen", line) and not re.search(r"Abbildung|\.\.\.", line):
                    intable, years = True, None
                    continue
                if not intable:
                    continue
                ys = re.findall(r"\b(20\d\d|19\d\d)\b", line)
                if len(ys) >= 2 and re.fullmatch(r"[\s\d]+", line):
                    years = [int(y) for y in ys]
                    continue
                if years is None:
                    continue
                m = re.match(r"^\s*(\D+?)\s{2,}" + r"\s+".join([NUM] * (2 * len(years))) + r"\s*$", line)
                if not m:
                    continue
                label = m.group(1).strip()
                if label not in ROWS or label in done:
                    continue
                done.add(label)
                vals = [num(v) for v in m.groups()[1:]]
                for i, y in enumerate(years):
                    out.append(dict(report=rep, year=y, fach=ROWS[label], value=vals[2 * i], aerztinnen=vals[2 * i + 1],
                                    source_url=url, page=pno))
                if label == "Insgesamt":
                    intable = False
        missing = set(ROWS) - done
        if missing: print("missing", f, missing)

    with open(RAW / "anerkennungen_all.csv", "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(out[0])); w.writeheader(); w.writerows(out)
    # latest report per (year, fach)
    best = {}
    for r in out:
        k = (r["year"], r["fach"])
        if k not in best or r["report"] > best[k]["report"]:
            best[k] = r
    with open(RAW / "anerkennungen.csv", "w", newline="") as fh:
        w = csv.writer(fh); w.writerow(["year", "fach", "value", "aerztinnen", "report", "source_url", "page"])
        for k in sorted(best):
            r = best[k]; w.writerow([r["year"], r["fach"], r["value"], r["aerztinnen"], r["report"], r["source_url"], r["page"]])
    # revisions: same (year, fach) differing between reports
    for k in sorted(best):
        vs = {r["report"]: r["value"] for r in out if (r["year"], r["fach"]) == k}
        if len(set(vs.values())) > 1: print("revision", k, vs)


if __name__ == "__main__":
    main()
