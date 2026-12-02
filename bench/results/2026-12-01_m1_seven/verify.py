"""Recompute per-session summaries from compressed samples and power logs."""
import argparse
import csv
from datetime import datetime
from collections import defaultdict
import gzip
import hashlib
from itertools import chain
import math
from pathlib import Path
from statistics import median
import sys
import tomllib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "2026-11-29_m1_two_caller_level3"))
from summarize import calibration_drift

REVISION = "54a375b6d912aa3c8796e39e12fbaae8f61cf1f2"
CHECKED_REVISION = "eb7339dafc4f92d3eb012cf5bcec5f6976cf7c43"
CASES = {"qr":42, "batch":32, "small":96, "precision":96, "tri":368,
         "qr_refine":81, "tri_refine":448, "qr_window":576}


def power_ok(path):
    with path.open() as stream:
        power = list(csv.DictReader(stream))
    times = [datetime.fromisoformat(row["utc"]) for row in power]
    return (len(power) >= 2
            and all(row["ac"] == row["low_power_mode_off"] == "1" for row in power)
            and all(0 < (b-a).total_seconds() < 10 for a,b in zip(times,times[1:])))


def verify(path, *, checked_image=False):
    images = set()
    for file in sorted(path.glob("*.toml.gz")):
        job = file.name.removesuffix(".toml.gz")
        rec = tomllib.loads(gzip.decompress(file.read_bytes()).decode())
        ac = power_ok(path / (job+"-power.csv"))
        script = "cold.jl" if job.startswith("cold-") else "pairs.jl"
        assert rec["script_sha256"] == hashlib.sha256((HERE/script).read_bytes()).hexdigest()
        revision = CHECKED_REVISION if checked_image and path.name == "candidate" else REVISION
        assert rec["target"] == "apple-m1" and rec["revision"] == revision
        if rec.get("family") in ("qr_refine", "tri_refine", "qr_window"):
            assert rec["preliminary_full_calibration"]
        if rec.get("preliminary_full_calibration"):
            wrapper = "qr_window.jl" if rec["family"] == "qr_window" else "settled.jl"
            assert rec["warmup_script_sha256"] == hashlib.sha256((HERE/wrapper).read_bytes()).hexdigest()
        if rec.get("family") in ("qr_refine", "tri_refine"):
            assert rec["case_script_sha256"] == hashlib.sha256((HERE/"refinement_cases.jl").read_bytes()).hexdigest()
        images.add((rec["revision"],rec["image_sha256"]))
        if job.startswith("cold-"):
            patch_name = "checked-image.patch.gz" if checked_image else "weighted-image.patch.gz"
            patch = gzip.decompress((HERE/patch_name).read_bytes()) if path.name=="candidate" else b""
            assert rec["source_diff_sha256"] == hashlib.sha256(patch).hexdigest()
            assert rec["allocated_bytes"] == 0 and len(rec["warm_batch_ns"]) == 11
            yield [job, "cold", rec["stage"]+"/"+rec["scalar"], int(ac), 0,
                   *rec["first_seconds"], *rec["stage_seconds"], *rec["warm_seconds"],
                   median(rec["warm_batch_ns"]), rec["image_bytes"]]
            continue
        family, callers, seed = job.split("-")
        assert (family, int(callers), int(seed)) == (rec["family"], rec["callers"], rec["seed"])
        before, after = rec["calibration_before"], rec["calibration_after"]
        drift = calibration_drift(before,after)
        assert math.isclose(rec["calibration_drift"],drift) and not (before["quick"] or after["quick"])
        assert len(rec["rows"]) == CASES[rec["family"]]
        seen = set()
        for row in rec["rows"]:
            assert row["case"] not in seen
            seen.add(row["case"])
            assert sorted(row["candidate_first"]) == [False]*6 + [True]*6
            assert row["oracle_passed"] and row["allocated_bytes"] == [[0,0]]*rec["callers"]
            base, alt, controls = (row[k] for k in ("baseline_ns","candidate_ns","controls"))
            assert len(base) == len(alt) == len(controls) == 12 and row["reps"] >= 1
            assert all(math.isfinite(v) and v>0 for v in base+alt+controls)
            ratio = sorted(b/a for a,b in zip(base,alt))
            yield [job, rec["family"], row["case"], int(ac and drift<=0.05), drift,
                   median(base), median(alt), median(ratio),ratio[2],ratio[-3],median(controls)]
    assert len(images) == 1, images


def repeated(rows, writer):
    groups = defaultdict(dict)
    for row in rows:
        if not row[3] or row[1] == "cold":
            continue
        job,family,case,_,_,_,_,ratio,lo,hi,control = row
        _, callers, seed = job.split("-")
        by_seed = groups[family,callers,case]
        assert seed not in by_seed
        by_seed[seed] = ratio,lo,hi,control
    writer.writerow(["family","callers","case","seeds","ratio_min","ratio_max","interval_low",
                     "interval_high","control_min","control_max"])
    for (family,callers,case), by_seed in sorted(groups.items()):
        ratios,low,high,control = zip(*by_seed.values())
        writer.writerow([family,callers,case,len(by_seed),min(ratios),max(ratios),
                         min(low),max(high),min(control),max(control)])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory",type=Path)
    parser.add_argument("--additional-directory",type=Path,action="append",default=[],
                        help="include records from a separate repeat collection")
    parser.add_argument("--cold",action="store_true")
    parser.add_argument("--across-seeds",action="store_true")
    args = parser.parse_args()
    writer = csv.writer(sys.stdout,lineterminator="\n")
    rows = chain.from_iterable(verify(p) for p in (args.directory, *args.additional_directory))
    if args.across_seeds:
        return repeated(rows,writer)
    fields = ["first_s","first_compile_s","stage_s","stage_compile_s","warm_s","warm_compile_s","warm_batch_ns","image_bytes"] if args.cold else [
        "baseline_ns","candidate_ns","ratio","median_low","median_high","control"]
    writer.writerow(["job","family","case","qualified","drift"]+fields)
    for row in rows:
        if (row[1]=="cold") == args.cold:
            writer.writerow(row)


if __name__ == "__main__":
    main()
