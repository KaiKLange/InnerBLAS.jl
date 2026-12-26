#!/usr/bin/env python3
"""Markdown tables of the measurements of `trmm_fit.jl` and
`trmm_first_call.jl`, as the record shows them.

    python3 trmm_tables.py DIR blocks TYPE COLUMNS
    python3 trmm_tables.py DIR left TYPE
    python3 trmm_tables.py DIR packs TYPE [VARIANT]
    python3 trmm_tables.py DIR tile
    python3 trmm_tables.py DIR first
    python3 trmm_tables.py DIR routes
    python3 trmm_tables.py DIR cells MODE [ABOVE]
    python3 trmm_tables.py DIR right

DIR holds the files `trmm_MODE_LABEL_TYPE_p<process>.csv` and
`trmm_first_call_LABEL.csv`. A time of a cell in a process is the least over
the two passes of the time of the slowest caller. A ratio is taken within
one process, and a ratio "by the least" divides the least times over the
processes.

`blocks`: the time with equal column blocks of at most COLUMNS columns over
the time with the blocks of the packed algorithm, for the modes `blocks` and
`left`. `left`: the time of the packed driver over that of the unpacked
route (`op(A)` transposed or conjugated) or of the default tile
(`op(A) = A`), and whether `TRMM_LEFT_TILE_PACK` packs the shape. `packs`:
the times before, the times after over those before, and the times over
those of MKL. `tile`: `Fast` with the label `:measured` over `Fast` with the
profile of the table, before and after. `first`: the bytes of the package
image, the load time and the sums of the first calls per element type.
`routes`: the times after over those before of the mode `routes` by variant
and caller count, by the least and by the median over the processes of a
tree, for the cells whose route is the same in both trees, and the range
for the other cells. `cells`: every cell of the mode MODE (`routes` or
`packs`) in DIR whose route is the same in both trees, with the time of each
process, as for the repeat of selected cells; with ABOVE only the cells
whose ratio by the least is above it. VARIANT of `packs` is
`Fast(table)` or `BySize` and keeps the rows of that variant. `right`: for
the mode `right`, the least and the largest ratio of the packed driver to
the unpacked route over the processes and the placements, and the times
over that of MKL at the first placement.
"""
import csv
import glob
import math
import os
import statistics
import sys
from collections import defaultdict

PACK = {"ComplexF32": (960, 192, 192), "ComplexF64": (960, 480, 512)}


def read(directory, mode):
    """(type, flags, m, n, callers, variant, label, process) -> seconds."""
    cells = defaultdict(lambda: math.inf)
    for path in sorted(glob.glob(os.path.join(directory, f"trmm_{mode}_*.csv"))):
        with open(path, newline="") as handle:
            lines = csv.reader(handle)
            header = next(lines)
            at = header.index("variant")
            for fields in lines:
                # The name of a variant can hold a comma.
                extra = len(fields) - len(header)
                fields = fields[:at] + [",".join(fields[at:at + extra + 1])] + fields[at + extra + 1:]
                row = dict(zip(header, fields))
                key = (row["type"], row["flags"], int(row["m"]), int(row["n"]), int(row["callers"]),
                       row["variant"], row["label"], row["process"])
                cells[key] = min(cells[key], float(row["slowest"]))
    return cells


def processes(cells, case, variant, label=None):
    """process -> seconds of one variant of a case (type, flags, m, n, callers)."""
    return {k[7]: t for k, t in cells.items()
            if k[:5] == case and k[5] == variant and (label is None or k[6] == label)}


def ratios(top, bottom):
    return [top[p] / bottom[p] for p in sorted(bottom, key=process_order) if p in top]


def process_order(p):
    return (len(p), p)


def listed(values, digits=3):
    return ", ".join(f"{v:.{digits}f}" for v in values) if values else "–"


def shape(m, n):
    return f"{m} × {n}"


def block_columns(columns, n, nr=6, nc=2048):
    """The column block of `block_packed` for a rule of `columns` columns."""
    blocks = max(1, -(-n // columns))
    tiles = max(1, -(-(-(-n // blocks)) // nr))
    return nr * tiles if tiles < -(-nc // nr) else nc


def blocks(directory, kind, columns):
    cells = read(directory, "blocks")
    cells.update(read(directory, "left"))
    candidates = (192, 256, 384, 512)
    cases = sorted({k[:4] for k in cells if k[0] == kind and k[5] == "nc=2048"},
                   key=lambda c: (c[2], c[3], c[1]))
    print("| Shape | Flags | 8 callers | One caller | One caller, by the least | 16 callers |")
    print("|:--|:--|:--|:--|--:|:--|")
    for (_, flags, m, n) in cases:
        nc = block_columns(columns, n)
        if nc >= n:
            continue
        label = "columns=%d" % next(c for c in candidates if block_columns(c, n) == nc)
        per = {}
        for callers in (8, 1, 16):
            case = (kind, flags, m, n, callers)
            per[callers] = (processes(cells, case, label), processes(cells, case, "nc=2048"))
        if not per[8][0]:
            continue
        one = [p for p in per[1][1] if p not in ("16",) and p in per[1][0]]
        least = min(per[1][0][p] for p in one) / min(per[1][1][p] for p in one) if one else math.nan
        print(f"| {shape(m, n)} | `{flags}` | {listed(ratios(*per[8]))} | {listed(ratios(*per[1]))} | "
              f"{least:.3f} | {listed(ratios(*per[16]))} |")


def tile_packs(kind, flags, m, n):
    stored, transposed, thin = PACK[kind]
    if flags[2] == "N":
        return m >= stored and 4 * n >= m
    return m >= transposed and (4 * n >= m if m >= thin else n >= m)


def left(directory, kind):
    cells = read(directory, "left")
    cases = sorted({k[:4] for k in cells if k[0] == kind and k[5] == "nc=2048"},
                   key=lambda c: (c[1][2] == "N", c[2], c[3], c[1]))
    print("| Shape | Flags | Base | Packs | 8 callers | One caller | 16 callers |")
    print("|:--|:--|:--|:--|:--|:--|:--|")
    for (_, flags, m, n) in cases:
        base = "default tile" if flags[2] == "N" else "unpacked"
        row = []
        for callers in (8, 1, 16):
            case = (kind, flags, m, n, callers)
            row.append(listed(ratios(processes(cells, case, "nc=2048"), processes(cells, case, base))))
        print(f"| {shape(m, n)} | `{flags}` | {base} | {'yes' if tile_packs(kind, flags, m, n) else 'no'} | "
              + " | ".join(row) + " |")


def packs(directory, kind, only=None):
    cells = read(directory, "packs")
    cases = sorted({k[:4] for k in cells if k[0] == kind}, key=lambda c: (c[1][2] == "N", c[2], c[3], c[1]))
    print("| Shape | Flags | Variant | Packs | Before, 8 callers (ms) | After / before, 8 callers | "
          "After / before, one caller | × MKL before, 8 callers | × MKL after, 8 callers |")
    print("|:--|:--|:--|:--|:--|:--|:--|:--|:--|")
    for (_, flags, m, n) in cases:
        for variant in ("Fast(table)", "BySize") if only is None else (only,):
            eight = (kind, flags, m, n, 8)
            before, after = processes(cells, eight, variant, "before"), processes(cells, eight, variant, "after")
            if not before:
                continue
            one = (kind, flags, m, n, 1)
            mkl_before = processes(cells, eight, "mkl", "before")
            mkl_after = processes(cells, eight, "mkl", "after")
            name = "`Fast` with the profile" if variant == "Fast(table)" else "`BySize`"
            print(f"| {shape(m, n)} | `{flags}` | {name} | {'yes' if tile_packs(kind, flags, m, n) else 'no'} | "
                  f"{listed([1e3 * before[p] for p in sorted(before)])} | {listed(ratios(after, before))} | "
                  f"{listed(ratios(processes(cells, one, variant, 'after'), processes(cells, one, variant, 'before')))} | "
                  f"{listed(ratios(before, mkl_before), 2)} | {listed(ratios(after, mkl_after), 2)} |")


def tile(directory):
    cells = read(directory, "tile")
    cases = sorted({k[:4] for k in cells}, key=lambda c: (c[0], c[1], c[2]))
    print("| Type | Flags | Order | Before, one caller | Before, 8 callers | After, one caller | After, 8 callers | "
          "After, with a workspace, 8 callers |")
    print("|:--|:--|--:|:--|:--|:--|:--|:--|")
    for (kind, flags, m, n) in cases:
        row = []
        for label, top in (("before", "Fast(measured)"), ("after", "Fast(measured)"),
                           ("after", "Fast(measured), workspace")):
            for callers in ((1, 8) if top == "Fast(measured)" else (8,)):
                case = (kind, flags, m, n, callers)
                row.append(listed(ratios(processes(cells, case, top, label),
                                         processes(cells, case, "Fast(table)", label))))
        print(f"| {kind} | `{flags}` | {m} | " + " | ".join(row) + " |")


def first(directory):
    values = defaultdict(list)
    for label in ("before", "after"):
        path = os.path.join(directory, f"trmm_first_call_{label}.csv")
        if not os.path.isfile(path):
            continue
        with open(path, newline="") as handle:
            for fields in csv.reader(handle):
                values[(fields[0], fields[1], fields[2])].append(float(fields[3]))
    print("| Type | Quantity | Before | After |")
    print("|:--|:--|:--|:--|")
    kinds = sorted({k[1] for k in values})
    names = (("image bytes", "bytes of the package image", 0), ("load", "load (s)", 3),
             ("fast total", "first calls with `Fast()` (s)", 3),
             ("fast avx512 total", "first calls with `Fast` and the profile (s)", 2))
    for kind in kinds:
        for quantity, name, digits in names:
            print(f"| {kind} | {name} | {listed(values[('before', kind, quantity)], digits)} | "
                  f"{listed(values[('after', kind, quantity)], digits)} |")
    for quantity, name, digits in names[1:]:
        sums = []
        for label in ("before", "after"):
            runs = [values[(label, kind, quantity)] for kind in kinds]
            sums.append(listed([sum(r[i] for r in runs) for i in range(min(map(len, runs)))], digits)
                        if all(runs) else "–")
        print(f"| all four | {name} | {sums[0]} | {sums[1]} |")


NAMES = {"fast backend": "`Fast()`", "Fast(table)": "`Fast` with the profile", "BySize": "`BySize`"}


def changed(kind, flags, m, n, variant):
    """Whether the route of a cell differs between the trees."""
    if variant == "fast backend" or flags[0] != "L":
        return False
    if kind in PACK:
        return tile_packs(kind, flags, m, n)
    return kind == "Float64" and 768 <= min(m, n) and max(m, n) <= 1000


def trees(cells, case, variant):
    return [[t for _, t in sorted(processes(cells, case, variant, label).items(),
                                  key=lambda item: process_order(item[0]))]
            for label in ("before", "after")]


def mean(logs):
    return math.exp(sum(logs) / len(logs)) if logs else math.nan


def routes(directory):
    cells = read(directory, "routes")
    groups = defaultdict(lambda: ([], [], []))
    for key in sorted({k[:6] for k in cells}):
        before, after = trees(cells, key[:5], key[5])
        if not before or not after:
            continue
        same, medians, other = groups[(key[5], key[4])]
        ratio = min(after) / min(before)
        if changed(*key[:4], key[5]):
            other.append(ratio)
        else:
            same.append(ratio)
            medians.append(statistics.median(after) / statistics.median(before))
    print("| Variant | Callers | Cells of the same route | Geometric mean | Least | Largest | Above 1.03 | "
          "Above 1.02 | Geometric mean of the medians | Cells of another route | Their least | Their largest |")
    print("|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|")
    for (variant, callers), (same, medians, other) in sorted(groups.items()):
        ends = f"{min(other):.3f} | {max(other):.3f}" if other else "– | –"
        print(f"| {NAMES[variant]} | {callers} | {len(same)} | {mean([math.log(r) for r in same]):.3f} | "
              f"{min(same):.3f} | {max(same):.3f} | {sum(r > 1.03 for r in same)} | "
              f"{sum(r > 1.02 for r in same)} | {mean([math.log(r) for r in medians]):.3f} | "
              f"{len(other)} | {ends} |")


def cells_table(directory, mode, bound=0.0):
    cells = read(directory, mode)
    print("| Type | Flags | Shape | Variant | Callers | By the least | By the median | Before (ms) | After (ms) |")
    print("|:--|:--|:--|:--|--:|--:|--:|:--|:--|")
    above = defaultdict(int)
    count = 0
    for key in sorted({k[:6] for k in cells if k[5] != "mkl"}):
        before, after = trees(cells, key[:5], key[5])
        if not before or not after or changed(*key[:4], key[5]):
            continue
        ratio = min(after) / min(before)
        count += 1
        above[1.02] += ratio > 1.02
        above[1.03] += ratio > 1.03
        digits = 4 if min(before) < 1e-3 else 3
        if ratio <= bound:
            continue
        print(f"| {key[0]} | `{key[1]}` | {shape(key[2], key[3])} | {NAMES[key[5]]} | {key[4]} | {ratio:.3f} | "
              f"{statistics.median(after) / statistics.median(before):.3f} | "
              f"{listed([1e3 * t for t in before], digits)} | {listed([1e3 * t for t in after], digits)} |")
    print(f"\n{count} cells, {above[1.02]} above 1.02 and {above[1.03]} above 1.03 by the least.")


def right(directory):
    cells = defaultdict(lambda: math.inf)
    for path in sorted(glob.glob(os.path.join(directory, "trmm_right_*.csv"))):
        with open(path, newline="") as handle:
            for row in csv.DictReader(handle):
                key = (row["flags"], int(row["m"]), int(row["n"]), int(row["callers"]), row["variant"],
                       row["placement"], row["process"])
                cells[key] = min(cells[key], float(row["slowest"]))
    shapes = sorted({k[:3] for k in cells}, key=lambda c: (c[1] != c[2], c[1] if c[1] != c[2] else 0, c[2], c[0]))
    runs = sorted({k[5:] for k in cells})
    print("| Shape | Flags | Packed / unpacked, 8 callers | Packed / unpacked, one caller | "
          "Unpacked × MKL, 8 callers | Packed × MKL, 8 callers |")
    print("|:--|:--|:--|:--|:--|:--|")
    for flags, m, n in shapes:
        row = []
        for callers in (8, 1):
            case = (flags, m, n, callers)
            rs = [cells[case + ("packed",) + r] / cells[case + ("unpacked",) + r]
                  for r in runs if case + ("packed",) + r in cells]
            row.append(f"{min(rs):.3f} to {max(rs):.3f}")
        for variant in ("unpacked", "packed"):
            rs = [cells[(flags, m, n, 8, variant, "0", p)] / cells[(flags, m, n, 8, "mkl", "0", p)]
                  for p in sorted({r[1] for r in runs}) if (flags, m, n, 8, "mkl", "0", p) in cells]
            row.append(listed(rs, 2))
        print(f"| {shape(m, n)} | `{flags}` | " + " | ".join(row) + " |")


def main(args):
    directory, table = args[0], args[1]
    if table == "blocks":
        blocks(directory, args[2], int(args[3]))
    elif table == "left":
        left(directory, args[2])
    elif table == "packs":
        packs(directory, args[2], args[3] if len(args) > 3 else None)
    elif table == "tile":
        tile(directory)
    elif table == "first":
        first(directory)
    elif table == "routes":
        routes(directory)
    elif table == "right":
        right(directory)
    elif table == "cells":
        cells_table(directory, args[2], float(args[3]) if len(args) > 3 else 0.0)
    else:
        raise SystemExit(f"unknown table {table}")


if __name__ == "__main__":
    main(sys.argv[1:])
