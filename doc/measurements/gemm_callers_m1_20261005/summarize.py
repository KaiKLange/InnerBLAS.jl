"""Summarize the 1024-square M1 runs of blocks.jl.

Usage: python3 summarize.py run_a.tsv run_b.tsv > summary.csv
Each input contains 240 configurations. Rates use the recorded median wall
span. The default fraction compares its rate with the best in that run,
so timing noise in the selected best can lower the fraction.
"""

import csv
import sys
from collections import defaultdict
from pathlib import Path


def summarize(path):
    groups = defaultdict(dict)
    with open(path) as source:
        for row in csv.reader(source, delimiter="\t"):
            if len(row) != 10:
                raise ValueError(f"{path}: expected ten columns, got {row}")
            typ, tile = row[:2]
            callers, mc, nc, a_kib, b_kib = map(int, row[2:7])
            mean, slow, rate = map(float, row[7:])
            if not 0 < mean <= slow or rate <= 0:
                raise ValueError(f"{path}: invalid timing: {row}")
            group = groups[typ, tile, callers]
            key = a_kib, nc
            if key in group:
                raise ValueError(f"{path}: repeated configuration: {row}")
            group[key] = rate / callers
    expected_groups = {(t, p, c) for t in ("Float64", "ComplexF64")
                       for p in ("default", "neon") for c in (1, 2, 4)}
    expected_grid = {(a, n) for a in (96, 192, 384, 768)
                     for n in (256, 512, 1024, 2048, 4096)}
    if set(groups) != expected_groups:
        raise ValueError(f"{path}: incomplete type, tile or caller groups")
    for key, grid in sorted(groups.items()):
        if set(grid) != expected_grid:
            raise ValueError(f"{path}: incomplete grid for {key}")
        best = max(grid, key=grid.get)
        default = grid[384, 2048]
        yield (Path(path).stem, *key, *best, f"{grid[best]:.3f}",
               f"{default:.3f}", f"{default / grid[best]:.4f}")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit("Give at least one blocks.jl TSV file")
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(("run", "type", "tile", "callers", "best_A_KiB", "best_nc",
                     "best_GFs_per_caller", "default_GFs_per_caller",
                     "default_over_best"))
    for path in sys.argv[1:]:
        writer.writerows(summarize(path))
