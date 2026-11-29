"""Compare matched full grids and type-specific slices on two pinned M1 images."""
import csv
import hashlib
import io
import json
import math
import statistics
import sys
import tarfile
from pathlib import Path

def load(root):
    with tarfile.open(root/"records.tar.gz") as archive:
        read=lambda name: archive.extractfile(name).read()
        meta=json.loads(read("build.json"))
        groups={}
        for category, source in (("all",meta["runs"]),("type",meta.get("type_runs",[]))):
            for item in source:
                if item["drift"]>0.05:
                    continue
                raw=read(item["file"])
                assert hashlib.sha256(raw).hexdigest()==item["sha256"]
                rows=csv.DictReader(line for line in raw.decode().splitlines() if not line.startswith("#"))
                group=item.get("eltype",category)
                cases={}
                for row in rows:
                    key=tuple(row[k] for k in ("kernel","eltype","flags","order"))
                    t=float(row["ns_min"])
                    assert key not in cases and math.isfinite(t) and t>0
                    assert group=="all" or row["eltype"]==group
                    cases[key]=t
                assert cases
                if group=="all":
                    assert len(cases)==1974
                groups.setdefault(group,[]).append((item["file"],cases))
        return meta,groups

def comparison(zero,padding):
    a,base=load(zero); b,new=load(padding)
    assert a["source"]==b["source"] and a["seed"]==b["seed"]
    assert a["padding"]==0 and b["padding"]>0 and a["outputs_sha256"]==b["outputs_sha256"]
    assert a["image_sha256"]!=b["image_sha256"] and a["module_sha256"]!=b["module_sha256"]
    for group in sorted(base.keys() & new.keys()):
        for left,x in base[group]:
            for right,y in new[group]:
                assert x.keys()==y.keys()
                r=[y[k]/t for k,t in x.items()]
                qs=statistics.quantiles(r,n=10,method="inclusive")
                yield (group,left,right,len(r),statistics.geometric_mean(r),qs[0],statistics.median(r),qs[8])

def table(zero,padding):
    buf=io.StringIO()
    out=csv.writer(buf,lineterminator="\n")
    out.writerow(("grid","unpadded_run","padded_run","cases","geometric_mean","p10","median","p90"))
    out.writerows(comparison(zero,padding))
    return buf.getvalue()

if __name__=="__main__":
    root=Path(__file__).resolve().parent
    baseline=Path(sys.argv[1]) if len(sys.argv)>1 else root.parent/"placement-zero-repeat"
    text=table(baseline,root)
    if "--write" in sys.argv:
        (root/"placement-ratios.csv").write_text(text)
    else:
        assert text==(root/"placement-ratios.csv").read_text()
        print(f"Verified {len(text.splitlines())-1} matched calibrated process pairs")
