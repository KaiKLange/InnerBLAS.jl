"""Validate the measurements and summarize within-pass ratios, keeping both controls."""
import csv
from hashlib import sha256
from itertools import product
from math import isfinite
from pathlib import Path
from statistics import median
import sys

here = Path(__file__).resolve().parent
sys.path.insert(0, str(Path.cwd() / "bench/results/2026-12-02_m1_symv_second_image"))
from run import qualification


def digest(name):
    return sha256((here / name).read_bytes()).hexdigest()


def expected_cases(vector):
    if vector:
        orders = [*range(29, 36), 39, 40, 47, 48, 49, 55, 63, 64, 65, 71,
                  79, 80, 81, 95, 96, 97, 111, 112]
        return {f"{n}/{pad}/{u}/{beta}" for n, pad, u, beta in
                product(orders, ("false", "true"), "UL", ("0.0", "-0.3"))}
    types = ("Float32", "Float64", "ComplexF32", "ComplexF64")
    return {f"{t}/{f}/{side}/{k}/{w}/{step}"
            for t, f, side, k, step in product(types, ("symm!", "hemm!"), "LR",
                                               (16, 32, 48, 64, 96), (1, 2))
            if f == "symm!" or t.startswith("Complex")
            for w in (k//8, k//2, k, k*2)}


def summarize(folder):
    seen = set()
    paths = sorted(folder.glob("*.toml.gz"))
    assert paths, "no measurement records"
    for path in paths:
        d, (passed, drift, pairs, power) = qualification(path)
        kind, callers, seed, attempt = path.name.split("-")
        attempt = attempt.split(".")[0]
        assert kind in ("study", "symv")
        vector = kind == "symv"
        assert d["revision"] == "ce0a51c06c3b0f0f505e42476b7f8e647b214924"
        assert d["common"] == digest("study.jl") and d["script"] == digest(kind + ".jl")
        assert d["callers"] == int(callers) and d["seed"] == int(seed)
        assert d["target"] == "apple-m1" and d["julia"] == "1.13.0"
        rows = d["rows"]
        expected = expected_cases(vector)
        assert len(rows) == len(expected) and {r["case"] for r in rows} == expected
        assert d["settings"]["threads"] == int(callers) and d["settings"]["opt_level"] >= 2
        floor = 1e9 * max(c["t_min"] for c in d["before"] + d["after"])
        print(path.name, passed, drift, pairs, power, max(r["ratio"] for r in rows),
              d["image"], file=sys.stderr)
        for row in rows:
            times = row["times"]
            assert 0 <= row["ratio"] <= 1
            assert len(times) == (5 if vector else 4)
            for i, arm in enumerate(times):
                reps = 1 if not vector and i == 2 else row["reps"]
                assert len(arm) == (10 if vector else 12)
                assert all(isfinite(t) and t * reps >= floor for t in arm)
            assert power
            key = kind, callers, seed, attempt, int(passed), row["case"]
            assert key not in seen
            seen.add(key)
            comparisons = [(3,0),(3,1),(3,2),(4,3)] if vector else [(1,0),(2,0),(3,0)]
            for i,j in comparisons:
                arms = ("fast","rows","end16","fused","repeat") if vector else (
                    "direct","reuse","growth","repeat")
                ratios = sorted(x/y for x,y in zip(times[i], times[j], strict=True))
                yield (*key, arms[i]+"/"+arms[j], median(times[i]), median(times[j]),
                       median(ratios), ratios[1], ratios[-2], row.get("bytes",0))


if __name__ == "__main__":
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow(("kind","callers","seed","attempt","qualified","case","comparison","ns","base_ns","median",
                  "low","high","growth_bytes"))
    out.writerows(summarize(Path(sys.argv[1])))
