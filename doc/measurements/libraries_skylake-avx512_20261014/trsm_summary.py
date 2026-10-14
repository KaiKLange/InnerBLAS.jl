# The time of trsm! with a workspace divided by that of OpenBLAS and of MKL,
# from trsm_openblas.txt and trsm_mkl.txt: geometric mean, minimum and
# maximum by element type, side and shape (squares up to 128, squares from
# 256, and the panels of blocked factorizations).
#
# Usage: python3 trsm_summary.py <directory>
import sys, math, collections
g = collections.defaultdict(list)
for lib in ("openblas", "mkl"):
    for line in open(f"{sys.argv[1]}/trsm_{lib}.txt"):
        if line.startswith("#"): continue
        T, side, uplo, trans, m, n, ti, tw, tl = line.split()
        m, n = int(m), int(n)
        shape = ("squares ≤ 128" if m <= 128 else "squares ≥ 256") if m == n else "panels"
        g[(T, side, shape, lib)].append(float(tw) / float(tl))
print("| type | side | shape | library | cases | geometric mean | minimum | maximum |")
print("|---|---|---|---|---:|---:|---:|---:|")
for k, v in sorted(g.items()):
    gm = math.exp(sum(map(math.log, v)) / len(v))
    print("| " + " | ".join(k) + f" | {len(v)} | {gm:.2f} | {min(v):.2f} | {max(v):.2f} |")
