"""Verify image identity, calibration, checked grids and paired effects."""
from hashlib import sha256
from itertools import product
from math import isfinite
from pathlib import Path
from statistics import median
import csv
import sys

here = Path(sys.argv[2]).resolve()
sys.path.insert(0, str(Path("bench/results/2026-12-02_m1_symv_second_image").resolve()))
from run import qualification

TYPES = ("Float32", "Float64", "ComplexF32", "ComplexF64")
ARMS = {"study": ("direct", "reuse", "growth", "repeat"),
        "symv": ("fast", "rows", "end16", "fused", "repeat"),
        "triangle": ("previous", "current", "copy", "repeat"),
        "pull": ("two", "single", "repeat")}
PAIRS = {"study": [(1,0),(2,0),(3,0)], "symv": [(0,1),(0,2),(3,0),(3,1),(4,3)],
         "triangle": [(1,0),(2,1),(3,1)], "pull": [(1,0),(2,0),(1,2)]}


def expected(kind):
    if kind == "symv":
        return {f"{n}/{p}/{u}/{b}" for n,p,u,b in
                product(range(29,81),("false","true"),"UL",("0.0","-0.3"))}
    if kind == "study":
        return {f"{t}/{f}/{s}/{k}/{w}/{d}" for t,f,s,k,d in
                product(TYPES, ("symm!", "hemm!"), "LR", (12,16,20,24,32,48,64), (1,2,3))
                if f == "symm!" or t.startswith("Complex")
                for w in (max(2,k//8),k//4,3*k//8,k//2,3*k//4,k,5*k//4,2*k,3*k)}
    if kind == "pull":
        return {f"{f}/{t}/{n}/{u}/{save}" for f,t,n,u,save in
                product(("syr!","her!","syr2!","her2!"),("Float64","ComplexF64"),
                        (1,4,8,16,24,31,32,33,48,64,65,80,96,128,192,256,384,512),
                        "LU",("false","true")) if t == "ComplexF64" or f.startswith("syr")}
    orders = {"Float32": (240,255,256,257,271,288,319,320,383,384,447,448,510,511),
              "Float64": (127,128,142,143,144,145,151,159,160,175,176,191,192,193)}
    return {f"{f}/{t}/{n}/{u}/{op}/{s}" for f,t,u,s in
            product(("trsv!","trmv!"),TYPES,"LU",(2,-2,3,-3))
            for op in ("TC" if t.startswith("Complex") else "T")
            for n in ((79,*range(85,97)) if f == "trsv!" else
                      orders.get(t,(63,95,127,143,159,192,193,256,321,511)))}


def verify(folder):
    paths = sorted(folder.glob("*.toml.gz"))
    assert paths
    images = set()
    accepted = set()
    for path in paths:
        data, (ok, drift, pairs, power) = qualification(path)
        kind, count, seed, attempt = path.name.removesuffix(".toml.gz").split("-")
        if ok:
            assert (kind,count) not in accepted
            accepted.add((kind,count))
        assert data["callers"] == int(count) and data["seed"] == int(seed)
        assert data["target"] == data["image"] == "apple-m1"
        assert data["revision"] == "2ad468fab2e888b271c10a78c9a79c645bc05309" and data["julia"] == "1.13.0"
        for key,name in (("common","study"),("script",kind)):
            assert data[key] == sha256((here/(name+".jl")).read_bytes()).hexdigest()
        images.add(data["digest"])
        assert len(images) == 1 and len(data["digest"]) == 64
        settings = data["settings"]
        assert settings["threads"] == int(count) and settings["julia_image_threads"] == "1"
        assert settings["cpu_target"] == "native" and settings["opt_level"] == 2
        cases = expected(kind)
        rows = data["rows"]
        assert len(rows) == len(cases) and {r["case"] for r in rows} == cases
        print(path.name, ok, round(drift,5), pairs, power, len(rows),
              max(r["ratio"] for r in rows), file=sys.stderr)
        floor = 1e9 * max(c["t_min"] for c in data["before"] + data["after"])
        for row in rows:
            if kind == "pull":
                assert 0 < row["bytes"][1] < row["bytes"][0]
            if kind == "study":
                t,f,side,n,w,step = row["case"].split("/")
                n,w,step = int(n),int(w),int(step)
                square = (16 if side == "L" else {"ComplexF32":48,"Float32":24}.get(t,16))
                selected = (n*n*w >= 262144 or
                            (step == 1 and n == w and n >= square) or
                            (n >= 16 and (w >= 2*n if step == 1 else 2*w >= n)))
                assert (row["bytes"] > 0) == selected
            times = row["times"]
            assert 0 <= row["ratio"] <= 1 and len(times) == len(ARMS[kind])
            for j, arm in enumerate(times):
                reps = 1 if kind == "study" and j == 2 else row["reps"]
                assert len(arm) == (12 if kind == "study" else 10)
                assert all(isfinite(t) and t*reps >= floor for t in arm)
            for a,b in PAIRS[kind]:
                ratios = sorted(x/y for x,y in zip(times[a],times[b],strict=True))
                yield (kind,count,seed,attempt,int(ok),row["case"],ARMS[kind][a]+"/"+ARMS[kind][b],
                       median(times[a]),median(times[b]),median(ratios),ratios[1],ratios[-2],
                       row.get("bytes",""))
    assert accepted == {("symv","1"),("symv","2"),("triangle","1"),("study","1"),("pull","1")}
    print("image", *images, file=sys.stderr)


if __name__ == "__main__":
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow(("kind","callers","seed","attempt","qualified","case","comparison",
                  "ns","base_ns","median","low","high","bytes"))
    out.writerows(verify(Path(sys.argv[1])))
