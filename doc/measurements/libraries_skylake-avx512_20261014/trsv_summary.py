# The time of trsv! and trmv! divided by that of OpenBLAS and of MKL, from
# trsv_openblas.txt and trsv_mkl.txt: geometric mean, minimum and maximum by
# kernel, element type, form (op(A) = A or transposed) and order range.
#
# Usage: python3 trsv_summary.py <directory>
import sys, math, collections
g = collections.defaultdict(list)
for lib in ("openblas", "mkl"):
    for line in open(f"{sys.argv[1]}/trsv_{lib}.txt"):
        if line.startswith("#"): continue
        k, T, uplo, trans, n, ti, tl = line.split()
        n = int(n)
        form = "N" if trans == "N" else "T/C"
        size = "16–256" if n <= 256 else "1024–4096"
        g[(k, T, form, size, lib)].append(float(ti) / float(tl))
print("| kernel | type | form | orders | library | cases | geometric mean | minimum | maximum |")
print("|---|---|---|---|---|---:|---:|---:|---:|")
for key, v in sorted(g.items()):
    gm = math.exp(sum(map(math.log, v)) / len(v))
    print("| " + " | ".join(key) + f" | {len(v)} | {gm:.2f} | {min(v):.2f} | {max(v):.2f} |")
