#!/usr/bin/env python3
# The ratios of the times of two variants in data files of `trmm_check.jl` or
# `trmm_fit.jl`:
#     python3 trmm_check_ratio.py NUM DEN FILE... [--filter REGEX]
# For each case and number of callers it prints the time of the variant NUM
# over that of DEN in each process (the least over the passes of the column
# `slowest`), the ratio of the least times over the processes, and the least
# time of DEN. REGEX keeps the cases whose "TYPE FLAGS MxN" contains a match.
import csv, re, sys, collections
args = sys.argv[1:]
flt = None
if "--filter" in args:
    i = args.index("--filter"); flt = re.compile(args[i + 1]); del args[i:i + 2]
num, den, files = args[0], args[1], args[2:]
t = collections.defaultdict(lambda: float("inf"))
procs = set()
for f in files:
    for r in csv.DictReader(open(f)):
        key = (r["type"], r["flags"], int(r["m"]), int(r["n"]), int(r["callers"]))
        if flt and not flt.search("%s %s %sx%s" % (r["type"], r["flags"], r["m"], r["n"])):
            continue
        p = (r["label"], r["process"])
        procs.add(p)
        k = (key, r["variant"], p)
        t[k] = min(t[k], float(r["slowest"]))
keys = sorted({k for (k, v, p) in t})
procs = sorted(procs)
print("# %s / %s ; processes %s" % (num, den, procs))
lo, hi = collections.defaultdict(lambda: 9.0), collections.defaultdict(lambda: 0.0)
for k in keys:
    rs = []
    ln, ld = float("inf"), float("inf")
    for p in procs:
        a, b = t.get((k, num, p)), t.get((k, den, p))
        if a is None or b is None:
            continue
        rs.append(a / b); ln = min(ln, a); ld = min(ld, b)
    if not rs:
        continue
    least = ln / ld
    print("%-10s %s %5dx%-5d callers %2d: %s | least %.3f | den %.4g ms" % (k[0], k[1], k[2], k[3], k[4], " ".join("%.3f" % r for r in rs), least, ld * 1e3))
