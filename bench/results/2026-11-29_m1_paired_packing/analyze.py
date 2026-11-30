"""Verify both M1 records and print the paired comparisons as CSV."""
import csv
from datetime import datetime, timezone
import gzip
import hashlib
from pathlib import Path
import statistics
import sys
import tomllib

root = Path(__file__).resolve().parent
bench = next(p for p in root.parents if (p / "study_statistics.py").is_file())
sys.path.insert(0, str(bench))
from study_statistics import ratio_interval

source = "7133282dc87f0eb6335fb43551d2426b82e754ba"
script_digest = hashlib.sha256((root / "packing_pairs.jl").read_bytes()).hexdigest()
with (root / "power.csv").open() as f:
    power = list(csv.DictReader(f))
assert {s["seed"] for s in power} == {"2003", "2027"}
assert all(s["ac"] == s["low_power_mode_off"] == "1" for s in power)

def geomean(a, b):
    return statistics.geometric_mean(y / x for x, y in zip(a, b))

writer = csv.writer(sys.stdout, lineterminator="\n")
writer.writerow(("input_seed", "layout", "order", "portable_us", "candidate_us", "ratio",
                 "ci95_low", "ci95_high", "ab_ratio", "ba_ratio", "first_half", "second_half",
                 "direction", "calibration_drift"))
for seed, order_seed in ((2003, 2011), (2027, 2029)):
    d = tomllib.loads(gzip.decompress((root / f"{seed}.toml.gz").read_bytes()).decode())
    times = [datetime.fromisoformat(s["utc"]) for s in power if s["seed"] == str(seed)]
    assert len(times) >= 3 and all(0 < (b-a).total_seconds() < 8 for a,b in zip(times, times[1:]))
    assert d["innerblas_commit"] == source and not d["innerblas_dirty"] and not d["source_changed"]
    assert times[0] < datetime.fromisoformat(d["date"]).replace(tzinfo=timezone.utc) < times[-1]
    assert d["julia"] == "1.13.0" and d["manifest_hash"] == "aca6e7e8ad16ad0adab7198bd8059e3dd9effdd8f07fa8939ed4569053465cb0"
    assert d["experiment_sha256"] == script_digest and d["complete"] and d["prewarmed"]
    assert d["cpu"] == d["image_target"] == "apple-m1" and d["image_threads"] == 1
    assert (d["settings"]["threads"], d["callers"], d["backend_threads"]) == (2, 2, 1)
    assert (d["input_seed"], d["order_seed"]) == (seed, order_seed)
    assert (d["blocks"], d["rounds"], d["warm_allocation_bytes"]) == (30, 20, 0)
    before, after = d["calibration_before"], d["calibration_after"]
    assert before["calibration_complete"] and after["calibration_complete"]
    assert before["levels"] and before["levels"] == after["levels"]
    readings = []
    for typ, rates in before["fma"].items():
        other = after["fma"][typ]
        readings.append((rates["peak_gflops"], other["peak_gflops"]))
        for callers, rate in rates["peak_gflops_per_caller"].items():
            readings.append((rate, other["peak_gflops_per_caller"][callers]))
    for count, levels in before["level_bandwidth"].items():
        for level in (before["levels"][-1]["name"], "memory"):
            for name, rate in levels[level].items():
                readings.append((rate, after["level_bandwidth"][count][level][name]))
    drift = max(abs(a-b)/max(abs(a), abs(b)) if a != b else 0.0 for a,b in readings)
    assert abs(drift - d["calibration_drift"]) < 1e-12
    assert d["disturbed"] == (drift > 0.05)
    rows = d["rows"]
    assert len(rows) == 240
    for layout in ("dense", "padded"):
        for n in (127, 128):
            pairs = [r for r in rows if r["layout"] == layout and r["n"] == n]
            assert len(pairs) == 60
            a, b, orders = [], [], []
            for block in range(1, 31):
                arm = [r for r in pairs if r["block"] == block]
                assert [r["position"] for r in arm] == [1, 2]
                order = arm[0]["order"]
                assert order == arm[1]["order"] and order in ("AB", "BA")
                assert [r["variant"] for r in arm] == (
                    ["portable-fast", "columns192"] if order == "AB" else ["columns192", "portable-fast"])
                for r in arm:
                    assert (r["m"],r["k"],r["transA"],r["transB"]) == (n,n,"N","N")
                    assert r["a_strides"] == r["b_strides"] == [1, n + (3 if layout == "padded" else 0)]
                    assert (r["kernel"], r["eltype"], r["alpha"], r["beta"]) == ("gemm!", "Float32", "1.0", "0.5")
                    assert r["checked_callers"] == 2
                    assert r["seconds_slowest_median"] >= r["seconds_slowest_min"] > 10 * d["t_min"]
                baseline, candidate = arm if order == "AB" else reversed(arm)
                a.append(baseline["seconds_slowest_median"])
                b.append(candidate["seconds_slowest_median"])
                orders.append(order)
            assert orders.count("AB") == orders.count("BA") == 15
            summary = ratio_interval(a, b)
            by_order = [statistics.geometric_mean(y/x for x,y,o in zip(a,b,orders) if o == group)
                        for group in ("AB", "BA")]
            metrics = [1e6 * statistics.median(a), 1e6 * statistics.median(b), summary["ratio"],
                       summary["ci95_low"], summary["ci95_high"], *by_order,
                       geomean(a[:15],b[:15]), geomean(a[15:],b[15:])]
            writer.writerow([seed, layout, n, *(f"{v:.6f}" for v in metrics),
                             summary["direction"], f'{d["calibration_drift"]:.6f}'])
