# The time of InnerBLAS divided by that of the faster library, OpenBLAS or MKL,
# for each case of a suite and element type, the faster pass of each backend:
# geometric mean, minimum and maximum by group of shapes and flags, and the 25
# worst cases.
#
# Usage: python3 analyze.py <records dir> <suite> <eltype>
#   e.g. python3 analyze.py records gemm Float64
import tomllib, sys, glob, collections, statistics as st
d = sys.argv[1]; suite = sys.argv[2]; eltype = sys.argv[3]
recs = {}
for f in glob.glob(f"{d}/{suite}_*.toml"):
    r = tomllib.load(open(f, "rb"))
    if r["eltypes"] != [eltype]: continue
    recs.setdefault(r["backend"], []).append(r)
def key(row):
    return (row["kernel"], row.get("transA",""), row.get("transB",""), row.get("uplo",""), row.get("trans",""), row["m"], row["n"], row["k"], row["beta"])
# The faster of the passes of each backend.
t = {}
for b, rs in recs.items():
    t[b] = {}
    for r in rs:
        for x in r["rows"]:
            k = key(x)
            if k not in t[b] or x["seconds_min"] < t[b][k]["seconds_min"]:
                t[b][k] = x
print({b: [(r.get("pass"), r.get("disturbed"), r.get("failures"), round(r.get("calibration_drift",0),3)) for r in rs] for b,rs in recs.items()})
rows = []
for k, x in t["innerblas"].items():
    lib = min(t[b][k]["seconds_min"] for b in t if b != "innerblas")
    which = min((t[b][k]["seconds_min"], b) for b in t if b != "innerblas")[1]
    rows.append((k, x["seconds_min"], lib, x["seconds_min"]/lib, which, x.get("check_flag")))
def shape(k):
    kern, ta, tb, up, tr, m, n, kk, beta = k
    if suite.startswith("gemm"):
        if m == n == kk: return ("square", "small" if m <= 64 else "mid" if m <= 512 else "large")
        if m == n: return ("s×s×L" if kk > m else "L×L×s",)
        return ("L×s×s",)
    else:
        if n == kk: return ("square", "small" if n <= 64 else "mid" if n <= 512 else "large")
        return ("s, k=L",) if kk > n else ("n=L, k=s",)
g = collections.defaultdict(list)
for r in rows:
    k = r[0]
    form = ta_tb = (k[1]+k[2]) if suite=="gemm" else (k[0][:4]+" "+k[4])
    g[(form,)+shape(k)].append(r[3])
print("ratio = InnerBLAS time / best library time (geomean, max, share > 1.1)")
for gk in sorted(g):
    v = g[gk]
    gm = st.geometric_mean(v)
    print(f"{' '.join(map(str,gk)):28s} n={len(v):4d} geo {gm:5.2f} min {min(v):5.2f} max {max(v):6.2f} >1.1: {sum(x>1.1 for x in v)}")
print("worst 25:")
for r in sorted(rows, key=lambda r: -r[3])[:25]:
    print(r[0], f"ib {r[1]*1e9:.0f} ns lib {r[2]*1e9:.0f} ns ({r[4]}) ratio {r[3]:.2f}")
