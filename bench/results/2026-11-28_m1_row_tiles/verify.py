"""Check the exact tile cases and recompute the calibrated, batched ratios."""
import csv
import hashlib
import json
import math
import statistics
import tarfile
import tomllib
from pathlib import Path

root = Path(__file__).resolve().parent
manifest = json.loads((root / "sessions.json").read_text())
expected = {}
stats = []
with tarfile.open(root / "records.tar.gz") as archive:
    assert sorted(archive.getnames()) == sorted(entry["file"] for entry in manifest)
    for e in manifest:
        raw = archive.extractfile(e["file"]).read()
        assert hashlib.sha256(raw).hexdigest() == e["sha256"]
        d = tomllib.loads(raw.decode())
        assert d["innerblas_commit"] == e["source"] and not d["innerblas_dirty"]
        assert d["complete"] and not d["source_changed"] and not d["quick"]
        assert d["image_threads"] == d["backend_threads"] == d["callers"] == 1
        assert d["image_target"] == d["cpu"] == "apple-m1"
        before, after = d["calibration_before"], d["calibration_after"]
        assert before["calibration_complete"] and after["calibration_complete"]
        assert before["levels"] == after["levels"]
        rows = d["rows"]
        assert rows and all(r["check_passed"] and not r["allocated"] for r in rows)
        assert all(r["vector_fma"] > 0 and r["stack_accesses"] >= 0 for r in rows)
        accepted = not d["disturbed"] and d["calibration_drift"] <= 0.05
        batched = e["job"].startswith("row-tile-batched-")
        calls = 128 if batched else 1
        assert all(r.get("calls_per_interval", 1) == calls for r in rows)
        stats.append((len(rows), batched and accepted))
        if not (accepted and batched):
            continue
        assert min(r["seconds_min"] for r in rows) >= 20 * before["clock_tick_seconds"]
        for k in sorted({r["k"] for r in rows}):
            group = [r for r in rows if r["k"] == k]
            baseline = str(group[0]["default_kb"])
            times = {(r["pass"], r["variant"]): r["seconds_median"] for r in group}
            assert len(group) == len(times)
            for v in {variant for _, variant in times} - {baseline}:
                ratios = [times[i,v] / times[i,baseline] for i in (1,2,3)]
                expected[e["job"], k, v] = (baseline, e["sha256"], ratios)
count = len(expected)
with (root / "batched-ratios.csv").open() as f:
    for r in csv.DictReader(f):
        k = json.loads(r["case"])["k"]
        baseline, digest, ratios = expected.pop((r["job"], k, r["variant"]))
        assert baseline == r["baseline"] and digest == r["sha256"]
        for value, field in ((min(ratios), "min_ratio"), (max(ratios), "max_ratio"),
                             (statistics.geometric_mean(ratios), "ratio")):
            assert math.isclose(value, float(r[field]), rel_tol=1e-13)
assert not expected
print(f"{len(manifest)} records, {sum(n for n,_ in stats)} rows, "
      f"calibrated batched sessions = {sum(q for _,q in stats)}, {count} verified ratios")
