"""Check balanced cross-process warm image comparisons and export one ratio per block."""
import csv
import gzip
import hashlib
import math
from pathlib import Path
from statistics import median
import tomllib

from verify import CHECKED_REVISION, HERE, REVISION, power_ok


def summarize(folder, output, images, *, checked_image=False):
    script = hashlib.sha256((HERE / "warm_image.jl").read_bytes()).hexdigest()
    patch_name = "checked-image.patch.gz" if checked_image else "weighted-image.patch.gz"
    patch = gzip.decompress((HERE / patch_name).read_bytes())
    summaries = []
    expected_cases = {(n, t) for n in (16, 32) for t in ("Float64", "Int64")}
    for block in range(8):
        arms = ("baseline", "candidate", "baseline") if block % 2 == 0 else (
                "candidate", "baseline", "candidate")
        cases = {}
        for pos, arm in enumerate(arms):
            name = f"warm-{block}-{pos}-{arm}"
            rec = tomllib.loads(gzip.decompress((folder / (name + ".toml.gz")).read_bytes()).decode())
            assert power_ok(folder / (name + "-power.csv"))
            assert rec["seed"] == 14327 + block * 101
            revision = CHECKED_REVISION if checked_image and arm == "candidate" else REVISION
            assert (rec["revision"], rec["target"], rec["julia"]) == (revision, "apple-m1", "1.13.0")
            assert rec["script_sha256"] == script and rec["image_sha256"] == images[arm]
            assert rec["source_diff_sha256"] == hashlib.sha256(patch if arm == "candidate" else b"").hexdigest()
            assert len(rec["rows"]) == 4 and {(r["n"],r["scalar"]) for r in rec["rows"]} == expected_cases
            for row in rec["rows"]:
                assert row["allocated_bytes"] == 0 and row["oracle_passed"]
                times = row["warm_ns"]
                assert len(times) == 21 and all(math.isfinite(t) and t > 0 for t in times)
                assert row["reps"] == (4096 if row["n"] == 16 else 1024)
                cases.setdefault((row["n"], row["scalar"]), []).append(median(times))
        for (n, scalar), (early, mid, late) in sorted(cases.items()):
            bracket = math.sqrt(early * late)
            ratio = mid / bracket if arms[1] == "candidate" else bracket / mid
            summaries.append((block, n, scalar, arms[1], early, mid, late, ratio, late / early))
    with output.open("w") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(("block", "order", "scalar", "middle_image", "first_ns", "middle_ns", "last_ns",
                         "candidate_over_baseline", "same_image_last_over_first"))
        writer.writerows(summaries)
