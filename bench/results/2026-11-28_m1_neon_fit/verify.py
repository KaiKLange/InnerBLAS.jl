"""Recompute the held-out scores for the Float32 GEMM packing candidates."""
import csv
import hashlib
import math
import statistics
from pathlib import Path

root=Path(__file__).resolve().parent
file=root/"thresholds-Float32.tsv"
assert hashlib.sha256(file.read_bytes()).hexdigest() == "03b730e4cd1fa221c88805a81266237364391cf30cc022d14c61e07dc04b0140"
with file.open() as f:
    rows=[r for r in csv.DictReader((line for line in f if not line.startswith("#")),delimiter="\t")
          if r["form"] != "form"]
assert len(rows)==2041
rules = {
    "a_columns": ((0,0,0,7077888), (0,0,0,56623104), (13,13,1.27,0.06)),
    "a_rows": ((128,32,0,0), (96,12,16,110592), (24,17,9.33,7.41)),
}
for family,(shipped,candidate,expected) in rules.items():
    group=[r for r in rows if r["form"]==family]
    assert len(group)==440
    ratios=[]
    regrets=[0.0,0.0]
    for r in group[2::3]:
        m,n,k=(int(r[key]) for key in ("rows","cols","k"))
        u,p=(float(r[key]) for key in ("unpacked_s","packed_s"))
        assert all(math.isfinite(t) and t>0 for t in (u,p))
        choices=[m>=mr and n>=nr and k>=kr and m*n*k>=volume
                 for mr,nr,kr,volume in (shipped,candidate)]
        times=[p if pack else u for pack in choices]
        for i,t in enumerate(times):regrets[i]+=math.log(t/min(u,p))
        if choices[0]!=choices[1]:ratios.append(times[1]/times[0])
    assert (len(ratios),sum(v<1 for v in ratios),*(round(v,2) for v in regrets))==expected
    print(f"{family}: {len(ratios)} changed decisions, geometric mean time ratio "
          f"{statistics.geometric_mean(ratios):.4f}, largest time ratio {max(ratios):.4f}")

with file.open() as f:
    group=[r for r in csv.DictReader((s for s in f if not s.startswith("#")),delimiter="\t")
           if r["form"]=="a_rows"]
for heldout,changed in ((False,10),(True,3)):
    ratios=[]
    for index,r in enumerate(group,1):
        if (index % 3 == 0) != heldout: continue
        m,n=int(r["rows"]),int(r["cols"])
        if m>=128 and 24<=n<32:
            ratios.append(float(r["packed_s"])/float(r["unpacked_s"]))
    assert len(ratios)==changed and max(ratios)<1
