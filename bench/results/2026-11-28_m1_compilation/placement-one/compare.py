"""Compare the qualified observations of two M1 builds without setting acceptance limits."""
import csv
import io
import json
from pathlib import Path
import statistics
import tarfile
import tomllib

def observations(folder):
    with tarfile.open(folder/"records.tar.gz") as tar:
        def read(name):
            return tar.extractfile(name).read().decode()
        meta=json.loads(read("build.json"))
        scans=[]
        for run in meta["runs"]:
            calibration=tomllib.loads(read(run["calibration"]))
            if calibration["drift"]>0.05:
                continue
            lines=read(run["file"]).splitlines()
            cases={(r["kernel"],r["eltype"],r["flags"],int(r["order"])):float(r["ns_min"])
                   for r in csv.DictReader(l for l in lines if not l.startswith("#"))}
            assert len(cases)==1974 and all(v>0 for v in cases.values())
            scans.append(cases)
        assert scans and all(s.keys()==scans[0].keys() for s in scans)
        return meta,len(scans),{k:min(s[k] for s in scans) for k in scans[0]}

def compare(base,padded):
    a,n,x=observations(base); b,m,y=observations(padded)
    assert a["source"]==b["source"] and a["seed"]==b["seed"] and a["padding"]==0 and b["padding"]==1
    assert a["image_sha256"]!=b["image_sha256"] and a["module_sha256"]!=b["module_sha256"]
    assert set(x)==set(y)
    ratios=[y[k]/v for k,v in x.items()]
    print(n,m,len(ratios),"qualified processes and cases")
    print("median ratio",statistics.median(ratios),"geometric mean",statistics.geometric_mean(ratios))
    print("central 80%",*(statistics.quantiles(ratios,n=10,method="inclusive")[i] for i in (0,8)))
    return ratios

if __name__=="__main__":
    here=Path(__file__).resolve().parent
    compare(here.parent/"placement",here)
