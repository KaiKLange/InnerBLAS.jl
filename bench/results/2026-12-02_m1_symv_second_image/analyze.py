"""Check the archived sessions and compute paired ratios for every qualified case."""
import argparse
import csv
import hashlib
from itertools import product
import math
from pathlib import Path
from statistics import median

from run import HERE, qualification

SEEDS = (61057, 63031)
EXTRA_SEEDS = (68131, 71261)
LAYOUTS = ("dense", "aligned", "shifted")
ARMS = ("fast", "end16", "fused", "repeat")
REVISION = "6fdfd831fd32310368f181f968ccea1a0178e6aa"
FIRST_IMAGE = "4177b72830dcbe32d63ac0f0960db9c0b35c8f22dd31720f7db6a6215d38a36f"


def analyze(folder, out, partial):
    out.mkdir(parents=True, exist_ok=True)
    seen = set()
    images = set()
    script = hashlib.sha256((HERE / "compare.jl").read_bytes()).hexdigest()
    with (out / "sessions.csv").open("w") as log, (out / "paired.csv").open("w") as comparisons:
        sessions = csv.writer(log, lineterminator="\n")
        summary = csv.writer(comparisons, lineterminator="\n")
        sessions.writerow(("record","qualified","drift","passing_pairs_of_9","power_ok","max_error_ratio","image_sha256"))
        summary.writerow(("callers","seed","order","layout","beta",*[arm+"_ns" for arm in ARMS],
                          *[label+suffix for label in ("fused_fast","fused_end16","repeat_fused","repeat_end16")
                            for suffix in ("","_low","_high")]))
        for path in sorted(folder.glob("symv-*.toml.gz")):
            d, (ok, change, count, power) = qualification(path)
            callers, seed, orders = d["callers"], d["seed"], d["orders"]
            assert callers in (1, 2) and seed in SEEDS + EXTRA_SEEDS and len(set(orders)) == len(orders)
            assert set(orders) <= set(range(29,34))
            if seed in EXTRA_SEEDS:
                assert callers == 2 and orders == [31]
            tag = f"symv-c{callers}-{seed}-" + "_".join(map(str,orders)) + "-"
            assert path.name.removesuffix(".toml.gz").removeprefix(tag).isdigit()
            assert d["revision"] == REVISION and d["julia"] == "1.13.0" and d["script_sha256"] == script
            assert d["target"] == "apple-m1" and d["image_threads"] == 1
            assert len(d["image_sha256"]) == 64 and d["image_sha256"] != FIRST_IMAGE
            images.add(d["image_sha256"])
            floor = max(c["t_min"] for c in d["before"]+d["after"])
            rows = {(r["n"],r["layout"],float(r["beta"]),r["arm"]):r for r in d["rows"]}
            assert len(rows) == len(d["rows"]) == len(orders)*len(LAYOUTS)*2*len(ARMS)
            for n, layout, beta in product(orders,LAYOUTS,(0,-0.3)):
                times = {}
                for arm in ARMS:
                    row = rows[n,layout,beta,arm]
                    assert row["uplo"] == "L" and row["eltype"] == "Float32" and row["m"] == n
                    assert row["lda"] == (n if layout == "dense" else 64) and row["input_index"] == n-24
                    assert row["checked_results"] == callers and row["check_passed"] and not row["allocated"]
                    assert 0 <= row["error_ratio"] <= 1
                    times[arm] = row["times"]
                    assert len(times[arm]) == 8 and all(math.isfinite(t) and t*row["batch"] >= floor for t in times[arm])
                if ok:
                    key = callers,seed,n,layout,beta
                    assert key not in seen, key
                    seen.add(key)
                    ratios = []
                    for a,b in (("fused","fast"),("fused","end16"),("repeat","fused"),("repeat","end16")):
                        pairs = sorted(x/y for x,y in zip(times[a],times[b],strict=True))
                        ratios.extend((median(pairs),pairs[1],pairs[-2]))
                    summary.writerow((*key,*[1e9*median(times[arm]) for arm in ARMS],*ratios))
            sessions.writerow((path.name,int(ok),change,count,int(power),max(r["error_ratio"] for r in rows.values()),d["image_sha256"]))
    assert len(images) == 1
    if not partial:
        grid = set(product((1,2),SEEDS,range(29,34),LAYOUTS,(0,-0.3)))
        focus = set(product((2,),EXTRA_SEEDS,(31,),LAYOUTS,(0,-0.3)))
        assert seen == grid | focus
    print(len(seen),"qualified case/seed/caller combinations")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("records",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--partial",action="store_true")
    args = parser.parse_args()
    analyze(args.records,args.output,args.partial)
