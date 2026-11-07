#!/usr/bin/env python3
"""Run validation and calibrated M1 studies serially, retaining logs and status.

Run from the repository with an absolute Julia executable:
  caffeinate -is python3 dev/run_m1_audit.py --julia /path/to/julia
Resume an unchanged tree with --resume. No Git writes or pushes are performed.
"""
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import time
import tomllib

ROOT = Path(__file__).resolve().parents[1]


def source_identity():
    # Resume only an identical checkout, including untracked inputs. Git HEAD
    # alone cannot distinguish two runs over different uncommitted changes.
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=ROOT)
    digest = hashlib.sha256(git("diff", "HEAD", "--binary"))
    for raw in git("ls-files", "--others", "--exclude-standard", "-z").split(b"\0"):
        if raw:
            path = ROOT / os.fsdecode(raw)
            digest.update(raw)
            digest.update(path.read_bytes())
    return {"commit": git("rev-parse", "HEAD").decode().strip(), "diff_sha256": digest.hexdigest()}


def timestamp():
    return dt.datetime.now(dt.timezone.utc).isoformat()


def retained_records(log):
    records = []
    for name in sorted(set(re.findall(r"[Rr]ecord: (\S+\.toml)", Path(log).read_text()))):
        path = Path(name)
        if not path.is_absolute():
            path = ROOT / path
        try:
            data = tomllib.loads(path.read_text())
        except (OSError, tomllib.TOMLDecodeError) as error:
            records.append({"path": str(path), "qualified": False, "error": str(error)})
            continue
        valid = all(row.get("check_passed", True) and not row.get("error") for row in data["rows"])
        compilation = data.get("suite") == "budget"
        qualified = (data.get("budget_pass", False) if compilation else
                     data.get("complete") and not data.get("disturbed", True))
        records.append({"path": str(path), "rows": len(data["rows"]),
            "kind": "compilation" if compilation else "calibrated_performance",
            "qualified": bool(qualified and not data.get("source_changed", False) and valid),
            "calibration_drift": data.get("calibration_drift"),
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
    return records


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
    output.mkdir(parents=True, exist_ok=True)
    status_path = output / "status.json"
    identity = source_identity()
    if args.resume:
        state = json.loads(status_path.read_text())
        if state["source"] != identity:
            raise SystemExit("Source changed; use a new output directory and revalidate.")
    else:
        if status_path.exists():
            raise SystemExit("Output already contains a run; use --resume or a new directory.")
        state = {"source": identity, "started": timestamp(), "jobs": {}, "complete": False}

    def save():
        # Replace atomically so an interrupted writer leaves a readable status.
        state["updated"] = timestamp()
        temporary = status_path.with_suffix(".tmp")
        temporary.write_text(json.dumps(state, indent=2, ensure_ascii=False) + "\n")
        temporary.replace(status_path)

    env = dict(os.environ, JULIA_IMAGE_THREADS="1", OPENBLAS_NUM_THREADS="1",
               JULIA_NUM_THREADS="1", JULIA_PKG_PRECOMPILE_AUTO="0", JULIA_PKG_OFFLINE="true",
               RETESTITEMS_NWORKER_THREADS="2", RETESTITEMS_MEMORY_THRESHOLD="0.65")
    for job in jobs:
        name = job["name"]
        if state["jobs"].get(name, {}).get("status") == "passed":
            continue
        if source_identity() != identity:
            state["error"] = "Source changed between jobs; stopped without measuring another tree."
            save()
            return 1
        entry = dict(job, status="running", started=timestamp(), log=str(output / f"{name}.log"))
        state["jobs"][name] = entry
        save()
        print(f"{timestamp()} START {name}", flush=True)
        start = time.monotonic()
        with open(entry["log"], "a") as log:
            process = subprocess.Popen(job["command"], cwd=ROOT, env=env, stdout=log,
                                       stderr=subprocess.STDOUT, start_new_session=True)
            entry["pid"] = process.pid
            save()
            try:
                result = process.wait(timeout=job["timeout_seconds"])
                entry["status"] = "passed" if result == 0 else "failed"
                entry["exit_code"] = result
            except (subprocess.TimeoutExpired, KeyboardInterrupt) as error:
                os.killpg(process.pid, signal.SIGTERM)
                try:
                    process.wait(timeout=20)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    process.wait()
                entry["status"] = "timeout" if isinstance(error, subprocess.TimeoutExpired) else "interrupted"
            entry["seconds"] = time.monotonic() - start
            entry["finished"] = timestamp()
            entry["records"] = retained_records(entry["log"])
            if source_identity() != identity:
                entry["status"] = "source_changed"
            save()
        print(f"{timestamp()} {entry['status'].upper()} {name}", flush=True)
        if entry["status"] != "passed":
            return 1
    state["complete"] = True
    save()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
