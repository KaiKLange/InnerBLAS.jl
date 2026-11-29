"""Verify session identities, validation outcomes and all within-pass comparisons."""
import csv
import hashlib
import json
import math
import statistics
import tarfile
import tomllib
from pathlib import Path

root = Path(__file__).resolve().parent
manifest = json.loads((root / "sessions.json").read_text())
with (root / "session-checks.csv").open() as f:
    checks = {r["sha256"]:r for r in csv.DictReader(f)}
assert len(checks) == len(manifest)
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


expected = {}
with tarfile.open(root / "records.tar.gz") as archive:
    assert sorted(archive.getnames()) == sorted(e["file"] for e in manifest)
    for e in manifest:
        raw = archive.extractfile(e["file"]).read()
        h = hashlib.sha256(raw).hexdigest()
        assert h == e["sha256"]
        d = tomllib.loads(raw.decode())
        assert d["innerblas_commit"] == e["source"] and not d["innerblas_dirty"]
        assert d["complete"] and not d["source_changed"] and not d["quick"]
        assert d["image_target"] == d["cpu"] == "apple-m1"
        assert d["backend_threads"] == d["image_threads"] == 1
        a,b = d["calibration_before"],d["calibration_after"]
        assert a["calibration_complete"] and b["calibration_complete"] and a["levels"] == b["levels"]
        rows = d["rows"]
        assert len(rows) == int(checks[h]["rows"])
        assert all(r["check_passed"] and r["allocated"] is False for r in rows)
        accepted = not d["disturbed"] and d["calibration_drift"] <= 0.05
        assert accepted == (checks[h]["qualified"] == "True")
        assert math.isclose(drift(a,b),d["calibration_drift"],rel_tol=1e-14)
        split = e["job"].startswith("rank-k-repeat-")
        ncases = 14 if split else 28
        assert (d["input_seed"],d["order_seed"]) == ((1433,1439) if split else (1373,1379))
        assert len(rows)==ncases*6
        assert {r["variant"] for r in rows} == {"shipped","frozen"}
        assert {(r["variant"],r["pass"],r["input_index"]) for r in rows} == {
            (v,p,i) for v in ("shipped","frozen") for p in (1,2,3) for i in range(1,ncases+1)}
        for r in rows:
            assert r["a_strides"][0] == 1 and "b_strides" not in r
            assert r["output_strides"] == [1,r["n"]] and r["checked_results"]>=1
        if not accepted: continue
        job = e["job"]
        base="shipped"
        keys=("n","k","trans","uplo","layout")
        field="seconds_slowest_median"
        cases = {}
        for r in rows:
            signature = json.dumps({k:r[k] for k in keys},sort_keys=True)
            group = cases.setdefault(signature,{})
            key = r["variant"],r["pass"]
            assert key not in group
            group[key] = r
        for case, group in cases.items():
            for v in {v for v,_ in group} - {base}:
                pairs = [(group[v,i],group[base,i]) for i in (1,2,3)]
                if any(r[field]*r.get("batch",1) < d["t_min"] for rs in pairs for r in rs):
                    continue
                ratios = [n[field]/d[field] for n,d in pairs]
                expected[job,case,v] = (base,h,ratios)
count = len(expected)
with (root / "paired-ratios.csv").open() as f:
    for r in csv.DictReader(f):
        base,h,vals = expected.pop((r["job"], r["case"], r["variant"]))
        assert base == r["baseline"] and h == r["sha256"]
        for value,k in ((min(vals),"min_ratio"), (max(vals),"max_ratio"),
                        (statistics.geometric_mean(vals),"ratio")):
            assert math.isclose(value,float(r[k]),rel_tol=1e-13)
assert not expected
print(f"{len(manifest)} sessions and {count} verified case ratios")
