"""Build an isolated image for one placement and run two fresh processes against it."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import tomllib
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("julia")
parser.add_argument("build", type=int)
parser.add_argument("output", type=Path)
parser.add_argument("--source", help="revision for all image-placement builds")
opts = parser.parse_args()
repo = Path.cwd()
host_commit = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
commit = subprocess.check_output(["git","rev-parse","--verify",(opts.source or host_commit)+"^{commit}"],text=True).strip()
subprocess.run(["git","diff","--quiet",commit,host_commit,"--","src","ext","Project.toml","bench",":(exclude)bench/results"],check=True)
target = opts.output.resolve() / f"placement-{opts.build}"
target.mkdir(parents=True, exist_ok=True)
env = os.environ.copy()
if shutil.disk_usage(target).free < 8 * 1024**3:
    raise SystemExit("Less than 8 GiB free")
def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()
with tempfile.TemporaryDirectory(prefix="innerblas-placement-", dir="/private/tmp") as tmp:
    root = Path(tmp) / "tree"
    depot = Path(tmp) / "depot"
    root.mkdir()
    depot.mkdir()
    env["JULIA_DEPOT_PATH"] = str(depot) + ":" + env["JULIA_DEPOT_PATH"]
    env["JULIA_IMAGE_THREADS"] = "1"
    tar = Path(tmp) / "sources.tar"
    subprocess.run(["git", "archive", "--output", str(tar), commit, "src", "ext", "Project.toml", "bench/Project.toml", "bench/Manifest.toml", "bench/placement.jl"], check=True)
    subprocess.run(["tar", "-xf", str(tar), "-C", str(root)], check=True)
    jl = [opts.julia, "--startup-file=no", "--project=bench", "--threads=1"]
    def run(args, log):
        with (target / log).open("w") as f:
            subprocess.run([*jl, *args], cwd=root, env=env, stdout=f, stderr=subprocess.STDOUT, check=True)
    if opts.build:
        run(["bench/placement.jl", "pad", str(root), str(opts.build)], "pad.log")
    run(["-e", 'id=Base.identify_package("InnerBLAS"); Base.compilecache(id); using InnerBLAS; println(Base.pkgorigins[id].cachepath)'], "build.log")
    ji = Path((target / "build.log").read_text().splitlines()[-1])
    assert ji.is_relative_to(depot) and ji.is_file()
    binary = ji.with_suffix(".dylib")
    assert binary.is_file()
    metadata = dict(source=commit, harness_commit=host_commit, padding=opts.build, module_sha256=sha(root/"src/InnerBLAS.jl"), image_sha256=sha(binary), image_bytes=binary.stat().st_size, image_threads=1, seed=1, runs=[])
    checker = Path(__file__).resolve().with_name("placement_check.jl")
    checks = target / "validation.toml"
    run(["--compiled-modules=existing", str(checker), str(checks)], "validation.log")
    validation = tomllib.loads(checks.read_text())
    assert validation["validated"] and validation["image"] == str(ji)
    assert validation["orders"] == [2, 4, 8, 16, 32, 64, 128]
    metadata["validation_sha256"] = sha(checks)
    metadata["checker_sha256"] = sha(checker)
    # Retain every attempt, keeping the first two qualified process runs
    # of this exact binary. A rebuild has a new identity.
    accepted = 0
    for i in range(1, 5):
        csv = target / f"run-{i}.csv"
        cal = target / f"calibration-{i}.toml"
        run(["--compiled-modules=existing", str(Path(__file__).resolve().with_name("placement_run.jl")), str(repo), str(csv), str(cal)], f"run-{i}.log")
        session = tomllib.loads(cal.read_text())
        assert session["image_threads"] == 1 and session["image_target"] == "apple-m1"
        assert ("# image=" + str(ji)) in csv.read_text().splitlines()
        assert sum(1 for line in csv.read_text().splitlines() if not line.startswith("#")) - 1 == validation["cases"]
        metadata["runs"].append(dict(file=csv.name, sha256=sha(csv), calibration=cal.name, drift=session["drift"]))
        accepted += session["drift"] <= 0.05
        if accepted == 2:
            break
    metadata["qualified_processes"] = accepted
    (target / "build.json").write_text(json.dumps(metadata, indent=2)+"\n")
