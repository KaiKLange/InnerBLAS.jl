# For each record of bench/sweep_defaults.jl: for each kernel and type, the
# candidate with the least geometric mean of its time divided by that of the
# default, that mean over all cases and over the cases in the caches, and its
# worst ratio.
#
# Usage: python3 sweepsum.py sweep/<record>.toml...
import tomllib, sys, collections, statistics as st
recs = [tomllib.load(open(f, "rb")) for f in sys.argv[1:]]
for rec in recs:
    print("record", rec.get("cpu"), "disturbed", rec.get("disturbed"))
    t = collections.defaultdict(dict)   # (kernel, eltype) -> {(level,n,offset): {cand: time}}
    default = {}
    for r in rec["rows"]:
        key = (r["kernel"], r["eltype"])
        case = (r["level"], r["n"], r["offset"])
        cand = (r["bytes"], r["U"])
        t[key].setdefault(case, {})[cand] = r["seconds_min"]
        if r["default"]: default[key] = cand
    for key in sorted(t):
        d = default[key]
        cands = {c for case in t[key].values() for c in case}
        res = []
        for c in cands:
            ratios = [v[c] / v[d] for v in t[key].values() if c in v and d in v]
            big = [v[c] / v[d] for (lvl, n, o), v in t[key].items() if lvl != "short" and c in v and d in v]
            res.append((st.geometric_mean(ratios), max(ratios), st.geometric_mean(big) if big else 1, c))
        res.sort()
        g, w, gb, c = res[0]
        print(f"  {key[0]:7s} {key[1]:10s} default {d[0]:3d}B U={d[1]}  best {c[0]:3d}B U={c[1]}: geo {g:.3f} (caches {gb:.3f}) worst {w:.2f}")
