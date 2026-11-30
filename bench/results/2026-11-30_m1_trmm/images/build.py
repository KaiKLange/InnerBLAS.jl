"""Build and inspect fresh parent/candidate package images in balanced order on macOS."""
import argparse
import csv
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import threading
import time
import tomllib

parser = argparse.ArgumentParser()
parser.add_argument("julia")
parser.add_argument("output", type=Path)
args = parser.parse_args()
out = args.output.resolve()
out.mkdir(parents=True, exist_ok=False)
here = Path(__file__).resolve().parent
repo = Path.cwd()
parent = "be3e22b6143c76eb52b6f64f32482702a5f8c824"
study = repo / "bench/results/2026-11-29_m1_two_caller_level3/drivers/diagonal-tile"
checker = repo / "bench/results/2026-11-28_m1_compilation/placement-zero-repeat/placement_check_bits.jl"
patch = study / "candidate.patch"
files = ["src", "ext", "Project.toml", "bench/Project.toml", "bench/Manifest.toml", "dev/check_helpers.jl"]
files += [p for p in subprocess.check_output(["git","ls-tree","-r","--name-only",parent,"--","bench"],text=True).splitlines()
          if p.endswith(".jl") and not p.startswith("bench/results/")]
def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def utc():
    return datetime.now(timezone.utc).isoformat()

def store(path, data):
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2)+"\n")
    tmp.replace(path)

def power():
    ac = "'AC Power'" in subprocess.check_output(["pmset","-g","batt"],text=True)
    mode = subprocess.check_output(["pmset","-g","live"],text=True)
    return ac, bool(re.search(r"^\s*lowpowermode\s+0\s*$",mode,re.M))

def build(name, variant, root, depot):
    env = dict(os.environ, JULIA_DEPOT_PATH=str(depot)+":"+os.environ["JULIA_DEPOT_PATH"],
               JULIA_IMAGE_THREADS="1", JULIA_NUM_PRECOMPILE_TASKS="1", OPENBLAS_NUM_THREADS="1")
    base = [args.julia,"--startup-file=no","--project=bench","--threads=1"]
    def run(cmd, log):
        with (out/log).open("x") as log_file:
            subprocess.run(cmd, cwd=root, env=env, stdout=log_file, stderr=subprocess.STDOUT,check=True)
    src = root/"src/level3/trmm_packed.jl"
    if variant == "candidate":
        subprocess.run(["patch","-s","-p1","-i",str(patch)],cwd=root/"src",check=True)
    source_sha = sha(src)
    assert source_sha == {"parent":"c74aa6826269317c74552b6077d78dfacbbaff4c165bae23d6d216b84d851c18",
                          "candidate":"d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883"}[variant]
    start = time.monotonic()
    code = 'id=Base.identify_package("InnerBLAS"); Base.compilecache(id); using InnerBLAS; println(Base.pkgorigins[id].cachepath)'
    run(["/usr/bin/time","-l",*base,"-e",code],name+"-build.log")
    elapsed = time.monotonic()-start
    lines = (out/(name+"-build.log")).read_text().splitlines()
    cache = next(Path(line) for line in lines if line.startswith("/") and line.endswith(".ji"))
    cache = cache.resolve()
    assert cache.is_relative_to(depot) and cache.is_file()
    native = cache.with_suffix(".dylib")
    rss = next(int(s.split()[0]) for s in lines if "maximum resident set size" in s)
    result = dict(variant=variant,source_sha256=source_sha,image_sha256=sha(native),ji_bytes=cache.stat().st_size,
                  native_bytes=native.stat().st_size,build_seconds=elapsed,peak_rss_bytes=rss,first_calls=[])
    for i in range(5):
        log = f"{name}-first-{i}.toml"
        run([*base,"--compiled-modules=existing",str(here/"first_call.jl"),str(cache)],log)
        row = tomllib.loads((out/log).read_text())
        assert row["reference_bits"] and row["allocated"]==0
        result["first_calls"].append(row)
    log = name+"-validation.toml"
    run([*base,"--compiled-modules=existing",str(checker),str(out/log)], name+"-checks.log")
    checks = tomllib.loads((out/log).read_text())
    assert Path(checks["image"]).resolve()==cache and checks["validated"] and checks["cases"]==1974
    result["validated_cases"] = checks["cases"]
    result["outputs_sha256"] = checks["outputs_sha256"]
    result["warm_runs"] = []
    for seed in (2273, 2281):
        for callers in (1, 2):
            record = f"{name}-warm-{callers}-{seed}.toml"
            cmd = [args.julia,"--startup-file=no","--compiled-modules=existing","--project=bench",
                   f"--threads={callers}",str(here/"image_times.jl"),str(cache),str(callers),str(seed),str(out/record)]
            run(cmd,record+".log")
            data = tomllib.loads((out/record).read_text())
            assert len(data["rows"]) == 93
            result["warm_runs"].append(dict(file=record,sha256=sha(out/record),drift=data["drift"]))
    return result

result = dict(parent=parent,patch_sha256=sha(patch),probe_sha256=sha(here/"first_call.jl"),
              warm_script_sha256=sha(here/"image_times.jl"),builder_sha256=sha(Path(__file__)),validation_sha256=sha(checker),builds={})
with (out/"power.csv").open("x") as stream:
    writer = csv.writer(stream,lineterminator="\n")
    writer.writerow(["utc","build","ac","low_power_mode_off"])
    for i,variant in enumerate(("parent","candidate","candidate","parent"),1):
        if shutil.disk_usage(out).free < 8*1024**3:
            raise RuntimeError("Insufficient disk space for isolated package image")
        name = f"{i}-{variant}"
        def sample():
            ac, normal = power()
            writer.writerow([utc(),name,int(ac),int(normal)])
            stream.flush()
            return ac and normal
        assert sample(), "Connect AC and disable Low Power Mode before build"
        stop = threading.Event()
        def monitor():
            while not stop.wait(15):
                sample()
        watcher = threading.Thread(target=monitor,daemon=True)
        watcher.start()
        started = utc()
        store(out/"status.json",dict(current=name,started=started,completed=list(result["builds"])))
        try:
            with tempfile.TemporaryDirectory(prefix="ib-trmm-image-") as temporary:
                root = Path(temporary).resolve()/"tree"
                depot = Path(temporary).resolve()/"depot"
                root.mkdir()
                depot.mkdir()
                tar = Path(temporary)/"source.tar"
                subprocess.run(["git","archive","--output",str(tar),parent,*files],check=True)
                subprocess.run(["tar","-xf",str(tar),"-C",str(root)],check=True)
                row = build(name,variant,root,depot)
        finally:
            stop.set()
            watcher.join()
        row.update(started=started,finished=utc())
        assert sample()
        result["builds"][name] = row
        store(out/"results.json",result)
    assert len({r["outputs_sha256"] for r in result["builds"].values()})==1
    store(out/"status.json",dict(current=None,completed=list(result["builds"])))
