#!/usr/bin/env python3
"""Run validation and calibrated M1 studies serially, retaining logs and status.

Run from the repository with an absolute Julia executable:
  caffeinate -is python3 dev/run_m1_audit.py --julia /path/to/julia
Resume an unchanged tree with --resume. No Git writes or pushes are performed.
The job loop is that of dev/run_queue.py; this file holds the M1 job list, which
assumes that the root, bench and test environments are installed (it runs offline).
"""
import argparse
import importlib.util
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _load_queue():
    # The generic runner of dev/run_queue.py: the source identity, the records of
    # a log and the resumable job loop.
    spec = importlib.util.spec_from_file_location("run_queue", Path(__file__).with_name("run_queue.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


queue = _load_queue()
source_identity = queue.source_identity
timestamp = queue.timestamp
retained_records = queue.retained_records


def audit_jobs(julia, output):
    base = [julia, "--startup-file=no", "--project=."]
    jobs = []

    def add(name, command, timeout=7200):
        jobs.append({"name": name, "command": command, "timeout_seconds": timeout})

    def test(name, patterns, sweep=False):
        args = ["--workers=1", *(["--sweep"] if sweep else []), patterns]
        code = ("using Pkg; Pkg.test(; test_args=" + json.dumps(args, ensure_ascii=False) +
                ', julia_args=["--check-bounds=yes", "--threads=2"])')
        add(name, base + ["-e", code])

    add("precompile", base + ["-e", "using Pkg; Pkg.instantiate(); Pkg.precompile()"])
    test("core", "test metadata|factorization roles|AD helpers|harness: budget|harness: compilation catalogue|"
         "harness: triangle reuse|profile sweeps: catalogue|gemm tile:|symv!, hemv!: accuracy|"
         "guard pages: kernels with a triangle|precompiled kernels")
    test("ad", "^Enzyme rules: (gemm! and trsm!|symm!, hemm!)|β terms in the compute type|"
         "Fast coverage: narrow active matrix derivatives")
    test("factorizations", "^(getrf!|trtri!|sygst!|hegst!|Fast coverage: factorization wrappers)")
    bench = [julia, "--startup-file=no", "--project=bench", "--threads=1"]
    for part in ("triangle", "row_shapes"):
        for element in ("Float64", "ComplexF64", "Float32", "ComplexF32"):
            add(f"{part}-{element}", bench + ["bench/simplification_study.jl", part, element, "0.03"])
    for seed in (711, 712):
        add(f"paired-fast-{seed}", bench + ["bench/paired_fast.jl", str(seed), "0.02"])
    for suite in ("level1_focus", "level2_focus", "level3_focus"):
        add(suite, bench + ["bench/compare.jl", suite,
            "--eltypes=Float32,Float64,ComplexF32,ComplexF64", "--backends=innerblas,openblas",
            "--callers=1,2", "--passes=2", "--seconds=0.03", "--rounds=20",
            "--out=" + str(output / "records")], timeout=14400)
    add("compilation-budget", bench + ["bench/budget.jl", "--repeats=1", "--image-threads=1",
        "--eltypes=Float64,ComplexF64", "--kernels=^(dotc|core .*trtri.*)$",
        "--out=" + str(output / "records")])
    test("parameter-sweeps", "gemm tile:|profile algorithms: allocation|"
         "guard pages: triangle sweep|harness: Level 1 study checks|"
         "Enzyme rules: gemm! and trsm!", sweep=True)
    return jobs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--julia", required=True)
    parser.add_argument("--out", type=Path, default=ROOT / "doc/measurements/m1-simplification")
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()
    output = args.out.resolve()
    jobs = audit_jobs(args.julia, output)
    if args.list:
        print(json.dumps(jobs, indent=2, ensure_ascii=False))
        return 0
    identity = source_identity()

    def environment(job):
        return dict(os.environ, JULIA_IMAGE_THREADS="1", OPENBLAS_NUM_THREADS="1",
                    JULIA_NUM_THREADS="1", JULIA_PKG_PRECOMPILE_AUTO="0",
                    JULIA_PKG_OFFLINE="true", RETESTITEMS_NWORKER_THREADS="2",
                    RETESTITEMS_MEMORY_THRESHOLD="0.65")

    return queue.run_jobs(jobs, output, args.resume, identity, environment=environment)


if __name__ == "__main__":
    raise SystemExit(main())
