"""Run with a clean checkout as cwd and a native package image in JULIA_DEPOT_PATH."""
import argparse
from contextlib import chdir
import importlib.util
import itertools
import fcntl
import os
from pathlib import Path
import random
import time

from verify import power_ok

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("power_queue", HERE.parent / "2026-11-30_m1_product_followup/queue.py")
queue = importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("julia")
    parser.add_argument("output", type=Path)
    parser.add_argument("families", nargs="+", choices=["images", "cold", "qr", "batch", "tri", "small", "precision"])
    parser.add_argument("--wait-for-power",action="store_true",
                        help="wait for AC and normal power mode between sessions")
    parser.add_argument("--candidate",type=Path,help="checkout with the experimental workload")
    parser.add_argument("--candidate-depot",type=Path,help="depot of the native candidate image")
    parser.add_argument("--patch",type=Path,help="exact Git diff for the experimental checkout")
    opts = parser.parse_args()
    if "images" in opts.families:
        if not all((opts.candidate,opts.candidate_depot,opts.patch)):
            parser.error("images requires --candidate, --candidate-depot and --patch")
        opts.candidate,opts.candidate_depot,opts.patch = (
            p.resolve(strict=True) for p in (opts.candidate,opts.candidate_depot,opts.patch))
    out = opts.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    with (out / "queue.lock").open("a") as lock:
        fcntl.flock(lock,fcntl.LOCK_EX | fcntl.LOCK_NB)
        studies(opts,out)


def studies(opts,out):
    baseline = Path.cwd()

    def session(job, script, args, callers, folder=out, depot=None):
        folder.mkdir(exist_ok=True)
        if not (folder / (job+".toml.gz")).exists() and not all(queue.power()):
            if not opts.wait_for_power:
                raise RuntimeError("timings require AC power and Low Power Mode off")
            print(f"Waiting for AC and normal power mode before {job}",flush=True)
            while not all(queue.power()):
                time.sleep(30)
        accepted = queue.run(job,str(HERE/script),args,os.path.abspath("bench"),depot,callers,folder,opts.julia)
        return accepted and power_ok(folder / (job+"-power.csv"))

    missing = []
    for family in opts.families:
        if family == "images":
            for trial in range(3):
                cases = list(itertools.product(("baseline","candidate"),("integer","native")))
                random.Random(3511+trial).shuffle(cases)
                for image,scalar in cases:
                    candidate = image == "candidate"
                    with chdir(opts.candidate if candidate else baseline):
                        os.environ["INNERBLAS_WORKLOAD_PATCH"] = str(opts.patch) if candidate else ""
                        for attempt in range(5):
                            job = f"cold-image-{trial}-{scalar}-{attempt}"
                            if session(job,"cold.jl",["cold",scalar],1,out/image,
                                       opts.candidate_depot if candidate else None):
                                break
                        else:
                            raise RuntimeError(f"power changed during {image} image probes")
            os.environ.pop("INNERBLAS_WORKLOAD_PATCH",None)
            continue
        if family == "cold":
            cases = list(itertools.product(("cold","copy","gemm","resolved","precompile"),("integer","native")))
            for trial in range(3):
                random.Random(6401+trial).shuffle(cases)
                for stage, scalar in cases:
                    job = f"cold-{trial}-{stage}-{scalar}"
                    for attempt in range(5):
                        name = job if attempt == 0 else f"{job}-retry{attempt}"
                        if session(name,"cold.jl",[stage,scalar],1):
                            break
                    else:
                        raise RuntimeError(f"power changed in five attempts at {job}")
            continue
        for callers in ((1,2) if family == "batch" else (1,)):
            accepted = 0
            for seed in range(9803,10914,101):
                accepted += session(f"{family}-{callers}-{seed}","pairs.jl",[family,str(seed)],callers)
                if accepted == 2:
                    break
            if accepted < 2:
                missing.append(f"{family} with {callers} callers ({accepted}/2)")
    if missing:
        raise RuntimeError("Insufficient qualified repeats: "+", ".join(missing))


if __name__ == "__main__":
    main()
