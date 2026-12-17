"""Check the independent inputs without qualifying low-power timings."""
from collections import defaultdict
from hashlib import sha256
from pathlib import Path
from statistics import median
import tomllib
from itertools import product
from math import isfinite
import gzip

TYPES = ("Float32", "Float64", "ComplexF32", "ComplexF64")
ARMS = {"study": ("direct", "reuse", "growth", "repeat"),
        "symv": ("fast", "rows", "end16", "fused", "repeat"),
        "triangle": ("direct", "supplied", "copy", "repeat"),
        "pull": ("two", "single", "repeat")}
# Candidate and baseline indexes in the recorded arm order.
PAIRS = {"study": (1, 0), "symv": (3, 1), "triangle": (2, 1), "pull": (1, 0)}


def expected(kind):
    if kind == "symv":
        return {f"{n}/{p}/{u}/{b}" for n,p,u,b in
                product(range(29,81),("false","true"),"UL",("0.0","-0.3"))}
    if kind == "study":
        return {f"{t}/{f}/{s}/{k}/{w}/{d}" for t,f,s,k,d in
                product(TYPES, ("symm!", "hemm!"), "LR", (12,16,20,24,32,48,64), (1,2))
                if f == "symm!" or t.startswith("Complex")
                for w in (max(2,k//8),k//4,3*k//8,k//2,3*k//4,k,5*k//4,2*k)}
    if kind == "pull":
        return {f"{t}/{n}/{u}/{h}/{s}" for t,n,u,h,s in
                product(TYPES,(4,8,16,24,31,32,33,48,64,65,80,96,128,192,256,384,512),
                        "LU",("false","true"),(1,2)) if h == "false" or t.startswith("Complex")}
    orders = {"Float32": (240,255,256,257,271,288,319,320,383,384,447,448,510,511),
              "Float64": (127,128,142,143,144,145,151,159,160,175,176,191,192,193)}
    return {f"{f}/{t}/{n}/{u}/{op}/{s}" for f,t,u,s in
            product(("trsv!","trmv!"),TYPES,"LU",(2,-2,3,-3))
            for op in ("TC" if t.startswith("Complex") else "T")
            for n in ((79,*range(85,97)) if f == "trsv!" else
                      orders.get(t,(63,95,127,143,159,192,193,256,321,511)))}




here = Path(__file__).resolve().parent
groups = defaultdict(list)
names = {"symv-1-72133", "symv-2-72407", "study-1-72319", "triangle-1-73373", "pull-1-73729"}
for name in sorted(names):
    path = here / "raw" / (name + ".toml.gz")
    d = tomllib.loads(gzip.decompress(path.read_bytes()).decode())
    k, count, seed = name.split("-")
    assert d["revision"] == "c26a27ac966d5e13563015e1420cf19215d922f1"
    assert d["julia"] == "1.13.0" and d["image"] == "apple-m1"
    assert d["callers"] == int(count) and d["seed"] == int(seed)
    for key, script in (("common","study"), ("script",k)):
        assert d[key] == sha256((here/(script+".jl")).read_bytes()).hexdigest()
    settings = d["settings"]
    assert settings["threads"] == int(count) and settings["julia_image_threads"] == "1"
    assert settings["opt_level"] == 2 and settings["cpu_target"] == "native"
    assert d["digest"] == "876ac3a2f0dfc2b6610e61eb75db24c592d268b67945c18e7f5211c1b0adfb51"
    assert d["before"] == d["after"] == []
    rows = d["rows"]
    assert len(rows) == len(expected(k)) and {r["case"] for r in rows} == expected(k)
    print(path.name,len(rows),max(r["ratio"] for r in rows),d["digest"][:12])
    for r in rows:
        assert 0 <= r["ratio"] <= 1
        times = r["times"]
        assert len(times) == len(ARMS[k]) and r["reps"] > 0
        assert all(len(arm) == (12 if k == "study" else 10) for arm in times)
        assert all(isfinite(t) and t > 0 for arm in times for t in arm)
        fields = r["case"].split("/")
        i, j = PAIRS[k]
        ratio = median(a/b for a, b in zip(times[i], times[j], strict=True))
        if k == "symv":
            n, padded, u, beta = fields
            group = "fused above 32" if int(n) > 32 else "fused through 32"
        elif k == "study":
            t, f, side, n, width, step = fields
            n, width = int(n), int(width)
            assert r["bytes"] > 0
            if n < 16 or n*n*width >= 262144:
                continue
            if step == "1" and width >= 2*n:
                group = "dense double width"
            elif step == "2" and 2*width >= n:
                group = "stepped half width or wider"
            else:
                continue
            groups[group + " (growth)"].append(median(a/b for a,b in zip(times[2],times[0],strict=True)))
        elif k == "triangle":
            f, t, n, u, op, step = fields
            if f == "trsv!" and 87 <= int(n) < 95:
                group = "solve"
            elif f == "trmv!" and t == "Float32" and 256 <= int(n) < 511:
                group = "Float32 multiply"
            elif f == "trmv!" and t == "Float64" and 143 <= int(n) < 193:
                group = "Float64 multiply"
            else:
                continue
        else:
            t, n, u, h, step = fields
            assert 0 < r["bytes"][1] < r["bytes"][0]
            group = "dense double" if t.endswith("64") and step == "1" else "other derivatives"
        groups[group].append(ratio)

for group, vals in sorted(groups.items()):
    print(group, sum(x < 1 for x in vals), "of", len(vals))
