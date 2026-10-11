"""Summarize the fixed before/after runs; execute with Python 3 from any directory."""
import csv
import json
import math
import pathlib
import statistics
import sys
from collections import defaultdict

ROOT = pathlib.Path(__file__).resolve().parent
PREFIX = sys.argv[1] if len(sys.argv) > 1 else ""
records = defaultdict(list)
checks = defaultdict(lambda: [0, 0, 0])
for revision in ("before", "after"):
    for run in (1, 2):
        with (ROOT / f"{PREFIX}{revision}_{run}.tsv").open() as f:
            for row in csv.DictReader(f, delimiter="\t"):
                key = tuple(row[x] for x in ("T", "kernel", "flags", "m", "n", "k", "mode"))
                records[revision, key].append((run, float(row["seconds_min"])))
                checks[revision][0] += 1
                checks[revision][1] += row["check_passed"] != "true"
                checks[revision][2] += row["allocated"] != "false"

def gm(values):
    return math.exp(statistics.mean(map(math.log, values)))

keys = sorted(key for revision, key in records if revision == "before")
table = []
for key in keys:
    before = statistics.median(x[1] for x in records["before", key])
    after = statistics.median(x[1] for x in records["after", key])
    ratios = []
    for run in (1, 2):
        a = statistics.median(x[1] for x in records["after", key] if x[0] == run)
        b = statistics.median(x[1] for x in records["before", key] if x[0] == run)
        ratios.append(a / b)
    table.append(dict(zip(("T", "kernel", "flags", "m", "n", "k", "mode"), key),
                      before_ns=before*1e9, after_ns=after*1e9, ratio=after/before,
                      pass1_ratio=ratios[0], pass2_ratio=ratios[1]))

groups = defaultdict(list)
for row in table:
    groups[row["kernel"], row["T"], row["flags"], row["mode"]].append(row["ratio"])

with (ROOT / f"{PREFIX}ratios.tsv").open("w") as f:
    writer = csv.DictWriter(f, fieldnames=list(table[0]), delimiter="\t")
    writer.writeheader()
    writer.writerows(table)

lines = ["# M1 timing summary", "", "Ratios are after/before; below 1 is faster.", "",
         "| Kernel | Type | Flags | Mode | Cases | Geometric mean | Min | Max |",
         "|---|---|---|---|---:|---:|---:|---:|"]
for key, values in sorted(groups.items()):
    lines.append("| " + " | ".join(key) + f" | {len(values)} | {gm(values):.3f} | {min(values):.3f} | {max(values):.3f} |")
lines += ["", "## Largest repeatable regressions", "",
          "Both pass ratios exceed 1.10. This filter does not establish statistical significance.", "",
          "| Kernel | Type | Flags | m,n,k | Mode | Before ns | After ns | Ratio | Pass 1 | Pass 2 |",
          "|---|---|---|---|---|---:|---:|---:|---:|---:|"]
worst = sorted((r for r in table if r["mode"] != "openblas" and
                min(r["pass1_ratio"],r["pass2_ratio"]) > 1.10), key=lambda r:r["ratio"], reverse=True)
for r in worst[:30]:
    lines.append(f'| {r["kernel"]} | {r["T"]} | {r["flags"]} | {r["m"]},{r["n"]},{r["k"]} | {r["mode"]} | {r["before_ns"]:.1f} | {r["after_ns"]:.1f} | {r["ratio"]:.3f} | {r["pass1_ratio"]:.3f} | {r["pass2_ratio"]:.3f} |')
(ROOT / f"{PREFIX}tables.md").write_text("\n".join(lines)+"\n")
print(json.dumps({"checks":checks,"rows":len(table),"repeatable_regressions":len(worst),
                  "openblas_control_gmean":gm(r["ratio"] for r in table if r["mode"]=="openblas")}, indent=2))
print("Top regressions:")
for r in worst[:12]:
    print(r)
