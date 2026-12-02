"""Verify the complete AC study and export the session index and cross-seed comparisons."""
import argparse
from collections import Counter
import csv
import gzip
import json
from pathlib import Path
import tomllib

from warm_summary import summarize
from verify import CASES, HERE, repeated, verify

COLLECTIONS = (("qualified", ""), ("qualified", "baseline"), ("qualified", "candidate"),
               ("image-repeat", "baseline"), ("image-repeat", "candidate"), ("settled", ""), ("qr-window", ""),
               ("checked/images", "baseline"), ("checked/images", "candidate"))


def export(root, output, archived_images):
    expected_base = json.loads((HERE / "validation.json").read_text())["image_sha256"]
    expected_candidate = json.loads((HERE / "image-diagnostics.json").read_text()
                                    )["candidate"]["fresh_processes"][0]["image_sha256"]
    expected_checked = json.loads((HERE / "checked-image.json").read_text())["image_sha256"] if archived_images else None
    sessions, pairs = [], []
    cold_counts, pair_counts = Counter(), Counter()
    signatures = {}
    for collection, arm in COLLECTIONS:
        folder = root / collection / arm
        jobs = {}
        checked = collection == "checked/images"
        for row in verify(folder, checked_image=checked):
            job, family, case, accepted, drift = row[:5]
            jobs[job] = jobs.get(job, 0) + 1
            if jobs[job] == 1:
                rec = tomllib.loads(gzip.decompress((folder / (job + ".toml.gz")).read_bytes()).decode())
                image = rec["image_sha256"]
                key = "checked" if checked and arm == "candidate" else arm or "baseline"
                assert signatures.setdefault(key, image) == image
                if archived_images:
                    assert image == {"baseline":expected_base, "candidate":expected_candidate,
                                     "checked":expected_checked}[key]
                assert rec["julia"] == "1.13.0"
                if collection in ("settled", "qr-window"):
                    assert rec["preliminary_full_calibration"]
                sessions.append((collection, arm or "base", job, family, CASES.get(family, 1), accepted, drift))
                if accepted and family != "cold":
                    pair_counts[family, rec["callers"]] += 1
            if family == "cold":
                assert row[10] == 0  # second public call compilation
                if accepted:
                    cold_counts[collection, arm, case] += 1
            else:
                pairs.append(row)
    expected = {(f, 1): 2 for f in CASES}
    expected["batch", 2] = 2
    assert pair_counts == expected, pair_counts
    stages = ("cold", "copy", "gemm", "resolved", "precompile")
    expected_cold = {("qualified", "", stage + "/" + t): 3 for stage in stages for t in ("Float64", "Int64")}
    expected_cold.update({(s, arm, "cold/" + t): 3 for s in ("qualified", "image-repeat", "checked/images")
                          for arm in ("baseline", "candidate") for t in ("Float64", "Int64")})
    assert cold_counts == expected_cold, cold_counts
    assert len(set(signatures.values())) == 3
    # Each accepted independent seed must have exactly the same grid.
    seed_cases = {}
    for job, family, case, accepted, *_ in pairs:
        if accepted:
            seed_cases.setdefault((family, job.split("-")[1]), {}).setdefault(job, set()).add(case)
    for (family, _), jobs in seed_cases.items():
        first, second = jobs.values()
        assert first == second and len(first) == CASES[family]

    output.mkdir(exist_ok=True, parents=True)
    summarize(root / "warm-images", output / "warm-images.csv", signatures)
    summarize(root / "checked/warm", output / "warm-checked.csv",
              {"baseline":signatures["baseline"], "candidate":signatures["checked"]}, checked_image=True)
    with (output / "ac-sessions.csv").open("w") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(("collection", "image", "job", "family", "cases", "qualified", "max_calibration_drift"))
        writer.writerows(sessions)
    with (output / "ac-comparisons.csv").open("w") as stream:
        repeated(pairs, csv.writer(stream, lineterminator="\n"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, help="contains qualified, image-repeat, settled and warm-images")
    parser.add_argument("output", type=Path)
    parser.add_argument("--archived-images", action="store_true", help="require the original native image digests")
    args = parser.parse_args()
    export(args.root, args.output, args.archived_images)
