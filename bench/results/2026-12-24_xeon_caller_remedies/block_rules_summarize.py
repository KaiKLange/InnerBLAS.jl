#!/usr/bin/env python3
"""Compare the guard measurements of the block rules of two trees.

    python3 block_rules_summarize.py DIR [BEFORE AFTER]

DIR holds the files of `block_rules_run.sh`. BEFORE and AFTER list the
labels of the builds of each tree, separated by commas (`before,before_pad5`
and `after,after_pad5` by default). The time of a cell (kernel, type, case,
variant, callers) in a build is the least `slowest_min_us` over the passes
and the processes of the build, and in a tree the geometric mean over its
builds. The output lists, by variant and caller count, the geometric mean
and the range of the ratio of the trees, of each pair of builds, and of the
two builds of each tree, with the cells outside 0.98 to 1.02; then the
cells whose tree ratio is outside, the cells whose digest or workspace
differs between any two builds, and the image size, load time and
first-call times of every build, unless a build has no file of first calls.
"""
import csv
import glob
import math
import os
import sys
from collections import defaultdict


def read_guard(directory, label):
    best = {}
    facts = {}
    pattern = f"block_rules_guard_{label}_p[0-9]*.csv"
    paths = sorted(glob.glob(os.path.join(directory, pattern)))
    for path in paths:
        with open(path, newline="") as handle:
            for row in csv.DictReader(handle):
                key = (row["kernel"], row["type"], row["case"], row["variant"], int(row["callers"]))
                time = float(row["slowest_min_us"])
                best[key] = min(best.get(key, math.inf), time)
                facts[key] = (row["digest"], row["workspace"])
    return best, facts, len(paths)


def read_first_call(directory, label):
    values = defaultdict(list)
    path = os.path.join(directory, f"block_rules_first_call_{label}.csv")
    with open(path, newline="") as handle:
        for _, quantity, value in csv.reader(handle):
            values[quantity].append(float(value))
    return values


def geometric_mean(values):
    values = list(values)
    return math.exp(sum(map(math.log, values)) / len(values))


def outside(ratio):
    return not 0.98 <= ratio <= 1.02


def rows(name, new, old, keys):
    groups = defaultdict(list)
    for k in keys:
        groups[(k[3], k[4])].append(new[k] / old[k])
    for (variant, callers), ratios in sorted(groups.items()):
        print(f"| {name} | {variant} | {callers} | {len(ratios)} | {geometric_mean(ratios):.3f} | "
              f"{min(ratios):.3f} | {max(ratios):.3f} | {sum(map(outside, ratios))} |")


def main(args):
    directory = args[0]
    before = (args[1] if len(args) >= 3 else "before,before_pad5").split(",")
    after = (args[2] if len(args) >= 3 else "after,after_pad5").split(",")
    builds, facts = {}, {}
    for label in before + after:
        builds[label], facts[label], processes = read_guard(directory, label)
        print(f"build {label}: {len(builds[label])} cells, {processes} processes")
    keys = sorted(set.intersection(*(set(b) for b in builds.values())))
    first = before[0]
    different = [(k, label) for label in before + after for k in keys
                 if facts[label][k] != facts[first][k]]
    print(f"cells: {len(keys)}; cells with another digest or workspace than {first}: "
          f"{len(different)}")
    for k, label in different:
        print("  ", label, *k, facts[first][k], facts[label][k])
    tree = {}
    for name, labels in (("before", before), ("after", after)):
        tree[name] = {k: geometric_mean(builds[label][k] for label in labels) for k in keys}
    print("\n| ratio | variant | callers | cells | geometric mean | least | largest | "
          "outside 0.98 to 1.02 |")
    print("|:--|:--|--:|--:|--:|--:|--:|--:|")
    rows("after / before, trees", tree["after"], tree["before"], keys)
    for new, old in zip(after, before):
        rows(f"{new} / {old}", builds[new], builds[old], keys)
    for labels in (before, after):
        for other in labels[1:]:
            rows(f"{other} / {labels[0]}, one tree", builds[other], builds[labels[0]], keys)
    print("\ncells whose tree ratio is outside 0.98 to 1.02 (tree ratio, ratio of each pair of "
          "builds, time before in us):")
    for k in keys:
        r = tree["after"][k] / tree["before"][k]
        if outside(r):
            pairs = " ".join(f"{builds[new][k] / builds[old][k]:.3f}"
                             for new, old in zip(after, before))
            print(f"  {r:.3f}  {pairs}  {tree['before'][k]:10.2f}  ", *k)
    labels = before + after
    if not all(os.path.exists(os.path.join(directory, f"block_rules_first_call_{label}.csv"))
               for label in labels):
        return
    print("\n| quantity | " + " | ".join(labels) + " |")
    print("|:--|" + "--:|" * len(labels))
    first_calls = {label: read_first_call(directory, label) for label in labels}
    for quantity in first_calls[first]:
        least = [min(first_calls[label][quantity]) for label in labels]
        if quantity == "image bytes":
            print(f"| {quantity} | " + " | ".join(str(int(v)) for v in least) + " |")
        else:
            print(f"| {quantity} (s) | " + " | ".join(f"{v:.4g}" for v in least) + " |")


if __name__ == "__main__":
    main(sys.argv[1:])
