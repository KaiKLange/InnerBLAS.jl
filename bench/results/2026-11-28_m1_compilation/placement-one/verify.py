"""Validate the isolated image and all public kernel timing cases for each process."""
import csv
import hashlib
import io
import itertools
import json
import math
from pathlib import Path
import tarfile
import tomllib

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



root=Path(__file__).resolve().parent
with tarfile.open(root/"records.tar.gz") as tar:
    def read(name):
        return tar.extractfile(name).read()
    meta=json.loads(read("build.json"))
    assert len(meta["image_sha256"])==64 and meta["image_bytes"]>0 and meta["image_threads"]==1
    checks=read("validation.toml")
    assert hashlib.sha256(checks).hexdigest()==meta["validation_sha256"]
    assert hashlib.sha256((root/"placement_check.jl").read_bytes()).hexdigest()==meta["checker_sha256"]
    validation=tomllib.loads(checks.decode())
    assert validation["validated"] and validation["cases"]==1974 and validation["seed"]==meta["seed"]==1
    assert validation["image"]==read("build.log").decode().splitlines()[-1]
    allkeys=[]
    for run in meta["runs"]:
        raw=read(run["file"])
        assert hashlib.sha256(raw).hexdigest()==run["sha256"]
        lines=raw.decode().splitlines()
        assert "# image="+validation["image"] in lines
        rows=list(csv.DictReader(line for line in lines if not line.startswith("#")))
        assert len(rows)==validation["cases"]
        assert all(0<float(r["ns_min"])<=float(r["ns_median"]) for r in rows)
        keys={(r["kernel"],r["eltype"],r["flags"],int(r["order"])) for r in rows}
        assert len(keys)==len(rows)
        assert {n for _,_,_,n in keys}==set(validation["orders"])
        allkeys.append(keys)
        d=tomllib.loads(read(run["calibration"]).decode())
        before,after=d["before"],d["after"]
        assert before["calibration_complete"] and after["calibration_complete"] and before["levels"]==after["levels"]
        assert d["image_target"]=="apple-m1" and d["image_threads"]==1
        observed=drift(before,after)
        assert math.isclose(observed,run["drift"],rel_tol=1e-14) and d["drift"]==run["drift"]
        print(run["file"],len(keys),"cases, calibration drift",format(observed,".2%"))
    assert 2 <= len(allkeys) <= 4 and all(keys==allkeys[0] for keys in allkeys)
    qualified=[r for r in meta["runs"] if r["drift"]<=0.05]
    assert len(qualified)==meta["qualified_processes"]
    assert len(allkeys)==4 or len(qualified)==2
