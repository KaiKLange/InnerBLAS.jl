"""Check recorded sessions and write one row per measured comparison."""
import argparse
import csv
import gzip
import hashlib
import itertools
import math
from pathlib import Path
from statistics import median
import sys
import tomllib

from run import module, ORDERS, REVISIONS, STRUCTURED


def read(path):
    if path.suffix == ".gz":
        return tomllib.loads(gzip.decompress(path.read_bytes()).decode())
    with path.open("rb") as stream:
        return tomllib.load(stream)


def trmm(records, original_image):
    check = module(STRUCTURED / "verify.py")
    shapes = [(m, n, 0, "LLNN", "0.0", "padded") for m in ORDERS for n in (6, 7, 8)]
    check.cases = lambda _: shapes
    src = (STRUCTURED / "pairs.jl").read_text().replace("(88,112,136,176,208)", str(ORDERS).replace(" ", ""))
    digest = hashlib.sha256(src.encode()).hexdigest()
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow("callers seed qualified drift_pc m n k flags beta layout control floor base_us packed_us ratio low high".split())
    paths = sorted(records.glob("*.toml.gz"))
    assert paths
    images = set()
    for path in paths:
        d = read(path)
        assert d["complete"] and not d["innerblas_dirty"] and not d["source_changed"]
        assert d["innerblas_commit"] == check.BASE and d["suite"] == "trmm"
        assert d["script_sha256"] == digest
        assert d["julia"] == "1.13.0" and d["image_target"] == d["cpu"] == "apple-m1"
        assert d["backend_threads"] == d["image_threads"] == 1
        assert d["manifest_hash"] == "aca6e7e8ad16ad0adab7198bd8059e3dd9effdd8f07fa8939ed4569053465cb0"
        assert not any(d[k]["quick"] for k in ("calibration_before", "calibration_after"))
        callers, seed = d["callers"], d["input_seed"]
        assert path.name == f"trmm-c{callers}-{seed}.toml.gz"
        steady = check.on_ac(records/f"trmm-c{callers}-{seed}-power.csv")
        drift = check.calibration_drift(d["calibration_before"], d["calibration_after"])
        assert math.isclose(drift, d["calibration_drift"]) and d["disturbed"] == (drift > .05)
        images.add(d["native_image_sha256"])
        assert len(images) == 1
        for row in check.pairs(d, original_image):
            out.writerow([callers, seed, int(steady and drift <= .05), 100*drift, *row])


def latency(records):
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow("revision family scalar trial first_ms compile_ms warm_ms warm_compile_ms".split())
    images = {}
    for rev, family, scalar, trial in itertools.product(REVISIONS, ("axpy","syr","gemmw"), ("integer","native"), range(3)):
        d = read(records/f"{rev}-{scalar}-{family}-{trial}.toml")
        assert d["checked"] and d["revision"].startswith(rev)
        assert d["cpu"] == d["target"] == "apple-m1" and d["julia"] == "1.13.0"
        assert d["family"] == family and d["scalar"] == scalar
        assert d["scalar_type"] == ("Int64" if scalar == "integer" else "Float64")
        assert images.setdefault(rev, d["image_sha256"]) == d["image_sha256"]
        times = [d[key] for key in ("seconds","compile_seconds","warm_seconds","warm_compile_seconds")]
        assert all(math.isfinite(x) and x >= 0 for x in times)
        out.writerow([rev,family,scalar,trial,*(1000*x for x in times)])


def warm(records, study):
    types = ("Float32","Float64","ComplexF32","ComplexF64")
    if study == "small":
        grid = set(itertools.product(types, ("symm!", "hemm!"), "LR", (2,4,8,16,24,32,48,63)))
    elif study == "batch":
        grid = set(itertools.product((512,768), (8,16), "NT"))
    else:
        grid = {(t, f, n) for t in types for f in ("asum","nrm2","axpby","symv")
                for n in ((64,193) if f == "symv" else (1023,8192))}
    keys = {"small": ("type","kernel","side","n"), "batch": ("n","b","trans"),
            "unchanged": ("type","kernel","n")}[study]
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow(["seed", "qualified", "drift_pc", *keys, "base_bytes", "candidate_bytes", "ratio", "control"])
    check = module(STRUCTURED / "verify.py")
    script = {"small":"small_symm.jl", "batch":"batch.jl", "unchanged":"unchanged.jl"}[study]
    scripts = Path(__file__).resolve().parent
    paths = sorted(records.glob(study+"-*.toml.gz"))
    assert len(paths) >= 2
    revision = ("23d21f6dfaeb990cb5ad67cd67cb5f67ed8178bb" if study == "batch" else
                "55774b30ba1732b2837d52dcb89728ccbccfb70c")
    qualified_seeds = set()
    for path in paths:
        prefix = path.name.removesuffix(".toml.gz")
        seed = int(prefix.rsplit("-",1)[1])
        d = read(path)
        assert d["script_sha256"] == check.sha(scripts/script)
        assert d["timing_sha256"] == check.sha(scripts/"paired_trials.jl")
        assert d["blas_threads"] == 1
        drift = check.calibration_drift(d["calibration_before"], d["calibration_after"])
        assert math.isclose(drift, d["calibration_drift"])
        with (records / (prefix + "-power.csv")).open() as source:
            samples = list(csv.DictReader(source))
        assert len(samples) >= 2
        steady = all(r["ac"] == r["low_power_mode_off"] == "1" for r in samples)
        assert d["revision"] == revision
        assert d["cpu"] == "apple-m1" and d["julia"] == "1.13.0"
        qualified = steady and drift <= .05
        if qualified:
            qualified_seeds.add(seed)
        seen = set()
        for r in d["rows"]:
            assert r["seed"] == seed and len(r["ratios"]) == len(r["controls"]) == 24
            key = tuple(r[k] for k in keys)
            assert key not in seen and all(math.isfinite(x) and x > 0 for x in r["controls"]+r["ratios"])
            seen.add(key)
            assert r["allocations"] == [0,0]
            if study == "batch":
                assert r["sizes"][0] < r["sizes"][1]
            out.writerow([seed,int(qualified),100*drift,*key,*r["allocations"],median(r["ratios"]),median(r["controls"])])
        assert seen == grid
    assert len(qualified_seeds) >= 2, f"{study} needs two independently qualified seeds"


def small_pilot(records):
    """Summarize the two exploratory square-product sessions without a drift filter."""
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow("seed kernel type side n plain_bytes borrowed_bytes ratio control".split())
    types = ("Float32", "Float64", "ComplexF32", "ComplexF64")
    expected = {(t, "hemm!" if t.startswith("Complex") else "symm!", side, n)
                for t in types for side in "LR" for n in (2,4,8,16,24,32,48,63)}
    for seed in (8451, 8552):
        d = read(records / f"small-{seed}.toml")
        assert d["julia"] == "1.13.0" and d["cpu"] == "apple-m1" and d["revision"].startswith("55774b30")
        assert len(d["rows"]) == len(expected)
        assert {(r["type"],r["kernel"],r["side"],r["n"]) for r in d["rows"]} == expected
        for r in d["rows"]:
            assert r["seed"] == seed and r["reps"] > 0
            assert len(r["ratios"]) == len(r["controls"]) == 24
            assert all(math.isfinite(x) and x > 0 for x in r["ratios"] + r["controls"])
            out.writerow([seed,r["kernel"],r["type"],r["side"],r["n"],*r["allocations"],
                          median(r["ratios"]),median(r["controls"])])


def indexed(records):
    paths = sorted(records.glob("indexed-*.toml.gz"))
    assert len(paths) == 2
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow(["revision", "n", "alloc_bytes", "median_ms", "min_ms", "max_ms"])
    for path in paths:
        d = read(path)
        rev = path.name.removeprefix("indexed-").removesuffix(".toml.gz")
        assert d["commit"].startswith(rev) and d["cpu"] == "apple-m1" and d["julia"] == "1.13.0"
        assert [r["n"] for r in d["rows"]] == [1000,10000,30000]
        with (records / f"indexed-{rev}-power.csv").open() as stream:
            power = list(csv.DictReader(stream))
        assert len(power) >= 2 and all(r["ac"] == r["low_power_mode_off"] == "1" for r in power)
        for r in d["rows"]:
            times = [x*1000 for x in r["seconds"]]
            assert len(times) == 7 and all(math.isfinite(x) and x > 0 for x in times)
            assert r["seed"] == 2791 and r["bytes"] == 0
            out.writerow([d["commit"],r["n"],r["bytes"],median(times),min(times),max(times)])


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("study", choices=("trmm", "latency", "small", "batch", "unchanged", "indexed", "small-pilot"))
    p.add_argument("records", type=Path)
    p.add_argument("--rebuilt-image", action="store_true", help="allow a newly compiled candidate image")
    args = p.parse_args()
    if args.study == "trmm":
        trmm(args.records, not args.rebuilt_image)
    elif args.study == "small-pilot":
        small_pilot(args.records)
    elif args.study == "indexed":
        indexed(args.records)
    elif args.study == "latency":
        latency(args.records)
    else:
        warm(args.records, args.study)
