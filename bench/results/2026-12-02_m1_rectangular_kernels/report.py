"""Verify the two image configurations and recompute paired warm-time ratios."""
import argparse
import csv
import gzip
import hashlib
import json
import math
from pathlib import Path
from statistics import median
import sys
import tomllib

HERE = Path(__file__).resolve().parent
REPO = Path.cwd()
sys.path.insert(0, str(REPO / "bench/results/2026-12-01_m1_seven"))
from verify import calibration_drift, power_ok

# Number of input shapes/layouts per seed and the expected comparisons.
MEASURED_REVISION = '37e1b875600d9f621872b4f4ec85e8480fdd5ca6'
VALIDATION_REVISION = 'd0ffd27bd2e8fb9f78d087195832dd4f1990a33b'
GROUPS = {
    "lu": (72, 1, ("fast", "reference", "scalar", "vector")),
    "symv": (60, 1, ("fast", "rows", "fused", "accelerate")),
    "right-four": (18, 4, ("default", "candidate")),
    "right-pad": (3, 2, ("default", "candidate")),
    "left": (3, 1, ("default", "neon", "packed", "unpacked")),
    "gemm": (34, 2, ("shipped", "candidate")),
}
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_record(d, image):
    family = d["family"]
    count, callers, arms = GROUPS[family]
    assert d["target"] == "apple-m1" and d["image_sha256"] == image and d["callers"] == callers
    assert d["script_sha256"] == sha(HERE/"warm.jl") and d["cases_sha256"] == sha(HERE/"cases.jl")
    rows = {(row["index"], row["arm"]): row for row in d["rows"]}
    assert len(rows) == len(d["rows"]) == count*len(arms)
    for i in range(1, count+1):
        for arm in arms:
            r = rows[i, arm]
            assert r["check_passed"] and not r["allocated"] and r["checked_results"] == callers
            assert 0 <= r["error_ratio"] <= 1
            assert r["batch"] >= 1
            assert len(r["times"]) == (0 if d["validate_only"] else 8)
            assert all(math.isfinite(x) and x > 0 for x in r["times"])
            if r["times"]:
                assert min(r["times"])*r["batch"] >= d["timer_floor_s"]
            if family == "symv" and r["layout"] != "dense":
                assert r["lda"] == 64 and r["first_byte_mod64"] == (4 if r["layout"] == "shifted" else 0)
            if family == "gemm":
                assert r["route"] in ("packed","unpacked","copy-A")
    return rows


def check_preflight(root,image):
    directory = root/"validation"
    for group in GROUPS:
        plain = directory/(group+".toml")
        compressed = directory/(group+".toml.gz")
        raw = gzip.decompress(compressed.read_bytes()).decode() if compressed.exists() else plain.read_text()
        d = tomllib.loads(raw)
        assert d["validate_only"] and d["family"] == group and d["seed"] == 40177
        assert not d["source_diff"] and d["revision"] in (MEASURED_REVISION,VALIDATION_REVISION)
        check_record(d,image)


def write_summary(root, output, partial):
    switches = json.loads((root/"switch.json").read_text())
    assert len(switches) == 4 and switches[:2] == switches[2:]
    image = switches[1]["sha256"]
    check_preflight(root,image)
    selected, revisions = set(), set()
    session_writer = csv.writer(sys.stdout, lineterminator="\n")
    session_writer.writerow(("session", "accepted", "drift", "power_ok", "thread_probe_ok"))
    with output.open("w") as stream:
        out = csv.writer(stream,lineterminator="\n")
        out.writerow(("family","seed","index","type","m","n","k","flags","beta","layout",
                      "baseline","arm","base_route","route","base_ns","arm_ns",
                      "median_ratio","second_fastest_ratio","second_slowest_ratio"))
        for path in sorted((root/"records").glob("*.toml.gz")):
            name = path.name.removesuffix(".toml.gz")
            d = tomllib.loads(gzip.decompress(path.read_bytes()).decode())
            rows = check_record(d,image)
            family, seed = d["family"], d["seed"]
            assert not d["validate_only"] and not d["source_diff"] and d["image_threads"] == 1
            assert d["revision"] == MEASURED_REVISION
            revisions.add(d["revision"])
            assert seed in (40177,51329)
            before, after = d["before"], d["after"]
            drift = calibration_drift(before,after)
            assert not (before["quick"] or after["quick"]) and math.isclose(drift,d["calibration_drift"])
            ac = power_ok(root/"records"/(name+"-power.csv"))
            cpu = all(0 < t["process_ns"] <= 1.01*t["caller_ns"] for trials in
                      d.get("accelerate_threads",{}).values() for t in trials)
            accepted = ac and drift <= .05 and cpu
            session_writer.writerow((name, int(accepted),drift,int(ac),int(cpu)))
            if not accepted:
                continue
            assert (family,seed) not in selected
            selected.add((family,seed))
            count, _, arms = GROUPS[family]
            for i in range(1,count+1):
                for arm in arms[1:]:
                    r = rows[i,arm]
                    base_arm = "scalar" if family=="lu" and arm=="vector" else arms[0]
                    b = rows[i,base_arm]
                    ratios = sorted(x/y for x,y in zip(r["times"],b["times"],strict=True))
                    flags = "".join(r.get(k,"") for k in ("side","uplo","trans","transA","transB","diag"))
                    out.writerow((family,seed,i,r["eltype"],r["m"],r["n"],r.get("k",""),flags,r["beta"],r["layout"],
                                  base_arm,arm,b.get("route",""),r.get("route",""),1e9*median(b["times"]),
                                  1e9*median(r["times"]),median(ratios),ratios[1],ratios[-2]))
    assert len(revisions) <= 1
    if not partial:
        assert selected == {(f,s) for f in GROUPS for s in (40177,51329)}, selected


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--partial",action="store_true")
    args = parser.parse_args()
    write_summary(args.root,args.output,args.partial)
