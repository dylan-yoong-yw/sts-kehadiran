"""Summarise line coverage from coverage/lcov.info (no lcov install needed).

Usage, from the repository root, after `flutter test --coverage`:

    python docs/testing/lcov_summary.py [coverage/lcov.info]

Prints line coverage for all of lib/, for the business logic
(lib/services + lib/models + lib/state, the NFR-06 target), per top-level
folder of lib/, per file, and lists lib/ files that no test loads (they
are missing from lcov.info, so their lines are not counted at all).
"""

import pathlib
import sys
from collections import defaultdict

BUSINESS = ("services", "models", "state")


def read_lcov(path):
    files = {}
    current = None
    for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        if line.startswith("SF:"):
            current = line[3:].replace("\\", "/")
            # Keep the path from lib/ on, whatever the absolute prefix.
            if "/lib/" in current:
                current = "lib/" + current.split("/lib/", 1)[1]
            files[current] = {}
        elif line.startswith("DA:") and current is not None:
            number, hits = line[3:].split(",")[:2]
            hits = int(hits)
            lines = files[current]
            lines[number] = max(lines.get(number, 0), hits)
        elif line == "end_of_record":
            current = None
    return {
        name: (len(lines), sum(1 for h in lines.values() if h > 0))
        for name, lines in files.items()
        if name.startswith("lib/")
    }


def pct(hit, found):
    return f"{100 * hit / found:5.1f}%" if found else "  n/a"


def folder_of(name):
    parts = name.split("/")
    return parts[1] if len(parts) > 2 else "(lib root)"


def main():
    lcov = sys.argv[1] if len(sys.argv) > 1 else "coverage/lcov.info"
    files = read_lcov(lcov)

    total_found = sum(f for f, _ in files.values())
    total_hit = sum(h for _, h in files.values())
    print(f"Overall lib/: {total_hit}/{total_found} lines = "
          f"{pct(total_hit, total_found).strip()}")

    bl = [v for k, v in files.items() if folder_of(k) in BUSINESS]
    bl_found = sum(f for f, _ in bl)
    bl_hit = sum(h for _, h in bl)
    print(f"Business logic (services+models+state): {bl_hit}/{bl_found} "
          f"lines = {pct(bl_hit, bl_found).strip()}")

    by_folder = defaultdict(lambda: [0, 0, 0])
    for name, (found, hit) in files.items():
        row = by_folder[folder_of(name)]
        row[0] += found
        row[1] += hit
        row[2] += 1
    print("\nPer folder:")
    print(f"  {'folder':<12} {'files':>5} {'hit':>6} {'found':>6} {'cover':>7}")
    for folder in sorted(by_folder):
        found, hit, count = by_folder[folder]
        print(f"  {folder:<12} {count:>5} {hit:>6} {found:>6} {pct(hit, found):>7}")

    print("\nPer file:")
    for name in sorted(files):
        found, hit = files[name]
        print(f"  {pct(hit, found):>7}  {hit:>4}/{found:<4} {name}")

    on_disk = sorted(
        p.as_posix() for p in pathlib.Path("lib").rglob("*.dart")
    )
    missing = [p for p in on_disk if p not in files]
    print(f"\nlib/ files not in lcov.info (never loaded by a test): "
          f"{len(missing)}")
    for name in missing:
        print(f"  {name}")


if __name__ == "__main__":
    main()
