#!/usr/bin/env python3
"""Print the tables of the record from the harness records beside this file.

    dev/records.sh fetch bench/results/2026-12-22_xeon_callers
    python3 bench/results/2026-12-22_xeon_callers/summarize.py [--accepted]

The time of a case for one backend is the smallest `seconds_slowest_min` of
its passes: the minimum over the rounds of the time of the slowest caller.
A ratio is the time of an InnerBLAS backend over the time of a library for
the same case, and a table entry the geometric mean of the ratios of its
cases. The cases marked `placement_sensitive` are left out, as in
`bench/report.jl`.

The records store infinite calibration drift, because the harness of the
measured revision compared the unmeasured L3 bandwidth of 8 and 16 callers.
This script evaluates the rule of 3a0392c7 (`drift` of `bench/export_studies.py`,
equal to `calibration_drift` of `bench/calibration.jl`) on the two
calibrations of each record. With `--accepted` the ratios use only the
records within the drift threshold; without it they use every record.
"""
import collections
import gzip
import math
import pathlib
import sys
import tomllib

here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here.parents[1]))
from export_studies import drift, rel  # noqa: E402

INNER = ["innerblas-fast", "innerblas-tuned"]
LIBRARIES = ["openblas", "mkl"]
BACKENDS = INNER + LIBRARIES
TYPES = ["Float64", "Float32", "ComplexF64", "ComplexF32"]
KERNELS = ["gemm!", "gemmt!", "symm!", "hemm!", "syrk!", "herk!", "syr2k!", "her2k!",
           "trmm!", "trsm!", "potrf!", "potri!", "potrs!", "trtri!", "getrf!", "getrs!",
           "geqrf!"]
CASE = ["kernel", "m", "n", "k", "side", "uplo", "trans", "transA", "transB", "diag",
        "alpha", "beta", "stride", "offset", "cache", "batch", "level", "input_index"]
LEVEL = CASE.index("level")
LEVELS = ["L1", "L2", "L3", "memory"]


def gmean(values):
    return math.exp(sum(map(math.log, values)) / len(values)) if values else math.nan


def fmt(x):
    return "–" if math.isnan(x) else f"{x:.2f}"


def watched_levels(calibration):
    """The last cache level and memory: the levels that the drift rule compares."""
    return [calibration["levels"][-1]["name"], "memory"]


def drift_terms(record):
    """The compared terms of the current drift rule, largest first."""
    a, b = record["calibration_before"], record["calibration_after"]
    terms = []
    for typ, d in a["fma"].items():
        terms.append((rel(d["peak_gflops"], b["fma"][typ]["peak_gflops"]), f"FMA {typ}"))
        for c, v in d.get("peak_gflops_per_caller", {}).items():
            terms.append((rel(v, b["fma"][typ]["peak_gflops_per_caller"][c]),
                          f"FMA {typ}, {c} callers"))
    for c, levels in a["level_bandwidth"].items():
        for level in watched_levels(a):
            for kind, v in levels[level].items():
                w = b["level_bandwidth"][c][level][kind]
                if level != "memory" and math.isnan(v) and math.isnan(w):
                    continue
                terms.append((rel(v, w), f"{level} {kind}, {c} callers"))
    return sorted(terms, reverse=True)


def load():
    records = []
    for path in sorted((here / "records").glob("*.toml.gz")):
        with gzip.open(path, "rb") as stream:
            record = tomllib.load(stream)
        record["file"] = path.name
        record["drift"] = drift(record)
        assert math.isclose(record["drift"], drift_terms(record)[0][0])
        assert record["complete"] and not record["source_changed"] and record["failures"] == 0
        record["accepted"] = record["drift"] <= record["drift_threshold"]
        records.append(record)
    return records


def case_times(records, accepted_only):
    """times[(callers, type)][case][backend] and the counts of rows left out."""
    times = collections.defaultdict(lambda: collections.defaultdict(dict))
    counts = collections.Counter()
    for r in records:
        for row in r["rows"]:
            counts["rows"] += 1
            counts["failed"] += not row["check_passed"]
            counts["allocating"] += bool(row["allocated"])
            counts["loose"] += row["check_flag"] == "loose"
            counts["unresolved"] += (row["seconds_min"] * row.get("batch", 1) < r["t_min"]
                                     or row["clock_resolution_limited"])
            if row.get("placement_sensitive"):
                counts["placement"] += 1
                continue
            if accepted_only and not r["accepted"]:
                continue
            case = tuple(str(row.get(name)) for name in CASE)
            cell = times[(r["callers"], row["eltype"])][case]
            cell[r["backend"]] = min(row["seconds_slowest_min"],
                                     cell.get(r["backend"], math.inf))
    return times, counts


def ratios(cases, inner, library, keep=lambda case: True):
    return [t[inner] / t[library] for case, t in cases.items()
            if keep(case) and inner in t and library in t]


def describe(case):
    return " ".join(f"{name}={value}" for name, value in zip(CASE, case)
                    if value != "None" and name not in ("stride", "offset", "cache", "batch",
                                                        "input_index", "alpha", "beta"))


def main():
    accepted_only = "--accepted" in sys.argv[1:]
    records = load()
    times, counts = case_times(records, accepted_only)
    print(f"{len(records)} records, {counts['rows']} rows: {counts['failed']} failed checks, "
          f"{counts['allocating']} allocating, {counts['loose']} loose bounds, "
          f"{counts['unresolved']} unresolved times, "
          f"{counts['placement']} placement-sensitive rows left out")
    print("ratios from", "the records within the drift threshold" if accepted_only
          else "every record")

    print("\n## Jobs and calibration drift\n")
    print("| callers | type | backend | pass | position | drift | largest term | "
          "within threshold |")
    print("|--:|:--|:--|--:|--:|--:|:--|:--|")
    for r in sorted(records, key=lambda r: (r["callers"], TYPES.index(r["eltypes"][0]),
                                             r["pass"], r["position"])):
        value, name = drift_terms(r)[0]
        print(f"| {r['callers']} | {r['eltypes'][0]} | {r['backend']} | {r['pass']} | "
              f"{r['position']} | {100 * value:.1f}% | {name} | "
              f"{'yes' if r['accepted'] else 'no'} |")
    outside = [r for r in records if not r["accepted"]]
    print(f"\n{len(outside)} of {len(records)} records are outside the threshold; "
          f"every record stores drift {sorted({r['calibration_drift'] for r in records})} "
          f"and disturbed {sorted({r['disturbed'] for r in records})}.")
    print("\nTerms above the threshold:\n")
    for r in outside:
        terms = ", ".join(f"{name} {100 * value:.1f}%" for value, name in drift_terms(r)
                          if value > r["drift_threshold"])
        print(f"- {r['callers']} callers, {r['eltypes'][0]}, {r['backend']}, "
              f"pass {r['pass']}: {terms}")

    print("\n## Configurations\n")
    for r in records:
        if r["backend"] in INNER:
            print(f"- {r['callers']} callers, {r['eltypes'][0]}, pass {r['pass']}: "
                  f"{r['backend_config']}")

    print("\n## All cases\n")
    print("| callers | type | cases | Fast / OpenBLAS | Fast / MKL | Tuned / OpenBLAS | "
          "Tuned / MKL |")
    print("|--:|:--|--:|--:|--:|--:|--:|")
    for callers in (8, 16):
        for typ in TYPES:
            cases = times[(callers, typ)]
            cells = [fmt(gmean(ratios(cases, inner, library)))
                     for inner in INNER for library in LIBRARIES]
            print(f"| {callers} | {typ} | {len(cases)} | " + " | ".join(cells) + " |")

    print("\n## By the level that holds the operands\n")
    print("| callers | type | level | cases | Fast / OpenBLAS | Fast / MKL | "
          "Tuned / OpenBLAS | Tuned / MKL |")
    print("|--:|:--|:--|--:|--:|--:|--:|--:|")
    for callers in (8, 16):
        for typ in TYPES:
            cases = times[(callers, typ)]
            for level in ("L1", "L2", "L3", "memory"):
                keep = lambda case, level=level: case[LEVEL] == level  # noqa: E731
                n = sum(map(keep, cases))
                if n == 0:
                    continue
                cells = [fmt(gmean(ratios(cases, inner, library, keep)))
                         for inner in INNER for library in LIBRARIES]
                print(f"| {callers} | {typ} | {level} | {n} | " + " | ".join(cells) + " |")

    for library in ("mkl", "openblas"):
        for callers in (8, 16):
            print(f"\n## By kernel against {library}, {callers} callers (Fast / Tuned)\n")
            print("| kernel | " + " | ".join(TYPES) + " |")
            print("|:--|" + "--:|" * len(TYPES))
            for kernel in KERNELS:
                keep = lambda case, kernel=kernel: case[0] == kernel  # noqa: E731
                cells = []
                for typ in TYPES:
                    cases = times[(callers, typ)]
                    if not any(map(keep, cases)):
                        cells.append("–")
                        continue
                    cells.append(" / ".join(fmt(gmean(ratios(cases, inner, library, keep)))
                                            for inner in INNER))
                print(f"| `{kernel}` | " + " | ".join(cells) + " |")

    print("\n## Cases above 1.1 times the MKL time\n")
    print("| callers | type | cases | Fast | Tuned |")
    print("|--:|:--|--:|--:|--:|")
    for callers in (8, 16):
        for typ in TYPES:
            cases = times[(callers, typ)]
            cells = [str(sum(x > 1.1 for x in ratios(cases, inner, "mkl"))) for inner in INNER]
            print(f"| {callers} | {typ} | {len(cases)} | " + " | ".join(cells) + " |")

    print("\n## Largest ratios against MKL with the tuned profile\n")
    print("| callers | type | Tuned / MKL | Fast / MKL | case |")
    print("|--:|:--|--:|--:|:--|")
    for callers in (8, 16):
        for typ in TYPES:
            cases = {case: t for case, t in times[(callers, typ)].items()
                     if all(b in t for b in ("innerblas-fast", "innerblas-tuned", "mkl"))}
            order = sorted(cases, key=lambda c: -cases[c]["innerblas-tuned"] / cases[c]["mkl"])
            for case in order[:4]:
                t = cases[case]
                print(f"| {callers} | {typ} | {t['innerblas-tuned'] / t['mkl']:.2f} | "
                      f"{t['innerblas-fast'] / t['mkl']:.2f} | {describe(case)} |")

    print("\n## Time with 16 callers over time with 8 callers\n")
    print("| type | cases | " + " | ".join(BACKENDS) + " |")
    print("|:--|--:|" + "--:|" * len(BACKENDS))
    for typ in TYPES:
        low, high = times[(8, typ)], times[(16, typ)]
        common = [case for case in low if case in high]
        cells = [fmt(gmean([high[c][b] / low[c][b] for c in common
                            if b in high[c] and b in low[c]])) for b in BACKENDS]
        print(f"| {typ} | {len(common)} | " + " | ".join(cells) + " |")

    print("\n## The two passes of one backend\n")
    print("Geometric mean and maximum of the larger over the smaller time of a case.\n")
    print("| callers | type | " + " | ".join(BACKENDS) + " |")
    print("|--:|:--|" + "--:|" * len(BACKENDS))
    passes = collections.defaultdict(lambda: collections.defaultdict(list))
    for r in records:
        for row in r["rows"]:
            if not row.get("placement_sensitive"):
                case = tuple(str(row.get(name)) for name in CASE)
                passes[(r["callers"], row["eltype"], r["backend"])][case].append(
                    row["seconds_slowest_min"])
    for callers in (8, 16):
        for typ in TYPES:
            cells = []
            for b in BACKENDS:
                spread = [max(v) / min(v) for v in passes[(callers, typ, b)].values()
                          if len(v) == 2]
                cells.append(f"{gmean(spread):.3f} ({max(spread):.2f})")
            print(f"| {callers} | {typ} | " + " | ".join(cells) + " |")

    print("\nPairs of passes of one case and backend that differ by more than 1.5, of all")
    print("pairs, by the level that holds the operands.\n")
    print("| callers | " + " | ".join(LEVELS) + " |")
    print("|--:|" + "--:|" * len(LEVELS))
    for callers in (8, 16):
        apart = collections.Counter()
        pairs = collections.Counter()
        for (count, _, _), cases in passes.items():
            for case, v in cases.items():
                if count == callers and len(v) == 2:
                    pairs[case[LEVEL]] += 1
                    apart[case[LEVEL]] += max(v) / min(v) > 1.5
        print(f"| {callers} | " + " | ".join(
            f"{apart[level]}/{pairs[level]}" if pairs[level] else "–" for level in LEVELS) + " |")

    print("\n## The spread between callers\n")
    print("Geometric mean of the slowest-caller minimum over the least time of any call of a")
    print("row, and the share of the rows above 1.10, by the level that holds the operands. A")
    print("dash is a level without rows.\n")
    print("| callers | level | " + " | ".join(BACKENDS) + " |")
    print("|--:|:--|" + "--:|" * len(BACKENDS))
    callers_spread = collections.defaultdict(list)
    for r in records:
        for row in r["rows"]:
            if not row.get("placement_sensitive"):
                callers_spread[(r["callers"], row["level"], r["backend"])].append(
                    row["seconds_slowest_min"] / row["seconds_min"])
    for callers in (8, 16):
        for level in LEVELS:
            cells = []
            for b in BACKENDS:
                spread = callers_spread[(callers, level, b)]
                above = sum(x > 1.10 for x in spread) / max(len(spread), 1)
                cells.append(f"{gmean(spread):.3f} ({100 * above:.0f}%)" if spread else "–")
            print(f"| {callers} | {level} | " + " | ".join(cells) + " |")


if __name__ == "__main__":
    main()
