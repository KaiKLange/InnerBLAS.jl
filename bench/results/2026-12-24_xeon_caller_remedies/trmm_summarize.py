#!/usr/bin/env python3
"""Tables of the measurements of `trmm_fit.jl`.

    python3 trmm_summarize.py DIR MODE [CALLERS]

DIR holds the files `trmm_MODE_LABEL_TYPE_p<process>.csv`. A time of a cell is
the least over the two passes of the time of the slowest caller.

`blocks`, `left`: one line per case and number of callers with the time of
the base variant in milliseconds per process and, for every other variant,
its time over that of the base per process. The base is the packed driver
with the blocks of the packed algorithm (`blocks`), the unpacked route
(`left`, `op(A)` transposed) or the default tile (`left`, `op(A) = A`).
`tile`: the times of `Fast` with the measured label over those of `Fast()`
and of `Fast` with the profile of the table.
`right`: the least, the median and the greatest time over the placements and
processes of the unpacked route and of the packed driver, and packed over
unpacked for the three.
`blockfit` (with an optional element type in place of CALLERS): the column
blocks of the modes `blocks` and `left` against the bounds of a block rule.
`routes`: the time after over the time before per cell, with the least over
the processes of each label, the geometric means, and the cells outside
0.97 to 1.03.
`packs`: per case, variant and number of callers the times before in
milliseconds per process, the times after over the times before per
process, and the ratio of the least times over the processes; with MKL, the
time of the variant over that of MKL in the same process, before and after.
"""
import csv
import glob
import math
import os
import statistics
import sys
from collections import defaultdict


def read(directory, mode):
    cells = defaultdict(lambda: math.inf)
    digests = defaultdict(set)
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
                case = (row["type"], row["flags"], int(row["m"]), int(row["n"]), int(row["callers"]))
                key = (case, row["variant"], row["label"], row["process"], int(row["placement"]))
                cells[key] = min(cells[key], float(row["slowest"]))
                if row["variant"] != "mkl":
                    # The variants of a mode other than `routes` give equal bits.
                    digests[case[:4] + ((row["variant"],) if mode == "routes" else ())].add(row["digest"])
    return cells, digests


def ordered(items):
    return sorted(items, key=lambda c: (c[0], c[4], c[1], c[2], c[3]))


def per_process(cells, case, variant, label=None):
    return {(l, p): t for (c, v, l, p, _), t in cells.items()
            if c == case and v == variant and (label is None or l == label)}


def ratios(mode, cells, wanted):
    bases = {"blocks": ("nc=2048",), "left": ("unpacked", "default tile")}[mode]
    cases = {c for (c, _, _, _, _) in cells}
    for case in ordered(cases):
        if wanted and case[4] != wanted:
            continue
        variants = []
        for (c, v, _, _, _) in cells:
            if c == case and v not in variants:
                variants.append(v)
        base = next(b for b in bases if b in variants)
        reference = per_process(cells, case, base)
        processes = sorted(reference)
        line = "%-10s %s %4dx%-4d %2d callers  %s (ms) %s" % (
            case[0], case[1], case[2], case[3], case[4], base,
            " ".join("%.3f" % (1e3 * reference[p]) for p in processes))
        for v in variants:
            if v == base:
                continue
            times = per_process(cells, case, v)
            line += " | %s %s" % (v, " ".join(
                "%.3f" % (times[p] / reference[p]) if p in times else "-" for p in processes))
        print(line)


def block_columns(columns, n, nr=6, nc=2048):
    """The column block of `block_packed` for a rule of `columns` columns."""
    blocks = max(1, -(-n // columns))
    tiles = max(1, -(-(-(-n // blocks)) // nr))
    return nr * tiles if tiles < -(-nc // nr) else nc


def blockfit(directory, wanted_type):
    """Per type, candidate and shape: the times with the column blocks of the
    candidate over those with the blocks of the packed algorithm, the least
    and the greatest over the flags and the processes, with 8 callers and
    with one, and whether the shape meets the bounds: every case at most
    0.98 with 8 callers, and at most 1.02 with one caller, or 1.05 where the
    case is at most 0.90 with 8. A flag that fails them, or that lacks a
    caller count, has the mark `!`; the ratios are listed per process."""
    cells = {}
    for mode in ("blocks", "left"):
        cells.update(read(directory, mode)[0])
    candidates = (192, 256, 384, 512)
    shapes = sorted({(c[0], c[2], c[3]) for (c, v, _, _, _) in cells if v == "nc=2048"})
    for kind in sorted({s[0] for s in shapes}):
        if wanted_type and kind != wanted_type:
            continue
        for columns in candidates:
            print("%s, columns = %d" % (kind, columns))
            for (_, m, n) in [s for s in shapes if s[0] == kind]:
                nc = block_columns(columns, n)
                label = "columns=%d" % next(c for c in candidates if block_columns(c, n) == nc)
                if nc >= n:
                    print("  %4dx%-4d one block" % (m, n))
                    continue
                flags = sorted({c[1] for (c, v, _, _, _) in cells if c[0] == kind and c[2] == m and c[3] == n and v == label})
                text = "  %4dx%-4d" % (m, n)
                for flag in flags:
                    per = {}
                    for callers in (1, 8, 16):
                        case = (kind, flag, m, n, callers)
                        base = per_process(cells, case, "nc=2048")
                        times = per_process(cells, case, label)
                        per[callers] = [times[p] / base[p] for p in sorted(base) if p in times]
                    ok = bool(per[8]) and bool(per[1]) and max(per[8]) <= 0.98 and (
                        max(per[1]) <= 1.02 or (max(per[1]) <= 1.05 and max(per[8]) <= 0.90))
                    text += " | %s%s" % (flag, "" if ok else "!")
                    for callers in (8, 1, 16):
                        if per[callers]:
                            text += " %d: %s" % (callers, " ".join("%.3f" % x for x in per[callers]))
                print(text)


def tile(cells, wanted):
    cases = {c for (c, _, _, _, _) in cells}
    for case in ordered(cases):
        if wanted and case[4] != wanted:
            continue
        fast = per_process(cells, case, "Fast()")
        table = per_process(cells, case, "Fast(table)")
        line = "%-10s %s %4d %2d callers" % (case[0], case[1], case[2], case[4])
        for label in sorted({l for (l, _) in fast}):
            processes = sorted(p for p in fast if p[0] == label)
            line += " | %s Fast() (us) %s" % (label, " ".join("%.2f" % (1e6 * fast[p]) for p in processes))
            for name in ("Fast(table)", "Fast(measured)", "Fast(measured), workspace"):
                times = per_process(cells, case, name)
                line += "; %s/Fast() %s" % (name, " ".join("%.3f" % (times[p] / fast[p]) for p in processes))
            measured = per_process(cells, case, "Fast(measured)")
            line += "; measured/table %s" % " ".join("%.3f" % (measured[p] / table[p]) for p in processes)
        print(line)


def right(cells, wanted):
    cases = {c for (c, _, _, _, _) in cells}
    for case in ordered(cases):
        if wanted and case[4] != wanted:
            continue
        stats = {}
        for v in ("unpacked", "packed", "default", "mkl"):
            times = [t for (c, name, _, _, _), t in cells.items() if c == case and name == v]
            if times:
                stats[v] = (min(times), statistics.median(times), max(times), len(times))
        u, p = stats["unpacked"], stats["packed"]
        line = "%-8s %s %4dx%-4d %2d callers  unpacked (ms) %.3f %.3f %.3f  packed %.3f %.3f %.3f  packed/unpacked %.3f %.3f %.3f (%d times)" % (
            case[0], case[1], case[2], case[3], case[4], 1e3 * u[0], 1e3 * u[1], 1e3 * u[2],
            1e3 * p[0], 1e3 * p[1], 1e3 * p[2], p[0] / u[0], p[1] / u[1], p[2] / u[2], u[3])
        for v in ("default", "mkl"):
            if v in stats:
                line += "  %s %.3f %.3f" % (v, 1e3 * stats[v][0], 1e3 * stats[v][1])
        # Per placement: the median over the processes of packed over unpacked.
        placements = sorted({pl for (c, _, _, _, pl) in cells if c == case})
        parts = []
        for pl in placements:
            us = [t for (c, name, _, _, q), t in cells.items() if c == case and name == "unpacked" and q == pl]
            ps = [t for (c, name, _, _, q), t in cells.items() if c == case and name == "packed" and q == pl]
            if us and ps:
                parts.append("%d: %.3f" % (pl, statistics.median(ps) / statistics.median(us)))
        print(line + "  by placement " + ", ".join(parts))


def packs(cells, wanted):
    cases = {c for (c, _, _, _, _) in cells}
    for case in ordered(cases):
        if wanted and case[4] != wanted:
            continue
        mkl = per_process(cells, case, "mkl")
        for variant in ("Fast(table)", "BySize"):
            before = per_process(cells, case, variant, "before")
            after = per_process(cells, case, variant, "after")
            if not before:
                continue
            processes = sorted(p for (_, p) in before)
            line = "%-10s %s %4dx%-4d %2d callers %-11s before (ms) %s x MKL %s" % (
                case[0], case[1], case[2], case[3], case[4], variant,
                " ".join("%.3f" % (1e3 * before[("before", p)]) for p in processes),
                " ".join("%.2f" % (before[("before", p)] / mkl[("before", p)]) for p in processes))
            if after:
                both = [p for p in processes if ("after", p) in after]
                line += " | after/before %s least %.3f | after x MKL %s" % (
                    " ".join("%.3f" % (after[("after", p)] / before[("before", p)]) for p in both),
                    min(after.values()) / min(before.values()),
                    " ".join("%.2f" % (after[("after", p)] / mkl[("after", p)]) for p in both))
            print(line)


def routes(cells, digests, wanted):
    pooled = defaultdict(lambda: math.inf)
    for (case, variant, label, _, _), t in cells.items():
        pooled[(case, variant, label)] = min(pooled[(case, variant, label)], t)
    logs = defaultdict(list)
    outside = []
    for (case, variant, label), before in sorted(pooled.items(), key=lambda i: (ordered([i[0][0]]), i[0][1])):
        if label != "before" or (case, variant, "after") not in pooled:
            continue
        ratio = pooled[(case, variant, "after")] / before
        logs[(variant, case[4])].append(math.log(ratio))
        if not 0.97 <= ratio <= 1.03 and (not wanted or case[4] == wanted):
            outside.append("%-10s %s %4dx%-4d %2d callers %-12s before %.4f ms after %.4f ms ratio %.3f" % (
                case[0], case[1], case[2], case[3], case[4], variant, 1e3 * before,
                1e3 * pooled[(case, variant, "after")], ratio))
    for (variant, callers), values in sorted(logs.items()):
        print("geometric mean after/before, %-12s %2d callers: %.4f over %d cells" % (
            variant, callers, math.exp(sum(values) / len(values)), len(values)))
    print("cells outside 0.97 to 1.03: %d" % len(outside))
    for line in outside:
        print(line)
    mixed = [case for case, values in digests.items() if len(values) > 1]
    print("cells whose outputs differ between labels or processes: %d" % len(mixed))


def main(args):
    directory, mode = args[0], args[1]
    if mode == "blockfit":
        return blockfit(directory, args[2] if len(args) > 2 else "")
    wanted = int(args[2]) if len(args) > 2 else 0
    cells, digests = read(directory, mode)
    if mode in ("blocks", "left"):
        ratios(mode, cells, wanted)
    elif mode == "tile":
        tile(cells, wanted)
    elif mode == "right":
        right(cells, wanted)
    elif mode == "packs":
        packs(cells, wanted)
    else:
        routes(cells, digests, wanted)
    if mode != "routes":
        mixed = [case for case, values in digests.items() if len(values) > 1]
        print("cases whose outputs differ between variants or processes: %d %s" % (len(mixed), mixed[:5]))


if __name__ == "__main__":
    main(sys.argv[1:])
