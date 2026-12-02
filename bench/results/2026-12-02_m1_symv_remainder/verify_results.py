"""Recompute per-pass ratios and check numerical, power and calibration records."""
import argparse
import csv
import gzip
import hashlib
import math
from pathlib import Path
from statistics import median
import sys
import tomllib

HERE = Path(__file__).resolve().parent
sys.path.insert(0,str(Path.cwd()/"bench/results/2026-12-01_m1_seven"))
from verify import calibration_drift, power_ok

REVISION = 'e2e026b4c9f50f5b037345547d0baf01fde15857'
ORDERS = (24,25,27,28,29,30,31,32,33,35,39)
ARMS = ("fast","rows","fused","end8","end16")


def summarize(records, output, partial=False):
    output.mkdir(parents=True,exist_ok=True)
    passed = set()
    images = set()
    with (output/"paired.csv").open("w") as comparisons, (output/"sessions.csv").open("w") as sessions:
        pairs = csv.writer(comparisons,lineterminator="\n")
        log = csv.writer(sessions,lineterminator="\n")
        pairs.writerow(("seed","order","layout","beta","arm","median_ns","vs_fast","vs_fused","vs_rows",
                        "vs_fast_second_lowest","vs_fast_second_highest"))
        log.writerow(("record","seed","qualified","power_ok","full_calibration_drift","max_error_ratio"))
        for path in sorted(records.glob("lower-*.toml.gz")):
            name = path.name.removesuffix(".toml.gz")
            d = tomllib.loads(gzip.decompress(path.read_bytes()).decode())
            seed = d["seed"]
            assert int(name.split("-")[1]) == seed and seed in (61057,63031)
            assert d["revision"] == REVISION and d["target"] == "apple-m1" and d["julia"]=="1.13.0"
            assert d["script_sha256"] == hashlib.sha256((HERE/"measure.jl").read_bytes()).hexdigest()
            images.add(d["image_sha256"])
            a,b = d["before"],d["after"]
            assert not a["quick"] and not b["quick"] and a["cache_discovery"]["complete"] and b["cache_discovery"]["complete"]
            drift = calibration_drift(a,b)
            assert math.isclose(drift,d["calibration_drift"])
            power = power_ok(records/(name+"-power.csv"))
            ok = power and drift<=0.05
            rows = {(r["n"],r["layout"],float(r["beta"]),r["arm"]):r for r in d["rows"]}
            assert len(rows) == len(d["rows"]) == len(ORDERS)*3*2*len(ARMS)
            for n in ORDERS:
                for layout in ("dense","aligned","shifted"):
                    for beta in (0,-0.3):
                        def row(arm):
                            return rows[n,layout,beta,arm]
                        for arm in ARMS:
                            r = row(arm)
                            assert r["uplo"]=="L" and r["eltype"]=="Float32" and r["m"]==n
                            assert r["check_passed"] and r["checked_results"]==1 and not r["allocated"]
                            assert 0<=r["error_ratio"]<=1 and len(r["times"])==8
                            assert all(math.isfinite(x) and x*r["batch"]>=a["t_min"] for x in r["times"])
                            if ok:
                                def ratios(base):
                                    return sorted(x/y for x,y in zip(r["times"],row(base)["times"],strict=True))
                                fast = ratios("fast")
                                pairs.writerow((seed,n,layout,beta,arm,1e9*median(r["times"]),median(fast),
                                                median(ratios("fused")),median(ratios("rows")),fast[1],fast[-2]))
            log.writerow((name,seed,int(ok),int(power),drift,max(r["error_ratio"] for r in d["rows"])))
            if ok:
                assert seed not in passed
                passed.add(seed)
    assert len(images)<=1
    if not partial:
        assert passed == {61057,63031}
    print("Qualified seeds",sorted(passed))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("records",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--partial",action="store_true")
    args = parser.parse_args()
    summarize(args.records,args.output,args.partial)
