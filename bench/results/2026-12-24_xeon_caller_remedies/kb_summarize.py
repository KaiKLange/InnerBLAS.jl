#!/usr/bin/env python3
"""Tables of the measurements of the blocks of the rows of `A`.

    python3 kb_summarize.py fit DATA_DIRECTORY
    python3 kb_summarize.py profile DATA_DIRECTORY
    python3 kb_summarize.py selected DATA_DIRECTORY
    python3 kb_summarize.py candidates DATA_DIRECTORY

`fit` and `selected` read `kb_fit_*.csv` (`kb_fit.jl` in the mode `fit`),
`profile` reads `kb_profile_before_*.csv` and `kb_profile_after_*.csv`, and
`candidates` reads `kb_candidates_before.csv` and `kb_candidates_after.csv`
(`kb_candidates.jl`). The time of a case,
variant and caller count in one process is the median over its passes and
repeats of the least time over the rounds of the slowest caller; the time of
a table is the median of those of the processes unless the table names the
processes.
"""
import csv
import glob
import math
import os
import re
import statistics
import sys
from collections import defaultdict

GRID = ("thin", "small", "few rows")
PRESENT = {"Float32": "KB=16", "Float64": "KB=8", "ComplexF32": "KB=8", "ComplexF64": "KB=4"}
# The packing thresholds of the transposed rank-k updates of `:avx512`:
# least order, least inner steps, least work (rows, columns, steps).
THRESHOLDS = {"Float32": (64, 3, 0), "Float64": (48, 0, 32**3), "ComplexF32": (32, 0, 32**3)}


def read(pattern):
    """(type, kernel, case, class, variant, callers) -> {process: [times]}"""
    times = defaultdict(lambda: defaultdict(list))
    for path in sorted(glob.glob(pattern)):
        process = re.search(r"_p(\d+)\.csv$", path).group(1)
        with open(path, newline="") as f:
            for row in csv.DictReader(f):
                key = (row["type"], row["kernel"], row["case"], row["class"], row["variant"],
                       int(row["callers"]))
                times[key][process].append(float(row["slowest_min_us"]))
    return times


def by_process(times, key):
    return {p: statistics.median(v) for p, v in sorted(times[key].items())}


def value(times, key):
    return statistics.median(by_process(times, key).values())


def geomean(values):
    return math.exp(sum(math.log(v) for v in values) / len(values))


def fmt(x):
    return f"{x:.3g}" if x < 100 else f"{x:.0f}"


def fit(directory):
    times = read(os.path.join(directory, "kb_fit_*.csv"))
    keys = sorted(times)
    types = [t for t in ("Float32", "Float64", "ComplexF32", "ComplexF64")
             if any(k[0] == t for k in keys)]
    for T in types:
        variants = sorted({k[4] for k in keys if k[0] == T and k[4].startswith("KB=")},
                          key=lambda v: int(v[3:]))
        cases = sorted({(k[3], k[1], k[2]) for k in keys if k[0] == T},
                       key=lambda c: (c[0] not in GRID, c[0], c[1],
                                      [int(x) for x in re.findall(r"\d+", c[2])], c[2]))
        print(f"\n## {T}: present {PRESENT[T]}\n")
        print("| Block | Callers | Geometric mean over the chosen shapes of time / least time "
              "| Largest time / least time | Shapes above 1.05 | Largest time / present time "
              "of a guard | Guards above 1.03 |")
        print("|:--|--:|--:|:--|--:|:--|--:|")
        for callers in (1, 8):
            for v in variants:
                ratios, guards = [], []
                for (cl, kernel, case) in cases:
                    t = {u: value(times, (T, kernel, case, cl, u, callers)) for u in variants}
                    if cl in GRID:
                        ratios.append((t[v] / min(t.values()), f"{kernel} {case}"))
                    elif cl in ("guard", "rank-k"):
                        guards.append((t[v] / t[PRESENT[T]], f"{kernel} {case}"))
                worst = max(ratios)
                worst_guard = max(guards) if guards else (float("nan"), "")
                print(f"| {v[3:]} | {callers} | {geomean([r for r, _ in ratios]):.3f} | "
                      f"{worst[0]:.3f} ({worst[1]}) | {sum(r > 1.05 for r, _ in ratios)} | "
                      f"{worst_guard[0]:.3f} ({worst_guard[1]}) | "
                      f"{sum(r > 1.03 for r, _ in guards)} |")
        print(f"\n### {T}: times (µs), processes 1 / 2\n")
        head = " | ".join(f"KB {v[3:]}, {c} caller{'s' if c > 1 else ''}"
                          for c in (1, 8) for v in variants)
        print(f"| Class | Case | {head} | Packed, 8 | MKL, 8 |")
        print("|:--|:--|" + "--:|" * (2 * len(variants) + 2))
        for (cl, kernel, case) in cases:
            cells = []
            for callers in (1, 8):
                for v in variants:
                    p = by_process(times, (T, kernel, case, cl, v, callers))
                    cells.append(" / ".join(fmt(x) for x in p.values()))
            for other in ("packed", "mkl"):
                key = (T, kernel, case, cl, other, 8)
                cells.append(" / ".join(fmt(x) for x in by_process(times, key).values())
                             if key in times else "")
            print(f"| {cl} | {kernel} {case} | " + " | ".join(cells) + " |")
        if T in THRESHOLDS:
            thresholds(times, T, variants, cases)


def thresholds(times, T, variants, cases):
    """The packing decision of the table against the faster driver."""
    order, steps, work = THRESHOLDS[T]
    print(f"\n### {T}: transposed rank-k updates, unpacked time / packed time\n")
    print("| Case | Table | " + " | ".join(f"KB {v[3:]}, {c}" for c in (1, 8) for v in variants)
          + " |")
    print("|:--|:--|" + "--:|" * (2 * len(variants)))
    for (cl, kernel, case) in cases:
        if cl not in ("rank-k", "threshold"):
            continue
        n, k = (int(x) for x in re.findall(r"\d+", case)[:2])
        packs = n >= order and k >= steps and n * n * k >= work
        cells = []
        for callers in (1, 8):
            packed = value(times, (T, kernel, case, cl, "packed", callers))
            for v in variants:
                cells.append(f"{value(times, (T, kernel, case, cl, v, callers)) / packed:.2f}")
        print(f"| {kernel} {case} | {'packed' if packs else 'unpacked'} | "
              + " | ".join(cells) + " |")


def profile(directory):
    before = read(os.path.join(directory, "kb_profile_before_*.csv"))
    after = read(os.path.join(directory, "kb_profile_after_*.csv"))
    print("| Type | Class | Case | Variant | Callers | Before (µs), processes | "
          "After (µs), processes | After / before | After / MKL |")
    print("|:--|:--|:--|:--|--:|--:|--:|--:|--:|")
    order = {"Float32": 0, "Float64": 1, "ComplexF32": 2, "ComplexF64": 3}
    for key in sorted(after, key=lambda k: (order[k[0]], k[3] not in GRID, k[3], k[1],
                                            [int(x) for x in re.findall(r"\d+", k[2])], k[2],
                                            k[4], k[5])):
        T, kernel, case, cl, variant, callers = key
        if variant == "mkl" or key not in before:
            continue
        b, a = by_process(before, key), by_process(after, key)
        mkl = value(after, (T, kernel, case, cl, "mkl", callers))
        tb, ta = statistics.median(b.values()), statistics.median(a.values())
        print(f"| {T} | {cl} | {kernel} {case} | {variant} | {callers} | "
              f"{' / '.join(fmt(x) for x in b.values())} | "
              f"{' / '.join(fmt(x) for x in a.values())} | {ta / tb:.3f} | {ta / mkl:.2f} |")


SELECTED = ("4096x8x4 TN", "4096x8x8 TN", "4096x8x12 TN", "4096x8x24 TN", "4096x24x24 TN",
            "8x8x8 TN", "8x8x256 TN", "8x8x4096 TN", "24x24x24 TN", "24x8x1000 TN",
            "24x8x1024 TN", "64x64x1000 TN", "64x64x1024 TN", "120x120x250 TN",
            "128x128x256 TN", "250x8x2000 TN", "256x8x2048 TN", "250x250x250 TN",
            "256x256x256 TN", "500x500x500 TN", "512x512x512 TN", "4096x4096x8 TN")


def selected(directory):
    """Times of `gemm!` for chosen shapes, median of the processes."""
    times = read(os.path.join(directory, "kb_fit_*.csv"))
    for T in ("Float32", "Float64", "ComplexF32"):
        variants = sorted({k[4] for k in times if k[0] == T and k[4].startswith("KB=")},
                          key=lambda v: int(v[3:]))
        classes = {k[2]: k[3] for k in times if k[0] == T and k[1] == "gemm"}
        head = " | ".join(f"KB {v[3:]}, {c}" for c in (1, 8) for v in variants)
        print(f"\n### {T}\n\n| Case | {head} | MKL, 8 |")
        print("|:--|" + "--:|" * (2 * len(variants) + 1))
        for case in SELECTED:
            if case not in classes:
                continue
            cells = [fmt(value(times, (T, "gemm", case, classes[case], v, c)))
                     for c in (1, 8) for v in variants]
            cells.append(fmt(value(times, (T, "gemm", case, classes[case], "mkl", 8))))
            print(f"| {case} | " + " | ".join(cells) + " |")


def candidates(directory):
    """The measured profiles and the times of the panel of rows by block."""
    print("| Tree | Type | Unpacked algorithm of the measured profile: processes | "
          "Block: least, median and largest time of the panel (ps per multiply-add) |")
    print("|:--|:--|:--|:--|")
    for label in ("before", "after"):
        chosen = defaultdict(lambda: defaultdict(set))
        panel = defaultdict(lambda: defaultdict(list))
        with open(os.path.join(directory, f"kb_candidates_{label}.csv"), newline="") as f:
            for _, process, T, algorithm, block, ps in csv.reader(f):
                chosen[T][algorithm].add(process)
                panel[T][int(block)].append(float(ps))
        for T in chosen:
            algorithms = ", ".join(f"`{a.replace(' ', ',')}`: {len(p)}"
                                   for a, p in sorted(chosen[T].items()))
            blocks = "; ".join(f"{b}: {min(v):.1f}, {statistics.median(v):.1f}, {max(v):.1f}"
                               for b, v in sorted(panel[T].items()))
            print(f"| {label} | {T} | {algorithms} | {blocks} |")


if __name__ == "__main__":
    {"fit": fit, "profile": profile, "selected": selected,
     "candidates": candidates}[sys.argv[1]](sys.argv[2])
