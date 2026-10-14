# The time of InnerBLAS divided by that of OpenBLAS, of MKL and of the faster
# of the two in each case (`faster`), for the cases of the level2 suite with
# matching protocol, batch and cache regime: geometric mean, minimum and
# maximum by kernel and class (latency or cache level).
#
# Usage: python3 level2_summary.py <records dir>
import tomllib, sys, glob, math, collections
recs = {}
for f in glob.glob(f"{sys.argv[1]}/level2_*.toml"):
    r = tomllib.load(open(f, "rb"))
    recs[r["backend"]] = {}
    for x in r["rows"]:
        k = (x["kernel"], x.get("trans", ""), x["m"], x["n"], x.get("offset"), x.get("stride"), x["alpha"], x["beta"])
        recs[r["backend"]][k] = x
g = collections.defaultdict(list)
def matches(x, y):
    return y is not None and (y["protocol_version"], y["batch"], y["cache"], y["policy"]) == \
        (x["protocol_version"], x["batch"], x["cache"], x["policy"])
for k, x in recs["innerblas"].items():
    cls = "latency" if x["class"] == "latency" else x["level"]
    times = {}
    for lib in ("openblas", "mkl"):
        y = recs[lib].get(k)
        if matches(x, y):
            times[lib] = y["seconds_min"]
            g[(x["kernel"], cls, lib)].append(x["seconds_min"] / y["seconds_min"])
    if len(times) == 2:
        g[(x["kernel"], cls, "faster")].append(x["seconds_min"] / min(times.values()))
print("| kernel | class | library | cases | geometric mean | minimum | maximum |")
print("|---|---|---|---:|---:|---:|---:|")
order = {"latency": 0, "L1": 1, "L2": 2, "L3": 3, "memory": 4}
for (kern, cls, lib), v in sorted(g.items(), key=lambda t: (t[0][0], order.get(t[0][1], 9), t[0][2])):
    gm = math.exp(sum(map(math.log, v)) / len(v))
    print(f"| {kern} | {cls} | {lib} | {len(v)} | {gm:.2f} | {min(v):.2f} | {max(v):.2f} |")
