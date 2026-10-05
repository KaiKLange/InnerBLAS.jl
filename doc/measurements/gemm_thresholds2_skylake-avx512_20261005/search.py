# Search of the thresholds of BySize on validate.tsv: for each form, every
# combination of the grid's values of rows, columns and k (and 0), and of a
# minimum work in multiply-adds, scored by the mean, over the cases of every
# type, of the time of the chosen driver divided by that of the faster one.
# For `both`, the columns are a multiple of the rows of a micro-panel of the
# type (`R W`: 8, 16, 4 and 8 for Float64, Float32, ComplexF64, ComplexF32).
#
# Usage: python3 search.py validate.tsv
import sys, itertools, collections

MR = {"Float64": 8, "Float32": 16, "ComplexF64": 4, "ComplexF32": 8}
rows = collections.defaultdict(list)
for line in open(sys.argv[1]):
    T, flags, m, n, k, tu, tp = line.split("\t")[:7]
    m, n, k, tu, tp = int(m), int(n), int(k), float(tu), float(tp)
    form = "a_columns" if flags[0] == "N" else "a_rows" if flags[1] == "N" else "both"
    r, c = (n, m) if form == "both" else (m, n)
    rows[form].append((T, r, c, k, tu, tp))

def score(cases, t, colmul):
    tr, tc, tk, tw = t
    worst, total = 0.0, 0.0
    for (T, r, c, k, tu, tp) in cases:
        cmin = tc * MR[T] if colmul else tc
        pack = r >= tr and c >= cmin and k >= tk and r * c * k >= tw
        x = (tp if pack else tu) / min(tu, tp)
        total += x
        worst = max(worst, x)
    return total / len(cases), worst

for form, cases in rows.items():
    R = sorted({0} | {c[1] for c in cases})
    C = sorted({0} | {c[2] for c in cases})
    K = sorted({0} | {c[3] for c in cases})
    Wk = (0, 16**3, 32**3, 64**3, 128**3)
    colmul = form == "both"
    Cs = (0, 1, 2) if colmul else C
    best = min(((score(cases, t, colmul), t) for t in itertools.product(R, Cs, K, Wk)),
               key=lambda x: x[0][0])
    print(form, "cases", len(cases), "best", best[1], "(cols × R W)" if colmul else "",
          "mean %.3f worst %.2f" % best[0])
    for T in MR:
        sub = [c for c in cases if c[0] == T]
        if sub:
            print("   ", T, "mean %.3f worst %.2f" % score(sub, best[1], colmul))

# The thresholds of `pack_thresholds` before this record, on the same cases.
CURRENT = {"a_columns": ((64, 16, 16, 64**3), False), "a_rows": ((16, 4, 8, 0), False),
           "both": ((32, 1, 2, 0), True)}
for form, (t, colmul) in CURRENT.items():
    cases = rows[form]
    print("previous", form, t, "mean %.3f worst %.2f" % score(cases, t, colmul))
    for T in MR:
        sub = [c for c in cases if c[0] == T]
        print("   ", T, "mean %.3f worst %.2f" % score(sub, t, colmul))
