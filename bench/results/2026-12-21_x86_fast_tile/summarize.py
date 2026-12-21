"""Print the tables of README.md from the CSV files beside this script.

Fetch the data first: dev/records.sh fetch bench/results/2026-12-21_x86_fast_tile
"""
import csv
import math
import pathlib
import statistics

HERE = pathlib.Path(__file__).resolve().parent
TYPES = ("Float64", "Float32", "ComplexF64", "ComplexF32")
median = statistics.median


def read(name, here=HERE):
    """Times by case and method; a case is (group, type, m, n, k, callers)."""
    rows = {}
    with open(here / (name + ".csv")) as file:
        for r in csv.DictReader(file):
            key = (r["group"], r["type"], int(r["m"]), int(r["n"]), int(r["k"]),
                   int(r["callers"]))
            rows[key, r["method"]] = [float(r[f"us{i}"]) for i in range(1, 12)]
    return rows


def cases(data, method="fast"):
    return sorted(key for key, m in data if m == method)


def paired(data, key, a, b):
    """Median over the rounds of the time of method `a` over that of `b`."""
    return median(x / y for x, y in zip(data[key, a], data[key, b]))


def mean(values):
    values = list(values)
    return math.exp(sum(map(math.log, values)) / len(values))


def span(values):
    values = list(values)
    return f"{mean(values):.2f} ({min(values):.2f}–{max(values):.2f})"


def builds(trees=("fast", "tile"), here=HERE):
    print("| Tree | Build (min:s) | Peak memory (GB) | Library (bytes) |\n|:--|--:|--:|--:|")
    for tree in trees:
        text = (here / f"build_{tree}.log").read_text()
        elapsed = text.split("Elapsed (wall clock) time (h:mm:ss or m:ss): ")[1].split()[0]
        peak = int(text.split("Maximum resident set size (kbytes): ")[1].split()[0])
        size = int([line for line in text.splitlines() if line.endswith("bytes")][0].split()[0])
        print(f"| {tree} | {elapsed[:5]} | {peak / 1e6:.2f} | {size:,} |")


def wide_shape(T, m):
    """The rule of PLAIN_WIDE_TILE for an untransposed A: columns of more than 64 bytes."""
    return m * {"Float64": 8, "Float32": 4, "ComplexF64": 16, "ComplexF32": 8}[T] > 64


def tiles(names=("tile1", "tile2", "tile1_mkl"), here=HERE):
    """Fast() beside the default tile: one caller, two callers, one caller with MKL."""
    one, two, mkl = (read(name, here) for name in names)
    keys = cases(one)
    for name, data in zip(names, (one, two, mkl)):
        control = [paired(data, k, "control", "fast") for k in cases(data)]
        print(f"{name}: {len(control)} cases, repeat of Fast {min(control):.3f}–{max(control):.3f}")
    print("| Type | Rows | Columns | Inner steps | Fast() (µs) | Fast() / default tile | "
          "two callers | Call without an algorithm / Fast() | Wide tile / Fast() | "
          "OpenBLAS / Fast() | MKL / Fast() |\n|:--|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|")
    for k in keys:
        k2 = (*k[:5], 2)
        print(f"| {k[1]} | {k[2]:,} | {k[3]} | {k[4]} | {median(one[k, 'fast']):,.2f} | "
              f"{paired(one, k, 'fast', 'default'):.2f} | "
              f"{paired(two, k2, 'fast', 'default'):.2f} | "
              f"{paired(one, k, 'plain', 'fast'):.2f} | {paired(one, k, 'wide', 'fast'):.2f} | "
              f"{paired(one, k, 'open', 'fast'):.2f} | {paired(mkl, k, 'open', 'fast'):.2f} |")
    groups = (
        ("thin, more than one inner step", lambda k: k[0] == "thin" and k[4] > 1),
        ("thin, one inner step", lambda k: k[0] == "thin" and k[4] == 1),
        ("square, orders 16 to 256", lambda k: k[0] == "square" and k[2] >= 16),
        ("square, orders 4 and 8", lambda k: k[0] == "square" and k[2] < 16))
    print("| Products | Cases | Fast() / default tile | two callers | "
          "Call without an algorithm / Fast() | OpenBLAS / Fast() | MKL / Fast() |\n"
          "|:--|--:|--:|--:|--:|--:|--:|")
    for title, select in groups:
        ks = [k for k in keys if select(k)]
        print(f"| {title} | {len(ks)} | {span(paired(one, k, 'fast', 'default') for k in ks)} | "
              f"{span(paired(two, (*k[:5], 2), 'fast', 'default') for k in ks)} | "
              f"{span(paired(one, k, 'plain', 'fast') for k in ks)} | "
              f"{span(paired(one, k, 'open', 'fast') for k in ks)} | "
              f"{span(paired(mkl, k, 'open', 'fast') for k in ks)} |")
    for title, select in groups[::2]:
        for kind in ("real", "complex"):
            ks = [k for k in keys if select(k) and k[1].startswith("Complex") == (kind == "complex")]
            print(f"{title}, {kind}: Fast() / default tile "
                  f"{span(paired(one, k, 'fast', 'default') for k in ks)}")
    for name, data in (("one caller", one), ("two callers", two)):
        slow = [(k, paired(data, k, "fast", "default")) for k in cases(data)]
        for k, r in slow:
            if r > 1.02:
                print(f"  slower, {name}: {k[1]} {k[2]}x{k[3]}, {k[4]} steps: {r:.2f}"
                      + ("" if wide_shape(k[1], k[2]) else " (default tile by the shape rule)"))


def small(before="fast", after="tile", here=HERE):
    """Products of 4 to 15 rows with one inner step, across the trees."""
    runs = [tuple(read(f"small_{tree}{i}", here) for tree in (before, after)) for i in ("", "2")]
    keys = cases(runs[0][0])
    time = lambda i, k, method: mean(median(run[i][k, method]) for run in runs)
    print(f"| Type | Fast(): {after} / {before} | Call without an algorithm: {after} / {before} | "
          f"Explicit default: {after} / {before} |\n|:--|--:|--:|--:|")
    for T in TYPES:
        ks = [k for k in keys if k[1] == T and k[2] < 16]
        cross = lambda method: span(time(1, k, method) / time(0, k, method) for k in ks)
        print(f"| {T} | {cross('fast')} | {cross('plain')} | {cross('default')} |")
    same = [median(runs[1][i][k, m]) / median(runs[0][i][k, m])
            for i in (0, 1) for k in keys if k[2] < 16 for m in ("fast", "plain", "default")]
    print(f"two processes of one tree: {min(same):.2f}–{max(same):.2f}")


def read_entry(tree, here=HERE):
    """The least time of two processes of a tree, in ns, by (type, m, n, k, method)."""
    times = {}
    for i in (1, 2):
        with open(here / f"entry_{tree}{i}.csv") as file:
            for r in csv.DictReader(file):
                key = (r["type"], int(r["m"]), int(r["n"]), int(r["k"]), r["method"])
                times[key] = min(times.get(key, math.inf), float(r["ns"]))
    return times


def entry_table(before, after):
    print("| Type | Product | Fast() before (ns) | Fast() (ns) | Call without an algorithm "
          "before (ns) | Call without an algorithm (ns) | Default profile before (ns) | "
          "Default profile (ns) |\n|:--|:--|--:|--:|--:|--:|--:|--:|")
    for T in TYPES:
        for m, n, k in ((4, 4, 1), (4, 4, 4), (8, 8, 8)):
            cells = [f"{tree[T, m, n, k, method]:.1f}" for method in ("fast", "plain", "default")
                     for tree in (before, after)]
            print(f"| {T} | {m} x {n}, {k} steps | " + " | ".join(cells) + " |")


def entry():
    """The entry point for orders 4 and 8: the least time of two processes per tree."""
    fast, tile = read_entry("fast"), read_entry("tile")
    entry_table(fast, tile)
    for method in ("fast", "plain", "default"):
        added = [tile[key] - fast[key] for key in fast
                 if key[4] == method and not wide_shape(key[0], key[1])]
        print(f"{method}, default tile by the shape rule: {statistics.mean(added):+.1f} ns on "
              f"average ({min(added):+.1f} to {max(added):+.1f}) over {len(added)} products")


def first():
    """The first call of a process by form, in ms."""
    def read_first(tree):
        with open(HERE / f"first_{tree}.csv") as file:
            return {(int(r["form"]), r["type"]): r for r in csv.DictReader(file)}
    fast, tile = read_first("fast"), read_first("tile")
    print("| Call | Float64 before | Float64 | ComplexF32 before | ComplexF32 |\n"
          "|:--|--:|--:|--:|--:|")
    for form in range(1, 7):
        cells = [f"{float(tree[form, T]['first_ms']):.2f}" for T in ("Float64", "ComplexF32")
                 for tree in (fast, tile)]
        print(f"| {tile[form, 'Float64']['description']} | " + " | ".join(cells) + " |")
    later = [float(r[column]) for r in tile.values() for column in ("second_ms", "third_ms")]
    print(f"second and third calls: {min(later):.3f} to {max(later):.3f} ms")


def read_updates(name, here=HERE):
    """Cases (type, flag, m, n, k, beta) with the time of the wide tile over the default's."""
    with open(here / (name + ".csv")) as file:
        return [(r["type"], r["flag"], int(r["m"]), int(r["n"]), int(r["k"]), int(r["beta"]),
                 float(r["wide_ns"]) / float(r["default_ns"])) for r in csv.DictReader(file)]


WIDE_LANES = {"Float64": 8, "Float32": 16, "ComplexF64": 8, "ComplexF32": 16}
CLASSES = ("under 1 vector", "1 to 2 vectors", "2 to 4 vectors", "4 to 8 vectors",
           "whole vectors")


def row_class(T, m):
    """The rows in vectors of the wide tile, whose last vector is masked unless whole."""
    lanes = WIDE_LANES[T]
    if m % lanes == 0:
        return "whole vectors"
    return CLASSES[0 if m < lanes else 1 if m < 2 * lanes else 2 if m < 4 * lanes else 3]


def streams(case):
    """Both profiles call the same rank-one kernel at these x86 row counts and above."""
    T, _, m, _, k = case[:5]
    return k == 1 and m >= {"Float64": 16, "Float32": 64, "ComplexF64": 16, "ComplexF32": 32}[T]


def updates(rows=None):
    """A ratio per case, the wide tile over the default tile, by the rows in vectors."""
    rows = read_updates("updates") if rows is None else rows
    for beta in (0, 1):
        controls = [r[6] for r in rows if r[5] == beta and streams(r)]
        print(f"Rank-one controls, beta = {beta}: {sum(v > 1.05 for v in controls)} of "
              f"{len(controls)} above 1.05")
    rows = [r for r in rows if not streams(r)]
    print()
    print("| Type | beta | Columns | " + " | ".join(CLASSES) + " |\n|:--|--:|:--|" + "--:|" * 5)
    for T in sorted({r[0] for r in rows}, key=TYPES.index):
        for beta in (0, 1):
            for title, select in (("1", lambda n: n == 1), ("4 to 64", lambda n: n > 1)):
                cells = []
                for c in CLASSES:
                    ratios = [r[6] for r in rows if r[0] == T and r[5] == beta and select(r[3])
                              and row_class(T, r[2]) == c]
                    cells.append(span(ratios) if ratios else "")
                print(f"| {T} | {beta} | {title} | " + " | ".join(cells) + " |")
    for beta in (0, 1):
        slow = [r for r in rows if r[5] == beta and r[6] > 1.05]
        total = sum(r[5] == beta for r in rows)
        worst = max((r for r in rows if r[5] == beta), key=lambda r: r[6])
        print(f"beta = {beta}: {len(slow)} of {total} cases above 1.05, the largest {worst[6]:.2f} "
              f"({worst[0]} {worst[2]}x{worst[3]}, {worst[4]} steps, flag {worst[1]})")


if __name__ == "__main__":
    for title, call in (("Builds", builds), ("Fast() with the tile of the process", tiles),
                        ("Small products across the trees", small),
                        ("The entry point", entry), ("First calls", first),
                        ("The tiles for products of few rows", updates)):
        print(f"\n## {title}\n")
        call()
