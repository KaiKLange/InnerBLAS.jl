"""Verify the paired measurements and reproduce the per-session effect sizes."""
import csv
import gzip
import hashlib
import json
import math
from pathlib import Path
import statistics
import sys
import tomllib
from datetime import datetime

ROOT = Path(__file__).resolve().parent
REPO = next(p for p in ROOT.parents if (p / "bench/study_statistics.py").is_file())
sys.path.insert(0, str(REPO / "bench/results/2026-11-29_m1_two_caller_level3"))
from summarize import calibration_drift, ratio_interval

PARENT = "5754592f2b18c67f7ad591d5d62e454cb0cbe78b"
CANDIDATE = "d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883"
CASES = [(128,128,"fast-candidate"), (128,128,"fast-control"), (128,128,"control-candidate"),
         (127,95,"fast-candidate"), (129,131,"fast-candidate")]


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def summarize(session):
    blob = (ROOT / (session["job"] + ".toml.gz")).read_bytes()
    assert digest(blob) == session["sha256"]
    record = tomllib.loads(gzip.decompress(blob).decode())
    assert record["suite"] == "m1-trmm-diagonal" and record["complete"] and record["bits_checked"]
    assert record["innerblas_commit"] == PARENT and not record["innerblas_dirty"]
    assert record["candidate_file_sha256"] == CANDIDATE
    assert record["original_file_sha256"] == "c74aa6826269317c74552b6077d78dfacbbaff4c165bae23d6d216b84d851c18"
    assert record["manifest_hash"] == "aca6e7e8ad16ad0adab7198bd8059e3dd9effdd8f07fa8939ed4569053465cb0"
    assert record["patch_sha256"] == digest((ROOT / "candidate.patch").read_bytes())
    assert record["script_sha256"] == digest((ROOT / "compare.jl").read_bytes())
    assert record["julia"] == "1.13.0" and record["cpu"] == record["image_target"] == "apple-m1"
    assert record["image_threads"] == record["backend_threads"] == 1
    assert record["settings"]["threads"] == record["callers"] == 2
    assert record["blocks"] == 30 and record["rounds"] == 12
    assert record["input_seed"] == session["seed"] and record["order_seed"] == session["order_seed"]
    assert record["layout"] == session["layout"]
    drift = calibration_drift(record["calibration_before"], record["calibration_after"])
    assert math.isclose(drift, record["calibration_drift"]) and record["disturbed"] == (drift > 0.05)
    assert len(record["rows"]) == 300
    for m, n, contrast in CASES:
        rows = [r for r in record["rows"] if (r["m"],r["n"],r["pair"]) == (m,n,contrast)]
        assert len(rows) == 60
        a, b, orders = [], [], []
        for block in range(1, 31):
            x,y = rows[2*block-2:2*block]
            assert (x["position"], y["position"]) == (1,2) and x["block"] == y["block"] == block
            assert x["order"] == y["order"]
            orders.append(x["order"])
            if x["order"] == "BA":
                x,y = y,x
            else:
                assert x["order"] == "AB"
            assert (x["arm"], y["arm"]) == (1,2)
            for r in (x,y):
                assert (r["eltype"],r["kernel"]) == ("Float32","trmm!")
                assert (r["side"],r["uplo"],r["trans"],r["diag"]) == ("L","L","N","N")
                assert r["checked_results"] == 2 and r["check_passed"] and not r["allocated"]
                assert r["seconds"] >= r["minimum"] >= record["t_min"] and r["batch"] == 1
            a.append(x["seconds"])
            b.append(y["seconds"])
        assert orders.count("AB") == orders.count("BA") == 15
        s = ratio_interval(a, b)
        ratios = [y/x for x,y in zip(a,b)]
        ab,ba = (statistics.geometric_mean(r for r,o in zip(ratios,orders) if o == group)
                 for group in ("AB","BA"))
        yield [session["job"],m,n,contrast,*(f"{v:.6f}" for v in
               (1e6*statistics.median(a),1e6*statistics.median(b),s["ratio"],s["ci95_low"],
                s["ci95_high"],ab,ba,drift)),sum(r < 1 for r in ratios)]


def main():
    sessions = json.loads((ROOT / "sessions.json").read_text())
    assert len(sessions) == 4 and {(s["layout"],s["seed"],s["order_seed"]) for s in sessions} == {
        (layout,seed,order) for layout in ("dense","padded") for seed,order in ((2137,2141),(2143,2153))}
    with (ROOT / "power.csv").open() as f:
        power = list(csv.DictReader(f))
    assert all(r["ac"] == r["low_power_mode_off"] == "1" for r in power)
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(["session","m","n","contrast","baseline_us","alternative_us","ratio","low95",
                     "high95","ab_ratio","ba_ratio","drift","alternative_wins"])
    for s in sessions:
        times = [datetime.fromisoformat(r["utc"]) for r in power if r["job"] == s["job"]]
        assert times[0] <= datetime.fromisoformat(s["started"]) < datetime.fromisoformat(s["finished"]) <= times[-1]
        assert all(0 < (b-a).total_seconds() < 8 for a,b in zip(times,times[1:]))
        writer.writerows(summarize(s))


if __name__ == "__main__":
    main()
