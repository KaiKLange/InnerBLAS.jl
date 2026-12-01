"""Run separate processes serially on macOS, sampling AC and Low Power Mode."""
import argparse
import csv
from datetime import datetime, timezone
import gzip
import json
import os
from pathlib import Path
import re
import subprocess
import tomllib

here = Path(__file__).resolve().parent

def now():
    return datetime.now(timezone.utc).isoformat()

def power():
    ac = "'AC Power'" in subprocess.check_output(["pmset", "-g", "batt"], text=True)
    mode = subprocess.check_output(["pmset", "-g", "live"], text=True)
    return ac, bool(re.search(r"^\s*lowpowermode\s+0\s*$", mode, re.M))

def run(job, script, args, project, depot, callers, folder, julia):
    env = dict(os.environ)
    if depot:
        env["JULIA_DEPOT_PATH"] = str(depot) + ":" + env["JULIA_DEPOT_PATH"]
    raw = folder / (job + ".toml")
    archive = raw.with_suffix(".toml.gz")
    powerfile = folder / (job + "-power.csv")
    if not archive.is_file():
        if raw.exists() or powerfile.exists():
            raise ValueError(f"unfinished session {job}: choose a fresh output directory")
        cmd = ["caffeinate","-is",julia,"--startup-file=no","--compiled-modules=existing",
               f"--project={project}",f"-t{callers}",str(here/script), *args, str(raw)]
        print(now(), job, flush=True)
        with powerfile.open("x") as stream, (folder/(job+".log")).open("x") as log:
            writer = csv.writer(stream, lineterminator="\n")
            writer.writerow(["utc","ac","low_power_mode_off"])
            def sample():
                ac, normal = power()
                writer.writerow([now(),int(ac),int(normal)])
                stream.flush()
                return ac and normal
            assert sample()
            with subprocess.Popen(cmd,env=env,stdout=log,stderr=subprocess.STDOUT) as proc:
                while proc.poll() is None:
                    try:
                        proc.wait(timeout=4)
                    except subprocess.TimeoutExpired:
                        sample()
                if proc.returncode:
                    raise RuntimeError(f"{job} failed: {(folder/(job+'.log')).read_text()[-2500:]}")
            sample()
        contents = raw.read_bytes()
        tomllib.loads(contents.decode())
        archive.write_bytes(gzip.compress(contents,mtime=0))
        raw.unlink()
    data = tomllib.loads(gzip.decompress(archive.read_bytes()).decode())
    with powerfile.open() as stream:
        steady = all(r["ac"] == r["low_power_mode_off"] == "1" for r in csv.DictReader(stream))
    return steady and data.get("calibration_drift", 0) <= 0.05

def main():
    p = argparse.ArgumentParser()
    p.add_argument("julia")
    p.add_argument("candidate", type=Path)
    p.add_argument("depot", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--attempts",type=int,default=8)
    opts = p.parse_args()
    opts.output.mkdir(exist_ok=True, parents=True)
    experiments = [("gemm32",2),("qr",1),("thin",1),("gemm64",2),("trsm32",2),
                   ("trsm128",2),("thin",2)]
    qualified = dict.fromkeys(experiments, 0)
    for attempt in range(opts.attempts):
        seed = 4111 + attempt*101
        if attempt < 2:
            run(f"profile-{seed}", "profile.jl",[str(seed)], opts.candidate/"bench",
                opts.depot,2,opts.output,opts.julia)
        for family, callers in experiments:
            if qualified[family,callers] >= 2:
                continue
            candidate = family == "thin"
            accepted = run(f"{family}-c{callers}-{seed}","paired.jl",[family,str(seed)],
                        opts.candidate/"bench" if candidate else "bench",
                        opts.depot if candidate else None, callers,opts.output,opts.julia)
            qualified[family,callers] += accepted
            print(f"{family} c{callers} qualified {qualified[family,callers]}",flush=True)

if __name__ == "__main__":
    main()
