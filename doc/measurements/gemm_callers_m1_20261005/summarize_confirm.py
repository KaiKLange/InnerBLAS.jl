"""Summarize confirm.jl CSVs; ratios below one favor the candidate blocks.

Usage: python3 summarize_confirm.py confirm_a.csv confirm_b.csv > confirmation.csv
Ratios pair each candidate with the default in the same round. Their median
reduces the effect of changes in speed between rounds.
"""

import csv
import statistics
import sys
from collections import defaultdict
from pathlib import Path


def summarize(path):
    groups = defaultdict(dict)
    with open(path) as source:
        for row in csv.DictReader(line for line in source if not line.startswith("#")):
            key = (row["type"], int(row["n"]), int(row["callers"]),
                   int(row["A_KiB"]), int(row["nc"]))
            r = int(row["round"])
            if r in groups[key]:
                raise ValueError(f"{path}: duplicate round for {key}")
            wall = float(row["wall_s"])
            if wall <= 0:
                raise ValueError(f"{path}: invalid wall time for {key}")
            groups[key][r] = wall
    expected = {(t, n, c, a, nc) for t in ("Float64", "ComplexF64")
                for n in (1024, 2048) for c in (1, 4)
                for a, nc in ((384, 2048), (96, 256), (96, 512), (96, 1024), (192, 1024))}
    if set(groups) != expected or any(set(v) != set(range(1, 8)) for v in groups.values()):
        raise ValueError(f"{path}: incomplete confirmation grid")
    for key, times in sorted(groups.items()):
        typ, n, callers, a, nc = key
        baseline = groups[typ, n, callers, 384, 2048]
        ratio = statistics.median(times[r] / baseline[r] for r in times)
        wall = statistics.median(times.values())
        gf = (8 if typ == "ComplexF64" else 2) * 1024 * n * 1024 * callers / wall / 1e9
        yield (Path(path).stem, *key, f"{wall:.9f}", f"{gf:.3f}", f"{ratio:.4f}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit("Give at least one confirm.jl CSV file")
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(("run", "type", "n", "callers", "A_KiB", "nc",
                     "median_wall_s", "aggregate_GFs", "paired_time_over_default"))
    for path in sys.argv[1:]:
        writer.writerows(summarize(path))
