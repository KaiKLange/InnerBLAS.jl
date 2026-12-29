#!/usr/bin/env python3
"""Tables of the measurements of the block rules of the `:avx512` profile.

    python3 packed_blocks_summarize.py fit DIR TYPE [MODE]
    python3 packed_blocks_summarize.py bounds DIR TYPE FAMILY VARIANT LO HI [MODE [BASE]]
    python3 packed_blocks_summarize.py orders DIR TYPE FAMILY VARIANT [MODE [BASE]]
    python3 packed_blocks_summarize.py table DIR TYPE FAMILY VARIANT [MODE [BASE]]
    python3 packed_blocks_summarize.py guard DIR BEFORE AFTER
    python3 packed_blocks_summarize.py cases DIR TYPE FAMILY VARIANT LO HI [MODE [BASE]]
    python3 packed_blocks_summarize.py builds DIR FILTER LABEL...
    python3 packed_blocks_summarize.py compositions DIR

`fit` reads `packed_blocks_MODE_TYPE_t*_p*.csv` of `packed_blocks_fit.jl` in
DIR (MODE `orders` by default). The time of a variant in a process is the
least of its passes of the time of the slowest caller. One line per case and
caller count: the time of `base` in microseconds, the least over the
processes, the ratio of `base` to MKL, and for each variant the ratio to
`base` in each process. It also checks the column `equal`.

`bounds` checks the cases of FAMILY (`triangle` or `symmetric`) whose
dimensions lie in LO to HI, the inner dimension of a product on a triangle
only from below, against the bounds of an entry: the ratio of VARIANT to
BASE (`base` by default) at most 0.98 with 8 callers in every process; with
one caller the least time over the processes at most 1.02 times that of
BASE, or 1.05 where 8 callers gain 10% in every process; with 16 callers
the least time over the processes at most 1.03 times that of BASE. It
prints the cases outside the bounds, their count, the orders of the cases
(the columns of the output) and the range and the median of the ratios: of
each process with 8 callers, of the least times with 1 and 16. MODE can
join the files of several modes, as in `orders+shapes`.

`orders` prints one row per order of the output (its columns) with the
number of the products of FAMILY at that order, the largest number of
processes of a product, the ranges of the ratios of VARIANT to BASE, of
each process with 8 callers and of the least times over the processes with
1 and 16, and the number of the products outside the bounds of `bounds`.

`table` prints, for the cases of FAMILY with the inner dimension of the
order, one row per kernel, flags and order with the ratio of VARIANT to
BASE of the least times over the processes for 1, 8 and 16 callers, the
ratios with 8 callers of each process and the ratio of VARIANT to MKL with
8 callers.

`guard` reads `packed_blocks_guard_LABEL_p*.csv` for the labels BEFORE and
AFTER and prints, per variant and caller count, the geometric mean of
after/before of the least time over the processes and every cell above
1.03 or below 0.97, with the times of each process; it checks digests and
workspaces. The four products of order 512 that the rules can reach are
listed apart.

`cases` prints one line per case of FAMILY whose order, the columns of the
output, lies in LO to HI: `in` or `out` for the range test of `bounds`, the
ratios of VARIANT to BASE of each process with 8 callers, the ratio of the
least times and of each process with one caller, the ratio of the least
times with 16 callers, and the bounds that the case leaves.

`builds` reads `packed_blocks_guard_LABEL_p*.csv` for several labels, each
a build of a tree, and prints for every cell whose kernel, type, case,
variant and caller count match the regular expression FILTER the times of
the processes and the least time of each label, and the ratios of the
least times to that of the first label.

`compositions` reads `packed_blocks_compositions_*.csv.route` and
`packed_blocks_compositions_p*.csv` of `packed_blocks_compositions.jl`. For
the routes it prints the number of cases, the cases whose digests differ
between the two variants, and the cases whose written workspace bytes
differ, which read a rule. For the times it prints, per case and caller
count, the least time without the rules in microseconds and the ratio of
`fast avx512` to `fast avx512, no blocks` of each process and of the least
times.
"""
import csv
import glob
import math
import os
import re
import statistics
import sys
from collections import defaultdict


def read_fit(directory, eltype, mode="orders"):
    times = defaultdict(lambda: defaultdict(dict))  # case -> variant -> process -> seconds
    unequal = []
    order = []
    for path in sorted(glob.glob(os.path.join(directory, f"packed_blocks_{mode}_{eltype}_t*_p*.csv"))):
        with open(path) as f:
            for row in csv.DictReader(f):
                case = (row["family"], row["kernel"], row["flags"], int(row["m"]), int(row["n"]),
                        int(row["k"]), int(row["callers"]))
                if case not in times:
                    order.append(case)
                cell = times[case][row["variant"]]
                process = row["process"]
                cell[process] = min(cell.get(process, math.inf), float(row["slowest"]))
                if row["equal"] == "0":
                    unequal.append((path, case, row["variant"]))
                if row["allocated"] != "false":
                    unequal.append((path, case, row["variant"], "allocates"))
    return times, order, unequal


def least(cell):
    return min(cell.values())


def label(case):
    family, kernel, flags, m, n, k, callers = case
    shape = f"{m}x{n}" if family == "symmetric" else f"{n}x{k}"
    return f"{kernel:5} {flags:3} {shape:10}"


def fit(directory, eltype, mode="orders"):
    times, order, unequal = read_fit(directory, eltype, mode)
    for case in order:
        cells = times[case]
        base = cells["base"]
        text = [f"{label(case)} c{case[6]:<2} base {1e6 * least(base):9.1f}"]
        if "mkl" in cells:
            text.append(f"/mkl {least(base) / least(cells['mkl']):.3f}")
        for variant, cell in cells.items():
            if variant in ("base", "mkl"):
                continue
            ratios = " ".join(f"{cell[p] / base[p]:.3f}" for p in sorted(cell) if p in base)
            text.append(f"| {variant} {ratios}")
        print(" ".join(text))
    print(f"# {len(order)} cells, {len(unequal)} outputs that differ from base or allocate")
    for item in unequal:
        print("# DIFFERENT", item)


def in_range(case, lo, hi):
    family, kernel, flags, m, n, k, callers = case
    if family == "symmetric":
        return lo <= min(m, n) and max(m, n) <= hi
    return lo <= min(n, k) and n <= hi


def by_callers(times, order, family, lo, hi):
    """case without callers -> callers -> cells, for the cases in the range."""
    result = defaultdict(dict)
    for case in order:
        if case[0] == family and in_range(case, lo, hi):
            result[case[:6]][case[6]] = times[case]
    return result


def bounds(directory, eltype, family, variant, lo, hi, mode="orders", basename="base"):
    cases, unequal = {}, []
    for part in mode.split("+"):
        times, order, differ = read_fit(directory, eltype, part)
        cases.update(by_callers(times, order, family, lo, hi))
        unequal.extend(differ)
    outside = 0
    eight, one, sixteen = [], [], []
    for case, cells in cases.items():
        notes = []
        gain10 = False
        if 8 in cells and variant in cells[8]:
            new, base = cells[8][variant], cells[8][basename]
            ratios = [new[p] / base[p] for p in sorted(new) if p in base]
            eight.extend(ratios)
            gain10 = all(r <= 0.90 for r in ratios)
            if any(r > 0.98 for r in ratios):
                notes.append("8 callers " + " ".join(f"{r:.3f}" for r in ratios))
        if 1 in cells and variant in cells[1]:
            new, base = cells[1][variant], cells[1][basename]
            ratio = least(new) / least(base)
            one.append(ratio)
            if ratio > (1.05 if gain10 else 1.02):
                each = " ".join(f"{new[p] / base[p]:.3f}" for p in sorted(new) if p in base)
                notes.append(f"1 caller {ratio:.3f} ({each})")
        if 16 in cells and variant in cells[16]:
            new, base = cells[16][variant], cells[16][basename]
            ratio = least(new) / least(base)
            sixteen.append(ratio)
            if ratio > 1.03:
                notes.append(f"16 callers {ratio:.3f}")
        if notes:
            outside += 1
            print(label(case + (0,)), "; ".join(notes))

    def span(ratios):
        if not ratios:
            return "none"
        middle = statistics.median(ratios)
        return f"{min(ratios):.3f} to {max(ratios):.3f}, median {middle:.3f}"

    orders = sorted({case[4] for case in cases})
    print(f"# {eltype} {family} {variant} {lo}:{hi}: {len(cases)} cases at the orders "
          f"{' '.join(map(str, orders))}, {outside} outside the bounds; 8 callers {span(eight)}; "
          f"1 caller {span(one)}; 16 callers {span(sixteen)}; {len(unequal)} outputs differ")


def table(directory, eltype, family, variant, mode="orders", basename="base"):
    times, order, _ = read_fit(directory, eltype, mode)
    cases = by_callers(times, order, family, 1, 10**9)
    print("| Product | Order | 1 caller | 8 callers | 8 callers by process | 16 callers | "
          "8 callers against MKL |")
    print("|:--|--:|--:|--:|:--|--:|--:|")
    for case, cells in cases.items():
        _, kernel, flags, m, n, k = case
        if m != n or (family == "triangle" and k != n):
            continue
        text = []
        for callers in (1, 8, 16):
            if callers in cells and variant in cells[callers]:
                new, base = cells[callers][variant], cells[callers][basename]
                text.append(f"{least(new) / least(base):.3f}")
                if callers == 8:
                    text.append(" ".join(f"{new[p] / base[p]:.3f}" for p in sorted(new) if p in base))
            else:
                text.append("")
                if callers == 8:
                    text.append("")
        mkl = ""
        if 8 in cells and variant in cells[8] and "mkl" in cells[8]:
            mkl = f"{least(cells[8][variant]) / least(cells[8]['mkl']):.3f}"
        print(f"| `{kernel}!` {flags} | {n} | " + " | ".join(text) + f" | {mkl} |")


def by_order(directory, eltype, family, variant, mode="orders", basename="base"):
    cases = {}
    for part in mode.split("+"):
        times, order, _ = read_fit(directory, eltype, part)
        cases.update(by_callers(times, order, family, 1, 10**9))
    print("| Order | Products | Processes | 8 callers | 1 caller | 16 callers | Outside the bounds |")
    print("|--:|--:|--:|:--|:--|:--|--:|")
    for n in sorted({case[4] for case in cases}):
        eight, one, sixteen, processes, outside, count = [], [], [], 0, 0, 0
        for case, cells in cases.items():
            if case[4] != n or 8 not in cells or variant not in cells[8]:
                continue
            count += 1
            new, base = cells[8][variant], cells[8][basename]
            ratios = [new[p] / base[p] for p in sorted(new) if p in base]
            processes = max(processes, len(ratios))
            eight.extend(ratios)
            bad = any(r > 0.98 for r in ratios)
            ratio = least(cells[1][variant]) / least(cells[1][basename])
            one.append(ratio)
            bad = bad or ratio > (1.05 if all(r <= 0.90 for r in ratios) else 1.02)
            if 16 in cells and variant in cells[16]:
                ratio = least(cells[16][variant]) / least(cells[16][basename])
                sixteen.append(ratio)
                bad = bad or ratio > 1.03
            outside += bad
        if count == 0:
            continue

        def span(ratios):
            return f"{min(ratios):.3f} to {max(ratios):.3f}" if ratios else ""

        print(f"| {n} | {count} | {processes} | {span(eight)} | {span(one)} | {span(sixteen)} | "
              f"{outside} |")


def read_guard(directory, label):
    times = defaultdict(dict)   # cell -> process -> microseconds
    facts = {}
    for path in sorted(glob.glob(os.path.join(directory, f"packed_blocks_guard_{label}_p*.csv"))):
        process = path.rsplit("_p", 1)[1].split(".")[0]
        with open(path) as f:
            for row in csv.DictReader(f):
                cell = (row["kernel"], row["type"], row["case"], row["variant"], int(row["callers"]))
                t = float(row["slowest_min_us"])
                times[cell][process] = min(times[cell].get(process, math.inf), t)
                facts.setdefault(cell, set()).add((row["workspace"], row["digest"]))
    return times, facts


def reached(cell):
    kernel, _, case, _, _ = cell
    return kernel in ("syrk", "herk", "syr2k", "her2k", "symm", "hemm") and case.startswith("512")


def guard(directory, before, after):
    b, bf = read_guard(directory, before)
    a, af = read_guard(directory, after)
    different = [c for c in b if c in a and bf[c] != af[c]]
    print(f"# cells {len(b)} before, {len(a)} after; digests or workspaces differ in "
          f"{len(different)}")
    for c in different:
        print("# DIFFERENT", c, bf[c], af[c])
    groups = defaultdict(list)
    for cell in b:
        if cell not in a:
            continue
        ratio = least(a[cell]) / least(b[cell])
        kind = "reached" if reached(cell) else "guard"
        groups[(kind, cell[3], cell[4])].append((ratio, cell))
    for key in sorted(groups):
        ratios = groups[key]
        mean = math.exp(sum(math.log(r) for r, _ in ratios) / len(ratios))
        print(f"{key[0]:8} {key[1]:24} callers {key[2]:2}: {len(ratios):3} cells, geometric mean "
              f"{mean:.4f}, range {min(r for r, _ in ratios):.3f} to {max(r for r, _ in ratios):.3f}")
        for ratio, cell in ratios:
            if key[0] == "reached" or ratio > 1.03 or ratio < 0.97:
                each_b = " ".join(f"{b[cell][p]:.1f}" for p in sorted(b[cell]))
                each_a = " ".join(f"{a[cell][p]:.1f}" for p in sorted(a[cell]))
                print(f"    {cell[0]:5} {cell[1]:10} {cell[2]:14} {ratio:.3f}  before {each_b}  "
                      f"after {each_a}")


def cases(directory, eltype, family, variant, lo, hi, mode="orders", basename="base"):
    found = {}
    for part in mode.split("+"):
        times, order, _ = read_fit(directory, eltype, part)
        found.update(by_callers(times, order, family, 1, 10**9))
    keys = sorted((c for c in found if lo <= c[4] <= hi),
                  key=lambda c: (c[4], c[3], c[5], c[1], c[2]))
    for case in keys:
        cells = found[case]
        text, notes, gain10 = [], [], False
        if 8 in cells and variant in cells[8]:
            new, base = cells[8][variant], cells[8][basename]
            ratios = [new[p] / base[p] for p in sorted(new) if p in base]
            gain10 = all(r <= 0.90 for r in ratios)
            if any(r > 0.98 for r in ratios):
                notes.append("8 callers")
            text.append("8 callers " + " ".join(f"{r:.3f}" for r in ratios))
        if 1 in cells and variant in cells[1]:
            new, base = cells[1][variant], cells[1][basename]
            ratio = least(new) / least(base)
            if ratio > (1.05 if gain10 else 1.02):
                notes.append("1 caller")
            each = " ".join(f"{new[p] / base[p]:.3f}" for p in sorted(new) if p in base)
            text.append(f"1 caller {ratio:.4f} ({each}), base {1e6 * least(base):.1f} us")
        if 16 in cells and variant in cells[16]:
            ratio = least(cells[16][variant]) / least(cells[16][basename])
            if ratio > 1.03:
                notes.append("16 callers")
            text.append(f"16 callers {ratio:.3f}")
        where = "in " if in_range(case + (0,), lo, hi) else "out"
        outside = "  OUTSIDE " + ", ".join(notes) if notes else ""
        print(f"{label(case + (0,))} {where} " + "; ".join(text) + outside)


def builds(directory, pattern, *labels):
    data = {name: read_guard(directory, name)[0] for name in labels}
    first = data[labels[0]]
    for cell in sorted(first, key=lambda c: (c[1], c[0], c[2], c[4], c[3])):
        name = f"{cell[0]} {cell[1]} {cell[2]} {cell[3]} {cell[4]}"
        if not re.search(pattern, name):
            continue
        print(f"{cell[0]} {cell[1]} {cell[2]}, `{cell[3]}`, callers {cell[4]}")
        for tree in labels:
            cell_times = data[tree].get(cell)
            if not cell_times:
                continue
            each = " ".join(f"{cell_times[p]:.1f}" for p in sorted(cell_times))
            print(f"    {tree:8} {each} | least {least(cell_times):.1f}, to {labels[0]} "
                  f"{least(cell_times) / least(first[cell]):.4f}")


def compositions(directory):
    routes = defaultdict(dict)   # case -> variant -> set of (digest, workspace, written)
    for path in sorted(glob.glob(os.path.join(directory, "packed_blocks_compositions_*.csv.route"))):
        with open(path) as f:
            for row in csv.DictReader(f):
                case = (row["kernel"], row["type"], row["case"])
                fact = (row["digest"], row["workspace"], row["written"])
                routes[case].setdefault(row["variant"], set()).add(fact)
    rule, plain = "fast avx512", "fast avx512, no blocks"
    digests = [c for c, v in routes.items()
               if {x[0] for x in v[rule]} != {x[0] for x in v[plain]} or len(v[rule]) > 1]
    reads = sorted(c for c, v in routes.items()
                   if {x[2] for x in v[rule]} != {x[2] for x in v[plain]})
    print(f"# routes of {len(routes)} cases; digests differ in {len(digests)}; "
          f"{len(reads)} cases read a rule:")
    for kernel, eltype, case in reads:
        print(f"#     {kernel} {eltype} {case}")
    times = defaultdict(lambda: defaultdict(dict))   # cell -> variant -> process -> us
    for path in sorted(glob.glob(os.path.join(directory, "packed_blocks_compositions_p*.csv"))):
        process = path.rsplit("_p", 1)[1].split(".")[0]
        with open(path) as f:
            for row in csv.DictReader(f):
                cell = (row["type"], row["kernel"], row["case"], int(row["callers"]))
                t = float(row["slowest_min_us"])
                per = times[cell][row["variant"]]
                per[process] = min(per.get(process, math.inf), t)
    by_count = defaultdict(list)
    for cell in sorted(times):
        new, base = times[cell][rule], times[cell][plain]
        ratio = least(new) / least(base)
        by_count[cell[3]].append(ratio)
        each = " ".join(f"{new[p] / base[p]:.3f}" for p in sorted(new) if p in base)
        print(f"{cell[1]:5} {cell[0]:10} {cell[2]:12} callers {cell[3]:2}: {least(base):9.1f} us, "
              f"by process {each}, least {ratio:.3f}")
    for count, ratios in sorted(by_count.items()):
        mean = math.exp(sum(math.log(r) for r in ratios) / len(ratios))
        print(f"# callers {count}: {len(ratios)} cells, geometric mean {mean:.4f}, range "
              f"{min(ratios):.3f} to {max(ratios):.3f}")


def main(args):
    kind = args[0]
    if kind == "fit":
        fit(*args[1:])
    elif kind == "bounds":
        directory, eltype, family, variant, lo, hi = args[1:7]
        bounds(directory, eltype, family, variant, int(lo), int(hi), *args[7:])
    elif kind == "orders":
        by_order(args[1], args[2], args[3], *args[4:])
    elif kind == "table":
        table(*args[1:])
    elif kind == "guard":
        guard(*args[1:])
    elif kind == "cases":
        directory, eltype, family, variant, lo, hi = args[1:7]
        cases(directory, eltype, family, variant, int(lo), int(hi), *args[7:])
    elif kind == "builds":
        builds(*args[1:])
    elif kind == "compositions":
        compositions(args[1])
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
