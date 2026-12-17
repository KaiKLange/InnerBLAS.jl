"""Summarize qualified paired medians. One observation per input and session."""
from collections import defaultdict
from statistics import median
import csv
import sys

groups = defaultdict(list)
for r in csv.DictReader(sys.stdin):
    if r["qualified"] != "1":
        continue
    k, comp = r["kind"], r["comparison"]
    s = r["case"].split("/")
    def add(label):
        groups[k, label, comp].append((float(r["median"]), float(r["high"])))
    if k == "symv":
        n,p,u,b = s
        n = int(n)
        if comp == "repeat/fused":
            add("control")
        if n > 32 and comp in ("fast/rows","fast/end16"):
            add("above32 c"+r["callers"])
            if n <= (64 if u == "U" else 80):
                add("changed")
        if n in (31,32,33,48) and comp in ("fused/rows","fast/rows"):
            add(u+str(n))
    elif k == "study":
        t,f,side,n,w,d = s
        n,w = int(n),int(w)
        if comp == "repeat/direct":
            add("control")
        elif n*n*w < 262144 and n >= 16:
            if d == "1" and w >= 2*n:
                add("dense "+str(w//n))
            elif d != "1" and 2*w >= n:
                add("step "+d)
            elif int(r["bytes"]) == 0:
                add("direct")
    elif k == "triangle":
        f,t,n,u,op,step = s
        n = int(n)
        if comp == "repeat/current":
            add("control")
        elif comp == "current/previous":
            if f == "trsv!" and 87 <= n < 95:
                add("solve")
                add("solve "+t)
            if f == "trmv!" and ((t=="Float32" and 256<=n<511) or (t=="Float64" and 143<=n<193)):
                add("multiply "+t)
        elif comp == "copy/current" and f == "trmv!" and t.startswith("Complex"):
            add("force "+t)
    else:
        f,t,n,u,save = s
        if comp == "repeat/two":
            add("control")
        elif comp == "single/repeat":
            add("duplicate baseline")
        else:
            add("all")
            add(f+" "+t)
            add("tape "+save)
            add("order "+str(n))
for group, values in sorted(groups.items()):
    med, hi = zip(*values)
    print(*group, len(med), sum(x<1 for x in med), sum(x<1 for x in hi),
          *(round(x,3) for x in (min(med),median(med),max(med))))
