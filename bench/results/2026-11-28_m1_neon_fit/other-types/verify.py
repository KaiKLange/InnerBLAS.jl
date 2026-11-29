"""Recompute every training and held-out score from the recorded paired driver times."""
import csv
import hashlib
import json
import math
from pathlib import Path
import re
import statistics

root = Path(__file__).resolve().parent
manifest = json.loads((root/"sessions.json").read_text())
small_rows = {"Float32":128,"Float64":40,"ComplexF32":128,"ComplexF64":64}
row_pattern = re.compile(r"^(\S+)\s+(table|candidate)\s+regret\s+([\d.]+) train \((\d+), worst\s+([\d.]+)\),\s+([\d.]+) held out \((\d+), worst\s+([\d.]+)\)\s+(.*)$")
def packs(rule, row):
    m,n,k = (int(row[key]) for key in ("rows","cols","k"))
    def shape(v):
        a,b,c,w = v
        return m>=a and n>=b and k>=c and m*n*k>=w
    if len(rule)==4:
        return shape(rule)
    span,*thresholds=rule
    byte_stride=int(row["bytes"])
    return (shape(thresholds[:4]) and k*(byte_stride & -byte_stride)>=span or
            byte_stride%64!=0 and shape(thresholds[4:]))
def seconds(rule,row):
    return float(row["packed_s" if packs(rule,row) else "unpacked_s"])
for item in manifest:
    name = item["eltype"]
    raw = (root/item["file"]).read_bytes()
    log = (root/item["log"]).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==item["tsv_sha256"]
    assert hashlib.sha256(log).hexdigest()==item["log_sha256"]
    lines=raw.decode().splitlines()
    assert "# source = "+item["fingerprint"] in lines and "# rounds = 7" in lines and "# type = "+name in lines
    parsed=csv.DictReader((s for s in lines if not s.startswith("#")),delimiter="\t")
    rows=[r for r in parsed if r["form"]!="form"]
    for row in rows:
        assert all(math.isfinite(float(row[key])) and float(row[key])>0 for key in ("packed_s","unpacked_s"))
    checked={}
    for line in log.decode().splitlines():
        match=row_pattern.match(line)
        if not match: continue
        family,label,tr,ntr,wtr,ho,nho,who,expr=match.groups()
        rule=[int(v) for v in re.findall(r'\d+',expr)]
        assert len(rule) in (4,9)
        source=family.removeprefix("strides.")
        if source=="rank_k_small": source="rank_k_transposed"
        subset=[r for r in rows if r["form"]==source]
        if source=="rank_k_transposed" and "rank_k_small" in log.decode():
            subset=[r for r in subset if (int(r["rows"])<small_rows[name])==(family=="rank_k_small")]
        for test,total,count,worst in ((False,tr,ntr,wtr),(True,ho,nho,who)):
            group=[r for i,r in enumerate(subset,1) if (i%3==0)==test]
            assert len(group)==int(count)
            regret=sum(math.log(seconds(rule,r)/min(float(r["unpacked_s"]),float(r["packed_s"]))) for r in group)
            loss=max([1.0]+[float(r["packed_s"])/float(r["unpacked_s"]) for r in group if packs(rule,r)])
            assert abs(regret-float(total))<=0.00501 and abs(loss-float(worst))<=0.00501,(name,family,label,test,regret,loss)
        checked.setdefault(family,{})[label]=rule
        if label=="candidate":
            a=checked[family]["table"]
            changed=[r for r in group if packs(rule,r)!=packs(a,r)]
            ratios=[seconds(rule,r)/seconds(a,r) for r in changed]
            print(name,family,"held out",len(group),"changed",len(changed),"better",sum(v<1 for v in ratios),
                  "geomean",round(statistics.geometric_mean(ratios),4) if ratios else None,
                  "worst",round(max(ratios),4) if ratios else None)
    assert len(checked)==9 and all(set(v)=={"table","candidate"} for v in checked.values())
