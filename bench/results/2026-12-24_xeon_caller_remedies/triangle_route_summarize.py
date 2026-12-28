#!/usr/bin/env python3
"""Tables of the measurements of the route of `triangle_orders`.

    python3 triangle_route_summarize.py fit DIR MODE [TYPE]
    python3 triangle_route_summarize.py guard DIR BEFORE AFTER
    python3 triangle_route_summarize.py routes DIR [TYPE]
    python3 triangle_route_summarize.py bounds DIR TYPE LO HI [BASE [NEW]]
    python3 triangle_route_summarize.py table DIR TYPE [BASE [NEW]]
    python3 triangle_route_summarize.py strides DIR TYPE [NEW [BASE [ORDERS]]]

`fit` reads `triangle_route_MODE_*_p*.csv` of `triangle_route_fit.jl` in DIR.
The time of a variant in a process is the least of its passes of the time of
the slowest caller. One line per case and caller count: the time of each
variant in microseconds, the least over the processes, and for each process
the ratios narrow/old, tile/old, narrow/tile, narrow/packed and old/mkl
(mode `orders`) or narrow/packed, tile/packed and narrow/old (mode
`strides`). It also checks that the digests of the variants of a case agree.

`guard` reads `triangle_route_guard_LABEL_p*.csv` for the labels BEFORE and
AFTER and prints, per variant and caller count, the geometric mean of
after/before of the least time over the processes and every cell above 1.03
or below 0.97, with the times of each process; it checks digests and
workspaces.

`routes` reads the same files as `fit` with the mode `orders` and prints,
per type, kernel and flags, the ratio narrow/old and tile/old by order for
each caller count and process, for the cases with `k = n` and the dense
layout.

`bounds` checks the cases of the mode `orders` with an order in LO to HI
against the bounds of a range: the ratio of NEW (`narrow` by default) to
BASE (`old` by default; `tile` or `plain` for the route of a call without
a workspace before the change) at most 0.98 with 8 callers in every process; with one caller the
least time over the processes at most 1.02 times that of BASE, or 1.05
where 8 callers gain 10% in every process; with 16 callers the least time
over the processes at most 1.03 times that of BASE. It prints the cases
outside the bounds and the counts.

`table` prints, for the cases with `k = n` and the dense layout, one row
per order with the ratio of NEW to BASE of the least times over the
processes for 1, 8 and 16 callers, per kernel and flags.

`strides` prints, for the mode `strides` and the columns of `A` a multiple
of 1024 bytes apart, one row per order and inner dimension and one column
per stride with the ratio of NEW (`narrow` by default) to BASE (`packed` by
default) of the least times over the processes for 1, 8 and 16 callers.
ORDERS, a list separated by commas, keeps these orders.
"""
import csv
import glob
import math
import os
import sys
from collections import defaultdict


def read_fit(directory, mode, eltype=None):
    times = defaultdict(lambda: defaultdict(dict))  # case -> variant -> process -> seconds
    digests = defaultdict(dict)
    order = []
    for path in sorted(glob.glob(os.path.join(directory, f"triangle_route_{mode}_*_p*.csv"))):
        with open(path, newline="") as f:
            for row in csv.DictReader(f):
                if eltype and row["type"] != eltype:
                    continue
                case = (row["type"], row["kernel"], row["flags"], int(row["n"]), int(row["k"]),
                        row["layout"], int(row["ld"]), int(row["callers"]))
                if case not in times:
                    order.append(case)
                process = row["process"]
                seconds = float(row["slowest"])
                known = times[case][row["variant"]]
                known[process] = min(known.get(process, math.inf), seconds)
                if row["variant"] != "mkl":
                    digests[case[:7]].setdefault(row["digest"], set()).add(row["variant"])
                if row["allocated"] == "true":
                    print("ALLOCATES:", case, row["variant"])
    return order, times, digests


def ratio(times, case, a, b, process):
    x = times[case].get(a, {}).get(process)
    y = times[case].get(b, {}).get(process)
    return x / y if x and y else float("nan")


def fit(directory, mode, eltype=None):
    order, times, digests = read_fit(directory, mode, eltype)
    bad = [case for case, d in digests.items() if len(d) > 1]
    print(f"# {len(digests)} cases, digests differ in {len(bad)}: {bad[:5]}")
    variants = (("old", "tile", "narrow", "narrow+workspace", "packed", "mkl") if mode == "orders"
                else ("old", "tile", "narrow", "packed"))
    pairs = ((("narrow", "old"), ("tile", "old"), ("narrow", "tile"), ("narrow", "packed"),
              ("old", "mkl")) if mode == "orders"
             else (("narrow", "packed"), ("tile", "packed"), ("narrow", "old")))
    print("type kernel flags n k layout ld callers | " + " ".join(variants) + " (us) | "
          + " ".join(f"{a}/{b}" for a, b in pairs) + " (per process)")
    for case in order:
        processes = sorted({p for v in times[case].values() for p in v})
        cells = []
        for v in variants:
            values = times[case].get(v, {})
            cells.append(f"{1e6 * min(values.values()):9.2f}" if values else "        -")
        ratios = [",".join(f"{ratio(times, case, a, b, p):.3f}" for p in processes)
                  for a, b in pairs]
        print(" ".join(str(x) for x in case) + " | " + " ".join(cells) + " | " + "  ".join(ratios))


def routes(directory, eltype=None):
    order, times, _ = read_fit(directory, "orders", eltype)
    groups = defaultdict(list)
    for case in order:
        t, kernel, flags, n, k, layout, ld, callers = case
        if k == n and layout == "dense":
            groups[(t, kernel, flags, callers)].append(case)
    for key, cases in groups.items():
        print("##", *key)
        print("    n   old(us)  narrow/old        tile/old          narrow/packed     old/mkl")
        for case in cases:
            processes = sorted({p for v in times[case].values() for p in v})
            line = [f"{case[3]:5d} {1e6 * min(times[case]['old'].values()):9.2f}"]
            for a, b in (("narrow", "old"), ("tile", "old"), ("narrow", "packed"), ("old", "mkl")):
                line.append(" ".join(f"{ratio(times, case, a, b, p):.3f}" for p in processes).ljust(17))
            print("  ".join(line))


def least(times, case, variant):
    values = times[case].get(variant, {})
    return min(values.values()) if values else float("nan")


def by_callers(order, times, eltype):
    """case without callers -> callers -> case"""
    cases = defaultdict(dict)
    for case in order:
        if case[0] == eltype:
            cases[case[:7]][case[7]] = case
    return cases


def bounds(directory, eltype, lo, hi, base="old", new="narrow"):
    lo, hi = int(lo), int(hi)
    order, times, _ = read_fit(directory, "orders", eltype)
    count = outside = 0
    logs = []
    for key, cases in by_callers(order, times, eltype).items():
        if not lo <= key[3] <= hi:
            continue
        count += 1
        eight = [ratio(times, cases[8], new, base, p)
                 for p in sorted(times[cases[8]].get(new, {}))]
        one = least(times, cases[1], new) / least(times, cases[1], base)
        sixteen = (least(times, cases[16], new) / least(times, cases[16], base)
                   if 16 in cases else float("nan"))
        logs.append(math.log(max(eight)))
        why = []
        if max(eight) > 0.98:
            why.append("8 callers")
        if one > (1.05 if max(eight) <= 0.90 else 1.02):
            why.append("1 caller")
        if sixteen > 1.03:
            why.append("16 callers")
        if why:
            outside += 1
            print(" ".join(str(x) for x in key[1:6]), f"| 1: {one:.3f} | 8:",
                  " ".join(f"{r:.3f}" for r in eight), f"| 16: {sixteen:.3f} |", ", ".join(why))
    mean = math.exp(sum(logs) / len(logs)) if logs else float("nan")
    print(f"# {eltype} {lo}:{hi} {new}/{base}: {count} cases, {outside} outside the bounds, "
          f"geometric mean of the larger 8-caller ratio {mean:.3f}")


def table(directory, eltype, base="old", new="narrow"):
    order, times, _ = read_fit(directory, "orders", eltype)
    columns = []
    rows = defaultdict(dict)
    for key, cases in by_callers(order, times, eltype).items():
        _, kernel, flags, n, k, layout, _ = key
        if k != n or layout != "dense":
            continue
        column = f"{kernel} {flags}"
        column in columns or columns.append(column)
        rows[n][column] = " ".join(
            f"{least(times, cases[c], new) / least(times, cases[c], base):.2f}"
            for c in (1, 8, 16) if c in cases)
    print(f"| Order | " + " | ".join(columns) + " |")
    print("|--:|" + ":--|" * len(columns))
    for n in sorted(rows):
        print(f"| {n} | " + " | ".join(rows[n].get(c, "") for c in columns) + " |")


def strides(directory, eltype, new="narrow", base="packed", orders=None):
    order, times, _ = read_fit(directory, "strides", eltype)
    size = {"Float32": 4, "Float64": 8, "ComplexF32": 8, "ComplexF64": 16}[eltype]
    keep = {int(n) for n in orders.split(",")} if orders else None
    cases = by_callers(order, times, eltype)
    rows = defaultdict(dict)
    columns = set()
    for key in cases:
        n, k, apart = key[3], key[4], key[6] * size
        if apart % 1024 or (keep and n not in keep):
            continue
        columns.add(apart)
        rows[(n, k)][apart] = " ".join(
            f"{least(times, cases[key][c], new) / least(times, cases[key][c], base):.2f}"
            for c in (1, 8, 16) if c in cases[key])
    columns = sorted(columns)
    print("| Order | Steps | " + " | ".join(f"{c} bytes" for c in columns) + " |")
    print("|--:|--:|" + ":--|" * len(columns))
    for n, k in sorted(rows):
        print(f"| {n} | {k} | " + " | ".join(rows[(n, k)].get(c, "") for c in columns) + " |")


def read_guard(directory, label):
    cells = defaultdict(dict)
    facts = {}
    for path in sorted(glob.glob(os.path.join(directory, f"triangle_route_guard_{label}_p*.csv"))):
        process = path.rsplit("_p", 1)[1].split(".")[0]
        with open(path, newline="") as f:
            for row in csv.DictReader(f):
                cell = (row["kernel"], row["type"], row["case"], row["variant"], int(row["callers"]))
                seconds = float(row["slowest_min_us"])
                cells[cell][process] = min(cells[cell].get(process, math.inf), seconds)
                facts.setdefault(cell[:4], set()).add((row["workspace"], row["digest"]))
    return cells, facts


def guard(directory, before, after):
    b, bf = read_guard(directory, before)
    a, af = read_guard(directory, after)
    differ = [cell for cell in bf if cell in af and (len(bf[cell] | af[cell]) > 1)]
    print(f"# {len(b)} cells before, {len(a)} after; digest or workspace differs in "
          f"{len(differ)}: {differ[:6]}")
    logs = defaultdict(list)
    flagged = []
    for cell in b:
        if cell not in a:
            continue
        r = min(a[cell].values()) / min(b[cell].values())
        logs[(cell[3], cell[4])].append(math.log(r))
        if r > 1.03 or r < 0.97:
            flagged.append((r, cell))
    for key in sorted(logs):
        values = logs[key]
        print(f"# {key[0]}, {key[1]} callers: {len(values)} cells, geometric mean "
              f"{math.exp(sum(values) / len(values)):.4f}, largest {math.exp(max(values)):.3f}, "
              f"least {math.exp(min(values)):.3f}")
    for r, cell in sorted(flagged, reverse=True):
        times = lambda d: " ".join(f"{d[p]:.2f}" for p in sorted(d))
        print(f"{r:.3f} {' '.join(str(x) for x in cell)} | before {times(b[cell])} | after {times(a[cell])}")


if __name__ == "__main__":
    kind = sys.argv[1]
    if kind == "fit":
        fit(*sys.argv[2:])
    elif kind == "routes":
        routes(*sys.argv[2:])
    elif kind == "bounds":
        bounds(*sys.argv[2:])
    elif kind == "table":
        table(*sys.argv[2:])
    elif kind == "strides":
        strides(*sys.argv[2:])
    elif kind == "guard":
        guard(*sys.argv[2:])
    else:
        sys.exit(__doc__)
