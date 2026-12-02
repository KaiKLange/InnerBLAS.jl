"""Verify or collect small batches with repeated full calibrations."""
import argparse
import csv
import gzip
import importlib.util
import json
import math
from pathlib import Path
from statistics import median
import sys
import tomllib

from report import GROUPS, MEASURED_REVISION, power_ok, sha

HERE = Path(__file__).resolve().parent
REPO = Path.cwd()


def rates(cal):
    assert cal["calibration_complete"] and not cal["quick"] and cal["cache_discovery"]["complete"]
    values = {}
    for typ, fma in cal["fma"].items():
        values[typ] = fma["peak_gflops"]
        for callers,rate in fma["peak_gflops_per_caller"].items():
            values[typ,callers] = rate
    for callers,levels in cal["level_bandwidth"].items():
        for level in (cal["levels"][-1]["name"],"memory"):
            for kind,rate in levels[level].items():
                values[callers,level,kind] = rate
    assert values and all(math.isfinite(x) and x>0 for x in values.values())
    return values


def drift(a,b):
    assert a.keys()==b.keys()
    return max(abs(a[k]-b[k])/max(a[k],b[k]) for k in a)


def assess(root,path):
    d=tomllib.loads(gzip.decompress(path.read_bytes()).decode())
    family,seed,lo,hi,attempt=path.name.removesuffix(".toml.gz").rsplit("-",4)
    assert (family,int(seed)) == (d["family"],d["seed"]) and int(seed) in (40177,51329)
    assert d["indices"]==list(range(int(lo),int(hi)+1))
    assert d["target"]=="apple-m1" and d["image_threads"]==1 and d["revision"]==MEASURED_REVISION
    assert d["script_sha256"]==sha(HERE/"subsets.jl") and d["cases_sha256"]==sha(HERE/"cases.jl")
    assert d["image_sha256"]==json.loads((root/"switch.json").read_text())[1]["sha256"]
    count,callers,arms=GROUPS[family]
    assert 1<=int(lo)<=int(hi)<=count and d["callers"]==callers
    rows={(r["index"],r["arm"]):r for r in d["rows"]}
    assert len(d["rows"]) == len(rows) == len(d["indices"])*len(arms)
    controls=[]
    for i in d["indices"]:
        for arm in arms:
            row=rows[i,arm]
            assert not row["allocated"] and row["check_passed"] and 0<=row["error_ratio"]<=1
            assert row["checked_results"]==callers and len(row["times"])==8
            assert len(row["control_times"])==(8 if arm==arms[0] else 0)
            assert all(math.isfinite(x) and x>0 for x in row["times"]+row["control_times"])
        b=rows[i,arms[0]]
        controls.append(median(x/y for x,y in zip(b["control_times"],b["times"],strict=True)))
    before,after=d["before_trials"],d["after_trials"]
    assert len(before)==len(after)==3 and all(cal["levels"]==before[0]["levels"] for cal in before+after)
    def aggregate(trials):
        samples=[rates(cal) for cal in trials]
        assert all(s.keys()==samples[0].keys() for s in samples)
        return {k:median([s[k] for s in samples]) for k in samples[0]}
    moved=drift(aggregate(before),aggregate(after))
    pairs=[drift(rates(b),rates(a)) for b in before for a in after]
    ac=power_ok(path.with_name(path.name.removesuffix(".toml.gz")+"-power.csv"))
    # Check how often entire individual full calibration pairs pass the 5% gate
    # in addition to checking drift between the boundary medians.
    pair_count=sum(p<=.05 for p in pairs)
    steady=ac and moved<=.05 and pair_count>=1 and min(controls)>=.95 and max(controls)<=1.05
    return d, (steady, moved, pair_count, min(controls), max(controls))


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode",choices=("run","verify"))
    p.add_argument("root",type=Path)
    p.add_argument("--project",type=Path)
    p.add_argument("--julia")
    p.add_argument("--family",default="right-four",choices=GROUPS)
    p.add_argument("--seeds",nargs="+",type=int,default=[40177,51329])
    p.add_argument("--attempts",type=int,default=3)
    args=p.parse_args()
    folder=args.root/"subsets"
    if args.mode=="verify":
        out=csv.writer(sys.stdout,lineterminator="\n")
        out.writerow(("session","accepted","median_drift","individual_pairs_within_5pct","min_control","max_control"))
        for path in sorted(folder.glob("*.toml.gz")):
            d,stats=assess(args.root,path)
            out.writerow((path.name,*stats))
        return
    spec=importlib.util.spec_from_file_location("power_queue",REPO/"bench/results/2026-11-30_m1_product_followup/queue.py")
    queue=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(queue)
    folder.mkdir(exist_ok=True)
    count,callers,_=GROUPS[args.family]
    for attempt in range(args.attempts):
        for seed in args.seeds:
            for start in range(1,count+1,6):
                end=min(start+5,count)
                tag=f"{args.family}-{seed}-{start}-{end}"
                if any(assess(args.root,path)[1][0] for path in folder.glob(tag+"-*.toml.gz")):
                    continue
                assert all(queue.power())
                name=f"{tag}-{attempt}"
                queue.run(name,str(HERE/"subsets.jl"),[args.family,str(seed),str(start),str(end)],
                          str(args.project),None,callers,folder,args.julia)
                print(name,assess(args.root,folder/(name+".toml.gz"))[1],flush=True)


if __name__=="__main__":
    main()
