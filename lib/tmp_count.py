import json, pathlib
from collections import defaultdict
from urllib.parse import unquote

suites, tests = {}, {}
counts = defaultdict(lambda: [0, 0, 0, 0])  # unit, widget, other, failed
skipped = 0

with open("test_report.json", encoding="utf-8") as f:
    for line in f:
        if not line.strip():
            continue
        e = json.loads(line)
        t = e.get("type")
        if t == "suite":
            suites[e["suite"]["id"]] = pathlib.Path(e["suite"]["path"]).name
        elif t == "testStart":
            tests[e["test"]["id"]] = e["test"]
        elif t == "testDone" and not e.get("hidden"):
            if e.get("skipped"):
                skipped += 1
                continue
            info = tests.get(e["testID"], {})
            fname = suites.get(info.get("suiteID"), "unknown")
            url = info.get("root_url") or info.get("url") or ""
            lineno = info.get("root_line") or info.get("line") or 0
            kind = 2
            if url.startswith("file:///") and lineno:
                raw = unquote(url[8:])
                p = pathlib.Path(raw) if pathlib.Path(raw).exists() else pathlib.Path("/" + raw)
                if p.exists():
                    src = p.read_text(encoding="utf-8", errors="ignore").splitlines()
                    if 0 < lineno <= len(src):
                        ln = src[lineno - 1]
                        if "testWidgets" in ln:
                            kind = 1
                        elif "test(" in ln:
                            kind = 0
            counts[fname][kind] += 1
            if e.get("result") != "success":
                counts[fname][3] += 1

tot = [sum(v[i] for v in counts.values()) for i in range(4)]
print(f"Files: {len(counts)} | Unit: {tot[0]} | Widget: {tot[1]} | Other: {tot[2]} | Failed: {tot[3]} | Skipped: {skipped} | Total: {tot[0]+tot[1]+tot[2]}")
for fn in sorted(counts):
    u, w, o, fail = counts[fn]
    print(f"{fn}: {u+w+o} (unit={u}, widget={w}, other={o}, fail={fail})")