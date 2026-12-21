"""Print the tables of README.md from the CSV files beside this script.

Fetch the data first: dev/records.sh fetch bench/results/2026-12-20_x86_fast_gemm
"""
import csv
import math
import pathlib
import statistics

HERE = pathlib.Path(__file__).resolve().parent
TYPES = ("Float64", "Float32", "ComplexF64", "ComplexF32")
median = statistics.median


def read(name):
    """Times by case and method; a case is (group, type, m, n, k, pad, scalar, callers)."""
    rows = {}
    with open(HERE / (name + ".csv")) as file:
        for r in csv.DictReader(file):
            if name in ("thin1", "thin2") and r["flag"] != "C":
                raise ValueError(f"{name} requires the N,C packing rule")
            key = (r["group"], r["type"], int(r["m"]), int(r["n"]), int(r["k"]),
                   int(r["pad"]), r["scalar"], int(r["callers"]))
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


def builds():
    print("| Tree | Build (min:s) | Peak memory (GB) | Library (bytes) |\n|:--|--:|--:|--:|")
    for tree in ("new", "fast", "new_hsw", "fast_hsw"):
        text = (HERE / f"build_{tree}.log").read_text()
        elapsed = text.split("Elapsed (wall clock) time (h:mm:ss or m:ss): ")[1].split()[0]
        peak = int(text.split("Maximum resident set size (kbytes): ")[1].split()[0])
        size = int([line for line in text.splitlines() if line.endswith("bytes")][0].split()[0])
        print(f"| {tree} | {elapsed[:5]} | {peak / 1e6:.2f} | {size:,} |")


def streams(name, rows):
    """Fast, the plain call and the library over the default schedule, by rows."""
    data = read(name)
    keys = cases(data)
    control = [paired(data, k, "control", "default") for k in keys]
    print(f"{name}: {len(keys)} cases, repeat of the default {min(control):.3f}–{max(control):.3f}")
    print("| Rows | " + " | ".join(TYPES) + " |\n|--:|" + "--:|" * len(TYPES))
    for m in rows:
        cells = [span(paired(data, k, "fast", "default") for k in keys if k[1] == T and k[2] == m)
                 for T in TYPES]
        print(f"| {m:,} | " + " | ".join(cells) + " |")
    print("| Type | Fast / default | Plain call / default | OpenBLAS / default | Fast slower |\n"
          "|:--|--:|--:|--:|--:|")
    for T in TYPES:
        ks = [k for k in keys if k[1] == T and streaming(T, k[2])]
        slow = sum(paired(data, k, "fast", "default") > 1.02 for k in ks)
        print(f"| {T} | {span(paired(data, k, 'fast', 'default') for k in ks)} | "
              f"{span(paired(data, k, 'plain', 'default') for k in ks)} | "
              f"{span(paired(data, k, 'open', 'default') for k in ks)} | {slow} of {len(ks)} |")
    return data, keys


def streaming(T, m):
    return m >= {"Float64": 16, "Float32": 64, "ComplexF64": 16, "ComplexF32": 32}[T]


def stream_losses(name):
    data = read(name)
    for k in cases(data):
        r = paired(data, k, "fast", "default")
        if streaming(k[1], k[2]) and r > 1.02:
            shapes = {s: paired(data, k, s, "default") for s in ("s64g1", "s64g2", "s64g4")
                      if (k, s) in data}
            print(f"  {k[1]} {k[2]}x{k[3]} pad {k[5]} callers {k[7]}: fast {r:.2f} "
                  + " ".join(f"{s} {v:.2f}" for s, v in shapes.items()))


def small():
    """The Fast call below the stream thresholds, across the trees."""
    new, fast = read("small_new"), read("small_fast")
    print("| Type | Fast: fast / new | Explicit default: fast / new |\n|:--|--:|--:|")
    for T in TYPES:
        ks = [k for k in cases(new) if k[1] == T and not streaming(T, k[2])]
        cross = lambda method: span(median(fast[k, method]) / median(new[k, method]) for k in ks)
        print(f"| {T} | {cross('fast')} | {cross('default')} |")


def edges():
    for name in ("edges1", "edges2", "edges1_hsw", "edges1_fast"):
        data = read(name)
        keys = cases(data, "exact")
        control = [paired(data, k, "control", "padded") for k in keys]
        print(f"{name}: {len(keys)} cases, repeat of the padded tile "
              f"{min(control):.3f}–{max(control):.3f}")
        print("| Type | 1 column | 2 columns | 3 columns | 4 columns | 5 columns | "
              "Public packed / padded |\n|:--|--:|--:|--:|--:|--:|--:|")
        for T in TYPES:
            cells = [span(paired(data, k, "exact", "padded") for k in keys
                          if k[1] == T and k[3] % 6 == e) for e in range(1, 6)]
            public = span(paired(data, k, "packed", "padded") for k in keys if k[1] == T)
            print(f"| {T} | " + " | ".join(cells) + f" | {public} |")
        ratio = {k: paired(data, k, "exact", "padded") for k in keys}
        steps = ", ".join(f"{s} steps {mean(ratio[k] for k in keys if k[4] == s):.2f}"
                          for s in sorted({k[4] for k in keys}))
        print(f"all cases: exact / padded {span(ratio.values())}; {steps}")
        least = min(keys, key=ratio.get)
        print(f"  least: {least[1]} {least[2]}x{least[3]}, {least[4]} steps: padded "
              f"{median(data[least, 'padded']):.1f} µs, exact {median(data[least, 'exact']):.1f} µs")
        for k in keys:
            if ratio[k] > 1.02:
                print(f"  slower: {k[1]} {k[2]}x{k[3]}, {k[4]} steps: {ratio[k]:.2f}")


def thin():
    for name in ("thin1", "thin2"):
        data = read(name)
        keys = cases(data)
        best = [median(data[k, "fast"]) / min(median(data[k, "direct"]), median(data[k, "packed"]))
                for k in keys]
        control = [paired(data, k, "control", "fast") for k in keys]
        print(f"{name}: {len(keys)} cases; Fast over the faster of the two schedules: mean "
              f"{mean(best):.3f}, above 1.10: {sum(b > 1.1 for b in best)}, above 1.20: "
              f"{sum(b > 1.2 for b in best)}, largest {max(best):.2f}; repeat "
              f"{min(control):.2f}–{max(control):.2f}")
    one, two = read("thin1"), read("thin2")
    print("| Type | Columns | Cases where Fast packs | Unpacked / packed, one caller | "
          "two callers |\n|:--|--:|--:|--:|--:|")
    for T in ("Float64", "Float32"):
        for n in (8, 13, 16, 18, 24, 32):
            # Inner steps of 16 to 32, where the two schedules cross.
            ks = [k for k in cases(one) if k[1] == T and k[3] == n and 16 <= k[4] <= 32
                  and packs(k)]
            print(f"| {T} | {n} | {len(ks)} | "
                  f"{span(paired(one, k, 'direct', 'packed') for k in ks)} | "
                  f"{span(paired(two, (*k[:7], 2), 'direct', 'packed') for k in ks)} |")


def thin_complex():
    """Packed over unpacked for outputs that the default thresholds never pack."""
    data = read("thin3")
    keys = cases(data)
    control = [paired(data, k, "control", "fast") for k in keys]
    print(f"thin3: {len(keys)} cases; repeat {min(control):.2f}–{max(control):.2f}")
    print("| Type | Columns | Rows | 8 steps | 16 steps | 32 steps | 64 steps |\n"
          "|:--|--:|--:|--:|--:|--:|--:|")
    for T in ("ComplexF64", "ComplexF32"):
        for n in (4, 8, 10, 13):
            for m in (256, 1024, 4096, 16384):
                cells = [f"{mean(paired(data, k, 'packed', 'direct') for k in keys if k[1] == T and k[2] == m and k[3] == n and k[4] == steps):.2f}"
                         for steps in (8, 16, 32, 64)]
                print(f"| {T} | {n} | {m:,} | " + " | ".join(cells) + " |")
    tall = [k for k in keys if k[3] < 12 and k[2] >= 4096 and k[4] >= 32]
    print(f"fewer than 12 columns, from 4,096 rows and 32 steps, {len(tall)} cases: packed / "
          f"unpacked {span(paired(data, k, 'packed', 'direct') for k in tall)}; Fast / unpacked "
          f"{span(paired(data, k, 'fast', 'direct') for k in tall)}")


def packs(key):
    """BySize for the real N,C products of thin1 and thin2 at 6b623b06.

    The fixture supplies the packed workspace. Both operands have unit
    row stride and leading dimensions m + pad and n + pad. The NT rule
    uses the larger power of two dividing either byte stride.
    """
    _, T, m, n, k, pad, _, _ = key
    size, work, min_rows, stride_work = {
        "Float64": (8, 96**3, 16, 24**3),
        "Float32": (4, 128**3, 24, 32**3),
    }[T]
    if m >= 96 and n >= 6 and k >= 12 and m * n * k >= work:
        return True
    period = size * max(ld & -ld for ld in (m + pad, n + pad))
    return m >= min_rows and n >= 16 and m * n * k >= stride_work and k * period >= 192 * 1024


def landscape():
    one, two, mkl = read("land1"), read("land2"), read("land1_mkl")
    print("| Type | Rows | Columns | Inner steps | Fast (µs) | Plain call / Fast | "
          "two callers | OpenBLAS / Fast | MKL / Fast |\n|:--|--:|--:|--:|--:|--:|--:|--:|--:|")
    for k in cases(one):
        k2 = (*k[:7], 2)
        print(f"| {k[1]} | {k[2]:,} | {k[3]} | {k[4]} | {median(one[k, 'fast']):,.2f} | "
              f"{paired(one, k, 'plain', 'fast'):.2f} | {paired(two, k2, 'plain', 'fast'):.2f} | "
              f"{paired(one, k, 'open', 'fast'):.2f} | {paired(mkl, k, 'open', 'fast'):.2f} |")
    for group in ("thin", "square"):
        ks = [k for k in cases(one) if k[0] == group and k[4] > 1]
        print(f"{group}, more than one inner step, {len(ks)} cases: plain call / Fast "
              f"{span(paired(one, k, 'plain', 'fast') for k in ks)}, OpenBLAS / Fast "
              f"{span(paired(one, k, 'open', 'fast') for k in ks)}, MKL / Fast "
              f"{span(paired(mkl, k, 'open', 'fast') for k in ks)}")


def projection():
    """The public calls of the December 19 study on both trees."""
    for suffix, runs in (("", ("p1", "p2")), ("_hsw", ("p1",))):
        P = {(run, tree): read(f"{run}_{tree}{suffix}") for run in runs for tree in ("new", "fast")}
        keys = cases(P[runs[0], "new"])
        time = lambda tree, k, method="fast": mean(median(P[run, tree][k, method]) for run in runs)
        ratio = lambda k: time("fast", k) / time("new", k)
        control = [paired(P[key], k, "control", "fast") for key in P for k in keys]
        print(f"trees new{suffix} and fast{suffix}: {len(keys)} cases, in-process repeat "
              f"{min(control):.3f}–{max(control):.3f}")
        print("| Group | Cases | fast / new | Slower by more than 5% |\n|:--|--:|--:|--:|")
        rules = lambda k: k[4] == 1 or k[3] % 6 != 0
        parts = [(g, [k for k in keys if k[0] == g]) for g in sorted({k[0] for k in keys})]
        parts.append(("one inner step", [k for k in keys if k[4] == 1]))
        parts.append(("partial last tile, more steps", [k for k in keys if k[4] > 1 and k[3] % 6]))
        parts.append(("neither rule", [k for k in keys if not rules(k)]))
        for T in TYPES:
            parts.append((f"neither rule, {T}", [k for k in keys if not rules(k) and k[1] == T]))
        for group, ks in parts:
            if ks:
                print(f"| {group} | {len(ks)} | {span(map(ratio, ks))} | "
                      f"{sum(ratio(k) > 1.05 for k in ks)} |")
        # The slower cases with the explicit drivers, which both trees share.
        for k in keys:
            if ratio(k) > 1.05:
                both = [m for m in ("direct", "packed") if (k, m) in P[runs[0], "new"]]
                print(f"  {k[1]} {k[2]}x{k[3]}, {k[4]} steps, pad {k[5]}, callers {k[7]}: fast / new "
                      f"{ratio(k):.2f}; " + "; ".join(
                          f"{m} {time('fast', k, m):,.1f} / {time('new', k, m):,.1f} µs"
                          for m in ["fast"] + both) + repeats(P, runs, k, both))
        if not suffix:
            print("| Type | Rows | Inner steps | new (µs) | fast (µs) | OpenBLAS (µs) | "
                  "fast / new |\n|:--|--:|--:|--:|--:|--:|--:|")
            for k in keys:
                if k[0] == "focus" and k[7] == 1 and k[6] == k[1]:
                    lib = mean(time(tree, k, "open") for tree in ("new", "fast"))
                    print(f"| {k[1]} | {k[2]:,} | {k[4]} | {time('new', k):,.1f} | "
                          f"{time('fast', k):,.1f} | {lib:,.1f} | {ratio(k):.2f} |")


def repeats(P, runs, k, methods):
    """The largest ratio between two processes of one tree, by explicit driver."""
    if len(runs) < 2:
        return ""
    spread = lambda m: max(max(t) / min(t) for t in (
        [median(P[run, tree][k, m]) for run in runs] for tree in ("new", "fast")))
    return "; processes of one tree differ by up to " + ", ".join(
        f"{m} {spread(m):.2f}" for m in methods)


if __name__ == "__main__":
    ROWS = (8, 15, 16, 24, 32, 48, 64, 100, 256, 1000, 4096, 16384, 65536)
    for title, call in (
            ("Builds", builds),
            ("One inner step, AVX-512 code", lambda: streams("stream1", ROWS)),
            ("One inner step, two callers",
             lambda: streams("stream2", (16, 64, 256, 4096, 16384, 65536))),
            ("One inner step, AVX2 code", lambda: streams("stream1_hsw", ROWS)),
            ("Cases where the stream is slower",
             lambda: [stream_losses(n) for n in ("stream1", "stream2", "stream1_hsw")]),
            ("Below the stream thresholds", small),
            ("Exact edges", edges),
            ("Thin outputs", thin),
            ("Thin complex outputs", thin_complex),
            ("Fast, the plain call and the libraries", landscape),
            ("Public calls of the projection study", projection)):
        print(f"\n## {title}\n")
        call()
