"""Keep all shapes; replace probed timing pairs by medians of six round minima.

Original sweep files remain unchanged. Large-matrix and previous-miss probes
are separate checks and do not enter the fit.
"""
from collections import defaultdict
from statistics import median
from summarize import read, write

groups = defaultdict(list)
for row in read("probe.tsv"):
    if row["source"] != "-":
        groups[row["source"], int(row["index"])].append(row)

replacements = []
for kernel in ("gemm", "syrk"):
    for dataset in ("sample", "validate"):
        file = f"{kernel}_{dataset}.tsv"
        rows = read(file)
        for i, row in enumerate(rows, 1):
            probes = groups.get((file, i))
            if not probes:
                continue
            assert len(probes) == 6
            assert {p["round"] for p in probes} == set(map(str, range(1, 7)))
            assert all(p[field] == row[field] for p in probes
                       for field in ("kernel", "T", "case", "d1", "d2", "d3"))
            old = row.copy()
            for algorithm in ("unpacked", "packed"):
                row[algorithm] = median(float(p[algorithm]) for p in probes)
            replacements.append(dict(source=file, index=i, reason=probes[0]["reason"],
                                     old_unpacked=old["unpacked"], old_packed=old["packed"],
                                     unpacked=row["unpacked"], packed=row["packed"]))
        write(f"{kernel}_{dataset}_refined.tsv", list(rows[0]), rows)
write("replacements.tsv", list(replacements[0]), replacements)
print(f"Replaced {len(replacements)} timing pairs; all 9600 shapes retained.")
