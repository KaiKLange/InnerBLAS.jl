"""Summarize the two paired M1 runs; use only the Python standard library.

Run from the repository root:
    python3 doc/measurements/level1_accelerate_m1_20261004/summarize.py \
        > doc/measurements/level1_accelerate_m1_20261004/summary.csv
"""

import csv
from collections import defaultdict
from pathlib import Path
from statistics import median
import sys


DIRECTORY = Path(__file__).resolve().parent
RUNS = ("run_a.csv", "run_b.csv")


def read_run(path):
    groups = defaultdict(list)
    with path.open(newline="") as stream:
        rows = csv.DictReader(line for line in stream if not line.startswith("#"))
        for row in rows:
            assert int(row["allocated_bytes"]) == 0, row
            key = (
                row["op"],
                row["type"],
                int(row["n"]),
                int(row["vector_bytes"]),
                row["variant"],
            )
            groups[key].append((int(row["pass"]), float(row["ns_per_call"])))
    for key, values in groups.items():
        assert sorted(p for p, _ in values) == list(range(1, 8)), (path, key)
    return {key: median(ns for _, ns in values) for key, values in groups.items()}


def main():
    a, b = (read_run(DIRECTORY / name) for name in RUNS)
    assert a.keys() == b.keys(), "The two runs contain different cases"
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(
        ("op", "type", "n", "vector_bytes", "variant", "run_a_ns",
         "run_b_ns", "combined_ns", "run_drift_pct")
    )
    for key in sorted(a):
        center = median((a[key], b[key]))
        drift = 100 * abs(a[key] - b[key]) / center
        writer.writerow((*key, f"{a[key]:.3f}", f"{b[key]:.3f}",
                         f"{center:.3f}", f"{drift:.1f}"))


if __name__ == "__main__":
    main()
