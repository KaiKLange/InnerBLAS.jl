#!/usr/bin/env python3
"""Tables of the verification of the pass of 8 columns by builds.

    python3 thin_gemm_verify.py small|eight|guard|digests DIR BEFORE AFTER
    python3 thin_gemm_verify.py levels DIR VARIANT REGEX
    python3 thin_gemm_verify.py callers DIR TYPE CALLERS VARIANT LETTER
    python3 thin_gemm_verify.py first FILE BUILD...

`small`, `eight`, `guard` and `digests` read the files `fixed_<build>_p<k>.csv`
of `thin_gemm_fixed.jl` in DIR for the builds BEFORE of the tree before and
the builds AFTER of a tree with the pass, each a list of build labels with
commas (`b1,b2` and `c1,c2`): the least time in nanoseconds over the
processes of each build, and the ratio of the least over the builds after
to the least over the builds before. `small` lists the squares of orders 2
to 16, the shapes next to the rule and 32 x 8 x 8, and marks a cell outside
the rule with `ABOVE` when every build after is above every build before
by more than 2% of the least before, and with `RATIO` when the ratio is
above 1.03. `guard` lists the
guard rows of the four types and every kernel in the files. `digests`
counts the cases whose output digests differ between the files.

`levels` prints the time of each process of each build in nanoseconds for
the cases of the files `fixed_<build>_p<k>.csv` whose type, kernel and
case match REGEX.

`callers` reads the files `thin_gemm_eight_<build>_<TYPE>_v_t8_p<k>.csv` of
`thin_gemm_run.sh` (mode `eight`, tag `v`, one label per build) in DIR for
the builds whose labels start with `b` (before) and with LETTER (after):
the least time in microseconds over the sets of operands per build with
CALLERS callers, the ratio of the pooled least times, the greatest ratio of
a build after to the least before (`worst`), and the time of the builds
after over that of MKL.

`first` reads lines `build,type,quantity,seconds` of
`thin_gemm_first_call.jl ... fast` and prints, per build and type, the
sorted totals of the first calls with `Fast()` over the processes.
"""
import collections
import csv
import glob
import math
import re
import sys


def data_files(pattern):
    paths = sorted(glob.glob(pattern))
    if not paths:
        sys.exit(f"No measurement files match {pattern}")
    return paths


def fixed(mode, directory, before, after):
    times = collections.defaultdict(dict)
    digests = collections.defaultdict(set)
    for name in data_files(directory + "/fixed_*_p*.csv"):
        with open(name) as handle:
            for row in csv.DictReader(line for line in handle if not line.startswith("#")):
                if mode in ("small", "eight") and row["kernel"] != "gemm!":
                    continue
                case = row["case"] if row["kernel"] == "gemm!" else row["kernel"] + " " + row["case"]
                key = (row["group"], row["type"], case, row["variant"])
                times[key][row["label"]] = min(float(row["ns_min"]),
                                               times[key].get(row["label"], math.inf))
                digests[key].add(row["digest"])
    if mode == "digests":
        differing = [key for key, values in digests.items() if len(values) > 1]
        print("cases", len(digests), "with differing digests", len(differing))
        return

    def in_rule(element, case):
        m, n, _ = (int(x) for x in case.split()[0].split("x"))
        return case.endswith("NN") and n == 8 and m <= (8 if element == "Float64" else 16)

    elements = ("Float64", "Float32")
    if mode == "guard":
        elements += ("ComplexF32", "ComplexF64")
    for variant in ("profile", "fast-profile", "fast"):
        every = []
        for element in elements:
            rows, logs = [], []
            for (group, element2, case, variant2), cell in times.items():
                if element2 != element or variant2 != variant:
                    continue
                if not all(label in cell for label in before + after):
                    continue
                if mode == "small" and not (group == "small" or case == "32x8x8 NN"):
                    continue
                if mode in ("eight", "guard") and group != mode:
                    continue
                least_before = min(cell[label] for label in before)
                greatest_before = max(cell[label] for label in before)
                least_after = min(cell[label] for label in after)
                flag = ""
                if group != "guard" and variant != "fast" and in_rule(element, case):
                    flag = "rule"
                else:
                    if least_after > greatest_before + 0.02 * least_before:
                        flag += "ABOVE "
                    if least_after / least_before > 1.03:
                        flag += "RATIO"
                    logs.append(math.log(least_after / least_before))
                rows.append("%-10s %-12s %-22s" % (element, variant, case) +
                            "".join(" %9.1f" % cell[label] for label in before) + " |" +
                            "".join(" %9.1f" % cell[label] for label in after) +
                            "  %5.3f  %s" % (least_after / least_before, flag))
            if rows:
                print("%-10s %-12s %-22s" % ("type", "variant", "case") +
                      "".join(" %9s" % label for label in before) + " |" +
                      "".join(" %9s" % label for label in after) + "  ratio")
                print("\n".join(rows))
            if logs:
                print("geometric mean of the ratios outside the rule: %.4f over %d cells" % (
                    math.exp(sum(logs) / len(logs)), len(logs)))
            every += logs
        if mode == "guard" and every:
            print("%s, all types: geometric mean %.4f over %d cells" % (
                variant, math.exp(sum(every) / len(every)), len(every)))


def levels(directory, variant, pattern):
    cells = collections.defaultdict(lambda: collections.defaultdict(list))
    for name in data_files(directory + "/fixed_*_p*.csv"):
        with open(name) as handle:
            for row in csv.DictReader(line for line in handle if not line.startswith("#")):
                case = " ".join((row["type"], row["kernel"], row["case"]))
                if row["variant"] == variant and re.search(pattern, case):
                    cells[case][row["label"]].append(float(row["ns_min"]))
    for case, cell in cells.items():
        print("%-28s" % case + "".join(
            " | %s %s" % (label, " ".join("%.1f" % x for x in cell[label]))
            for label in sorted(cell)))


def callers(directory, element, count, variant, letter):
    cells = collections.defaultdict(lambda: collections.defaultdict(list))
    order = []
    for name in data_files(directory + "/thin_gemm_eight_*_%s_v_t8_p*.csv" % element):
        with open(name) as handle:
            for row in csv.DictReader(handle):
                if row["callers"] != count or row["variant"] not in (variant, "mkl"):
                    continue
                if row["case"] not in order:
                    order.append(row["case"])
                cells[(row["case"], row["variant"])][row["label"]].append(
                    float(row["slowest_min_us"]))
    labels = sorted({label for cell in cells.values() for label in cell})
    before = [label for label in labels if label[0] == "b"]
    after = [label for label in labels if label[0] == letter]
    if not before or not after:
        sys.exit(f"Need both b and {letter} builds for {element} with {count} callers")
    width = 8 if element == "Float64" else 16
    print("%s, %s callers, %s; us" % (element, count, variant))
    print("%-14s " % "case" + " ".join("%8s" % label for label in before + after) +
          "   pooled  worst  after/mkl")
    inside, outside = [], []
    for case in order:
        least = {label: min(values) for label, values in cells[(case, variant)].items()}
        if not all(label in least for label in before + after):
            continue
        mkl = [min(values) for label, values in cells[(case, "mkl")].items()
               if label in before + after]
        least_before = min(least[label] for label in before)
        pooled = min(least[label] for label in after) / least_before
        worst = max(least[label] for label in after) / least_before
        rows = int(case.split("x")[0])
        (inside if rows <= width else outside).append((pooled, worst))
        print("%-14s " % case + " ".join("%8.3f" % least[label] for label in before + after) +
              "   %5.3f  %5.3f  %5.2f %s" % (
                  pooled, worst, min(least[label] for label in after) / min(mkl),
                  "rule" if rows <= width else ""))
    if not inside and not outside:
        sys.exit(f"No matching cases for {element}, {variant} with {count} callers")
    for name, group in (("rule", inside), ("outside", outside)):
        if group:
            print("%s: pooled %.3f to %.3f, worst %.3f, geometric mean %.4f over %d" % (
                name, min(p for p, _ in group), max(p for p, _ in group),
                max(w for _, w in group),
                math.exp(sum(math.log(p) for p, _ in group) / len(group)), len(group)))


def first(name, builds):
    totals = collections.defaultdict(list)
    with open(name) as handle:
        for row in csv.reader(handle):
            if len(row) == 4 and row[2] == "fast total":
                totals[(row[0], row[1])].append(float(row[3]))
    for element in ("Float64", "Float32"):
        for build in builds:
            values = sorted(totals[(build, element)])
            print("%-8s %-3s %s" % (element, build, " ".join("%.3f" % v for v in values)))


def main(argv):
    if argv[1] == "callers":
        callers(*argv[2:7])
    elif argv[1] == "levels":
        levels(*argv[2:5])
    elif argv[1] == "first":
        first(argv[2], argv[3:])
    else:
        fixed(argv[1], argv[2], argv[3].split(","), argv[4].split(","))


if __name__ == "__main__":
    main(sys.argv)
