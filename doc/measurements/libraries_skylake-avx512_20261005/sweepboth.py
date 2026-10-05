# The candidates of bench/sweep_defaults.jl that are faster than the default
# on two records, here AVX-512 and AVX2 code: a geometric mean of at most 0.97
# of the default's time on both and no case over 1.10.
#
# Usage: python3 sweepboth.py sweep/<AVX-512 record>.toml sweep/<AVX2 record>.toml
import tomllib, sys, collections, statistics as st
def load(f):
    rec = tomllib.load(open(f, "rb"))
    t = collections.defaultdict(dict); default = {}
    for r in rec["rows"]:
        key = (r["kernel"], r["eltype"]); case = (r["level"], r["n"], r["offset"])
        t[key].setdefault(case, {})[(r["bytes"], r["U"])] = r["seconds_min"]
        if r["default"]: default[key] = (r["bytes"], r["U"])
    return t, default
(a, da), (b, db) = load(sys.argv[1]), load(sys.argv[2])
def stats(t, key, c, d):
    rs = [v[c] / v[d] for v in t[key].values() if c in v and d in v]
    return st.geometric_mean(rs), max(rs)
print("kernel  type       default     candidate   AVX-512 geo/worst   AVX2 geo/worst")
for key in sorted(a):
    d = da[key]
    cands = {c for v in a[key].values() for c in v}
    rows = []
    for c in cands:
        if c == d: continue
        ga, wa = stats(a, key, c, d); gb, wb = stats(b, key, c, d)
        if ga <= 0.97 and gb <= 0.97 and wa <= 1.10 and wb <= 1.10:
            rows.append((max(ga, gb), c, ga, wa, gb, wb))
    for r in sorted(rows)[:2]:
        _, c, ga, wa, gb, wb = r
        print(f"{key[0]:7s} {key[1]:10s} {d[0]:3d}B U={d[1]}  {c[0]:3d}B U={c[1]}   {ga:.3f} / {wa:.2f}       {gb:.3f} / {wb:.2f}")
