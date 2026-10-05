# For the full gemm or syrk suite: the time of InnerBLAS after the changes
# divided by its time before, and its ratio to the faster library before and
# after, by group of shapes.
#
# Usage: python3 beforeafter.py records_before records <suite> <eltype>
# InnerBLAS time after / before per shape group, and the ratio to the best library before and after.
import tomllib, sys, glob, collections, statistics as st
def load(d, suite, eltype):
    t = collections.defaultdict(dict)
    for f in glob.glob(f"{d}/{suite}_*.toml"):
        r = tomllib.load(open(f, "rb"))
        if r["eltypes"] != [eltype]: continue
        for x in r["rows"]:
            k = (x["kernel"], x.get("transA",""), x.get("transB",""), x.get("uplo",""), x.get("trans",""), x["m"], x["n"], x["k"], x["beta"])
            b = r["backend"]
            if k not in t[b] or x["seconds_min"] < t[b][k]: t[b][k] = x["seconds_min"]
    return t
suite, eltype = sys.argv[3], sys.argv[4]
A, B = load(sys.argv[1], suite, eltype), load(sys.argv[2], suite, eltype)
def shape(k):
    kern, ta, tb, up, tr, m, n, kk, beta = k
    if suite == "gemm":
        if m == n == kk: return "square ≤64" if m <= 64 else "square 96–512" if m <= 512 else "square 544–2048"
        if m == n: return "s×s×L" if kk > m else "L×L×s"
        return "L×s×s"
    if n == kk: return "square ≤64" if n <= 64 else "square 96–512" if n <= 512 else "square 544–2048"
    return "n=s, k=L" if kk > n else "n=L, k=s"
g = collections.defaultdict(lambda: ([], [], []))
for k, tb in B["innerblas"].items():
    if k not in A["innerblas"]: continue
    libA = min(A[b][k] for b in A if b != "innerblas"); libB = min(B[b][k] for b in B if b != "innerblas")
    s = g[shape(k)]
    s[0].append(tb / A["innerblas"][k]); s[1].append(A["innerblas"][k] / libA); s[2].append(tb / libB)
print(f"{'shapes':18s} {'cases':>5s} {'after/before':>13s} {'vs best lib before':>19s} {'after':>7s}")
for name in sorted(g):
    a, b, c = g[name]
    print(f"{name:18s} {len(a):5d} {st.geometric_mean(a):13.2f} {st.geometric_mean(b):19.2f} {st.geometric_mean(c):7.2f}   worst {max(b):5.2f} -> {max(c):5.2f}")
