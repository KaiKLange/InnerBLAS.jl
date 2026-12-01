"""Check power, source identity, numerical results and matched pairs in the raw records."""
import argparse
from collections import Counter, defaultdict
import csv
from datetime import datetime
import gzip
import hashlib
import json
import math
from pathlib import Path
import sys
import tomllib

here = Path(__file__).resolve().parent
repo = next(p for p in (Path.cwd(), *here.parents) if (p/"bench/study_statistics.py").is_file())
sys.path.insert(0, str(repo/"bench/results/2026-11-29_m1_two_caller_level3"))
from summarize import calibration_drift, ratio_interval
sys.path.insert(0, str(repo/"bench/results/2026-11-29_m1_two_caller_level3/drivers/profile"))
from summary import phase

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def load(path):
    return tomllib.loads(gzip.decompress(path.read_bytes()).decode())

def on_ac(path):
    with path.open() as stream:
        rows = list(csv.DictReader(stream))
    times = [datetime.fromisoformat(r["utc"]) for r in rows]
    return (len(rows) >= 2 and all(r["ac"] == r["low_power_mode_off"] == "1" for r in rows)
            and all(0 < (b-a).total_seconds() < 10 for a,b in zip(times,times[1:])))

def shapes(family):
    if family == "qr":
        return [(m,n,"") for m,n in [(63,63),(65,63),(63,65),(64,64),(65,65),(66,66),(68,68),
                                      (72,64),(64,72),(72,65),(65,72)]]
    if family == "thin":
        return [(n,7,"LLNN") for n in [88,112,136,176,208]]
    n = int(family[4:])
    return [(n,n,flag) for flag in (["NN","TN"] if family.startswith("gemm") else ["LLNN"])]

def timing(data, out, steady):
    family, callers = data["suite"], data["callers"]
    expected = shapes(family)
    assert data["complete"] and not data["innerblas_dirty"] and not data["source_changed"]
    assert callers in (1,2) and data["backend_threads"] == 1
    assert data["blocks"] == 30 and data["rounds"] == 12
    assert data["order_seed"] == data["input_seed"]+79
    assert data["cpu"] == data["image_target"] == "apple-m1" and data["image_threads"] == 1
    assert data["script_sha256"] == sha(here/"paired.jl")
    assert data["candidate_image"] == (family == "thin")
    before, after = data["calibration_before"], data["calibration_after"]
    assert not before["quick"] and not after["quick"]
    drift = calibration_drift(before,after)
    assert math.isclose(drift,data["calibration_drift"]) and data["disturbed"] == (drift > .05)
    groups = defaultdict(list)
    for row in data["rows"]:
        groups[row["pair"]].append(row)
    assert set(groups) == set(range(1,len(expected)+2))
    for pair,(m,n,flag) in enumerate([*expected,expected[0]],1):
        control = pair > len(expected)
        label = "control" if control else flag
        orders = []
        base, alt = [], []
        group = groups[pair]
        assert len(group) == 60
        for block in range(30):
            a,b = group[block*2:block*2+2]
            assert (a["position"], b["position"]) == (1,2)
            orders.append(a["arm"])
            if a["arm"] == 2:
                a,b = b,a
            assert (a["arm"],b["arm"]) == (1,2)
            expected_arms = {"qr":("unblocked","blocked"),"thin":("unpacked","candidate")}.get(
                family,("innerblas-fast","openblas"))
            assert (a["backend"],b["backend"]) == (expected_arms[0],expected_arms[0] if control else expected_arms[1])
            for r in [a,b]:
                flags = "".join(r[k] for k in ("side","uplo","trans","diag","transA","transB") if k in r)
                assert (r["m"],r["n"],flags,r["control"],r["block"]) == (m,n,flag,control,block+1)
                assert r["checked_results"] == callers and r["check_passed"] and not r["allocated"]
                assert math.isfinite(r["error_ratio"]) and (not r["bound_justified"] or r["error_ratio"] <= 1)
                assert r["seconds"] >= r["minimum"] > 0 and r["minimum"]*r["batch"] >= data["t_min"]
                if family == "qr":
                    assert r["plain_borrows_workspace"] == (m*n*min(m,n) >= 262144)
            base.append(a["seconds"])
            alt.append(b["seconds"])
        assert orders.count(1) == orders.count(2) == 15
        s = ratio_interval(base,alt)
        out.writerow([family,callers,data["input_seed"],m,n,label,int(steady and drift<=.05),
                      f"{100*drift:.3f}",*(f"{v:.5f}" for v in [s["baseline_median_seconds"]*1e6,
                         s["candidate_median_seconds"]*1e6,s["ratio"],s["ci95_low"],s["ci95_high"]])])

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("records",type=Path)
    parser.add_argument("--profiles",action="store_true")
    args = parser.parse_args()
    files = sorted(args.records.glob("*.toml.gz"))
    assert files
    index = here / "checksums.json"
    if index.is_file():
        hashes = json.loads(index.read_text())
        assert {p.name for p in args.records.iterdir() if p.is_file()} == set(hashes)
        assert all(sha(args.records/name) == digest for name,digest in hashes.items())
    out = csv.writer(sys.stdout,lineterminator="\n")
    out.writerow(["seed","order","kernel_samples","diagonal","update","pack","scale","other"] if args.profiles else
                 ["family","callers","seed","m","n","flags","qualified","drift_pct","baseline_us","second_us","ratio","lo95","hi95"])
    commits, images = set(), defaultdict(set)
    count = 0
    for path in files:
        job = path.name.removesuffix(".toml.gz")
        profile = job.startswith("profile-")
        if profile != args.profiles:
            continue
        count += 1
        d = load(path)
        steady = on_ac(args.records/(job+"-power.csv"))
        commits.add(d["source"] if profile else d["innerblas_commit"])
        identity = d["identity"] if profile else d
        candidate = identity["candidate_image"]
        images[candidate].add(identity["native_image_sha256"])
        if candidate:
            assert identity["trmm_packed_sha256"] == "d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883"
        else:
            assert identity["trmm_packed_sha256"] == "c74aa6826269317c74552b6077d78dfacbbaff4c165bae23d6d216b84d851c18"
        if not profile:
            timing(d,out,steady)
            continue
        assert steady and candidate and d["script_sha256"] == sha(here/"profile.jl")
        assert d["image"] == d["cpu"] == "apple-m1" and d["image_threads"] == 1 and d["callers"] == 2
        assert set(d["cases"]) == {"128","512"}
        for n,c in d["cases"].items():
            counts = Counter()
            for stack,num in c["kernel_stacks"].items():
                counts[phase(stack)] += num
            total = sum(counts.values())
            assert 500 <= total <= c["total_stacks"] and c["allocated_bytes"] == 0
            assert c["checked_callers"] == 2 and min(c["calls"]) > 0
            out.writerow([d["seed"],n,total,*[counts[k] for k in ["diagonal","update","pack","scale","other"]]])
    assert count and commits == {"443a761972ef00864ec534d49516066a125aba59"}
    assert all(len(v)==1 for v in images.values())

if __name__ == "__main__":
    main()
