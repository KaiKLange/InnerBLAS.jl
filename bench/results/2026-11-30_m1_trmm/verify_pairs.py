"""Check the overnight TRMM records and emit one paired estimate per shape and process."""
import csv
from datetime import datetime
import gzip
import hashlib
import itertools
import json
import math
from pathlib import Path
import statistics
import subprocess
import tempfile
import sys
import tomllib

ROOT = Path(__file__).resolve().parent
REPO = next(p for p in ROOT.parents if (p/"bench/study_statistics.py").is_file())
sys.path.insert(0,str(REPO/"bench/results/2026-11-29_m1_two_caller_level3"))
from summarize import calibration_drift, ratio_interval

PARENT = "be3e22b6143c76eb52b6f64f32482702a5f8c824"
# The records retain PARENT. Git reads the same kernel from the public history.
PUBLIC_PARENT = "ac59e72f023da1ecfebb22543e59e22135cffa5b"
BASE_HASH = "c74aa6826269317c74552b6077d78dfacbbaff4c165bae23d6d216b84d851c18"


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def patched_hash(baseline, patch):
    with tempfile.TemporaryDirectory() as temp:
        source = Path(temp) / "level3" / "trmm_packed.jl"
        source.parent.mkdir()
        source.write_bytes(baseline)
        subprocess.run(["patch", "-s", "-p1", "-i", str(patch)], cwd=temp, check=True)
        return digest(source.read_bytes())


def cases(study, grid):
    if study == "public128":
        return [(128,128,pair) for pair in ("fast-public","diagonal-public","fast-repeat")]
    if study == "library":
        return [(n,n,pair) for n in (128,256,512,32) for pair in ("fast-openblas","diagonal-openblas")] + [(128,128,"openblas-repeat")]
    if study in ("block32", "public"):
        return [(*shape,pair) for shape in ((128,128),(127,95),(129,131),(256,256),(512,512))
                for pair in (("fast-public","diagonal-public") if study == "public" else ("fast-block32","block64-block32"))]
    if study == "thin":
        orders,widths = ((128,144,160,192,224,256),(7,11)) if grid == "thin" else ((65,68,72,76,80,84),(4,7,11))
        return list(itertools.product(orders,widths,("unpacked-fast","unpacked-candidate")))
    if study == "crossover":
        orders, widths = ((65,80,96,112,128),(7,32,96,128)) if grid == "grid" else ((71,87,103,119),(11,37,95))
        return list(itertools.product(orders,widths,("unpacked-fast","unpacked-candidate")))
    main, small, large = ((128,128),(127,95),(129,131)) if study == "diagonal" else ((512,512),(511,257),(257,131))
    return [(*main,name) for name in ("fast-candidate","fast-control","control-candidate")] + [
        (*shape,"fast-candidate") for shape in (small,large)]


def intervals(rows, count, resolution):
    assert len(rows) == 60
    a,b,orders = [],[],[]
    for block in range(1,31):
        x,y = rows[2*block-2:2*block]
        assert x["position"] == 1 and y["position"] == 2
        assert x["block"] == y["block"] == block and x["order"] == y["order"]
        orders.append(x["order"])
        if x["order"] == "BA":
            x,y = y,x
        assert (x["arm"],y["arm"]) == (1,2)
        for r in (x,y):
            assert (r["kernel"],r["eltype"],r["side"],r["uplo"],r["trans"],r["diag"]) == ("trmm!","Float32","L","L","N","N")
            assert r["check_passed"] and r["checked_results"] == count and not r["allocated"]
            assert r["seconds"] >= r["minimum"] and r["minimum"]*r["batch"] >= resolution
        a.append(x["seconds"])
        b.append(y["seconds"])
    assert orders.count("AB") == orders.count("BA") == 15
    stats = ratio_interval(a,b)
    ratios = [y/x for x,y in zip(a,b)]
    by_order = [statistics.geometric_mean(r for r,o in zip(ratios,orders) if o == group) for group in ("AB","BA")]
    values = [statistics.median(a)*1e6,statistics.median(b)*1e6,stats["ratio"],stats["ci95_low"],
              stats["ci95_high"],statistics.median(ratios),*by_order]
    return [*(f"{v:.6f}" for v in values),sum(r < 1 for r in ratios)]


def verify(folder):
    spec = json.loads((folder/"study.json").read_text())
    sessions = json.loads((folder/"sessions.json").read_text())
    assert set(spec["jobs"]) == {s["job"] for s in sessions} and len(spec["jobs"]) == len(sessions)
    study = spec["study"]
    baseline = subprocess.check_output(
        ["git", "show", PUBLIC_PARENT + ":src/level3/trmm_packed.jl"], cwd=REPO
    )
    assert digest(baseline) == BASE_HASH
    assert patched_hash(baseline, folder/"candidate.patch") == spec["candidate_source"]
    if study == "block32":
        control_hash = patched_hash(baseline, folder/"diagonal.patch")
    with (folder/"power.csv").open() as f:
        power = list(csv.DictReader(f))
    assert {r["job"] for r in power} == set(spec["jobs"])
    for session in sessions:
        job = session["job"]
        blob = (folder/(job+".toml.gz")).read_bytes()
        assert digest(blob) == session["sha256"]
        d = tomllib.loads(gzip.decompress(blob).decode())
        grid = session.get("grid")
        count = session.get("callers",spec["callers"])
        assert d["script_sha256"] == digest((folder/"compare.jl").read_bytes())
        assert d["patch_sha256"] == digest((folder/"candidate.patch").read_bytes())
        assert d["original_file_sha256"] == BASE_HASH and d["candidate_file_sha256"] == spec["candidate_source"]
        if study == "library":
            assert d["full_library_check"] and "openblas" in d["backend_config"].lower() and d["library_version"]
        if study == "block32":
            assert d["control_file_sha256"] == control_hash == "d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883"
            assert d["control_patch_sha256"] == digest((folder/"diagonal.patch").read_bytes())
        assert d["complete"] and d["bits_checked"] and not d["innerblas_dirty"] and d["innerblas_commit"] == PARENT
        assert d["manifest_hash"] == "aca6e7e8ad16ad0adab7198bd8059e3dd9effdd8f07fa8939ed4569053465cb0"
        assert d["julia"] == "1.13.0" and d["cpu"] == d["image_target"] == "apple-m1"
        assert d["callers"] == d["settings"]["threads"] == count and d["image_threads"] == d["backend_threads"] == 1
        assert (d["input_seed"],d["order_seed"],d["layout"],d.get("grid")) == (
            session["seed"],session["order_seed"],session["layout"],grid)
        assert d["suite"] == "m1-trmm-"+study and d["blocks"] == 30 and d["rounds"] == 12
        drift = calibration_drift(d["calibration_before"],d["calibration_after"])
        assert math.isclose(drift,d["calibration_drift"]) and d["disturbed"] == (drift > 0.05)
        rows = [r for r in power if r["job"] == job]
        times = [datetime.fromisoformat(r["utc"]) for r in rows]
        assert all(r["ac"] == r["low_power_mode_off"] == "1" for r in rows)
        assert times[0] <= datetime.fromisoformat(session["started"]) < datetime.fromisoformat(session["finished"]) <= times[-1]
        assert all(0 < (b-a).total_seconds() < 15 for a,b in zip(times,times[1:]))
        expected = cases(study,grid)
        assert len(d["rows"]) == 60*len(expected)
        for m,n,pair in expected:
            rows = [r for r in d["rows"] if (r["m"],r["n"],r["pair"]) == (m,n,pair)]
            yield [study,job,count,m,n,pair,*intervals(rows,count,d["t_min"]),f"{drift:.6f}"]


if __name__ == "__main__":
    w = csv.writer(sys.stdout,lineterminator="\n")
    w.writerow(["study","session","callers","m","n","pair","baseline_us","alternative_us",
                "ratio","lo95","hi95","paired_median","ab","ba","wins","drift"])
    for arg in sys.argv[1:] or ["diagonal","unroll","rowtile","rowfirst","addition","crossover","thin","public","block32","library","public128"]:
        w.writerows(verify(ROOT/arg))
