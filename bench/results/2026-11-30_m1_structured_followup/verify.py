"""Verify an M1 study directory and write one comparison per case and process."""
import argparse
from collections import defaultdict
import csv
import gzip
import hashlib
import math
from pathlib import Path
import statistics
import sys
import tomllib

here = Path(__file__).resolve().parent
repo = next(p for p in (Path.cwd(), *here.parents) if (p / "bench/study_statistics.py").is_file())
sys.path.insert(0, str(repo / "bench/results/2026-11-30_m1_product_followup"))
from verify import on_ac
sys.path.insert(0, str(repo / "bench/results/2026-11-29_m1_two_caller_level3"))
from summarize import calibration_drift, ratio_interval

BASE = "ac48a369ebbe6626b8d69fe11a5f67a4ce6bc785"
DIMS = {"f32nn": [(191,131,287),(193,147,259),(255,189,319)],
        "f64nn": [(95,159,139),(95,161,139),(127,161,129)],
        "f32tn": [(129,23,79),(129,24,79),(129,25,79),(383,257,13),(511,509,11),(511,509,17)],
        "c32tn": [(33,25,79),(33,25,97),(65,33,127),(129,511,11)],
        "c32tt": [(25,49,5),(25,49,65),(49,65,97),(129,193,13)]}
DIMS["f32narrow"] = DIMS["f32tn"]
IMAGES = {"trmm":"1c65f97c4d5a158aa7c9580e3d1423f4b6398fdaa26ec0e9396c850e7a84c08c",
          "stock":"329551a1b38ff80af17d17d839f550a5942056a6b2cdb3e981d314bb372c9ab2"}

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def cases(f):
    if f == "trmm":
        return [(m,n,0,"LLNN","0.0","padded") for m in (88,112,136,176,208) for n in (6,7,8)]
    if f.startswith("symv"):
        return [(n,n,0,u,b,l) for u in "LU" for n in (29,31,33,63)
                for b in ("0.0","-0.3") for l in ("dense","padded")]
    flags = "NN" if f.endswith("nn") else "TT" if f.endswith("tt") else "TN"
    return [(m,n,k,flags,"-0.3",l) for m,n,k in DIMS[f] for l in ("dense","padded")]

def pairs(d, original_image):
    f = d["suite"]
    if original_image:
        assert d["native_image_sha256"] == IMAGES["trmm" if f == "trmm" else "stock"]
    expected = ("d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883"
                if f == "trmm" else "c74aa6826269317c74552b6077d78dfacbbaff4c165bae23d6d216b84d851c18")
    assert d["trmm_packed_sha256"] == expected
    assert d["candidate_image"] == (f == "trmm")
    assert (d["blocks"], d["rounds"], d["order_seed"]-d["input_seed"]) == (30,6,79)
    expected = cases(f)
    arms = ("unpacked","packed") if f == "trmm" else ("default","fused") if f.endswith("fused") else (
        ("fast","openblas") if f.startswith("symv") else ("shipped","candidate"))
    groups = defaultdict(list)
    for row in d["rows"]:
        groups[row["pair"]].append(row)
    assert set(groups) == set(range(1,len(expected)+2))
    for i,shape in enumerate([*expected,expected[0]],1):
        m,n,k,flags,beta,layout = shape
        group = groups[i]
        assert len(group) == 60
        control = i == len(expected)+1
        base, alt, first = [], [], []
        floor = math.inf
        for block in range(30):
            a,b = group[2*block:2*block+2]
            assert (a["position"], b["position"]) == (1,2)
            first.append(a["arm"])
            if a["arm"] == 2:
                a,b = b,a
            assert (a["arm"], b["arm"], a["backend"], b["backend"]) == (1,2,arms[0],arms[0 if control else 1])
            for row in (a,b):
                rf = "".join(row[name] for name in ("side","uplo","trans","diag","transA","transB") if name in row)
                assert (row["m"],row["n"],row.get("k",0),rf,row["beta"],row["layout"]) == shape
                assert row["block"] == block+1 and row["control"] == control
                assert row["check_passed"] and row["checked_results"] == d["callers"] and not row["allocated"]
                assert math.isfinite(row["error_ratio"]) and (not row["bound_justified"] or row["error_ratio"] <= 1)
                assert row["seconds"] >= row["minimum"] > 0
                floor = min(floor,row["minimum"]*row["batch"]/d["t_min"])
            base.append(a["seconds"])
            alt.append(b["seconds"])
        assert first.count(1) == first.count(2) == 15
        s = ratio_interval(base,alt)
        yield [m,n,k,flags,beta,layout,int(control),floor,s["baseline_median_seconds"]*1e6,
               s["candidate_median_seconds"]*1e6,s["ratio"],s["ci95_low"],s["ci95_high"]]

def copies(d):
    assert d["order_seed"] == d["input_seed"]+19 and d["callers"] == 1
    groups = defaultdict(dict)
    for row in d["rows"]:
        assert row["check_passed"] and not row["allocated"] and row["allocated_bytes"] == 0
        key = row["eltype"],row["kernel"],row["n"],row["stride"],row["trans"]
        cell = (row["pass"],row["variant"])
        assert cell not in groups[key]
        groups[key][cell] = row
    T = d["rows"][0]["eltype"]
    exponent = d["suite"].split("both-")[1]
    assert set(groups) == {(T,op,n,stride,u+t+"-e"+exponent)
        for op in ("trsv!","trmv!") for n in (47,95,193,511) for stride in (2,5)
        for u in "LU" for t in ("TC" if T.startswith("Complex") else "T")}
    for (_,op,n,stride,flags),g in sorted(groups.items()):
        assert len(g) == 6
        a = [g[p,"fast"]["seconds_median"] for p in (1,2,3)]
        b = [g[p,"aligned-copy"]["seconds_median"] for p in (1,2,3)]
        ratios = [y/x for x,y in zip(a,b)]
        floor = min(r["seconds_min"]*r["batch"]/d["t_min"] for r in g.values())
        yield [n,0,0,op+flags,"",f"stride{stride}",0,floor,statistics.median(a)*1e6,
               statistics.median(b)*1e6,statistics.geometric_mean(ratios),min(ratios),max(ratios)]

def main():
    p = argparse.ArgumentParser()
    p.add_argument("records",type=Path)
    p.add_argument("--rebuilt-images", action="store_true",
                   help="verify a reproduction with newly compiled M1 images")
    args = p.parse_args()
    images = {}
    out = csv.writer(sys.stdout,lineterminator="\n")
    out.writerow("family callers seed calibrated drift_pc m n k flags beta layout control floor base_us alt_us ratio low high".split())
    files = sorted(args.records.glob("*.toml.gz"))
    assert files
    if not args.rebuilt_images:
        families = {"trmm": (1, 2), "symv32": (2,), "symv32fused": (2,),
                    "symv64": (1,), "symv64fused": (1,), **{f: (1,) for f in DIMS},
                    **{t: (1,) for t in ("Float32", "Float64", "ComplexF32", "ComplexF64")}}
        families["f64nn"] = (2,)
        required = {f"{f}-c{c}-{seed}.toml.gz" for f, callers in families.items()
                    for c in callers for seed in (6211, 6318)}
        assert required <= {p.name for p in files}, "missing required family, caller count or seed"
    for path in files:
        f,callers,seed = path.name.removesuffix(".toml.gz").split("-")
        d = tomllib.loads(gzip.decompress(path.read_bytes()).decode())
        is_copy = f.startswith(("Complex","Float"))
        assert d["innerblas_commit"] == BASE and d["complete"] and not d["source_changed"] and not d["innerblas_dirty"]
        assert d["cpu"] == d["image_target"] == "apple-m1" and d["image_threads"] == d["backend_threads"] == 1
        assert d["input_seed"] == int(seed) and callers == "c"+str(d["callers"])
        assert d["julia"] == "1.13.0" and "openblas" in d["backend_config"].lower()
        assert d["script_sha256"] == sha(here/("copy.jl" if is_copy else "pairs.jl"))
        drift = calibration_drift(d["calibration_before"],d["calibration_after"])
        assert math.isclose(drift,d["calibration_drift"]) and d["disturbed"] == (drift>.05)
        steady = on_ac(path.with_name(path.name.removesuffix(".toml.gz")+"-power.csv"))
        assert (d["rows"][0]["eltype"] == f if is_copy else d["suite"] == f)
        if not is_copy:
            image = d["native_image_sha256"]
            assert images.setdefault(f == "trmm", image) == image
        assert not d["calibration_before"]["quick"] and not d["calibration_after"]["quick"]
        assert d["manifest_hash"] == "aca6e7e8ad16ad0adab7198bd8059e3dd9effdd8f07fa8939ed4569053465cb0"
        for row in copies(d) if is_copy else pairs(d, not args.rebuilt_images):
            out.writerow([f,d["callers"],seed,int(steady and drift<=.05),round(100*drift,3),
                          *(round(x,6) if isinstance(x,float) else x for x in row)])

if __name__ == "__main__":
    main()
