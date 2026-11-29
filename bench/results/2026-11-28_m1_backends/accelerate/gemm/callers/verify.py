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
        external=d["accelerate_diagnostics"]
        assert external["veclib_threads"]=="1" and "Accelerate.framework" in external["library"]
        assert external["suffix"]=="$NEWLAPACK$ILP64" and "openblas" in external["openblas"].lower()
        callers=d["callers"]
        assert callers in (1,2) and d["input_seed"] == 1423 and d["order_seed"]==1427
        script = "accelerate_gemm_two_callers.jl" if callers==2 else "accelerate_gemm_repeat.jl"
        assert external["probe_sha256"] == hashlib.sha256((root/script).read_bytes()).hexdigest()
        flags={(r["transA"],r["transB"]) for r in rows}
        assert len(flags)==1
        cpu_checks=external["cpu_checks"]
        assert len(cpu_checks)==2 and {(v["n"],v["transA"],v["transB"]) for v in cpu_checks}=={(n,a,b) for n in (512,1024) for a,b in flags}
        for v in cpu_checks:
            assert sorted(t["pass"] for t in v["trials"])==[1,2,3]
            for t in v["trials"]:
                assert 0<t["process_cpu_ns"]<=1.01*t["caller_cpu_ns"]
                if callers==2:
                    assert v["callers"]==2 and len(t["calls"])==len(t["caller_thread_ns"])==2
                    assert all(x>0 for x in t["calls"]+t["caller_thread_ns"]) and t["wall_ns"]>=500_000_000
                    assert sum(t["caller_thread_ns"])==t["caller_cpu_ns"]
                else:
                    assert t["calls"]>0
        assert len(rows)==len(flags)*5*3*3
        assert all(r["checked_results"]>=1 for r in rows)
        if not accepted: continue
        job = e["job"]
        base="fast"
        keys=("m","n","k","transA","transB","layout")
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
assert not expected and count > 0
print(f"{len(manifest)} sessions and {count} verified case ratios")
