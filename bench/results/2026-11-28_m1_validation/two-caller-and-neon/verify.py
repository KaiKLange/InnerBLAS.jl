"""Check all numerical records, input coverage, and reasons for excluding timings."""
import csv
import hashlib
import json
import math
import sys
import tarfile
import tomllib
from collections import defaultdict
from pathlib import Path

root = Path(__file__).resolve().parent
manifest = json.loads((root / "sessions.json").read_text())
def drift(before, after):
    readings = []
    for name, fma in before["fma"].items():
        other = after["fma"][name]
        readings.append((fma["peak_gflops"], other["peak_gflops"]))
        for callers, value in fma.get("peak_gflops_per_caller", {}).items():
            readings.append((value, other["peak_gflops_per_caller"][callers]))
    for callers, levels in before["level_bandwidth"].items():
        for level in (before["levels"][-1]["name"], "memory"):
            for kind, value in levels[level].items():
                readings.append((value, after["level_bandwidth"][callers][level][kind]))
    assert readings and all(math.isfinite(x) for pair in readings for x in pair)
    return max(0.0 if x == y else abs(x-y)/max(abs(x), abs(y)) for x, y in readings)



counts = {}
for name in ("level3", "shard", "neon"):
    archive = name + ".tar.gz"
    sessions = [s for s in manifest if s["archive"] == archive]
    counts[name] = 0
    with tarfile.open(root / archive) as tar:
        assert sorted(tar.getnames()) == sorted(s["file"] for s in sessions)
        for item in sessions:
            raw = tar.extractfile(item["file"]).read()
            assert hashlib.sha256(raw).hexdigest() == item["sha256"]
            d = tomllib.loads(raw.decode())
            assert d["innerblas_commit"] == item["source"] and not d["innerblas_dirty"]
            assert d["complete"] and not d["source_changed"] and not d["quick"]
            assert d["cpu"] == d["image_target"] == "apple-m1"
            assert d["backend_threads"] == d["image_threads"] == 1
            a, b = d["calibration_before"], d["calibration_after"]
            assert a["calibration_complete"] and b["calibration_complete"] and a["levels"] == b["levels"]
            observed = drift(a, b)
            assert math.isclose(observed, d["calibration_drift"], rel_tol=1e-14)
            assert observed > 0.05 and d["disturbed"]
            rows = d["rows"]
            assert all(r["check_passed"] and r["allocated"] is False for r in rows)
            if name == "neon":
                actual = {(r["variant"], r["pass"], r["input_index"]) for r in rows}
                assert actual == {(v, p, i) for v in ("shipped", "frozen", "conservative")
                                  for p in (1, 2, 3) for i in range(1, 22)}
                assert len(rows) == len(actual)
            else:
                expected = range(1, 235, 4 if name == "shard" else 1)
                assert sorted(r["input_index"] for r in rows) == list(expected)
                assert d["source_end_commit"] == item["source"]
                if name == "shard":
                    assert d["case_shard"] == "1/4"
            counts[name] += len(rows)
assert counts == {"level3": 2340, "shard": 236, "neon": 756}
print("Verified", sum(counts.values()), "rows in", len(manifest), "excluded sessions.")
