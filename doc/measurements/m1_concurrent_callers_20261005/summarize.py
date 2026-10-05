"""Summarize complete runs of concurrent.jl.

The per-caller rate uses the median round's mean worker time. Aggregate
throughput uses the median span from the first worker's start to the last
worker's finish, including any start skew or straggler. These are useful
bytes per nanosecond, numerically equal to decimal GB/s. Ratios above one
mean InnerBLAS took longer than the library.

Usage: python3 summarize.py run.csv [run2.csv ...]
"""

import csv
import statistics
import sys
from collections import defaultdict


ROUNDS = set(range(1, 16))


def load(paths):
    if not paths:
        raise ValueError("Give at least one concurrent.jl CSV file")
    groups = defaultdict(list)
    expected_keys = None
    expected_metadata = None
    for path in paths:
        with open(path) as source:
            metadata = source.readline().strip()
            if not metadata.startswith("# time_utc="):
                raise ValueError(f"{path}: missing run metadata")
            stable_metadata = metadata.split(" commit=", 1)[1]
            if expected_metadata is None:
                expected_metadata = stable_metadata
            elif stable_metadata != expected_metadata:
                raise ValueError(f"{path}: run metadata differs")
            rows = csv.DictReader(source)
            required = {"op", "type", "vector_bytes", "callers", "variant",
                        "round", "mean_ns", "max_ns", "wall_ns",
                        "allocated_bytes"}
            if not required.issubset(rows.fieldnames or []):
                raise ValueError(f"{path}: missing columns {required - set(rows.fieldnames or [])}")
            cases = defaultdict(dict)
            for row in rows:
                key = (row["op"], row["type"], int(row["vector_bytes"]),
                       int(row["callers"]), row["variant"])
                round_number = int(row["round"])
                if round_number in cases[key]:
                    raise ValueError(f"{path}: duplicate round {round_number} for {key}")
                if int(row["allocated_bytes"]) != 0:
                    raise ValueError(f"{path}: allocation probe failed for {key}")
                mean, maximum, wall = (float(row[name]) for name in
                                       ("mean_ns", "max_ns", "wall_ns"))
                if not (0 < mean <= maximum <= wall):
                    raise ValueError(f"{path}: invalid timings for {key}, round {round_number}")
                cases[key][round_number] = (mean, maximum, wall)
        if expected_keys is None:
            expected_keys = set(cases)
        elif set(cases) != expected_keys:
            raise ValueError(f"{path}: cases differ from the first run")
        for key, rounds in cases.items():
            if set(rounds) != ROUNDS:
                raise ValueError(f"{path}: incomplete rounds for {key}")
            groups[key].extend(rounds.values())
    return {key: tuple(statistics.median(values[i] for values in rounds)
                       for i in range(3)) for key, rounds in groups.items()}


def main(paths):
    medians = load(paths)
    libraries = {k[4] for k in medians if k[4] != "innerblas"}
    if len(libraries) != 1:
        raise ValueError(f"Expected one reference library, found {libraries}")
    library = libraries.pop()
    print("op,type,vector_bytes,callers,variant,median_mean_ns,median_max_ns,"
          "median_wall_ns,GBs_per_caller,GBs_total,innerblas_over_library,"
          "wall_innerblas_over_library,slowdown_vs_1_caller")
    for key in sorted(medians):
        op, typ, nbytes, callers, variant = key
        mean_ns, max_ns, wall_ns = medians[key]
        useful = (2 if op == "dot" else 3) * nbytes
        rate = useful / mean_ns
        inner = medians[(op, typ, nbytes, callers, "innerblas")]
        reference = medians[(op, typ, nbytes, callers, library)]
        ratio = inner[0] / reference[0]
        wall_ratio = inner[2] / reference[2]
        slowdown = mean_ns / medians[(op, typ, nbytes, 1, variant)][0]
        print(f"{op},{typ},{nbytes},{callers},{variant},{mean_ns:.1f},"
              f"{max_ns:.1f},{wall_ns:.1f},{rate:.1f},{useful * callers / wall_ns:.1f},"
              f"{ratio:.2f},{wall_ratio:.2f},{slowdown:.2f}")


if __name__ == "__main__":
    main(sys.argv[1:])
