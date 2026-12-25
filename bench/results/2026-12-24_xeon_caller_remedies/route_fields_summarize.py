#!/usr/bin/env python3
"""Compare the guard measurements of the fields `triangle_orders` and
`a_copy` of `BySize` between two trees.

    python3 route_fields_summarize.py DIR BEFORE AFTER [PREFIX [CELLS]]

DIR holds the files of `route_fields_run.sh`; BEFORE and AFTER are the
labels of the two trees in the file names. The time of a cell (kernel,
type, case, variant, callers) in a process is the least `slowest_min_us`
over its passes, and its time in a tree the least over the processes. The
output lists, by variant and caller count, the geometric mean and the range
of the ratio after / before with the cells above 1.03, above 1.02 and below
0.97, and the geometric mean of the ratio of the medians of the processes
with the cells above 1.02 by it; then every cell above 1.02 by the least
or by the median with its time in each process of both trees, the cells
whose digest or workspace differs, and the image size, the load time and
the first-call times of both trees by element type. With
PREFIX, the files are `PREFIX_LABEL_p<process>.csv` in place of
`route_fields_guard_LABEL_p<process>.csv` and the first calls are left out.
With CELLS, a regular expression, the cells whose name matches it are
listed with their times in each process as well.
"""
import csv
import glob
import math
import os
import re
import statistics
import sys
from collections import defaultdict


def read_guard(directory, prefix, label):
    per, facts = defaultdict(dict), defaultdict(set)
    paths = sorted(glob.glob(os.path.join(directory, f"{prefix}_{label}_p[0-9]*.csv")))
    for path in paths:
        process = int(path.rsplit("_p", 1)[1].split(".")[0])
        with open(path, newline="") as handle:
            for row in csv.DictReader(handle):
                key = (row["kernel"], row["type"], row["case"], row["variant"], int(row["callers"]))
                time = float(row["slowest_min_us"])
                per[key][process] = min(per[key].get(process, math.inf), time)
                facts[key].add((row["digest"], row["workspace"]))
    best = {key: min(times.values()) for key, times in per.items()}
    return best, facts, per, len(paths)


def read_first_call(directory, label):
    values = defaultdict(list)
    path = os.path.join(directory, f"route_fields_first_call_{label}.csv")
    with open(path, newline="") as handle:
        for _, element, quantity, value in csv.reader(handle):
            values[(element, quantity)].append(float(value))
    return values


def geometric_mean(values):
    values = list(values)
    return math.exp(sum(map(math.log, values)) / len(values))


def processes(per):
    return " ".join(f"{per[p]:.3f}" for p in sorted(per))


def main(args):
    directory, before, after = args[:3]
    prefix = args[3] if len(args) > 3 else "route_fields_guard"
    cells = re.compile(args[4]) if len(args) > 4 else None
    old, old_facts, old_per, old_processes = read_guard(directory, prefix, before)
    new, new_facts, new_per, new_processes = read_guard(directory, prefix, after)
    keys = sorted(set(old) & set(new))
    print(f"{before}: {len(old)} cells, {old_processes} processes; "
          f"{after}: {len(new)} cells, {new_processes} processes; compared: {len(keys)}")
    different = [k for k in keys
                 if len(old_facts[k]) != 1 or len(new_facts[k]) != 1 or old_facts[k] != new_facts[k]]
    print(f"cells with another digest or workspace: {len(different)}")
    for k in different:
        print("  ", *k, sorted(old_facts[k]), sorted(new_facts[k]))
    median = {k: statistics.median(new_per[k].values()) / statistics.median(old_per[k].values())
              for k in keys}
    groups, medians = defaultdict(list), defaultdict(list)
    for k in keys:
        groups[(k[3], k[4])].append(new[k] / old[k])
        medians[(k[3], k[4])].append(median[k])
    print("\n| variant | callers | cells | geometric mean | least | largest | above 1.03 | "
          "above 1.02 | below 0.97 | geometric mean of the medians | above 1.02 by the median |")
    print("|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|")
    for (variant, callers), ratios in sorted(groups.items()):
        by_median = medians[(variant, callers)]
        print(f"| {variant} | {callers} | {len(ratios)} | {geometric_mean(ratios):.3f} | "
              f"{min(ratios):.3f} | {max(ratios):.3f} | {sum(r > 1.03 for r in ratios)} | "
              f"{sum(r > 1.02 for r in ratios)} | {sum(r < 0.97 for r in ratios)} | "
              f"{geometric_mean(by_median):.3f} | {sum(r > 1.02 for r in by_median)} |")

    def show(k):
        print(f"  {new[k] / old[k]:.3f}  {old[k]:10.3f}  {new[k]:10.3f}  ", *k,
              f" median {median[k]:.3f}")
        print(f"      {before}: {processes(old_per[k])}")
        print(f"      {after}: {processes(new_per[k])}")

    print("\ncells above 1.02 (ratio, least time before and after in us, the ratio of the "
          "medians, then the time of each process):")
    for k in keys:
        if new[k] / old[k] > 1.02:
            show(k)
    print("\ncells above 1.02 by the median alone:")
    for k in keys:
        if median[k] > 1.02 and new[k] / old[k] <= 1.02:
            show(k)
    if cells is not None:
        print("\nnamed cells:")
        for k in keys:
            if cells.search(" ".join(map(str, k[:3]))):
                show(k)
    if len(args) > 3:
        return
    labels = (before, after)
    first_calls = {label: read_first_call(directory, label) for label in labels}
    print("\n| type | quantity | " + " | ".join(labels) + " |")
    print("|:--|:--|--:|--:|")
    for element, quantity in first_calls[before]:
        least = [min(first_calls[label][(element, quantity)]) for label in labels]
        if quantity == "image bytes" or quantity.startswith("tiles"):
            print(f"| {element} | {quantity} | " + " | ".join(str(int(v)) for v in least) + " |")
        else:
            print(f"| {element} | {quantity} (s) | " + " | ".join(f"{v:.4g}" for v in least) + " |")
    print("\nsum over the types of the least total on a triangle (s):")
    for name in ("fast", "fast avx512"):
        sums = [sum(min(v) for (e, q), v in first_calls[label].items()
                    if q == f"{name} total on a triangle") for label in labels]
        print(f"  {name}: " + ", ".join(f"{label} {s:.2f}" for label, s in zip(labels, sums)))


if __name__ == "__main__":
    main(sys.argv[1:])
