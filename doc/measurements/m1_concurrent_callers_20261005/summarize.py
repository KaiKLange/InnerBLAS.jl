"""Summarize runs of concurrent.jl.

For each operation, type, vector size, number of callers and variant: the
median over the rounds of the mean time per call over the callers; the
useful-byte rate per caller and for all callers together (two vectors read for
dot, two read and one written for axpy!); the time of InnerBLAS divided by
that of the library (above 1 favors the library); and the time per call
relative to one caller of the same variant, which shows how much the callers
slow each other.

Usage: python3 summarize.py run.csv [run2.csv ...]
"""

import csv
import statistics
import sys
from collections import defaultdict


def load(paths):
    groups = defaultdict(list)
    for path in paths:
        with open(path) as source:
            rows = csv.DictReader(line for line in source if not line.startswith("#"))
            for row in rows:
                key = (row["op"], row["type"], int(row["vector_bytes"]),
                       int(row["callers"]), row["variant"])
                groups[key].append(float(row["mean_ns"]))
    return {key: statistics.median(values) for key, values in groups.items()}


def main(paths):
    medians = load(paths)
    library = next(k[4] for k in medians if k[4] != "innerblas")
    print("op,type,vector_bytes,callers,variant,median_ns,GBs_per_caller,GBs_total,"
          "innerblas_over_library,slowdown_vs_1_caller")
    for key in sorted(medians):
        op, typ, nbytes, callers, variant = key
        ns = medians[key]
        useful = (2 if op == "dot" else 3) * nbytes
        rate = useful / ns
        ratio = medians[(op, typ, nbytes, callers, "innerblas")] / \
            medians[(op, typ, nbytes, callers, library)]
        slowdown = ns / medians[(op, typ, nbytes, 1, variant)]
        print(f"{op},{typ},{nbytes},{callers},{variant},{ns:.1f},{rate:.1f},"
              f"{rate * callers:.1f},{ratio:.2f},{slowdown:.2f}")


if __name__ == "__main__":
    main(sys.argv[1:])
