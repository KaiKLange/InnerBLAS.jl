"""Summarize timings and within-round ratios from the interleaved check."""
import csv
import statistics
from collections import defaultdict
from pathlib import Path

root = Path(__file__).resolve().parent
fields = ("T", "flags", "m", "n", "k", "mode", "alpha")
data = defaultdict(dict)
with (root / "paired.tsv").open() as f:
    rows = list(csv.DictReader(f, delimiter="\t"))
assert len(rows) == 270
assert all(r["allocated"] == "false" for r in rows)
for r in rows:
    key = tuple(r[x] for x in fields)
    data[key, r["implementation"]][int(r["round"])] = float(r["seconds_min"])*1e9
summary = []
for key in sorted({k for k, implementation in data}):
    row = dict(zip(fields, key))
    for implementation in ("preblocks", "before", "after", "after_packed", "openblas"):
        values = data.get((key, implementation), {})
        if values:
            assert len(values) == 6
        row[f"{implementation}_ns"] = statistics.median(values.values()) if values else None
    for baseline in ("preblocks", "before"):
        ratios = [data[key, "after"][i]/data[key, baseline][i] for i in range(1,7)]
        row[f"after_{baseline}_paired_ratio"] = statistics.median(ratios)
        row[f"after_{baseline}_min"] = min(ratios)
        row[f"after_{baseline}_max"] = max(ratios)
    summary.append(row)
with (root / "paired_summary.tsv").open("w") as f:
    w = csv.DictWriter(f, fieldnames=list(summary[0]), delimiter="\t")
    w.writeheader()
    w.writerows(summary)
for row in summary:
    print(row)
