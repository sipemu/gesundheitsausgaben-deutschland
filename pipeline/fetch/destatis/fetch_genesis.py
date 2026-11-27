#!/usr/bin/env python3
"""Fetch GENESIS-Online tables as flat CSV (ffcsv) via the public web-frontend API.

Why not genesisWS/rest/2020 with GAST? Since 2026 the official webservice requires a
registered account/token for data/* and metadata/* (GAST only gets find/find and
helloworld -> Code 15 "nicht berechtigt"). The web frontend at
https://genesis.destatis.de/datenbank/online/ calls an anonymous JSON API at
https://genesis.destatis.de/genesis/api/rest/ which we use here:

  GET  /api/rest/tables/{code}/structure            -> table structure incl. initialState
  POST /api/rest/tables/{code}/download/ffcsv/de    -> ZIP with {code}_de_flat.csv
       body = initialState (JSON), browser-like headers (Origin/Referer/User-Agent)
       are required, otherwise the WAF answers 405.

Usage: fetch_genesis.py CODE [CODE ...]   (sequential, 1.5 s apart)
Optional per-call year filter: CODE:FROM-TO  (restricts the JAHR/STAG time variable)
"""
import io, json, sys, time, urllib.request, zipfile, pathlib, copy

BASE = "https://genesis.destatis.de/genesis/api/rest"
OUT = pathlib.Path(__file__).resolve().parent
HDRS = {
    "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) gesundheit-dashboard research fetch",
    "Origin": "https://genesis.destatis.de",
    "Accept": "*/*",
}


def req(url, body=None, referer=None, timeout=300):
    h = dict(HDRS)
    if referer:
        h["Referer"] = referer
    data = None
    if body is not None:
        data = json.dumps(body).encode()
        h["Content-Type"] = "application/json"
    r = urllib.request.Request(url, data=data, headers=h, method="POST" if data else "GET")
    with urllib.request.urlopen(r, timeout=timeout) as resp:
        return resp.read(), dict(resp.headers)


def build_body(st, code="", yr=""):
    """initialState from /structure, widened so every variable block selects ALL values."""
    init = copy.deepcopy(st["initialState"])
    for bid, blk in init["variableBlocks"].items():
        var = blk["mainVariable"]
        allv = st["variables"].get(var, {}).get("variableValues", [])
        sel = [a["attribute"] for a in blk["mainAttributes"]]
        if yr and st["variables"].get(var, {}).get("variableType", "").startswith("TIME"):
            lo, hi = yr.split("-")
            allv = [v for v in allv if lo <= v[:4] <= hi]
        if allv and set(sel) != set(allv):
            print(f"  {code}: block {bid} {var}: initialState selects {len(sel)} of {len(allv)} -> selecting all")
            tmpl = blk["mainAttributes"][0] if blk["mainAttributes"] else {
                "childVariable": None, "childAttributes": [], "isHidden": False, "isDocumentary": False}
            blk["mainAttributes"] = [dict(tmpl, attribute=v, childAttributes=[]) for v in allv]
    init["displayOption"]["showQualityInCells"] = True
    return init


def fetch(spec):
    code, _, yr = spec.partition(":")
    ref = f"https://genesis.destatis.de/datenbank/online/table/{code}"
    raw, _ = req(f"{BASE}/tables/{code}/structure", referer=ref)
    (OUT / f"{code}.structure.json").write_bytes(raw)
    st = json.loads(raw)
    init = build_body(st, code, yr)
    (OUT / f"{code}{'_'+yr if yr else ''}.request.json").write_text(json.dumps(init, ensure_ascii=False))
    body, hdr = req(f"{BASE}/tables/{code}/download/ffcsv/de", body=init, referer=ref)
    suffix = f"_{yr}" if yr else ""
    zpath = OUT / f"{code}{suffix}.ffcsv.zip"
    zpath.write_bytes(body)
    zf = zipfile.ZipFile(io.BytesIO(body))
    for n in zf.namelist():
        (OUT / f"{code}{suffix}.csv").write_bytes(zf.read(n))
    tv = {k: len(v.get("variableValues", [])) for k, v in st["variables"].items()}
    print(f"OK {code}{suffix}: zip {len(body)} B, csv {zf.infolist()[0].file_size} B, vars {tv}, "
          f"transposed={hdr.get('was-automatically-transposed')}, lastChange={st['table'].get('lastChange')}")


if __name__ == "__main__":
    if sys.argv[1:2] == ["--bodies"]:  # regenerate *.request.json from saved *.structure.json
        for f in sorted(OUT.glob("*.structure.json")):
            c = f.name.split(".")[0]
            (OUT / f"{c}.request.json").write_text(json.dumps(build_body(json.loads(f.read_text()), c), ensure_ascii=False))
        sys.exit()
    for i, c in enumerate(sys.argv[1:]):
        if i:
            time.sleep(1.5)
        try:
            fetch(c)
        except Exception as e:  # keep going, report
            print(f"FAIL {c}: {e!r}")
