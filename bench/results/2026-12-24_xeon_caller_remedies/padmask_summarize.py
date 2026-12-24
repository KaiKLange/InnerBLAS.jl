#!/usr/bin/env python3
"""Tables of the measurements of `padmask_run.sh` for two trees.

    python3 padmask_summarize.py OUT [AFTER]

OUT holds the files of the trees `before` and AFTER (`after` by default; the
tables name it "after"). A build of a tree has the label of the tree or the
label and a suffix (`before`, `before_pad5`).
The time of a case for a process is the least over its two passes, for a
build the least over its processes, and for a tree the geometric mean over
its builds, as in `bench/placement.jl`.
"""
import csv
import math
import re
import sys
from collections import defaultdict
from pathlib import Path

TREES = ["before", "after"]
PROCESSES = ("1", "2")


def gmean(values):
    values = list(values)
    return math.exp(sum(math.log(v) for v in values) / len(values))


def builds_of(out, tree):
    """The labels of the builds of a tree, the build without a suffix first."""
    labels = {re.fullmatch(r"padmask_callers_(.*)_p1\.csv", path.name).group(1)
              for path in out.glob(f"padmask_callers_{tree}*_p1.csv")}
    return sorted(label for label in labels if label == tree or label.startswith(tree + "_"))


def read_callers(out, builds):
    """(build, process, kernel, type, case, variant, callers, placement) -> rows."""
    cells = defaultdict(list)
    digests = defaultdict(set)
    for tree in TREES:
        for build in builds[tree]:
            for process in PROCESSES:
                path = out / f"padmask_callers_{build}_p{process}.csv"
                with open(path, newline="") as io:
                    for row in csv.DictReader(io):
                        key = (row["kernel"], row["type"], row["case"], row["variant"])
                        cells[(build, process) + key + (row["callers"], row["placement"])].append(row)
                        digests[key].add(row["digest"])
    return cells, digests


def least(cells, build, process, key, callers, placement, column="slowest_min_us"):
    rows = cells.get((build, process) + key + (callers, placement))
    return min(float(r[column]) for r in rows) if rows else None


def build_time(cells, build, key, callers, placement):
    times = [least(cells, build, p, key, callers, placement) for p in PROCESSES]
    return None if None in times else min(times)


def group(key):
    kernel, _, case, variant = key
    if variant in ("mkl", "unpacked"):
        return f"{kernel}, {variant} (control)"
    if kernel != "gemm":
        return f"rank-k, {variant}"
    m, n, _ = (int(x) for x in case.split()[0].split("x"))
    shape = "thin" if max(m, n) >= 8 * min(m, n) else "square"
    return f"gemm {shape}, {variant}"


def keys_of(cells):
    return sorted({k[2:6] for k in cells})


def present_table(cells, builds):
    print("## Pages after the output present: time after the change over time before\n")
    print("Each ratio is the time of the tree after over that of the tree before.")
    print("`builds` is the range of the ratios of one build after to one build before")
    print("over the cases of the class.\n")
    print("| Class | Cases | 1 caller: mean (least to largest) | 8 callers: mean (least to largest) | builds |")
    print("|:--|--:|:--|:--|:--|")
    classes = defaultdict(list)
    for key in keys_of(cells):
        classes[group(key)].append(key)
    details = []
    for name in sorted(classes):
        line = f"| {name} | {len(classes[name])} |"
        spread = []
        for callers in ("1", "8"):
            ratios = []
            for key in classes[name]:
                before = [build_time(cells, b, key, callers, "present") for b in builds["before"]]
                after = [build_time(cells, b, key, callers, "present") for b in builds[TREES[1]]]
                if None in before or None in after:
                    continue
                ratios.append(gmean(after) / gmean(before))
                spread += [a / b for a in after for b in before]
                details.append((name, key, callers, before, after))
            line += f" {gmean(ratios):.3f} ({min(ratios):.3f} to {max(ratios):.3f}) |"
        print(line + f" {min(spread):.3f} to {max(spread):.3f} |")
    print("\n### Every case\n")
    print("Times of the builds " + ", ".join(f"`{b}`" for b in builds["before"]) + " and "
          + ", ".join(f"`{b}`" for b in builds[TREES[1]]) + ".\n")
    print("| Class | Type | Case | Variant | Callers | Before (µs) | After (µs) | Ratio |")
    print("|:--|:--|:--|:--|--:|:--|:--|--:|")
    for name, key, callers, before, after in details:
        print(f"| {name} | {key[1]} | {key[0]} {key[2]} | {key[3]} | {callers} | "
              + " ".join(f"{t:.2f}" for t in before) + " | "
              + " ".join(f"{t:.2f}" for t in after) + " | "
              f"{gmean(after) / gmean(before):.3f} |")
    print()


def columns_table(cells, builds):
    print("## Pages after the output present: by the columns of the padded tile that exist\n")
    print("Thin `gemm!` cases of the real types with the profile tile, whose tile has six")
    print("columns: time of the tree after over that of the tree before, with the least")
    print("and the largest ratio of one build after to one build before.\n")
    print("| Type | Case | Existing columns | 1 caller | 8 callers |")
    print("|:--|:--|--:|:--|:--|")
    rows = []
    for key in keys_of(cells):
        kernel, eltype, case, variant = key
        if kernel != "gemm" or variant != "profile packed" or eltype.startswith("Complex"):
            continue
        m, n, k = (int(x) for x in case.split()[0].split("x"))
        if m < 8 * n:
            continue
        line = f"| {eltype} | {kernel} {case} | {n % 6 or 6} |"
        for callers in ("1", "8"):
            before = [build_time(cells, b, key, callers, "present") for b in builds["before"]]
            after = [build_time(cells, b, key, callers, "present") for b in builds[TREES[1]]]
            pairs = [a / b for a in after for b in before]
            line += f" {gmean(after) / gmean(before):.3f} ({min(pairs):.3f} to {max(pairs):.3f}) |"
        rows.append(((eltype, "beta=0" in case, k, m, n), line))
    for _, line in sorted(rows):
        print(line)
    print()


def placement_table(cells, builds):
    print("## Time by the pages after the output over the time with them present\n")
    print("`absent`: released with MADV_DONTNEED; `none`: PROT_NONE. The time with the")
    print("pages present is the least and the largest over the builds of a tree; a ratio")
    print("is taken within a process, and the table has the least and the largest over")
    print("the processes of the builds.\n")
    print("| Type | Case | Variant | Callers | Present before (µs) | Absent before | None before "
          "| Present after (µs) | Absent after | None after |")
    print("|:--|:--|:--|--:|:--|:--|:--|:--|:--|:--|")
    worst = defaultdict(lambda: defaultdict(list))
    for key in keys_of(cells):
        for callers in ("1", "8"):
            line = f"| {key[1]} | {key[0]} {key[2]} | {key[3]} | {callers} |"
            for tree in TREES:
                present = [build_time(cells, b, key, callers, "present") for b in builds[tree]]
                line += f" {min(present):.2f} {max(present):.2f} |"
                for placement in ("absent", "none"):
                    # The cases by the existing columns have no inaccessible pages.
                    if least(cells, builds[tree][0], "1", key, callers, placement) is None:
                        line += " |"
                        continue
                    ratios = [least(cells, b, p, key, callers, placement) /
                              least(cells, b, p, key, callers, "present")
                              for b in builds[tree] for p in PROCESSES]
                    line += f" {min(ratios):.3f} {max(ratios):.3f} |"
                    worst[group(key)][(tree, callers)] += ratios
            print(line)
    print("\n### Largest ratio of a class (absent or none over present)\n")
    print("| Class | 1 caller before | 1 caller after | 8 callers before | 8 callers after |")
    print("|:--|--:|--:|--:|--:|")
    for name in sorted(worst):
        w = worst[name]
        print(f"| {name} | " + " | ".join(
            f"{max(w[(tree, callers)]):.3f}" for callers in ("1", "8") for tree in TREES) + " |")
    print()


def natural_table(cells, builds):
    print("## Outputs that the harness allocates\n")
    print("The eight results of a cell (four per pass) in each process, in µs: the")
    print("slowest caller, and for 8 callers the largest ratio of the slowest to the")
    print("fastest caller. `backed` counts the results whose pages after the output")
    print("were all backed by memory when every caller made its output.\n")
    print("| Type | Case | Variant | Callers | Build | Process | Least | Largest | Slowest over fastest | Backed |")
    print("|:--|:--|:--|--:|:--|--:|--:|--:|--:|--:|")
    for key in keys_of(cells):
        for callers in ("1", "8"):
            for build in builds["before"] + builds[TREES[1]]:
                for process in PROCESSES:
                    rows = cells.get((build, process) + key + (callers, "natural"))
                    if not rows:
                        continue
                    times = [float(r["slowest_min_us"]) for r in rows]
                    ratio = max(float(r["slowest_min_us"]) / float(r["fastest_us"]) for r in rows)
                    backed = sum(r["placed_present_min"] == r["tail_pages"] for r in rows)
                    print(f"| {key[1]} | {key[0]} {key[2]} | {key[3]} | {callers} | {build} | "
                          f"{process} | {min(times):.2f} | {max(times):.2f} | {ratio:.3f} | "
                          f"{backed}/{len(rows)} |")
    print()


def digest_line(digests, builds):
    same = sum(len(d) == 1 for d in digests.values())
    count = len(PROCESSES) * sum(len(b) for b in builds.values())
    print(f"## Outputs\n\n{same} of {len(digests)} pairs of a case and a variant have one digest "
          f"of the output in the {count} processes.\n")


def triangle_table(out, builds):
    print("## Rank-k products of small orders (`triangle.jl` of the record of December 21)\n")
    print("Time of the tree after over that of the tree before, geometric mean over the")
    print("orders 6 to 100, both triangles and `k` = 4 and 32; least and largest ratio")
    print("of a case, and the least and the largest mean of the class for one build")
    print("after against one build before.\n")
    times = {}
    for tree in TREES:
        for build in builds[tree]:
            times[build] = defaultdict(lambda: math.inf)
            for process in PROCESSES:
                with open(out / f"padmask_triangle_{build}_p{process}.csv", newline="") as io:
                    for row in csv.DictReader(io):
                        key = (row["type"], row["kernel"], row["alg"], row["uplo"], row["n"],
                               row["k"], row["beta"])
                        times[build][key] = min(times[build][key], float(row["ns"]))
    keys = sorted(times[builds["before"][0]])

    def rows(class_of):
        classes = defaultdict(list)
        for key in keys:
            classes[class_of(key)].append(key)
        for name, members in sorted(classes.items()):
            ratios = [gmean(times[b][k] for b in builds[TREES[1]]) /
                      gmean(times[b][k] for b in builds["before"]) for k in members]
            pairs = [gmean(times[a][k] / times[b][k] for k in members)
                     for a in builds[TREES[1]] for b in builds["before"]]
            yield (name, f"{len(ratios)} | {gmean(ratios):.3f} | {min(ratios):.3f} | "
                   f"{max(ratios):.3f} | {min(pairs):.3f} to {max(pairs):.3f} |")

    print("| Type | Algorithm | beta | Cases | Mean | Least | Largest | Builds |")
    print("|:--|:--|--:|--:|--:|--:|--:|:--|")
    for (T, alg, beta), line in rows(lambda key: (key[0], key[2], key[6])):
        print(f"| {T} | {alg} | {beta} | {line}")
    print("\n| Order | Cases | Mean | Least | Largest | Builds |")
    print("|--:|--:|--:|--:|--:|:--|")
    for n, line in rows(lambda key: int(key[4])):
        print(f"| {n} | {line}")
    print()


def micro_table(out, builds):
    labels = builds["before"] + builds[TREES[1]]
    print("## A masked load or store without a lane (`padmask_micro.jl`), ns\n")
    print("| Pages | Operation | " + " | ".join(
        f"{label} {p}" for label in labels for p in PROCESSES) + " |")
    print("|:--|:--|" + "--:|" * (len(labels) * len(PROCESSES)))
    values = defaultdict(list)
    for label in labels:
        for process in PROCESSES:
            with open(out / f"padmask_micro_{label}_p{process}.csv", newline="") as io:
                for row in csv.DictReader(io):
                    values[(row["pages"], row["operation"])].append(row["ns_per_vector"])
    for (pages, operation), v in values.items():
        print(f"| {pages} | {operation} | " + " | ".join(v) + " |")
    print()


def first_call_table(out, builds):
    labels = [b for b in builds["before"] + builds[TREES[1]]
              if (out / f"padmask_first_call_{b}.csv").exists()]
    if not labels:
        return
    print("## Load and first calls of a tile outside the image (`padmask_first_call.jl`), s\n")
    print("Least of the processes of a build.\n")
    print("| Quantity | " + " | ".join(labels) + " |")
    print("|:--|" + "--:|" * len(labels))
    values = defaultdict(dict)
    for label in labels:
        with open(out / f"padmask_first_call_{label}.csv", newline="") as io:
            for _, quantity, seconds in csv.reader(io):
                values[quantity][label] = min(values[quantity].get(label, math.inf), float(seconds))
    for quantity, v in values.items():
        if "second" in quantity:
            continue
        print(f"| {quantity} | " + " | ".join(f"{v[label]:.3f}" for label in labels) + " |")
    print()


def main(out):
    builds = {tree: builds_of(out, tree) for tree in TREES}
    cells, digests = read_callers(out, builds)
    digest_line(digests, builds)
    micro_table(out, builds)
    placement_table(cells, builds)
    present_table(cells, builds)
    columns_table(cells, builds)
    natural_table(cells, builds)
    triangle_table(out, builds)
    first_call_table(out, builds)


if __name__ == "__main__":
    if len(sys.argv) > 2:
        TREES[1] = sys.argv[2]
    main(Path(sys.argv[1]))
