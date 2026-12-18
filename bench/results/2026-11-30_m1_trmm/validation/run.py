"""Run the packed TRMM regression items against the candidate in a private checkout."""
import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import tomllib

parser = argparse.ArgumentParser()
parser.add_argument("julia")
parser.add_argument("environment", type=Path, help="instantiated package test environment")
parser.add_argument("output",type=Path)
args = parser.parse_args()
p = args.output.resolve()
p.mkdir(exist_ok=False)
repo = Path.cwd()
parent = "ac59e72f023da1ecfebb22543e59e22135cffa5b"
patch = repo/"bench/results/2026-11-29_m1_two_caller_level3/drivers/diagonal-tile/candidate.patch"
env = dict(os.environ, JULIA_PKG_OFFLINE="true",OPENBLAS_NUM_THREADS="1",JULIA_IMAGE_THREADS="1")
tests = [("accuracy","--check-bounds=yes","^trmm!: accuracy$"),
         ("bits","--check-bounds=yes","^trmm!: the bits of trmv! on each column or row$"),
         ("quick","--check-bounds=yes","^trmm!: quick paths, mixed types and errors$"),
         ("allocation","--check-bounds=auto","^trmm!: allocation, concurrent calls and depth$"),
         ("bysize","--check-bounds=auto","^trmm!: BySize gives the bits of the default, and allocation$"),
         ("packed","--check-bounds=auto","^trmm!: packed and with a workspace, and allocation$"),
         ("fast_flags","--check-bounds=yes","^Fast: TRMM flags, thresholds and layouts$"),
         ("fast_transposed","--check-bounds=yes","^Fast: the real transposed TRMM packing rule$"),
         ("partial","--check-bounds=yes","^trmm!: packed partial row blocks take the tile of fewer vectors$")]
with tempfile.TemporaryDirectory(prefix="ib-trmm-validation-") as tmp:
    temp=Path(tmp).resolve()
    root=temp/"tree"
    root.mkdir()
    archive=temp/"src.tar"
    subprocess.run(["git","archive","--output",str(archive),parent,"src","ext","test","dev","Project.toml"],check=True)
    subprocess.run(["tar","-xf",str(archive),"-C",str(root)],check=True)
    subprocess.run(["patch","-s","-p1","-i",str(patch)],cwd=root/"src",check=True)
    source_hash=hashlib.sha256((root/"src/level3/trmm_packed.jl").read_bytes()).hexdigest()
    assert source_hash == "d635e632fe06508333b608c2f143eea1c94f90a70a183009f26b966fb4e3c883"
    testenv=temp/"environment"
    testenv.mkdir()
    shutil.copyfile(args.environment/"Project.toml",testenv/"Project.toml")
    manifest=(args.environment/"Manifest.toml").read_text()
    old=tomllib.loads(manifest)["deps"]["InnerBLAS"][0]["path"]
    anchored=manifest.replace('path = '+json.dumps(old),'path = '+json.dumps(str(root)))
    assert tomllib.loads(anchored)["deps"]["InnerBLAS"][0]["path"]==str(root)
    (testenv/"Manifest.toml").write_text(anchored)
    depot = temp/"depot"
    depot.mkdir()
    env["JULIA_DEPOT_PATH"]=str(depot)+":"+env["JULIA_DEPOT_PATH"]
    # Validate the actual source path even when another version of the package
    # with the same UUID is available in the shared dependency cache.
    launch = 'using InnerBLAS; @assert realpath(dirname(pathof(InnerBLAS))) == realpath("src"); include("test/runtests.jl")'
    results = []
    for name,bounds,pattern in tests:
        with (p/(name+".log")).open("x") as log:
            start=time.monotonic()
            cmd=[args.julia,"--startup-file=no","--compiled-modules=existing","-t2",bounds,"--project="+str(testenv),"-e",launch,pattern]
            proc=subprocess.run(cmd,cwd=root,env=env,stdout=log,stderr=subprocess.STDOUT)
        result=dict(item=name,bounds=bounds,pattern=pattern,seconds=time.monotonic()-start,exit=proc.returncode)
        if proc.returncode==0:
            log_text=(p/(name+".log")).read_text()
            labels=re.findall(r'\| DONE\s+\(1/1\) test item "([^"]+)"',log_text)
            assert len(labels)==1 and re.fullmatch(pattern,labels[0]), name
            counts=re.search(r"^InnerBLAS\s*\|\s*(\d+)\s+(\d+)\s+",log_text,re.M)
            assert counts and int(counts[1])>0 and counts[1]==counts[2], name
            result.update(label=labels[0],assertions=int(counts[1]))
        results.append(result)
        (p/"status.json").write_text(json.dumps(dict(parent=parent,candidate_sha256=source_hash,tests=results),indent=2)+"\n")
        if proc.returncode:
            raise SystemExit(proc.returncode)
