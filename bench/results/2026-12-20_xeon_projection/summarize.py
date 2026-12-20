"""Print the tables of README.md from the CSV files beside this script.

Fetch the data first: dev/records.sh fetch bench/results/2026-12-20_xeon_projection
"""
import csv
import math
import pathlib
import statistics

HERE = pathlib.Path(__file__).resolve().parent
median = statistics.median


def read(name):
    rows = {}
    with open(HERE / (name + ".csv")) as file:
        for r in csv.DictReader(file):
            key = (r["group"], r["type"], int(r["m"]), int(r["n"]), int(r["k"]),
                   int(r["pad"]), r["scalar"], int(r["callers"]))
            rows[key, r["method"]] = [float(r[f"us{i}"]) for i in range(1, 12)]
    return rows


def paired(a, b):
    return median(x / y for x, y in zip(a, b))


def mean(values):
    values = list(values)
    return math.exp(sum(map(math.log, values)) / len(values))


TREES = ("base", "new", "forced")
P = {(run, tree): read(f"{run}_{tree}") for run in ("p1", "p2") for tree in TREES}
KEYS = sorted({key for key, _ in P["p1", "base"]})


def time(tree, key, method="fast"):
    """Geometric mean of the medians of the two processes of a tree."""
    return mean(median(P[run, tree][key, method]) for run in ("p1", "p2"))


def builds():
    print("| Tree | Build (min:s) | Peak memory (GB) | Library (bytes) |\n|:--|--:|--:|--:|")
    for tree in TREES:
        text = (HERE / f"build_{tree}.log").read_text()
        elapsed = text.split("Elapsed (wall clock) time (h:mm:ss or m:ss): ")[1].split()[0]
        peak = int(text.split("Maximum resident set size (kbytes): ")[1].split()[0])
        size = int([line for line in text.splitlines() if line.endswith(".so")][0].split()[0])
        print(f"| {tree} | {elapsed[:5]} | {peak / 1e6:.2f} | {size:,} |")


def unchanged():
    ratios = [time("new", k) / time("base", k) for k in KEYS]
    control = [paired(P[run, tree][k, "control"], P[run, tree][k, "fast"])
               for run in ("p1", "p2") for tree in ("base", "new") for k in KEYS]
    print(f"cases {len(KEYS)}; new/base geometric mean {mean(ratios):.3f}, median "
          f"{median(ratios):.3f}, range {min(ratios):.2f}-{max(ratios):.2f}, within 5%: "
          f"{sum(abs(r - 1) < 0.05 for r in ratios)} of {len(ratios)}")
    print(f"in-process repeat: range {min(control):.3f}-{max(control):.3f}, within 2%: "
          f"{sum(abs(r - 1) < 0.02 for r in control)} of {len(control)}")
    print("| Group | Cases | new / base | forced / base |\n|:--|--:|--:|--:|")
    for group in sorted({k[0] for k in KEYS}):
        ks = [k for k in KEYS if k[0] == group]
        print(f"| {group} | {len(ks)} | {mean(time('new', k) / time('base', k) for k in ks):.3f} | "
              f"{mean(time('forced', k) / time('base', k) for k in ks):.3f} |")
    full = [k for k in KEYS if k[0] == "width" and k[3] in (12, 18, 24, 48)]
    print(f"full tiles (12, 18, 24, 48 columns), {len(full)} cases: new/base "
          f"{mean(time('new', k) / time('base', k) for k in full):.3f}, forced/base "
          f"{mean(time('forced', k) / time('base', k) for k in full):.3f}")


def products():
    mkl = read("mkl_p1_forced")
    print("| Type | Rows | Inner steps | Default (µs) | AArch64 rules (µs) | OpenBLAS (µs) | "
          "MKL (µs) | Rules / default |\n|:--|--:|--:|--:|--:|--:|--:|--:|")
    for k in KEYS:
        if k[0] == "focus" and k[7] == 1 and k[6] == k[1]:
            lib = mean(time(tree, k, "open") for tree in TREES)
            print(f"| {k[1]} | {k[2]:,} | {k[4]} | {time('base', k):,.1f} | {time('forced', k):,.1f} "
                  f"| {lib:,.1f} | {median(mkl[k, 'open']):,.1f} | "
                  f"{time('forced', k) / time('base', k):.2f} |")
    print()
    print("| Type | Rows | Callers | Default (µs) | AArch64 rules (µs) | OpenBLAS (µs) | "
          "MKL (µs) | Rules / default |\n|:--|--:|--:|--:|--:|--:|--:|--:|")
    for k in KEYS:
        if k[0] == "projection":
            lib = mean(time(tree, k, "native") for tree in TREES)
            print(f"| {k[1]} | {k[2]:,} | {k[7]} | {time('base', k):,.0f} | {time('forced', k):,.0f} "
                  f"| {lib:,.0f} | {median(mkl[k, 'native']):,.0f} | "
                  f"{time('forced', k) / time('base', k):.2f} |")


def remainders():
    runs = [read("rem1"), read("rem2")]
    print("| Type | 1 column | 2 columns | 3 columns | 4 columns | 5 columns |\n|:--|--:|--:|--:|--:|--:|")
    for T in ("Float64", "ComplexF64", "Float32", "ComplexF32"):
        cells = []
        for n in range(13, 18):
            values = [paired(d[k, "exact"], d[k, "padded"]) for d in runs
                      for k, method in d if method == "exact" and k[1] == T and k[3] == n]
            assert len(values) == 8
            cells.append(f"{median(values):.2f} ({min(values):.2f}–{max(values):.2f})")
        print(f"| {T} | " + " | ".join(cells) + " |")
    noise = [paired(d[k, "control"], d[k, "padded"]) for d in runs
             for k, method in d if method == "control"]
    print(f"repeat of the padded tile: {min(noise):.3f}-{max(noise):.3f} over {len(noise)} cases")


def tall():
    print("| Library | Callers | Inner steps | Default / library | AArch64 kernel / default |\n"
          "|:--|--:|--:|--:|--:|")
    for names, library in ((("tgrid_forced", "tgrid2_forced"), "OpenBLAS"),
                           (("mkl_tgrid_forced",), "MKL")):
        data = [read(name) for name in names]
        for callers in (1, 2):
            for steps in (1, 24, 32, 39, 48):
                pairs = [(d, k) for d in data for k, method in d
                         if method == "fast" and k[4] == steps and k[7] == callers]
                print(f"| {library} | {callers} | {steps} | "
                      f"{mean(paired(d[k, 'bysize'], d[k, 'open']) for d, k in pairs):.2f} | "
                      f"{mean(paired(d[k, 'fast'], d[k, 'bysize']) for d, k in pairs):.2f} |")


def prototype():
    runs = [read("proto1"), read("proto2")]
    mkl = read("proto1_mkl")

    def ratio(method, m, k, callers, data=runs):
        return mean(paired(d[key, method], d[key, "fast"]) for d in data
                    for key in [("proto", "Float64", m, 16, k, pad, "Float64", callers)
                                for pad in (0, 3)])

    print("| Inner steps | Rows | Default (µs) | OpenBLAS | MKL | 2 lanes, 10 rows | "
          "8 lanes, 16 rows | 8 lanes, 24 rows | 8 lanes, 40 rows | 40 rows, two callers |\n"
          "|--:|--:|--:|--:|--:|--:|--:|--:|--:|--:|")
    for k in (24, 32, 48):
        for m in (4096, 8192, 16384, 24576):
            us = mean(median(d[("proto", "Float64", m, 16, k, 0, "Float64", 1), "fast"])
                      for d in runs)
            print(f"| {k} | {m:,} | {us:,.0f} | {ratio('open', m, k, 1):.2f} | "
                  f"{ratio('open', m, k, 1, [mkl]):.2f} | {ratio('w2r5c4', m, k, 1):.2f} | "
                  f"{ratio('w8r2c4', m, k, 1):.2f} | {ratio('w8r3c4', m, k, 1):.2f} | "
                  f"{ratio('w8r5c4', m, k, 1):.2f} | {ratio('w8r5c4', m, k, 2):.2f} |")
    print()
    print("| Rows | Default (µs) | OpenBLAS | MKL | 4 lanes | 8 lanes | 8 lanes, two callers |\n"
          "|--:|--:|--:|--:|--:|--:|--:|")
    for m in (4096, 8192, 16384, 24576):
        us = mean(median(d[("proto", "Float64", m, 16, 1, 0, "Float64", 1), "fast"]) for d in runs)
        print(f"| {m:,} | {us:,.1f} | {ratio('open', m, 1, 1):.2f} | "
              f"{ratio('open', m, 1, 1, [mkl]):.2f} | {ratio('one4', m, 1, 1):.2f} | "
              f"{ratio('one8', m, 1, 1):.2f} | {ratio('one8', m, 1, 2):.2f} |")
    others = {method: mean(ratio(method, m, k, 1) for k in (24, 32, 48)
                           for m in (4096, 8192, 16384, 24576))
              for method in ("w2r5c4", "w4r5c4", "w4r3c8", "w8r1c16", "w8r2c4", "w8r2c8",
                             "w8r3c4", "w8r3c8", "w8r5c4")}
    print("mean over the multi-step grid, one caller:",
          ", ".join(f"{method} {value:.2f}" for method, value in sorted(others.items(), key=lambda x: x[1])))


for section in (builds, unchanged, products, remainders, tall, prototype):
    print(f"\n## {section.__name__}\n")
    section()
