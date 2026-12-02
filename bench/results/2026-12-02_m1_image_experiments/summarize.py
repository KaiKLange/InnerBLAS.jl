"""Validate AC power, source identity, results, allocations and paired timing records."""
import argparse
import csv
import gzip
import hashlib
import importlib.util
import math
from pathlib import Path
from statistics import median
import tomllib

HERE = Path(__file__).resolve().parent
REV = "49dc08e2709144d6ec0cbcfdd329c7240405a0b4"
# This report-only commit loaded the same baseline image for the resumed warm runs.
RESUMED_BASE = "e0259822e3bcaad063b4005fa65c052bf29c2357"


def load_previous(root):
    folder = root / "bench/results/2026-12-01_m1_seven"
    spec = importlib.util.spec_from_file_location("previous_verify",folder/"verify.py")
    prev = importlib.util.module_from_spec(spec)
    # Previous verify.py imports another module named summarize.
    spec.loader.exec_module(prev)
    return prev


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("records",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--repo",type=Path,default=Path.cwd())
    parser.add_argument("--allow-missing-warm",action="store_true",
                        help="export only complete warm pairs when power interrupts the study")
    args = parser.parse_args()
    prev = load_previous(args.repo.resolve())
    by_image, cold, sessions, warm_attempts = {}, [], {}, []
    script_hash = hashlib.sha256((HERE/"probe.jl").read_bytes()).hexdigest()
    for p in sorted(args.records.glob("*.toml.gz")):
        name = p.name.removesuffix(".toml.gz")
        mode, trial, arm, parameter = name.split("-")
        d = tomllib.loads(gzip.decompress(p.read_bytes()).decode())
        assert (d["mode"],d["variant"],d["parameter"]) == (mode,arm,parameter)
        revisions = (REV, RESUMED_BASE) if arm == "base" and mode in ("split", "dots") else (REV,)
        assert d["revision"] in revisions
        assert (d["target"],d["julia"]) == ("apple-m1","1.13.0")
        patch = b"" if arm == "base" else (HERE/(arm+".patch")).read_bytes()
        assert d["script_sha256"] == script_hash and d["patch_sha256"] == hashlib.sha256(patch).hexdigest()
        identity = (d["image_bytes"],d["cache_bytes"],d["image_sha256"])
        assert by_image.setdefault(arm,identity) == identity
        ac = prev.power_ok(p.with_name(name+"-power.csv"))
        if mode == "cold":
            assert ac and d["second_s"][1] == 0
            cold.append((arm,parameter,trial,d["load_s"],*d["first_s"],*d["second_s"]))
            continue
        drift = prev.calibration_drift(d["before"],d["after"])
        assert math.isclose(drift,d["calibration_drift"]) and not (d["before"]["quick"] or d["after"]["quick"])
        assert mode in ("split","dots") and arm in (mode,"base")
        rows = {x["case"]:x for x in d["rows"]}
        assert len(rows) == len(d["rows"]) == (192 if mode == "split" else 80)
        for row in rows.values():
            assert len(row["bits"]) == 64 and row["reps"] > 0
            assert len(row["ns"]) == 9 and all(math.isfinite(v) and v > 0 for v in row["ns"])
        qualified = ac and drift <= 0.05
        warm_attempts.append((mode, arm, parameter, trial, drift, int(ac), int(qualified)))
        if qualified:
            key = (mode,parameter,arm)
            assert key not in sessions
            sessions[key] = rows

    assert len(cold) == 16
    assert {(a,t,i) for a,t,i,*_ in cold} == {
        (a,t,i) for a in ("base","f64") for t in ("Float32","Float64","ComplexF32","ComplexF64") for i in ("0","1")}
    args.output.mkdir(exist_ok=True,parents=True)
    def save(file, header, rows):
        with (args.output/file).open("w") as f:
            w = csv.writer(f,lineterminator="\n"); w.writerow(header); w.writerows(rows)

    images = []
    for arm in ("base","dots","f64","split"):
        with (args.records / (arm + "-census.toml")).open("rb") as f:
            census = tomllib.load(f)
        assert (census["target"],census["julia"],census["revision"],census["variant"]) == ("apple-m1","1.13.0",REV,arm)
        patch = b"" if arm == "base" else (HERE/(arm+".patch")).read_bytes()
        assert census["patch_sha256"] == hashlib.sha256(patch).hexdigest()
        assert census["script_sha256"] == hashlib.sha256((HERE/"census.jl").read_bytes()).hexdigest()
        identity = tuple(census[k] for k in ("library_bytes","cache_bytes","image_sha256"))
        assert by_image.setdefault(arm,identity) == identity
        counts = census["three_trsm_methods_by_width"]
        images.append((arm,*identity,census["debug_bundle_bytes"],census["serialized_image_bytes"],census["inferred_string_bytes"],
                       census["trsm_tile_bytes"],sum(counts.get(k,0) for k in ("3","5")),
                       census["gemm_dots_bytes"]))
    assert len({x[-1] for x in by_image.values()}) == 4
    save("images.csv",("variant","library_bytes","cache_bytes","image_sha256","debug_bundle_bytes","serialized_image_bytes",
                       "inferred_string_bytes","trsm_tile_bytes","trsm_width_3_5_bytes","gemm_dots_bytes"),images)
    save("sessions.csv",("mode","variant","seed","attempt","calibration_drift","power_ok","qualified"),warm_attempts)
    save("cold.csv",("variant","type","trial","load_s","first_s","first_compile_s","second_s","second_compile_s"),cold)
    paired = []
    for mode in ("split","dots"):
        for seed in ("18731","20117"):
            if args.allow_missing_warm and any((mode,seed,arm) not in sessions for arm in ("base",mode)):
                continue
            baseline = sessions[mode,seed,"base"]
            candidate = sessions[mode,seed,mode]
            assert baseline.keys() == candidate.keys()
            for case in sorted(baseline):
                b,c = baseline[case],candidate[case]
                assert b["bits"] == c["bits"], (mode,seed,case)
                bt,ct = median(b["ns"]),median(c["ns"])
                paired.append((mode,seed,case,bt,ct,ct/bt))
    save("paired.csv",("variant","seed","case","baseline_ns","candidate_ns","ratio"),paired)


if __name__ == "__main__":
    main()
