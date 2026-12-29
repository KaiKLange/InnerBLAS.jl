#!/usr/bin/env python3
"""Ratios of the times of `trsm_rows_times.jl`.

    python3 trsm_rows_summarize.py DATA ratio LABEL:VARIANT LABEL:VARIANT [TYPE [GROUP [FILTER]]]
    python3 trsm_rows_summarize.py DATA rules LABEL:VARIANT LABEL:VARIANT [TYPE [GROUPS]]
    python3 trsm_rows_summarize.py DATA digests LABEL [TYPE]

DATA holds the files `trsm_rows_<LABEL>_<TYPE>_p<PROCESS>.csv`. `ratio`
prints, per case and count of callers, the time of the first variant over
the time of the second: one ratio per process that both labels have (the
same process when the labels are equal), and the ratio of the least times
over the processes. A label can be a comma-separated list, whose files are
pooled as one. The last lines give the geometric mean of the ratios of the
least times, their range and the cases above 1.03 and below 0.90.
`rules` takes the same ratios and prints, per element type, class of case
and count of callers, the count of cases, the range of the ratios of the
least times and the largest ratio of one process. The classes are the left
solves inside the rule of the first variant (a name with `avx`: the first `:avx512`
tile; another variant: the default algorithm), by the flag of `op(A)`, the
left solves outside it, the right solves and the other kernels. The rule is
that of the row form (`TRSM_LEFT_ROWS`, `TRSM_PROFILE_ROWS`,
`TRSM_FAST_ROWS`) and, above order 448, that of the blocks of Float32
(`TRSM_FAST_SINGLE`). For Float32 the rule is the row form with either
right tile: the shapes of `TRSM_LEFT_ROWS.tile` are not a class. GROUPS is
a comma-separated list.
`digests` lists the cases in which the variants of a label do not all
write the same output, and the variants that allocated.
Comparisons match the group and input index. For archived files without an
index, match occurrences within the same group in file order. The digest
check then compares only variants of the same process.
"""
import collections
import csv
import glob
import math
import os
import re
import sys


def load(data, labels, type_filter):
    times = {}
    rows = []
    for label in labels.split(","):
        for path in sorted(glob.glob(os.path.join(data, f"trsm_rows_{label}_*_p*.csv"))):
            m = re.match(rf"trsm_rows_{re.escape(label)}_([A-Za-z0-9]+)_p(\d+)\.csv$",
                         os.path.basename(path))
            if not m or (type_filter and m.group(1) != type_filter):
                continue
            process = f"{label}.p{m.group(2)}" if "," in labels else f"p{m.group(2)}"
            occurrences = collections.Counter()
            with open(path, newline="") as f:
                for row in csv.DictReader(f):
                    key = (row["type"], row["group"], row["kernel"], row["case"],
                           int(row["callers"]), row["variant"])
                    if "input_index" in row:
                        row["input"] = str(int(row["input_index"]))
                    else:
                        occurrences[key] += 1
                        row["input"] = f"legacy-{occurrences[key]}"
                    cell = times.setdefault((*key, row["input"]), {})
                    if process in cell:
                        raise ValueError(f"{path}: duplicate timing for {key}, input {row['input']}")
                    cell[process] = float(row["slowest_min_us"])
                    rows.append((process, row))
    return times, rows


def ratio(data, a, b, type_filter, group_filter, case_filter):
    (label_a, variant_a), (label_b, variant_b) = a.split(":"), b.split(":")
    times_a, _ = load(data, label_a, type_filter)
    times_b, _ = (times_a, None) if label_a == label_b else load(data, label_b, type_filter)
    pattern = re.compile(case_filter) if case_filter else None
    summary = {}
    print(f"# {a} / {b}: per process, then least / least; us of the least times")
    for key in sorted(times_a, key=lambda k: (k[0], k[1], k[2], case_order(k[3]), k[4])):
        type_, group, kernel, case, callers, variant, sample = key
        if variant != variant_a or (group_filter and group != group_filter):
            continue
        if pattern and not pattern.search(f"{kernel} {case}"):
            continue
        other = times_b.get((type_, group, kernel, case, callers, variant_b, sample))
        if not other:
            continue
        mine = times_a[key]
        shared = sorted(set(mine) & set(other))
        per = " ".join(f"{mine[p] / other[p]:.3f}" for p in shared)
        least_a, least_b = min(mine.values()), min(other.values())
        r = least_a / least_b
        summary.setdefault((type_, callers), []).append((r, f"{kernel} {case}"))
        print(f"{type_:10s} {kernel:5s} {case:16s} {callers:2d}  {per:24s} {r:.3f}"
              f"  {least_a:10.2f} {least_b:10.2f}")
    for (type_, callers), values in sorted(summary.items()):
        rs = [v[0] for v in values]
        mean = math.exp(sum(math.log(r) for r in rs) / len(rs))
        above = [f"{name} {r:.3f}" for r, name in values if r > 1.03]
        below = sum(1 for r in rs if r <= 0.90)
        print(f"# {type_} {callers} callers: {len(rs)} cases, geometric mean {mean:.3f}, "
              f"range {min(rs):.3f} to {max(rs):.3f}, {below} at most 0.90, "
              f"{len(above)} above 1.03: {'; '.join(above[:10])}{' ...' if len(above) > 10 else ''}")


# The orders of the row form of the complex types with `Fast`, for
# `op(A) = A` and for `op(A)` transposed or conjugated (`TRSM_FAST_ROWS`).
PROFILE_ROWS = {"ComplexF32": ((8, 320), (8, 448)), "ComplexF64": ((96, 192), (48, 448))}
DEFAULT_ROWS = {"ComplexF32": ((16, 320), (16, 320)), "ComplexF64": ((1, 0), (96, 320))}


def in_rule(type_, profile, m, n, flags):
    if flags[0] != "L" or n < 32:
        return False
    plain = flags[2] == "N"
    if type_ == "Float32":
        return 9 <= m <= 448 or (449 <= m <= 896 and n <= m)
    if type_ == "Float64":
        return profile and (96 <= m <= 128 and n <= m if plain else 96 <= m <= 320)
    low, high = (PROFILE_ROWS if profile else DEFAULT_ROWS)[type_][0 if plain else 1]
    return low <= m <= high


def rules(data, a, b, type_filter, groups):
    (label_a, variant_a), (label_b, variant_b) = a.split(":"), b.split(":")
    times_a, _ = load(data, label_a, type_filter)
    times_b, _ = (times_a, None) if label_a == label_b else load(data, label_b, type_filter)
    chosen = set(groups.split(",")) if groups else None
    classes = {}
    for key, mine in times_a.items():
        type_, group, kernel, case, callers, variant, sample = key
        if variant != variant_a or (chosen and group not in chosen):
            continue
        other = times_b.get((type_, group, kernel, case, callers, variant_b, sample))
        if not other:
            continue
        name = kernel
        if kernel == "trsm":
            m, n, flags = case_order(case)
            if flags[0] != "L":
                name = "right"
            else:
                inside = in_rule(type_, "avx" in variant_a, m, n, flags)
                name = ("in  " if inside else "out ") + ("op(A) = A" if flags[2] == "N" else "transposed")
        # The processes of pooled labels match by their number.
        by_number = {}
        for process, t in other.items():
            number = process.split(".")[-1]
            by_number[number] = min(t, by_number.get(number, t))
        per = [t / by_number[process.split(".")[-1]] for process, t in mine.items()
               if process.split(".")[-1] in by_number]
        r = min(mine.values()) / min(other.values())
        classes.setdefault((type_, name, callers), []).append((r, max(per + [r]), case))
    print(f"# {a} / {b}: least / least per class; the largest ratio of one process")
    for (type_, name, callers), values in sorted(classes.items()):
        low, high = min(values), max(values)
        worst = max(values, key=lambda v: v[1])
        print(f"{type_:10s} {name:14s} {callers:2d} callers {len(values):3d} cases  "
              f"{low[0]:.3f} to {high[0]:.3f} ({high[2]})  process {worst[1]:.3f} ({worst[2]})")


def case_order(case):
    m = re.match(r"(\d+)x(\d+) (\S+)", case)
    return (int(m.group(1)), int(m.group(2)), m.group(3)) if m else (0, 0, case)


def digests(data, label, type_filter):
    _, rows = load(data, label, type_filter)
    seen = {}
    for process, row in rows:
        key = (row["type"], row["group"], row["kernel"], row["case"], row["input"])
        if "input_index" not in row:
            key += (process,)
        seen.setdefault(key, {}).setdefault(row["digest"], set()).add(row["variant"])
        if row["allocated"] == "true":
            print(f"allocated: {process} {key} {row['variant']} {row['callers']}")
    different = 0
    for key, by_digest in sorted(seen.items()):
        groups = [sorted(v - {"mkl"}) for v in by_digest.values()]
        groups = [g for g in groups if g]
        if len(groups) > 1:
            different += 1
            print("different outputs:", *key, groups)
    print(f"# {len(seen)} cases, {different} with more than one output among the variants "
          "of InnerBLAS")


def main(argv):
    if len(argv) < 4 or (argv[2] in ("ratio", "rules") and len(argv) < 5):
        sys.exit("usage: trsm_rows_summarize.py DATA ratio|rules|digests LABEL[:VARIANT] ...\n"
                 + __doc__)
    data, mode = argv[1], argv[2]
    if mode == "ratio":
        rest = argv[5:] + [""] * 3
        ratio(data, argv[3], argv[4], rest[0], rest[1], rest[2])
    elif mode == "rules":
        rest = argv[5:] + [""] * 2
        rules(data, argv[3], argv[4], rest[0], rest[1])
    elif mode == "digests":
        digests(data, argv[3], argv[4] if len(argv) > 4 else "")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
