"""Verify the image budgets, first calls and warm runtime measurements."""
import csv
from datetime import datetime
import gzip
import hashlib
import json
import math
from pathlib import Path
import statistics
import sys
import tomllib

ROOT = Path(__file__).resolve().parent
REPO = next(p for p in ROOT.parents if (p/"bench/study_statistics.py").is_file())
sys.path.insert(0,str(REPO/"bench/results/2026-11-29_m1_two_caller_level3"))
from summarize import calibration_drift

def digest(data):
    return hashlib.sha256(data).hexdigest()

def main():
    result = json.loads((ROOT/"results.json").read_text())
    assert result["parent"] == "be3e22b6143c76eb52b6f64f32482702a5f8c824"
    assert result["patch_sha256"] == digest((REPO/"bench/results/2026-11-29_m1_two_caller_level3/drivers/diagonal-tile/candidate.patch").read_bytes())
    for key,name in (("builder_sha256","build.py"),("probe_sha256","first_call.jl"),("warm_script_sha256","image_times.jl")):
        assert result[key] == digest((ROOT/name).read_bytes())
    checker = REPO/"bench/results/2026-11-28_m1_compilation/placement-zero-repeat/placement_check_bits.jl"
    assert result["validation_sha256"] == digest(checker.read_bytes())
    builds = result["builds"]
    assert list(builds) == ["1-parent","2-candidate","3-candidate","4-parent"]
    assert len({b["outputs_sha256"] for b in builds.values()}) == 1
    assert len({r["output_sha256"] for b in builds.values() for r in b["first_calls"]}) == 1
    with (ROOT/"power.csv").open() as f:
        power = list(csv.DictReader(f))
    assert all(r["ac"] == r["low_power_mode_off"] == "1" for r in power)
    data = []
    for key,b in builds.items():
        assert b["source_sha256"] == {"parent":"c74aa6826269317c74552b6077d78dfacbbaff4c165bae23d6d216b84d851c18",
                                     "candidate":"d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883"}[b["variant"]]
        assert b["validated_cases"] == 1974 and min(b[k] for k in ("native_bytes","ji_bytes","build_seconds","peak_rss_bytes")) > 0
        samples = [datetime.fromisoformat(r["utc"]) for r in power if r["build"] == key]
        assert samples[0] <= datetime.fromisoformat(b["started"]) < datetime.fromisoformat(b["finished"]) <= samples[-1]
        assert all(0 < (y-x).total_seconds() < 32 for x,y in zip(samples,samples[1:]))
        assert len(b["first_calls"]) == 5
        for r in b["first_calls"]:
            assert r["reference_bits"] and r["allocated"] == 0 and r["workspace_bytes"] == 151741
            assert r["cpu"] == r["image_target"] == "apple-m1" and r["image_threads"] == 1 and r["julia"] == "1.13.0"
        assert len(b["warm_runs"]) == 4
        for record in b["warm_runs"]:
            raw = gzip.decompress((ROOT/(record["file"]+".gz")).read_bytes())
            assert digest(raw) == record["sha256"]
            d = tomllib.loads(raw.decode())
            drift = calibration_drift(d["calibration_before"],d["calibration_after"])
            assert math.isclose(drift,d["drift"]) and math.isclose(drift,record["drift"])
            assert record["file"] == f'{key}-warm-{d["callers"]}-{d["seed"]}.toml'
            assert d["callers"] in (1,2) and d["seed"] in (2273,2281)
            assert len(d["rows"]) == 93
            expected = {(m,n,"L","L","N",diag,layout) for m,n in
                        ((65,7),(96,33),(127,95),(128,128),(129,131),(256,256),(512,512))
                        for layout in ("dense","padded") for diag in ("U","N")}
            expected.update((128,128,s,u,t,"N","dense") for s,u,t in (("L","U","N"),("L","L","T"),("R","L","N")))
            groups = {}
            for r in d["rows"]:
                assert r["kernel"] == "trmm!" and r["eltype"] == "Float32"
                assert r["check_passed"] and not r["allocated"] and r["checked_results"] == d["callers"]
                assert r["seconds"] * r["batch"] >= d["t_min"]
                shape = tuple(r[k] for k in ("m","n","side","uplo","trans","diag","layout"))
                groups.setdefault(shape,[]).append(r)
            assert set(groups) == expected
            for shape,rows in sorted(groups.items()):
                assert sorted(r["pass"] for r in rows)==[1,2,3]
                data.append([key,d["callers"],d["seed"],*shape,
                            f'{1e6*statistics.median(r["seconds"] for r in rows):.6f}',f"{drift:.6f}"])
    w = csv.writer(sys.stdout,lineterminator="\n")
    w.writerow(["build","callers","seed","m","n","side","uplo","trans","diag","layout","median_us","drift"])
    w.writerows(data)

if __name__=="__main__":
    main()
