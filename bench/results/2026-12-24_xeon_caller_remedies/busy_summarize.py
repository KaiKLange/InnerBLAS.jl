#!/usr/bin/env python3
"""Tables of the busy period of the rounds.

    python3 busy_summarize.py idle FILE.csv ...     # files of busy_idle.jl
    python3 busy_summarize.py record DIRECTORY ...  # records of busy_record.sh
    python3 busy_summarize.py case FILE.csv ...     # files of busy_case.jl
    python3 busy_summarize.py series FILE.csv ...   # files of busy_series.jl
    python3 busy_summarize.py frequency FILE.csv ...

`idle` counts the calls of `time_rounds` whose slowest-caller minimum is
above 1.5 times the least one of the same file and backend. `record` prints
the slowest-caller minimum of every case in each run, the count of those
above 1.5 times the least one of the case and backend for the cases held in
L1, and by cache level the largest over the least time of a case and the
time with a busy period over the time without it, for the least and for the
median of the runs. `case` prints the median of the calls by order, backend
and busy period and its ratio to the median without a busy period. `series`
prints the times of the rounds by the time since the callers started. A
median leaves out the results above 1.5 times the least one. `frequency`
(files of busy_frequency.jl) prints the reported clock frequency by workload.
"""
import collections
import csv
import glob
import gzip
import math
import statistics
import sys
import tomllib

SLOW = 1.5


def gmean(values):
    return math.exp(sum(map(math.log, values)) / len(values))


def idle(paths):
    print("| callers | file | idle (s) | backend | busy (s) | slow | slow range (µs) | others (µs) |")
    print("|--:|:--|--:|:--|--:|--:|--:|--:|")
    totals = collections.defaultdict(lambda: [0, 0, []])
    for path in paths:
        with open(path) as file:
            rows = list(csv.DictReader(file))
        least = {}
        for row in rows:
            time = float(row["slowest_min_us"])
            least[row["backend"]] = min(time, least.get(row["backend"], math.inf))
        cells = collections.defaultdict(list)
        for row in rows:
            key = (row["callers"], float(row["idle_seconds"]), row["backend"], row["busy_seconds"])
            cells[key].append(float(row["slowest_min_us"]))
        for (callers, seconds, backend, busy), times in sorted(cells.items()):
            slow = [t for t in times if t > SLOW * least[backend]]
            rest = [t for t in times if t <= SLOW * least[backend]]
            span = lambda v: f"{min(v):.2f}–{max(v):.2f}" if v else "–"
            print(f"| {callers} | {path.split('/')[-1]} | {seconds:g} | {backend} | {busy} | "
                  f"{len(slow)}/{len(times)} | {span(slow)} | {span(rest)} |")
            total = totals[(int(callers), backend, busy, "after idle" if seconds > 0 else "direct")]
            total[0] += len(slow)
            total[1] += len(times)
            total[2] += rest
    print("\nAll files:\n")
    print("| callers | backend | busy (s) | start | slow | median of the others (µs) |")
    print("|--:|:--|--:|:--|--:|--:|")
    for (callers, backend, busy, start), (slow, count, rest) in sorted(totals.items()):
        print(f"| {callers} | {backend} | {busy} | {start} | {slow}/{count} | "
              f"{statistics.median(rest):.2f} |")


CASE = ("kernel", "m", "n", "k", "side", "uplo", "trans", "transA", "transB", "diag")


def record(directories):
    times = collections.defaultdict(lambda: collections.defaultdict(list))
    levels = {}
    for directory in directories:
        for path in sorted(glob.glob(f"{directory}/*.toml.gz")):
            with gzip.open(path) as file:
                r = tomllib.loads(file.read().decode())
            for row in r["rows"]:
                case = " ".join(str(row[name]) for name in CASE if name in row)
                levels[case] = (row["level"], row["batch"])
                key = (r["backend"], row.get("busy_seconds", 0.0))
                times[case][key].append(row["seconds_slowest_min"])
    keys = sorted({key for cell in times.values() for key in cell})
    names = [f"{backend}, busy {seconds:g} s" for backend, seconds in keys]
    least = {(case, backend): min(t for key, v in cell.items() if key[0] == backend for t in v)
             for case, cell in times.items() for backend, _ in keys}
    slow = collections.Counter()
    count = collections.Counter()
    for held in (True, False):
        print(f"Slowest-caller minimum of each run (µs), cases {'' if held else 'not '}held in L1:\n")
        print("| case | level | batch | " + " | ".join(names) + " |")
        print("|:--|:--|--:|" + ":--|" * len(keys))
        for case, cell in sorted(times.items()):
            if (levels[case][0] == "L1") == held:
                for key in keys if held else ():
                    slow[key] += sum(t > SLOW * least[(case, key[0])] for t in cell.get(key, []))
                    count[key] += len(cell.get(key, []))
                print(f"| {case} | {levels[case][0]} | {levels[case][1]} | " + " | ".join(
                    " ".join(f"{1e6 * t:.2f}" for t in cell.get(key, [])) for key in keys) + " |")
        print()

    def usual(case, key):
        """The median of the runs that are not slow."""
        return statistics.median(t for t in times[case][key] if t <= SLOW * least[(case, key[0])])

    print("Median of the runs with a busy period over the median without it, for the cases")
    print("where it is outside 0.97 to 1.03 for a backend:\n")
    print("| case | level | " + " | ".join(name for name, key in zip(names, keys) if key[1] > 0) + " |")
    print("|:--|:--|" + "--:|" * sum(key[1] > 0 for key in keys))
    for case in sorted(times):
        ratios = [usual(case, key) / usual(case, (key[0], 0.0)) for key in keys
                  if key[1] > 0 and key in times[case] and (key[0], 0.0) in times[case]]
        if any(abs(ratio - 1) > 0.03 for ratio in ratios):
            print(f"| {case} | {levels[case][0]} | " + " | ".join(f"{r:.3f}" for r in ratios) + " |")
    print(f"\nResults above {SLOW} times the least time of the case and backend, cases held in L1:\n")
    print("| " + " | ".join(names) + " |")
    print("|" + "--:|" * len(keys))
    print("| " + " | ".join(f"{slow[key]}/{count[key]}" for key in keys) + " |")
    print("\nLargest over least time of a case in the runs of one setting, geometric mean and")
    print("maximum; for a busy period, the least time over the least time without it, and the")
    print("median over the median without it, geometric mean and range:\n")
    print("| level | cases | " + " | ".join(names) + " |")
    print("|:--|--:|" + "--:|" * len(keys))
    for level in ("L1", "L2", "L3", "memory"):
        cases = [case for case in times if levels[case][0] == level]
        if cases:
            cells = []
            for key in keys:
                spread = [max(times[c][key]) / min(times[c][key]) for c in cases if key in times[c]]
                cell = f"{gmean(spread):.3f} ({max(spread):.2f})"
                first = (key[0], 0.0)
                if key != first and first in keys:
                    ratios = [min(times[c][key]) / min(times[c][first]) for c in cases
                              if key in times[c] and first in times[c]]
                    cell += f"; {gmean(ratios):.3f} ({min(ratios):.2f}–{max(ratios):.2f})"
                    ratios = [usual(c, key) / usual(c, first) for c in cases
                              if key in times[c] and first in times[c]]
                    cell += f"; {gmean(ratios):.3f} ({min(ratios):.2f}–{max(ratios):.2f})"
                cells.append(cell)
            print(f"| {level} | {len(cases)} | " + " | ".join(cells) + " |")


def case(paths):
    print("| file | order | backend | busy (s) | slow | median of the others (µs) | range (µs) "
          "| median over median without |")
    print("|:--|--:|:--|--:|--:|--:|--:|--:|")
    for path in paths:
        with open(path) as file:
            rows = list(csv.DictReader(file))
        cells = collections.defaultdict(list)
        for row in rows:
            key = (int(row["n"]), row["backend"], float(row["busy_seconds"]))
            cells[key].append(float(row["slowest_min_us"]))
        first = {}
        for (n, backend, busy), times in sorted(cells.items()):
            least = min(min(v) for key, v in cells.items() if key[:2] == (n, backend))
            rest = [t for t in times if t <= SLOW * least]
            median = statistics.median(rest)
            first.setdefault((n, backend), median)
            print(f"| {path.split('/')[-1]} | {n} | {backend} | {busy:g} | "
                  f"{len(times) - len(rest)}/{len(times)} | {median:.2f} | "
                  f"{min(rest):.2f}–{max(rest):.2f} | {median / first[(n, backend)]:.3f} |")


def series(paths):
    print("Least and largest over the repeats of a file: the minimum of the first 20 rounds and")
    print("the start of round 20, and the median of the rounds that start in each window of the")
    print("time since the callers started (µs).\n")
    for path in paths:
        with open(path) as file:
            rows = list(csv.DictReader(file))
        windows = sorted({(float(r["from_ms"]), r["to_ms"]) for r in rows if r["window"] == "window"})
        print(f"{path.split('/')[-1]}:\n")
        print("| order | backend | first 20 | round 20 at (ms) | "
              + " | ".join(f"{a:g}–{float(b):g} ms" for a, b in windows) + " |")
        print("|--:|:--|--:|--:|" + "--:|" * len(windows))
        span = lambda v: f"{min(v):.2f}–{max(v):.2f}" if v else "–"
        for n, backend in sorted({(int(r["n"]), r["backend"]) for r in rows}):
            mine = [r for r in rows if int(r["n"]) == n and r["backend"] == backend]
            head = [r for r in mine if r["window"] == "first 20"]
            cells = [span([float(r["slowest_median_us"]) for r in mine if r["window"] == "window"
                           and (float(r["from_ms"]), r["to_ms"]) == window]) for window in windows]
            print(f"| {n} | {backend} | {span([float(r['slowest_min_us']) for r in head])} | "
                  f"{span([float(r['to_ms']) for r in head])} | " + " | ".join(cells) + " |")
        print()


def frequency(paths):
    print("| file | workload | samples | MHz of the CPUs, least–largest | median (MHz) | µs per call |")
    print("|:--|:--|--:|--:|--:|--:|")
    for path in paths:
        with open(path) as file:
            rows = list(csv.DictReader(file))
        for workload in dict.fromkeys(row["workload"] for row in rows):
            mine = [row for row in rows if row["workload"] == workload]
            calls = [float(row["call_us"]) for row in mine]
            print(f"| {path.split('/')[-1]} | {workload} | {len(mine)} | "
                  f"{min(int(row['khz_min']) for row in mine) / 1e3:.0f}–"
                  f"{max(int(row['khz_max']) for row in mine) / 1e3:.0f} | "
                  f"{statistics.median(int(row['khz_median']) for row in mine) / 1e3:.0f} | "
                  f"{min(calls):.2f}–{max(calls):.2f} |")


if __name__ == "__main__":
    {"idle": idle, "record": record, "case": case, "series": series,
     "frequency": frequency}[sys.argv[1]](sys.argv[2:])
