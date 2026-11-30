"""Classify tested orders using all sessions for each shape in both packing studies."""
import csv
from collections import defaultdict
from pathlib import Path
import sys


here = Path(__file__).resolve().parent
shapes = defaultdict(list)
for study in ("crossover", "thin"):
    with (here.parent / study / "comparisons.csv").open() as stream:
        for row in csv.DictReader(stream):
            shapes[(int(row["n"]), row["pair"], int(row["m"]))].append(row)

writer = csv.writer(sys.stdout, lineterminator="\n")
writer.writerow(["rhs", "pair", "order", "sessions", "within_drift_limit",
                 "lowest_ratio", "highest_ratio", "direction"])
for (rhs, pair, order), rows in sorted(shapes.items()):
    contexts = {(r["callers"], "padded" in r["session"]) for r in rows}
    assert contexts == {(c, padded) for c in ("1", "2") for padded in (False, True)}
    assert len(rows) in (4, 8)
    ratios = [float(r["ratio"]) for r in rows]
    direction = "unresolved"
    if all(float(r["hi95"]) < 1 for r in rows):
        direction = "packed"
    elif all(float(r["lo95"]) > 1 for r in rows):
        direction = "unpacked"
    writer.writerow([rhs, pair, order, len(rows), sum(float(r["drift"]) <= 0.05 for r in rows),
                     f"{min(ratios):.6f}", f"{max(ratios):.6f}", direction])
