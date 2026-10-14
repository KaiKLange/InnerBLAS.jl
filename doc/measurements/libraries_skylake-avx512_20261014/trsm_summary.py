# The time of trsm! with a workspace divided by that of OpenBLAS, of MKL and
# of the faster of the two in each case (`faster`), from trsm_openblas.txt
# and trsm_mkl.txt: geometric mean, minimum and
# maximum by element type, side and shape (squares up to 128, squares from
# 256, and the panels of blocked factorizations).
#
# Usage: python3 trsm_summary.py <directory>
import sys, math, collections
g = collections.defaultdict(list)
cases = collections.defaultdict(dict)
for lib in ("openblas", "mkl"):
    for line in open(f"{sys.argv[1]}/trsm_{lib}.txt"):
        if line.startswith("#"): continue
        T, side, uplo, trans, m, n, ti, tw, tl = line.split()
        m, n = int(m), int(n)
        shape = ("squares ≤ 128" if m <= 128 else "squares ≥ 256") if m == n else "panels"
        g[(T, side, shape, lib)].append(float(tw) / float(tl))
        cases[(T, side, uplo, trans, m, n)][lib] = (shape, float(tw), float(tl))
for (T, side, *_), d in cases.items():
    if len(d) == 2:
        shape = d["openblas"][0]
        g[(T, side, shape, "faster")].append(min(v[1] for v in d.values()) / min(v[2] for v in d.values()))
print("| type | side | shape | library | cases | geometric mean | minimum | maximum |")
print("|---|---|---|---|---:|---:|---:|---:|")
for k, v in sorted(g.items()):
    gm = math.exp(sum(map(math.log, v)) / len(v))
    print("| " + " | ".join(k) + f" | {len(v)} | {gm:.2f} | {min(v):.2f} | {max(v):.2f} |")
