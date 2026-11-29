"""Check source, calibration, numerical results, allocation and every retained case ratio."""
import csv
import hashlib
import json
import math
import statistics
import tarfile
import tomllib
from pathlib import Path

def verify(root, revision, accepted, pairs):
    manifest = json.loads((root / "sessions.json").read_text())
    with (root / "session-checks.csv").open() as f:
        checks = {row["job"]: row for row in csv.DictReader(f)}
    assert len(manifest) == len(checks)
    studies = {}
    with tarfile.open(root / "records.tar.gz") as archive:
        assert set(archive.getnames()) == {entry["file"] for entry in manifest}
        for entry in manifest:
            check = checks[entry["job"]]
            raw = archive.extractfile(entry["file"]).read()
            assert hashlib.sha256(raw).hexdigest() == entry["sha256"] == check["sha256"]
            data = tomllib.loads(raw.decode())
            assert data["innerblas_commit"] == entry["source"] and entry["source"].startswith(revision)
            assert data["complete"] and not data["innerblas_dirty"] and not data["source_changed"]
            assert data["image_threads"] == data["backend_threads"] == 1 and not data["quick"]
            assert data["cpu"] == data["image_target"] == "apple-m1"
            assert len(data["rows"]) == int(check["rows"])
            assert all(r["check_passed"] and r["allocated"] is False for r in data["rows"])
            before, after = data["calibration_before"], data["calibration_after"]
            assert before["calibration_complete"] and after["calibration_complete"]
            assert before["levels"] == after["levels"]
            qualified = not data["disturbed"] and data["calibration_drift"] <= 0.05
            assert qualified == (check["qualified"] == "True")
            if qualified:
                studies[entry["job"]] = data
    count = 0
    with (root / "paired-ratios.csv").open() as f:
        for row in csv.DictReader(f):
            job = row["job"]
            case = json.loads(row["case"])
            field = "seconds_slowest_median" if job.startswith("panel-") else "seconds_median"
            assert checks[job]["sha256"] == row["sha256"]
            records = [r for r in studies[job]["rows"] if all(r[k] == v for k, v in case.items())]
            assert len(records) == 6
            values = {(r["pass"], r["variant"]): r[field] for r in records}
            times = [values[i, row["variant"]] / values[i, row["baseline"]] for i in (1, 2, 3)]
            assert math.isclose(statistics.geometric_mean(times), float(row["ratio"]), rel_tol=1e-12)
            count += 1
    assert len(studies) == accepted and count == pairs
    print(f"{len(manifest)} records, {len(studies)} qualified sessions, {count} verified ratios")


root = Path(__file__).resolve().parent
verify(root, "af7a21f", 6, 44)
verify(root / "two-callers", "9702a9a", 2, 12)
