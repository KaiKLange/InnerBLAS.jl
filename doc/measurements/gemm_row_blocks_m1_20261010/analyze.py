"""Summarize every measured KB and within-round ratios. Standard library only."""
import csv
from collections import defaultdict
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
groups = defaultdict(dict)
with (root / "paired.tsv").open() as f:
    for r in csv.DictReader(f, delimiter="\t"):
        key = tuple(r[k] for k in ("kind", "type", "tile", "m", "n", "k"))
        groups[key].setdefault(r["variant"], {})[int(r["round"])] = float(r["ns"])

for key, variants in groups.items():
    kind, typ, tile, m, n, k = key
    print(f"{kind} {typ} {tile} {m}×{n}×{k}")
    baseline = "1" if kind == "blocks" else "unpacked"
    for v, times in variants.items():
        ratios = [t / variants[baseline][r] for r, t in times.items()]
        print(f"  {v}: {median(times.values()) / 1000:.3f} us; "
              f"ratio to {baseline}: {median(ratios):.3f} "
              f"[{min(ratios):.3f}, {max(ratios):.3f}]")
