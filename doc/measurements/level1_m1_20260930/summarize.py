"""Summarize recorded CSV timings without executing kernels."""
import csv
import pathlib
import statistics
import sys

root = pathlib.Path(__file__).parent
for name in sys.argv[1:] or ["baseline", "sweep", "streaming"]:
    path = root / (name + ".csv")
    if not path.exists():
        continue
    groups = {}
    with path.open() as f:
        for r in csv.DictReader(f):
            key = (r["type"], r["kernel"], int(r["n"]), int(r["stride"]), r["scalar"])
            groups.setdefault(key, {}).setdefault(r["variant"], []).append(float(r["min_ns"]))
    print("\n" + name)
    for key, variants in sorted(groups.items()):
        if "default" not in variants:
            continue
        vals = {v: statistics.median(ts) for v, ts in variants.items()}
        base = vals["default"]
        if name == "baseline":
            if key[2] not in (32,4096,65536,1048576) or key[3] != 1 or key[4] != "real":
                continue
            if "openblas" in vals and base > 0:
                print(*key, "default_ns", round(base,2), "blas_ns", round(vals["openblas"],2), "blas/default", round(vals["openblas"]/base,3))
        else:
            winner = min(vals, key=vals.get)
            print(*key,"default_ns",round(base,2),"best",winner,round(vals[winner],2),"speedup",round(base/vals[winner],3),
                  "all", " ".join(f"{v}:{t:.1f}" for v,t in vals.items()))
