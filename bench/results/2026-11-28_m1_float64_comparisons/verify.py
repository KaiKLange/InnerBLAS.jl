"""Rebuild the case pairs from the archived backend sessions."""
import csv
import hashlib
import json
import math
import sys
import tarfile
import tomllib
from collections import defaultdict
from pathlib import Path

root = Path(sys.argv[1])
manifest = json.loads((root / "sessions.json").read_text())
def drift(before, after):
    readings = []
    for name, fma in before["fma"].items():
        other = after["fma"][name]
        readings.append((fma["peak_gflops"], other["peak_gflops"]))
        for callers, value in fma.get("peak_gflops_per_caller", {}).items():
            readings.append((value, other["peak_gflops_per_caller"][callers]))
    for callers, levels in before["level_bandwidth"].items():
        for level in (before["levels"][-1]["name"], "memory"):
            for kind, value in levels[level].items():
                readings.append((value, after["level_bandwidth"][callers][level][kind]))
    assert readings and all(math.isfinite(x) for pair in readings for x in pair)
    return max(0.0 if x == y else abs(x-y)/max(abs(x), abs(y)) for x, y in readings)


groups = defaultdict(dict)
with tarfile.open(root / "records.tar.gz") as archive:
    assert sorted(archive.getnames()) == sorted(item["file"] for item in manifest)
    for item in manifest:
        raw = archive.extractfile(item["file"]).read()
        digest = hashlib.sha256(raw).hexdigest()
        assert digest == item["sha256"]
        d = tomllib.loads(raw.decode())
        assert d["innerblas_commit"] == d["source_end_commit"] == item["source"]
        assert d["complete"] and not d["innerblas_dirty"] and not d["source_changed"]
        assert not d["quick"] and d["cpu"] == d["image_target"] == "apple-m1"
        assert d["backend_threads"] == d["image_threads"] == 1
        assert d["failures"] == 0 and all(
            r["check_passed"] and r["allocated"] is False for r in d["rows"]
        )
        a, b = d["calibration_before"], d["calibration_after"]
        assert a["calibration_complete"] and b["calibration_complete"] and a["levels"] == b["levels"]
        assert math.isclose(drift(a, b), d["calibration_drift"], rel_tol=1e-14)
        if d["disturbed"] or d["calibration_drift"] > 0.05:
            continue
        key = (d["suite"], d["compare_id"], d["pass"], d["callers"], d["input_seed"], d["order_seed"])
        assert d["backend"] not in groups[key]
        groups[key][d["backend"]] = (d, digest)

fields = "m n stride offset trans alpha beta chunk transA transB k uplo side diag layout workspace form itype order q".split()
expected = {}
for (suite, run, turn, callers, seed, _), group in groups.items():
    if not {"innerblas-fast", "openblas"}.issubset(group):
        continue
    (fast, fh), (blas, bh) = group["innerblas-fast"], group["openblas"]
    assert fast["position"] != blas["position"] and fast["input_scheme"] == blas["input_scheme"]
    sets = [sorted(d["rows"], key=lambda r: r["input_index"]) for d in (fast, blas)]
    for a, b in zip(*sets, strict=True):
        assert all(a.get(k) == b.get(k) for k in ["input_index", "eltype", "kernel", *fields])
        if a["clock_resolution_limited"] or b["clock_resolution_limited"]:
            continue
        metric = "seconds_slowest_median" if callers > 1 else "seconds_median"
        x, y = a[metric], b[metric]
        assert all(0 < t < math.inf for t in (x, y))
        case = json.dumps({k: a[k] for k in fields if k in a}, sort_keys=True)
        key = (suite, run, str(turn), str(callers), a["kernel"], a["eltype"], case, str(seed), fh, bh)
        assert key not in expected
        expected[key] = (x, y, x / y)

count = len(expected)
with (root / "backend-pairs.csv").open() as f:
    for r in csv.DictReader(f):
        key = tuple(r[k] for k in ("suite", "compare_id", "pass", "callers", "kernel", "type", "case", "seed", "fast_sha", "openblas_sha"))
        values = tuple(float(r[k]) for k in ("fast_s", "openblas_s", "fast_over_openblas"))
        assert values == expected.pop(key)
assert not expected and count > 0
print(f"Verified {len(manifest)} source records and {count} paired case timings.")
