# The time of InnerBLAS divided by that of OpenBLAS and of MKL for each level 1
# kernel and element type of level1_compare.jl, at its five lengths: 32 (16
# complex) elements, then operands that fit L1, L2 and L3, and memory.
#
# Usage: python3 level1_summary.py <directory of level1_*.txt>
import sys, collections
def load(lib):
    t = {}
    for line in open(f"{sys.argv[1]}/level1_{lib}.txt"):
        p = line.split()
        if len(p) < 5 or p[0].startswith("backend"): continue
        t[(p[0], p[1], int(p[2]))] = float(p[3])
    return t
ib, ob, mk = load("innerblas"), load("openblas"), load("mkl")
levels = ("short", "L1", "L2", "L3", "memory")
rows = collections.defaultdict(dict)
for (k, T, n), v in ib.items():
    rows[(k, T)][n] = (v / ob[(k, T, n)], v / mk[(k, T, n)])
print("| kernel | type | " + " | ".join(levels) + " |")
print("|---|---|" + "---|" * len(levels))
for (k, T), d in rows.items():
    cells = [f"{o:.2f} / {m:.2f}" for n, (o, m) in sorted(d.items())]
    print(f"| {k} | {T} | " + " | ".join(cells) + " |")
