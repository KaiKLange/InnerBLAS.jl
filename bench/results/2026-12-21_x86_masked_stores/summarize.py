"""Print the tables of README.md from the CSV files beside this script.

Fetch the data first: dev/records.sh fetch bench/results/2026-12-21_x86_masked_stores
"""
import csv
import importlib.util
import math
import pathlib

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location(
    "calls", HERE.parent / "2026-12-21_x86_fast_tile" / "summarize.py")
calls = importlib.util.module_from_spec(spec)
spec.loader.exec_module(calls)
TYPES, CLASSES, span = calls.TYPES, calls.CLASSES, calls.span


def stores():
    with open(HERE / "stores.csv") as file:
        rows = {(int(r["vectors"]), int(r["rows"]), r["order"]): float(r["ns_per_column"])
                for r in csv.DictReader(file)}
    orders = ("column by column", "next loads first", "loads first")
    print("| Vectors of a column | Rows | Column by column (ns) | Loads of the next column "
          "first (ns) | Loads of the tile first (ns) |\n|--:|--:|--:|--:|--:|")
    for vectors, m in sorted({key[:2] for key in rows}, reverse=True):
        cells = [f"{rows[vectors, m, o]:.2f}" if (vectors, m, o) in rows else "" for o in orders]
        print(f"| {vectors} | {m} | " + " | ".join(cells) + " |")


def read_times(tree, name="updates"):
    """The least time of two processes, in ns, by case: (wide tile, default tile)."""
    times = {}
    for i in (1, 2):
        with open(HERE / f"{name}_{tree}{i}.csv") as file:
            for r in csv.DictReader(file):
                key = (r["type"], r["flag"], int(r["m"]), int(r["n"]), int(r["k"]),
                       int(r["beta"]))
                wide, default = times.get(key, (math.inf, math.inf))
                times[key] = (min(wide, float(r["wide_ns"])),
                              min(default, float(r["default_ns"])))
    return times


def default_class(T, m):
    """The rows in vectors of the default tile, as `row_class` for the wide tile."""
    lanes = {"Float64": 8, "Float32": 16, "ComplexF64": 4, "ComplexF32": 8}[T]
    if m % lanes == 0:
        return "whole vectors"
    return CLASSES[0 if m < lanes else 1 if m < 2 * lanes else 2 if m < 4 * lanes else 3]


def across(before, after, tile, classify):
    """The time of one tile in the tree `store` over that in the tree `tile`."""
    print("| Type | beta | Columns | " + " | ".join(CLASSES) + " |\n|:--|--:|:--|" + "--:|" * 5)
    for T in sorted({key[0] for key in before}, key=TYPES.index):
        for beta in (0, 1):
            for title, select in (("1", lambda n: n == 1), ("4 to 64", lambda n: n > 1)):
                cells = []
                for c in CLASSES:
                    ratios = [after[key][tile] / before[key][tile] for key in before
                              if key[0] == T and key[5] == beta and select(key[3])
                              and classify(T, key[2]) == c]
                    cells.append(span(ratios) if ratios else "")
                print(f"| {T} | {beta} | {title} | " + " | ".join(cells) + " |")


def updates(name="updates", types=TYPES):
    before, after = read_times("tile", name), read_times("store", name)
    select = lambda times: {key: value for key, value in times.items() if key[0] in types}
    before, after = select(before), select(after)
    ratio = lambda times: [(*key, wide / default) for key, (wide, default) in times.items()]
    print("### The wide tile over the default tile, before\n")
    calls.updates(ratio(before))
    print("\n### The wide tile over the default tile, after\n")
    calls.updates(ratio(after))
    # The rank-one controls above do not use either tile's stores.
    before = {key: value for key, value in before.items() if not calls.streams(key)}
    after = {key: value for key, value in after.items() if not calls.streams(key)}
    print("\n### The wide tile, after over before, by its vectors\n")
    across(before, after, 0, calls.row_class)
    print("\n### The default tile, after over before, by its vectors\n")
    across(before, after, 1, default_class)
    for title, tile in (("wide", 0), ("default", 1)):
        for beta in (0, 1):
            ratios = [after[key][tile] / before[key][tile] for key in before if key[5] == beta]
            slow = sum(r > 1.05 for r in ratios)
            print(f"{title} tile, beta = {beta}: {span(ratios)}; {slow} of {len(ratios)} cases "
                  "above 1.05")


ORDERS = (("next column first; complex tiles of one vector only", "updates", "updates"),
          ("next column first", "columns", "columns"),
          ("tile first", "first", "first"),
          ("tile first; by column with beta = 0", "first", "branch"))


def orders(names=ORDERS, types=TYPES):
    """The orders of the stores: the wide tile after over before, columns 4 to 64."""
    groups = ((1, "under 1 vector"), (1, "1 to 2 vectors"), (0, "1 to 2 vectors"),
              (0, "2 to 4 vectors"))
    print("| Type | Order | " + " | ".join(f"beta = {beta}, {c}" for beta, c in groups)
          + " | Default tile, all cases |\n|:--|:--|" + "--:|" * 5)
    for T in types:
        for title, name0, name1 in names:
            before, after = read_times("tile", name0), read_times("store", name1)
            keys = [key for key in before if key[0] == T and key[3] > 1 and not calls.streams(key)]
            cells = []
            for beta, c in groups:
                ratios = [after[key][0] / before[key][0] for key in keys
                          if key[5] == beta and calls.row_class(T, key[2]) == c]
                cells.append(span(ratios) if ratios else "")
            control = span(after[key][1] / before[key][1] for key in keys)
            print(f"| {T} | {title} | " + " | ".join(cells) + f" | {control} |")


def registers():
    """Lines of native code and moves of vector registers to or from the stack."""
    def read_registers(tree):
        with open(HERE / f"registers_{tree}.csv") as file:
            return {(r["type"], int(r["lanes"]), int(r["vectors"])):
                    (int(r["lines"]), int(r["stack_moves"])) for r in csv.DictReader(file)}
    trees = [read_registers(tree) for tree in ("tile", "store", "columns")]
    print("| Type | Lanes | Vectors | Before | After | Next column first for every tile |\n"
          "|:--|--:|--:|--:|--:|--:|")
    for key in trees[0]:
        cells = [f"{tree[key][1]} ({tree[key][0]})" for tree in trees]
        print(f"| {key[0]} | {key[1]} | {key[2]} | " + " | ".join(cells) + " |")


def triangle():
    """Rank-k products: the least time of two processes per tree, after over before."""
    def read_triangle(tree):
        times = {}
        for i in (1, 2):
            with open(HERE / f"triangle_{tree}{i}.csv") as file:
                for r in csv.DictReader(file):
                    key = (r["type"], r["alg"], r["uplo"], int(r["n"]), int(r["k"]),
                           int(r["beta"]))
                    times[key] = min(times.get(key, math.inf), float(r["ns"]))
        return times
    before, after = read_triangle("tile"), read_triangle("store")
    ratio = lambda select: span(after[key] / before[key] for key in before if select(key))
    print("| Type | Algorithm | beta = 0 | beta = 1 |\n|:--|:--|--:|--:|")
    for T in ("Float64", "Float32", "ComplexF64"):
        for alg in ("fast", "default", "wide"):
            cells = [ratio(lambda key: key[0] == T and key[1] == alg and key[5] == beta)
                     for beta in (0, 1)]
            print(f"| {T} | {alg} | " + " | ".join(cells) + " |")
    print("\n| Order, real types | beta = 0 | beta = 1 |\n|--:|--:|--:|")
    for n in sorted({key[3] for key in before}):
        cells = [ratio(lambda key: key[0] != "ComplexF64" and key[3] == n and key[5] == beta)
                 for beta in (0, 1)]
        print(f"| {n} | " + " | ".join(cells) + " |")


def entry():
    before, after = calls.read_entry("tile", HERE), calls.read_entry("store", HERE)
    calls.entry_table(before, after)


if __name__ == "__main__":
    for title, call in (
            ("Builds", lambda: calls.builds(("tile", "store", "columns", "branch"), HERE)),
            ("The order of a masked store", stores),
            ("Products of few rows", updates),
            ("Complex products of few rows with real scalars",
             lambda: updates("real", ("ComplexF64", "ComplexF32"))),
            ("The orders of the stores", orders),
            ("The orders of the stores, complex products with real scalars",
             lambda: orders((("next column first; complex tiles of one vector only", "real",
                              "real"), ("next column first", "columns_real", "columns_real")),
                            ("ComplexF64", "ComplexF32"))),
            ("Registers of the edge tiles", registers),
            ("Updates of orders 4 and 8", entry),
            ("Rank-k products", triangle),
            ("Fast() with the tile of the process",
             lambda: calls.tiles(("calls1", "calls2", "calls1_mkl"), HERE)),
            ("Rank-one updates across the trees", lambda: calls.small("tile", "store", HERE))):
        print(f"\n## {title}\n")
        call()
