"""Summarize the saved search decisions against the unchanged timing records."""
import csv
import math
import re
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def read(name):
    with (ROOT / name).open() as f:
        return list(csv.DictReader(f, delimiter="\t"))


def write(name, fields, rows):
    with (ROOT / name).open("w", newline="") as f:
        writer = csv.DictWriter(f, fields, delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def packs(t, dims):
    r, c, k, work = t
    m, n, inner = dims
    return m >= r and n >= c and inner >= k and m * n * inner >= work


def geomean(xs):
    return math.exp(sum(map(math.log, xs)) / len(xs))


def integer(s):
    if s == "never":
        return 2**63 - 1
    values = s.split("^")
    return int(values[0]) if len(values) == 1 else int(values[0]) ** int(values[1])


def main():
    tag = sys.argv[1] if len(sys.argv) > 1 else ""
    assert tag in ("", "refined")
    suffix = f"_{tag}" if tag else ""
    fields = ["kernel", "T", "alg", "group", "rows", "cols", "k", "work"]
    baseline_rows = read("baseline.tsv")
    baseline = {tuple(r[f] for f in fields[:4]): tuple(int(r[f]) for f in fields[4:])
                for r in baseline_rows}
    selected, decisions = {}, {}
    for kernel in ("gemm", "syrk"):
        for row in read(f"{kernel}{suffix}_search.tsv"):
            key = tuple(row["group"].split())
            candidate = tuple(integer(s.strip()) for s in
                              re.fullmatch(r"PackThreshold\((.*)\)", row["threshold"])[1].split(","))
            selected[key] = candidate if row["decision"] == "change" else baseline[key]
            decisions[key] = row["decision"]
    assert selected.keys() == baseline.keys()
    write(f"selected{suffix}.tsv", fields,
          [dict(zip(fields, (*key, *selected[key]))) for key in sorted(selected)])

    groups = defaultdict(list)
    for kernel, expected in (("gemm", 3200), ("syrk", 1600)):
        for dataset in ("sample", "validate"):
            records = read(f"{kernel}_{dataset}{suffix}.tsv")
            assert len(records) == expected, (kernel, dataset, len(records))
            for row in records:
                dims = tuple(int(row[f]) for f in ("d1", "d2", "d3"))
                flags = row["case"]
                if kernel == "gemm":
                    name = "a_columns" if flags[0] == "N" else "a_rows" if flags[1] == "N" else "both"
                    dims = (dims[1], dims[0], dims[2]) if name == "both" else dims
                else:
                    name = "plain" if flags[1] == "N" else "transposed"
                    dims = (dims[0], dims[0], dims[1])
                key = row["kernel"], row["T"], row["alg"], name
                tu, tp = (float(row[f]) for f in ("unpacked", "packed"))
                assert all(t > 0 and math.isfinite(t) for t in (tu, tp))
                old = tp if packs(baseline[key], dims) else tu
                new = tp if packs(selected[key], dims) else tu
                groups[key].append((old / min(tu, tp), new / min(tu, tp), new / old,
                                    dataset, row["case"], dims, tu, tp))

    summaries, changed_cases = [], []
    for key, rows in sorted(groups.items()):
        old, new, ratios = ([r[i] for r in rows] for i in range(3))
        summaries.append(dict(zip(
            ["kernel", "T", "alg", "group", "decision", "count", "old_mean", "new_mean",
             "old_worst", "new_worst", "new_over_old"],
            (*key, decisions[key], len(rows), geomean(old), geomean(new), max(old), max(new), geomean(ratios)))))
        for _, _, ratio, dataset, flags, dims, tu, tp in rows:
            if packs(baseline[key], dims) != packs(selected[key], dims):
                changed_cases.append(dict(zip(
                    ["kernel", "T", "alg", "group", "set", "case", "rows", "cols", "k",
                     "unpacked", "packed", "old_packs", "new_packs", "new_over_old"],
                    (*key, dataset, flags, *dims, tu, tp, packs(baseline[key], dims),
                     packs(selected[key], dims), ratio))))
    write(f"scores{suffix}.tsv", list(summaries[0]), summaries)
    changed_cases.sort(key=lambda r: r["new_over_old"], reverse=True)
    write(f"changed_cases{suffix}.tsv", list(changed_cases[0]), changed_cases)
    print(f"Validated {sum(len(v) for v in groups.values())} timing pairs in {len(groups)} groups.")
    print(f"Changed {sum(v == 'change' for v in decisions.values())} thresholds; {len(changed_cases)} decisions differ.")
    for family in ("gemm", "rank-k"):
        rs = [r for key, rows in groups.items() for r in rows
              if (key[0] == "gemm") == (family == "gemm")]
        print(f"{family}: old/oracle {geomean([r[0] for r in rs]):.6f}, "
              f"new/oracle {geomean([r[1] for r in rs]):.6f}, "
              f"new/old {geomean([r[2] for r in rs]):.6f}")


if __name__ == "__main__":
    main()
