"""Verify retained raw records, qualifications and case ratios. Run from any directory."""
import collections
import csv
import hashlib
import json
import math
import statistics
import sys
import tarfile
import tomllib
from pathlib import Path

here = Path(__file__).resolve().parent
repo = next(p for p in here.parents if (p / "dev" / "run_queue.py").is_file())
sys.path.insert(0, str(repo / "dev"))
from run_queue import record_qualification

sessions = json.loads((here / "sessions.json").read_text())
by_file = {r["file"]: r for r in sessions}
assert len(by_file) == len(sessions)
with tarfile.open(here / "experiments.tar.gz","r:gz") as archive:
    scripts = {member.name: hashlib.sha256(archive.extractfile(member).read()).hexdigest()
               for member in archive}
studies = {}
with tarfile.open(here / "records.tar.gz", "r:gz") as archive:
    assert sorted(archive.getnames()) == sorted(by_file)
    for member in archive:
        meta = by_file[member.name]
        raw = archive.extractfile(member).read()
        assert hashlib.sha256(raw).hexdigest() == meta["sha256"]
        d = tomllib.loads(raw.decode())
        assert d["innerblas_commit"] == "caff2293bff9cc5c3df7322d43af829cd6b309f4"
        assert not d["innerblas_dirty"] and not d["source_changed"]
        assert d["image_threads"] == 1 and d["backend_threads"] == 1
        assert d["cpu"] == "apple-m1" and d["image_target"] == "apple-m1"
        assert d["run_id"] == meta["run_id"] and len(d["rows"]) == meta["rows"]
        if "script_sha256" in d:
            supplied=[s.removeprefix("REPO/") for s in meta["command"] if s.endswith(".jl")]
            assert any(scripts.get(p)==d["script_sha256"] for p in supplied)
        kind, qualified = record_qualification(d)
        if meta["job"].startswith("cholesky-"):
            qualified = bool(d["rows"]) and d["complete"] and not d["disturbed"] and all(
                r["factor_bits_equal"] and r["allocated_bytes"] == 0 for r in d["rows"])
        assert kind == meta["kind"] and qualified == meta["qualified"]
        if qualified and kind == "calibrated_performance":
            assert d["calibration_drift"] <= 0.05
            a,b = d["calibration_before"],d["calibration_after"]
            assert a["calibration_complete"] and b["calibration_complete"] and a["levels"] == b["levels"]
            assert meta["job"] not in studies
            studies[meta["job"]] = d

def verify_pairs(path, store, key):
    for r in csv.DictReader((here / path).open()):
        if "calibrated" in r and r["calibrated"] != "True":
            continue
        job, left, right, target, field, count = key(r)
        source = studies[job]
        rows = [v for v in source["rows"] if store(v, r)]
        by_pass = {(v["variant"],v["pass"]):v for v in rows}
        assert len(by_pass) == len(rows)
        pairs = []
        for i in range(1,4):
            a,b = by_pass[left,i],by_pass[right,i]
            assert min(a[field],b[field]) > 0
            if count:
                for v in (a,b):
                    assert v[field]*v.get("batch",1) >= source["t_min"]
            pairs.append(b[field]/a[field])
        assert math.isclose(statistics.geometric_mean(pairs),float(target),rel_tol=1e-12)

verify_pairs("qualified-pairs.csv",
             lambda v,r: (v["eltype"],v["kernel"],v["n"],v["stride"],v.get("trans","")) ==
             (r["eltype"],r["kernel"],int(r["n"]),int(r["stride"]),r["flags_or_shape"]),
             lambda r: (r["job"],r["baseline"],r["candidate"],r["geomean_time_ratio"],"seconds_min",True))
verify_pairs("panel-norm-ratios.csv",
             lambda v,r: v["n"]==int(r["n"]) and v.get("padding",0)==int(r["padding"]),
             lambda r: (r["study"]+"-"+r["eltype"],r["baseline"],r["candidate"],r["geomean_time_ratio"],"seconds_min",True))
verify_pairs("cholesky-ratios.csv",
             lambda v,r: v.get("n",v.get("order"))==int(r["order"]),
             lambda r: (r["job"],"default","panel4",r["panel4_over_default"],
                        "seconds_minimum" if r["job"].startswith("cholesky-") else "seconds_slowest_median",False))
print(f"{len(sessions)} records, {sum(r['rows'] for r in sessions)} rows, {len(studies)} qualified performance sessions")
