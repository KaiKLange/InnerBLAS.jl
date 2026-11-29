"""Check the benchmark record identities and the power samples bracketing each run."""
import csv
import json
import sys
from datetime import datetime
from pathlib import Path

root = Path(__file__).resolve().parent
triangle = (
    Path(sys.argv[1]) if len(sys.argv) > 1
    else root.parents[4] / "2026-11-29_m1_triangle_reuse"
)
with (root / "intervals.csv").open() as f:
    intervals = list(csv.DictReader(f))
with (root / "power.csv").open() as f:
    samples = list(csv.DictReader(f))

gemm_sessions = json.loads((root / "sessions.json").read_text())
triangle_sessions = json.loads((triangle / "sessions.json").read_text())
expected = {s["job"]: s["sha256"] for s in gemm_sessions}
triangle_job = "reuse-split-Float64-R-T"
expected[triangle_job], = [s["sha256"] for s in triangle_sessions if s["job"] == triangle_job]
assert len(intervals) == len(expected) == 4
assert {r["job"]: r["record_sha256"] for r in intervals} == expected
assert {s["job"] for s in samples} == expected.keys()
for interval in intervals:
    observed = [s for s in samples if s["job"] == interval["job"]]
    assert all(s["ac"] == s["low_power_mode_off"] == "1" for s in observed)
    times = [datetime.fromisoformat(s["utc"]) for s in observed]
    start = datetime.fromisoformat(interval["start_utc"])
    finish = datetime.fromisoformat(interval["finish_utc"])
    assert times[0] <= start < finish <= times[-1]
    assert len(times) > 2
    assert all(0 < (b - a).total_seconds() < 7 for a, b in zip(times, times[1:]))
print(f"Verified {len(samples)} power observations bracketing {len(intervals)} benchmarks.")
