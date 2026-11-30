"""Reconstruct paired ratios for the two-caller TRMM driver comparisons."""
import csv
from datetime import datetime
import gzip
import hashlib
import json
import math
from pathlib import Path
import statistics
import sys
import tomllib

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root.parent))
from summarize import calibration_drift, ratio_interval

def summary(d, layout, seed):
    assert (d["suite"],d["layout"],d["input_seed"]) == ("m1-trmm-drivers",layout,seed)
    assert d["order_seed"] == {2081:2083,2087:2089}[seed]
    assert d["innerblas_commit"] == "8450a3701bb2c40e5cefc7c0ee5ecef8c92d983c"
    assert d["experiment_sha256"] == hashlib.sha256((root/"trmm_drivers.jl").read_bytes()).hexdigest()
    assert d["complete"] and d["bits_checked"] and not d["innerblas_dirty"] and not d["source_changed"]
    assert d["callers"] == d["settings"]["threads"] == 2 and d["backend_threads"] == d["image_threads"] == 1
    assert d["cpu"] == d["image_target"] == "apple-m1" and d["julia"] == "1.13.0"
    assert d["blocks"] == 30 and d["rounds"] == 12
    drift=calibration_drift(d["calibration_before"],d["calibration_after"])
    assert math.isclose(drift,d["calibration_drift"]) and d["disturbed"]==(drift>0.05)
    assert len(d["rows"]) == 780
    cases=[]
    for n in (32,64,65,128,256,512):
        cases.extend([(n,"packed" if n<=64 else "vectorized-no-workspace"), (n,"fast-neon")])
    cases.append((128,"fast"))
    for i,(n,variant) in enumerate(cases,1):
        rows=[r for r in d["rows"] if r["pair"]==i]
        assert len(rows)==60
        a,b,orders=[],[],[]
        workspace=set()
        for k in range(30):
            x,y=rows[2*k:2*k+2]
            assert (x["position"],y["position"])==(1,2)
            assert x["order"]==y["order"] and x["block"]==y["block"]==k+1
            orders.append(x["order"])
            if x["order"]=="BA": x,y=y,x
            else: assert x["order"]=="AB"
            assert (x["arm"],y["arm"])==(1,2) and (x["variant"],y["variant"])==("fast",variant)
            for r in (x,y):
                assert r["n"]==r["m"]==n and (r["eltype"],r["kernel"])==("Float32","trmm!")
                assert (r["side"],r["uplo"],r["trans"],r["diag"])==("L","L","N","N")
                assert r["a_strides"]==r["b_strides"]==[1,n+(3 if layout=="padded" else 0)]
                assert r["check_passed"] and r["checked_results"]==2 and not r["allocated"]
                assert r["seconds"]>=r["minimum"] and r["minimum"]*r["batch"]>=d["t_min"]
            workspace.add((x["workspace_bytes"],y["workspace_bytes"]))
            a.append(x["seconds"]); b.append(y["seconds"])
        assert orders.count("AB")==orders.count("BA")==15 and len(workspace)==1
        s=ratio_interval(a,b)
        ratios=[y/x for x,y in zip(a,b)]
        by_order=[statistics.geometric_mean(v for v,o in zip(ratios,orders) if o==group) for group in ("AB","BA")]
        values=[1e6*statistics.median(a),1e6*statistics.median(b),s["ratio"],s["ci95_low"],s["ci95_high"],
                *by_order,statistics.geometric_mean(ratios[:15]),statistics.geometric_mean(ratios[15:]),drift]
        yield [layout,seed,n,variant,*workspace.pop(),*(f"{v:.6f}" for v in values),sum(v<1 for v in ratios)]

def main():
    sessions=json.loads((root/"sessions.json").read_text())
    assert len(sessions)==4 and {(s["layout"],s["seed"]) for s in sessions}=={
        (layout,seed) for layout in ("dense","padded") for seed in (2081,2087)}
    with (root/"power.csv").open() as f: power=list(csv.DictReader(f))
    assert {r["job"] for r in power}=={s["job"] for s in sessions}
    assert all(r["ac"]==r["low_power_mode_off"]=="1" for r in power)
    w=csv.writer(sys.stdout,lineterminator="\n")
    w.writerow(("layout","seed","n","candidate","fast_ws","candidate_ws","fast_us","candidate_us",
                "ratio","lo95","hi95","ab","ba","first_half","second_half","drift","candidate_faster_blocks"))
    for s in sessions:
        j=s["job"]
        timestamps=[datetime.fromisoformat(r["utc"]) for r in power if r["job"]==j]
        assert timestamps[0]<=datetime.fromisoformat(s["started"])<datetime.fromisoformat(s["finished"])<=timestamps[-1]
        assert len(timestamps)>2 and all(0<(b-a).total_seconds()<8 for a,b in zip(timestamps,timestamps[1:]))
        data=gzip.decompress((root/(j+".toml.gz")).read_bytes())
        assert hashlib.sha256(data).hexdigest()==s["sha256"]
        w.writerows(summary(tomllib.loads(data.decode()),s["layout"],s["seed"]))
if __name__=="__main__":main()
