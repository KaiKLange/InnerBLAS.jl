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
# The isolated build below verifies its extracted source against the pinned commit.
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
    files = subprocess.check_output(["git","ls-tree","-r","--name-only",commit,"--","bench"],text=True).splitlines()
    harness = [f for f in files if f.endswith(".jl") and not f.startswith("bench/results/")]
    paths = ["src", "ext", "Project.toml", "bench/Project.toml", "bench/Manifest.toml",
             "dev/check_helpers.jl", *harness]
    subprocess.run(["git", "archive", "--output", str(tar), commit, *paths], check=True)
    subprocess.run(["tar", "-xf", str(tar), "-C", str(root)], check=True)
    entries = subprocess.check_output(["git","ls-tree","-rz",commit,"--",*paths]).split(b"\0")
    expected = {}
    for entry in filter(None,entries):
        info,path = entry.split(b"\t",1)
        mode,kind,blob = info.split()
        assert kind == b"blob" and mode in (b"100644",b"100755")
        expected[os.fsdecode(path)] = blob.decode()
    extracted = {f.relative_to(root).as_posix() for f in root.rglob("*") if f.is_file()}
    assert extracted == set(expected)
    for name,blob in expected.items():
        content = (root/name).read_bytes()
        assert hashlib.sha1(b"blob "+str(len(content)).encode()+b"\0"+content).hexdigest() == blob
    source_manifest = json.dumps(expected,sort_keys=True,indent=2)+"\n"
    (target/"pinned-files.json").write_text(source_manifest)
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
    metadata = dict(source=commit, harness_commit=host_commit, padding=opts.build, module_sha256=sha(root/"src/InnerBLAS.jl"), image_sha256=sha(binary), pinned_manifest_sha256=sha(target/"pinned-files.json"), image_bytes=binary.stat().st_size, image_threads=1, seed=1, runs=[])
    checker = Path(__file__).resolve().with_name("placement_check_bits.jl")
    checks = target / "validation.toml"
    run(["--compiled-modules=existing", str(checker), str(checks)], "validation.log")
    validation = tomllib.loads(checks.read_text())
    assert validation["validated"] and validation["image"] == str(ji)
    assert validation["orders"] == [2, 4, 8, 16, 32, 64, 128]
    assert validation["cases"] == 1974
    assert validation["outputs_sha256"] == "ebf523ca60efa985b55701b74e8bfa4020706111f9fd401f10eaebab0b6d7a0d"
    metadata["validation_sha256"] = sha(checks)
    metadata["checker_sha256"] = sha(checker)
    # Retain every attempt, keeping the first two qualified process runs
    # of this exact binary. A rebuild has a new identity.
    accepted = 0
    for i in range(1, 5):
        csv = target / f"run-{i}.csv"
        cal = target / f"calibration-{i}.toml"
        run(["--compiled-modules=existing", str(Path(__file__).resolve().with_name("placement_run.jl")), str(root), str(csv), str(cal)], f"run-{i}.log")
        session = tomllib.loads(cal.read_text())
        assert session["image_threads"] == 1 and session["image_target"] == "apple-m1"
        assert ("# image=" + str(ji)) in csv.read_text().splitlines()
        assert sum(1 for line in csv.read_text().splitlines() if not line.startswith("#")) - 1 == validation["cases"]
        metadata["runs"].append(dict(file=csv.name, sha256=sha(csv), calibration=cal.name, drift=session["drift"]))
        accepted += session["drift"] <= 0.05
        if accepted == 2:
            break
    metadata["qualified_processes"] = accepted
    metadata["outputs_sha256"] = validation["outputs_sha256"]
    if accepted < 2:
        metadata["type_runs"] = []
        slice_script = Path(__file__).resolve().with_name("placement_by_type.jl")
        metadata["type_script_sha256"] = sha(slice_script)
        for t in ("Float32","Float64","ComplexF32","ComplexF64"):
            for attempt in (1,2):
                csv = target / f"slice-{t}-{attempt}.csv"
                cal = target / f"slice-{t}-{attempt}.toml"
                run(["--compiled-modules=existing",str(slice_script),str(root),str(csv),str(cal),t],f"slice-{t}-{attempt}.log")
                session=tomllib.loads(cal.read_text())
                assert session["image_threads"]==1 and session["image_target"]=="apple-m1" and session["eltype"]==t
                lines=csv.read_text().splitlines()
                assert "# image="+str(ji) in lines
                rows=[line.split(",") for line in lines if not line.startswith("#")][1:]
                assert rows and all(row[1]==t for row in rows)
                metadata["type_runs"].append(dict(eltype=t,attempt=attempt,file=csv.name,sha256=sha(csv),calibration=cal.name,drift=session["drift"]))
    (target / "build.json").write_text(json.dumps(metadata, indent=2)+"\n")
