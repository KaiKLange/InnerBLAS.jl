#!/usr/bin/env python3
"""Tables of the files that `thin_gemm_run.sh` and `thin_gemm_first_call.jl` write.

    python3 thin_gemm_summarize.py grid NUM DEN FILE...
    python3 thin_gemm_summarize.py list BASE FILE...
    python3 thin_gemm_summarize.py columns FILE...
    python3 thin_gemm_summarize.py pair NUM_LABEL DEN_LABEL VARIANT FILE...
    python3 thin_gemm_summarize.py eight NUM_LABEL DEN_LABEL VARIANT FILE...
    python3 thin_gemm_summarize.py first BEFORE.csv AFTER.csv

A time is the least over the given files, the processes, of the column
`slowest_min_us`, and a ratio is printed times 100 as "one caller/all
callers". `grid` prints, per element type, flags and count of rows, the
ratio of the variant NUM to the variant DEN by columns and inner steps.
`list` prints per case the time of the variant BASE with one caller, the
route of its `BySize`, and the ratio of every other variant to it.
`columns` prints, per element type and count of columns of the mode
`columns`, the range of the ratio of the variant `eight` to the variant
`profile` by the vectors of rows and the inner steps. `pair` prints per
case the ratio of VARIANT between the files of two labels, and `eight`
the same ratio for the outputs of 8 columns of the mode `eight` by rows
and inner steps. `first` prints
the least of the processes of each quantity of two files of first calls.
"""
import collections
import csv
import re
import sys


def least(files, key):
    times = collections.defaultdict(lambda: float("inf"))
    routes, order = {}, []
    for name in files:
        with open(name) as handle:
            for row in csv.DictReader(handle):
                k = key(row)
                if k is None:
                    continue
                if k not in times:
                    order.append(k)
                times[k] = min(times[k], float(row["slowest_min_us"]))
                routes[k] = row["route"]
    return times, routes, order


def shape(row):
    m, n, k, flags = re.match(r"(\d+)x(\d+)x(\d+) (\w+)", row["case"]).groups()
    return int(m), int(n), int(k), flags


def is_gemm(row):
    return row["kernel"] == "gemm!"


def cell(a, b):
    return "%3.0f" % (100 * a / b) if a < float("inf") and b < float("inf") else "  -"


def grid(num, den, files):
    def key(row):
        if not is_gemm(row):
            return None
        m, n, k, flags = shape(row)
        return (row["type"], flags, m, n, k, int(row["callers"]) > 1, row["variant"])

    times, _, _ = least(files, key)
    for group in sorted({k[:3] for k in times}):
        columns = sorted({k[3] for k in times if k[:3] == group})
        steps = sorted({k[4] for k in times if k[:3] == group})
        print("%s %s, %d rows: %s/%s by columns (lines) and inner steps" %
              (group[0], group[1], group[2], num, den))
        print("       " + " ".join("%9d" % k for k in steps))
        for n in columns:
            cells = []
            for k in steps:
                pair = [cell(times[group + (n, k, many, num)], times[group + (n, k, many, den)])
                        for many in (False, True)]
                cells.append("%9s" % "/".join(pair))
            print("%6d " % n + " ".join(cells))


def listing(base, files):
    def key(row):
        return (row["type"], row["class"], row["kernel"], row["case"],
                int(row["callers"]) > 1, row["variant"])

    times, routes, order = least(files, key)
    variants = []
    for k in order:
        if k[5] != base and k[5] not in variants:
            variants.append(k[5])
    print("%-46s %10s %9s " % ("case", base + " us", "route") +
          " ".join("%13s" % v for v in variants))
    seen = set()
    for k in order:
        case = k[:4]
        if case in seen or times[case + (False, base)] == float("inf"):
            continue
        seen.add(case)
        cells = ["%13s" % "/".join(cell(times[case + (many, v)], times[case + (many, base)])
                                   for many in (False, True)) for v in variants]
        print("%-46s %10.1f %9s " % (" ".join((case[0], case[2], case[3])),
                                     times[case + (False, base)],
                                     routes.get(case + (False, base), "")) + " ".join(cells))


def columns(files):
    def key(row):
        if row["mode"] != "columns":
            return None
        m, n, k, _ = shape(row)
        return (row["type"], m, n, k, int(row["callers"]) > 1, row["variant"])

    times, _, _ = least(files, key)
    width = {"Float64": 8, "Float32": 16}
    classes = (("1 vector", lambda v: v <= 1), ("2, 3 vectors", lambda v: 1 < v <= 3),
               ("4 vectors", lambda v: v > 3))
    print("%-8s %7s %-13s %14s %14s" % ("type", "columns", "rows", "8 steps", "64 to 4096"))
    for T in sorted({k[0] for k in times}):
        for n in sorted({k[2] for k in times if k[0] == T}):
            for name, rows in classes:
                cells = []
                for steps in (lambda k: k == 8, lambda k: k >= 64):
                    ratios = [times[k] / times[k[:5] + ("profile",)] for k in list(times)
                              if k[0] == T and k[2] == n and k[5] == "eight" and
                              rows(k[1] / width[T]) and steps(k[3])]
                    cells.append("%.2f to %.2f" % (min(ratios), max(ratios)) if ratios else "-")
                print("%-8s %7d %-13s %14s %14s" % (T, n, name, cells[0], cells[1]))


def pair(num, den, variant, files):
    def key(row):
        if row["variant"] != variant or row["label"] not in (num, den):
            return None
        return (row["type"], row["class"], row["kernel"], row["case"],
                int(row["callers"]) > 1, row["label"])

    times, _, order = least(files, key)
    print("%-10s %-46s %12s %9s" % ("class", "case", den + " us", num + "/" + den))
    seen = set()
    for k in order:
        case = k[:4]
        if case in seen:
            continue
        seen.add(case)
        print("%-10s %-46s %12.1f %9s" %
              (case[1], " ".join((case[0], case[2], case[3])), times[case + (False, den)],
               "/".join(cell(times[case + (many, num)], times[case + (many, den)])
                        for many in (False, True))))


def eight(num, den, variant, files):
    def key(row):
        if row["mode"] != "eight" or row["variant"] != variant or row["label"] not in (num, den):
            return None
        m, _, k, _ = shape(row)
        return (row["type"], m, k, int(row["callers"]) > 1, row["label"])

    times, _, _ = least(files, key)
    for T in sorted({k[0] for k in times}):
        steps = sorted({k[2] for k in times if k[0] == T})
        print("%s, %s: %s/%s by rows (lines) and inner steps" % (T, variant, num, den))
        print("       " + " ".join("%9d" % k for k in steps))
        for m in sorted({k[1] for k in times if k[0] == T}):
            cells = ["%9s" % "/".join(cell(times[(T, m, k, many, num)], times[(T, m, k, many, den)])
                                      for many in (False, True)) for k in steps]
            print("%6d " % m + " ".join(cells))


def first(before, after):
    def read(name):
        values, order = collections.defaultdict(lambda: float("inf")), []
        with open(name) as handle:
            for row in csv.reader(handle):
                if len(row) != 4:
                    continue
                k = (row[1], row[2])
                if k not in values:
                    order.append(k)
                values[k] = min(values[k], float(row[3]))
        return values, order

    b, order = read(before)
    a, _ = read(after)
    print("| Type | Quantity | Before | After |\n| --- | --- | --- | --- |")
    for k in order:
        form = "| %s | %s | %d | %d |" if k[1] == "image bytes" else "| %s | %s | %.3f | %.3f |"
        print(form % (k[0], k[1], b[k], a[k]))


def main(args):
    if len(args) >= 4 and args[0] == "grid":
        grid(args[1], args[2], args[3:])
    elif len(args) >= 3 and args[0] == "list":
        listing(args[1], args[2:])
    elif len(args) >= 2 and args[0] == "columns":
        columns(args[1:])
    elif len(args) >= 5 and args[0] == "pair":
        pair(args[1], args[2], args[3], args[4:])
    elif len(args) >= 5 and args[0] == "eight":
        eight(args[1], args[2], args[3], args[4:])
    elif len(args) == 3 and args[0] == "first":
        first(args[1], args[2])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
