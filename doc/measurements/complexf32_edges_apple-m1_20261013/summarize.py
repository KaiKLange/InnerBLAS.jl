"""Summarize the three passes per case in each fresh-process sweep."""
import csv
from collections import defaultdict
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
runs = []
for name in ("sweep.tsv", "reverse.tsv"):
    groups = defaultdict(list)
    with (root / name).open() as source:
        for row in csv.reader(source, delimiter="\t"):
            key = tuple(row[:3] if row[0] == "tile" else row[:5])
            groups[key].append(float(row[-1]))
    assert len(groups) == 82
    assert all(len(values) == 3 for values in groups.values())
    runs.append(groups)
assert runs[0].keys() == runs[1].keys()
with (root / "summary.tsv").open("w") as target:
    writer = csv.writer(target, delimiter="\t", lineterminator="\n")
    writer.writerow(("kind", "tile", "shape", "median_ratio_forward", "median_ratio_reverse"))
    for key in runs[0]:
        writer.writerow((key[0], key[1], ",".join(key[2:]),
                         median(runs[0][key]), median(runs[1][key])))
