"""Collect serial validation or calibrated M1 sessions using the benchmark project."""
import argparse
import importlib.util
import subprocess
import sys
import gzip
import tomllib
from pathlib import Path

HERE=Path(__file__).resolve().parent
GROUPS={"lu":1,"symv":1,"right-four":4,"right-pad":2,"left":1,"gemm":2}
SEEDS=(40177,51329)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode",choices=("check","time"))
    p.add_argument("project",type=Path)
    p.add_argument("output",type=Path)
    p.add_argument("julia")
    p.add_argument("groups",nargs="*",default=list(GROUPS))
    args=p.parse_args()
    repo=Path.cwd()
    sys.path.insert(0,str(repo/"bench/results/2026-12-01_m1_seven"))
    from verify import power_ok
    spec=importlib.util.spec_from_file_location("power_queue",repo/"bench/results/2026-11-30_m1_product_followup/queue.py")
    queue=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(queue)
    args.output.mkdir(parents=True,exist_ok=True)
    for seed in SEEDS[:1] if args.mode=="check" else SEEDS:
        for group in args.groups:
            callers=GROUPS[group]
            argv=[group,str(seed),args.mode]
            if args.mode=="check":
                output=args.output/(group+".toml")
                print("Validating",group,flush=True)
                with output.with_suffix(".log").open("w") as log:
                    subprocess.run([args.julia,"--startup-file=no","--compiled-modules=existing",
                         f"--project={args.project}",f"-t{callers}",str(HERE/"warm.jl"),*argv,str(output)],
                         stdout=log,stderr=subprocess.STDOUT,check=True)
                continue
            for attempt in range(8):
                name=f"{group}-{seed}-{attempt}"
                if not all(queue.power()):
                    raise SystemExit("AC and normal power mode are required for throughput timings.")
                if queue.run(name,str(HERE/"warm.jl"),argv,str(args.project),None,callers,
                             args.output,args.julia) and power_ok(args.output/(name+"-power.csv")):
                    data = tomllib.loads(gzip.decompress((args.output/(name+".toml.gz")).read_bytes()).decode())
                    if all(0 < t["process_ns"] <= 1.01*t["caller_ns"] for trials in
                           data.get("accelerate_threads", {}).values() for t in trials):
                        break
            else:
                print("Calibration unresolved:",group,seed,flush=True)
if __name__=="__main__":
    main()
