"""Audit all nine processes; summarize passes 2 and 3 after pass-1 control drift."""
import csv
import hashlib
import json
import math
from pathlib import Path
import statistics
from collections import defaultdict

ROOT = Path(__file__).resolve().parent
FIELDS = ("T", "kernel", "flags", "m", "n", "k", "mode")
SELECTED = (2, 3)
data = defaultdict(list)
validation = {}
digest = hashlib.sha256((ROOT / "benchmark.jl").read_bytes()).hexdigest()
for revision in ("preblocks", "before", "after"):
    for run in (1, 2, 3):
        stem = f"{revision}_{run}"
        with (ROOT / f"{stem}.tsv").open() as f:
            rows = list(csv.DictReader(f, delimiter="\t"))
        assert len(rows) == (120 if revision == "preblocks" else 210)
        assert all(r["check_passed"] == "true" for r in rows)
        assert all(r["bits_default"] == "true" for r in rows if r["mode"] != "openblas")
        meta = (ROOT / f"{stem}.toml").read_text()
        assert f'benchmark_sha256 = "{digest}"' in meta
        assert "image_threads = 1" in meta and "blas_threads = 1" in meta
        validation[stem] = dict(rows=len(rows), failed_checks=0,
                               allocated_rows=sum(r["allocated"] != "false" for r in rows))
        for r in rows:
            key = tuple(r[f] for f in FIELDS)
            data[revision, key].append((run, float(r["seconds_min"]) * 1e9))

def value(revision, key, run=None):
    xs = [v for p, v in data[revision, key] if (p in SELECTED if run is None else p == run)]
    return statistics.median(xs) if xs else None

def table(name, rows):
    with (ROOT / name).open("w") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]), delimiter="\t")
        w.writeheader()
        w.writerows(rows)

comparisons = []
for key in sorted(k for rev, k in data if rev == "after"):
    a, b, p = [value(rev, key) for rev in ("after", "before", "preblocks")]
    row = dict(zip(FIELDS, key), preblocks_ns=p, before_ns=b, after_ns=a,
               after_before=a/b, after_preblocks=a/p if p else None)
    for run in SELECTED:
        row[f"after_before_pass{run}"] = value("after", key, run)/value("before", key, run)
        pr = value("preblocks", key, run)
        row[f"after_preblocks_pass{run}"] = value("after", key, run)/pr if pr else None
    comparisons.append(row)
table("comparisons.tsv", comparisons)

real = []
for row in comparisons:
    if row["T"] not in ("Float32", "Float64") or row["flags"] != "TN" or row["mode"] != "default":
        continue
    key = tuple(row[x] for x in FIELDS)
    nn = key[:2] + ("NN",) + key[3:]
    blas = key[:-1] + ("openblas",)
    out = {x: row[x] for x in ("T", "m", "n", "k")}
    for rev in ("preblocks", "before", "after"):
        out[f"{rev}_tn_ns"] = value(rev, key)
        out[f"{rev}_nn_ns"] = value(rev, nn)
        out[f"{rev}_tn_over_nn"] = value(rev, key)/value(rev, nn)
    out["after_preblocks"] = row["after_preblocks"]
    out["after_before"] = row["after_before"]
    out["blas_after_preblocks"] = value("after", blas)/value("preblocks", blas)
    out["blas_after_before"] = value("after", blas)/value("before", blas)
    for run in SELECTED:
        out[f"after_preblocks_pass{run}"] = row[f"after_preblocks_pass{run}"]
    real.append(out)
table("real_rows.tsv", real)
gm = lambda xs: math.exp(statistics.mean(map(math.log, xs)))
validation["openblas_after_before_gmean"] = gm(r["after_before"] for r in comparisons if r["mode"] == "openblas")
validation["openblas_after_preblocks_gmean"] = gm(r["after_preblocks"] for r in comparisons if r["mode"] == "openblas" and r["after_preblocks"])
validation["selected_passes"] = SELECTED
controls = []
for r in comparisons:
    if r["mode"] != "openblas":
        continue
    key = tuple(r[x] for x in FIELDS)
    for run in (1, 2, 3):
        row = dict(zip(FIELDS, key), pass_number=run,
                   after_before=value("after",key,run)/value("before",key,run))
        pr = value("preblocks",key,run)
        row["after_preblocks"] = value("after",key,run)/pr if pr else None
        controls.append(row)
table("control_passes.tsv", controls)
(ROOT / "validation.json").write_text(json.dumps(validation, indent=2)+"\n")
print(json.dumps(validation, indent=2))
print("REAL ROWS:")
for row in real:
    print(row)
print("THREE CASES:")
for row in comparisons:
    if ((row["T"] == "ComplexF64" and row["flags"] == "CN" and row["m"] == "96" and row["mode"] == "default") or
        (row["T"] == "ComplexF32" and row["m"] == "9" and row["mode"] == "neon") or
        (row["T"] == "Float64" and row["flags"] == "TT" and row["m"] == "15" and row["n"] == "262")):
        print(row)
