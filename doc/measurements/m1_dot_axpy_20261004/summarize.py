"""Summarize the two exact-size M1 comparisons from the repository root."""

import csv
import statistics
import sys
from collections import defaultdict
from pathlib import Path


HERE = Path(__file__).resolve().parent
FIELDS = (
    "run",
    "op",
    "type",
    "n",
    "vector_bytes",
    "variant",
    "median_ns",
    "min_ns",
    "max_ns",
    "useful_GBs",
)


def summarize(path):
    with path.open() as source:
        rows = csv.DictReader(line for line in source if not line.startswith("#"))
        groups = defaultdict(list)
        for row in rows:
            key = (
                row["op"],
                row["type"],
                int(row["n"]),
                int(row["vector_bytes"]),
                row["variant"],
            )
            if int(row["allocated_bytes"]) != 0:
                raise ValueError(f"allocated during {key} in {path.name}")
            groups[key].append((int(row["pass"]), float(row["ns_per_call"])))
    for (op, typ, n, vector_bytes, variant), values in sorted(groups.items()):
        if sorted(p for p, _ in values) != list(range(1, 10)):
            raise ValueError(f"expected nine passes for {variant} in {path.name}")
        times = [t for _, t in values]
        median = statistics.median(times)
        useful_bytes = (2 if op == "dotc" else 3) * vector_bytes
        yield {
            "run": path.stem,
            "op": op,
            "type": typ,
            "n": n,
            "vector_bytes": vector_bytes,
            "variant": variant,
            "median_ns": f"{median:.3f}",
            "min_ns": f"{min(times):.3f}",
            "max_ns": f"{max(times):.3f}",
            "useful_GBs": f"{useful_bytes / median:.3f}",
        }


def main():
    writer = csv.DictWriter(sys.stdout, fieldnames=FIELDS, lineterminator="\n")
    writer.writeheader()
    for name in ("run_a.csv", "run_b.csv"):
        writer.writerows(summarize(HERE / name))


if __name__ == "__main__":
    main()
