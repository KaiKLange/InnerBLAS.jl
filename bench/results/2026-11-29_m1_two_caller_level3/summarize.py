"""Verify both input seeds and write one paired timing summary per case and process."""
import csv
from datetime import datetime
import gzip
import hashlib
import json
import math
from pathlib import Path
import statistics
import sys
import tomllib

root = Path(__file__).resolve().parent
# Allow the verifier to run from the published report or a working copy.
repo = next(p for p in root.parents if (p / "bench/study_statistics.py").is_file())
sys.path.insert(0, str(repo / "bench"))
from study_statistics import ratio_interval

ORIGINAL_PARENT = "8450a3701bb2c40e5cefc7c0ee5ecef8c92d983c"
ORIGINAL_ORDER_SEEDS = {2039: 2053, 2063: 2069}

def calibration_drift(before, after):
    assert before["calibration_complete"] and after["calibration_complete"]
    assert before["levels"] and before["levels"] == after["levels"]
    pairs = []
    for typ, fma in before["fma"].items():
        other = after["fma"][typ]
        pairs.append((fma["peak_gflops"], other["peak_gflops"]))
        for callers, rate in fma["peak_gflops_per_caller"].items():
            pairs.append((rate, other["peak_gflops_per_caller"][callers]))
    for count, levels in before["level_bandwidth"].items():
        for level in (before["levels"][-1]["name"], "memory"):
            for kind, rate in levels[level].items():
                pairs.append((rate, after["level_bandwidth"][count][level][kind]))
    assert pairs and all(math.isfinite(x) and x >= 0 for pair in pairs for x in pair)
    return max(abs(a-b)/max(a,b) if a != b else 0 for a,b in pairs)

def expected_cases(family):
    if family == "gemm":
        return [("gemm!", t + "N", n) for n in (32,64) for t in ("N","T")]
    sizes = (32,128) if family == "triangular-small" else (256,512)
    return [(op, "LLNN", n) for n in sizes for op in ("trmm!","trsm!")]

def check_session(session, observations, output=None, parent=ORIGINAL_PARENT, order_seeds=None,
                  cases=expected_cases, driver=None):
    output = root if output is None else output
    order_seeds = ORIGINAL_ORDER_SEEDS if order_seeds is None else order_seeds
    driver = root/"level3_pairs.jl" if driver is None else driver
    job = session["job"]
    seed = session["input_seed"]
    family = session["family"]
    data = gzip.decompress((output / (job + ".toml.gz")).read_bytes())
    assert hashlib.sha256(data).hexdigest() == session["sha256"]
    d = tomllib.loads(data.decode())
    assert d["experiment_sha256"] == hashlib.sha256(driver.read_bytes()).hexdigest()
    assert d["innerblas_commit"] == parent
    assert d["complete"] and not d["source_changed"] and not d["innerblas_dirty"]
    assert d["suite"] == "m1-paired-fast-openblas-" + family
    assert d["manifest_hash"] == "aca6e7e8ad16ad0adab7198bd8059e3dd9effdd8f07fa8939ed4569053465cb0"
    assert d["cpu"] == d["image_target"] == "apple-m1" and d["image_threads"] == 1
    assert d["callers"] == d["settings"]["threads"] == 2 and d["backend_threads"] == 1
    assert "openblas" in d["backend_config"].lower() and d["julia"] == "1.13.0"
    assert d["input_seed"] == seed and d["order_seed"] == order_seeds[seed]
    assert session.get("order_seed", order_seeds[seed]) == order_seeds[seed]
    assert d["rounds"] == 12 and d["blocks"] == 30
    drift = calibration_drift(d["calibration_before"],d["calibration_after"])
    assert math.isclose(drift, d["calibration_drift"]) and d["disturbed"] == (drift > 0.05)
    samples = [s for s in observations if s["job"] == job]
    assert all(s["ac"] == s["low_power_mode_off"] == "1" for s in samples)
    times = [datetime.fromisoformat(s["utc"]) for s in samples]
    assert times[0] <= datetime.fromisoformat(session["started"]) < datetime.fromisoformat(session["finished"]) <= times[-1]
    assert len(times) >= 3 and all(0 < (b-a).total_seconds() < 8 for a,b in zip(times,times[1:]))
    expected = cases(family)
    rows = d["rows"]
    assert len(rows) == 60 * (len(expected) + 1)
    for i,(kernel, flags, n) in enumerate([*expected, expected[0]], 1):
        control = i == len(expected) + 1
        selected = [r for r in rows if r["pair"] == i]
        assert len(selected) == 60
        baseline, candidate, orders = [], [], []
        floor = math.inf
        for k in range(30):
            a,b = selected[2*k:2*k+2]
            assert (a["position"],b["position"]) == (1,2)
            assert a["order"] == b["order"] and a["block"] == b["block"] == k+1
            orders.append(a["order"])
            if a["order"] == "BA":
                a,b = b,a
            else:
                assert a["order"] == "AB"
            assert (a["arm"],b["arm"]) == (1,2)
            assert (a["backend"],b["backend"]) == ("innerblas-fast","innerblas-fast" if control else "openblas")
            for r in (a,b):
                assert (r["kernel"],r["m"],r["n"],r["eltype"]) == (kernel,n,n,"Float32")
                assert r["control"] == control and r["index"] == (1 if control else i)
                if kernel == "gemm!":
                    assert r["transA"]+r["transB"] == flags and r["k"] == n
                else:
                    assert "".join(r[key] for key in ("side","uplo","trans","diag")) == flags
                assert r["check_passed"] and r["checked_results"] == 2 and not r["allocated"]
                assert r["batch"] >= 1 and r["seconds_slowest_median"] >= r["seconds_slowest_min"] > 0
                floor = min(floor, r["seconds_slowest_min"]*r["batch"]/d["t_min"])
            baseline.append(a["seconds_slowest_median"])
            candidate.append(b["seconds_slowest_median"])
        assert orders.count("AB") == orders.count("BA") == 15
        assert floor >= 1, "timer floor exceeded"
        summary = ratio_interval(baseline,candidate)
        ratios = [y/x for x,y in zip(baseline,candidate)]
        split = [statistics.geometric_mean(v for v,o in zip(ratios,orders) if o == direction)
                 for direction in ("AB","BA")]
        metrics = [1e6*statistics.median(baseline), 1e6*statistics.median(candidate),
                   summary["ratio"],summary["ci95_low"],summary["ci95_high"],*split,
                   statistics.geometric_mean(ratios[:15]),statistics.geometric_mean(ratios[15:]),drift,floor]
        yield [job,kernel,flags,n,int(control),*(f"{v:.6f}" for v in metrics), f"{statistics.median(ratios):.6f}",
               sum(v < 1 for v in ratios), sum(v == 1 for v in ratios)]

def main(output=None, parent=ORIGINAL_PARENT, order_seeds=None, *,
         families=("gemm","triangular-small","triangular-large"), cases=expected_cases, driver=None):
    output = root if output is None else output
    order_seeds = ORIGINAL_ORDER_SEEDS if order_seeds is None else order_seeds
    sessions = json.loads((output/"sessions.json").read_text())
    expected = {(f,s) for f in families for s in order_seeds}
    assert len(sessions) == len(expected) and {(s["family"],s["input_seed"]) for s in sessions} == expected
    with (output/"power.csv").open() as f:
        observations = list(csv.DictReader(f))
    assert {s["job"] for s in sessions} == {r["job"] for r in observations}
    writer = csv.writer(sys.stdout,lineterminator="\n")
    writer.writerow(("job","kernel","flags","n","control","fast_us","other_us","ratio","lo95","hi95",
                     "ab","ba","first_half","second_half","drift","min_timer_floors",
                     "median_paired_ratio","other_faster_blocks","tied_blocks"))
    for session in sessions:
        writer.writerows(check_session(session, observations, output=output, parent=parent,
                                       order_seeds=order_seeds, cases=cases, driver=driver))
if __name__ == "__main__":
    main()
