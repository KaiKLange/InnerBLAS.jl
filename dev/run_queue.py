#!/usr/bin/env python3
"""Run the validation and measurement queue of one machine serially and resumably.

Run from the repository with an absolute Julia executable, for example in tmux on a
rented host (bench/README.md, section "Rented machines"):

  python3 dev/run_queue.py --julia "$(which julia)" --machine-label zen4-c7a \\
      --backends innerblas,innerblas-fast,innerblas-tuned,openblas,mkl,aocl \\
      --workers 8 --cpus 2,3 --numa-node 0

The phases run in the order setup, correctness, digests, calibrate, compare,
tuning; --phases selects some of them. A preflight of the machine runs first on
every start and is saved with the status. Resume an interrupted queue on an
unchanged tree with --resume; --list prints the jobs. No Git writes are made.
Only the setup phase may use the network: every later job runs with
JULIA_PKG_OFFLINE=true. Timed jobs run with JULIA_IMAGE_THREADS=1, with
--compiled-modules=existing, pinned with taskset (and numactl with
--numa-node); a timed job whose record states a package image of more than one
partition (image_threads != 1) fails.
"""
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import subprocess
import sys
import time
import tomllib

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "bench"))
from record_checks import checked_row

PHASES = ("setup", "correctness", "digests", "calibrate", "compare", "tuning")
BLAS_TYPES = ("Float32", "Float64", "ComplexF32", "ComplexF64")
COMPARE_SUITES = ("level1_focus", "level2_focus", "level3_focus", "factorization",
                  "compositions", "factorization_extended")


def source_identity():
    # Resume only an identical checkout, including untracked inputs. Git HEAD
    # alone cannot distinguish two runs over different uncommitted changes.
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=ROOT)
    digest = hashlib.sha256()

    def field(value):
        digest.update(len(value).to_bytes(8, "big"))
        digest.update(value)

    field(git("diff", "HEAD", "--binary"))
    for raw in git("ls-files", "--others", "--exclude-standard", "-z").split(b"\0"):
        if raw:
            path = ROOT / os.fsdecode(raw)
            field(raw)
            field(b"link" if path.is_symlink() else b"file")
            field(os.readlink(os.fsencode(path)) if path.is_symlink() else path.read_bytes())
    return {"commit": git("rev-parse", "HEAD").decode().strip(), "diff_sha256": digest.hexdigest()}


def timestamp():
    return dt.datetime.now(dt.timezone.utc).isoformat()


def record_qualification(data):
    suite = data.get("suite", "")
    rows = data.get("rows")
    stable = (data.get("source_changed", False) is False
              and data.get("disturbed", False) is False)
    if suite in ("calibration", "calibration-stability"):
        snapshots = ["calibration_before"]
        if suite == "calibration-stability":
            snapshots.append("calibration_after")
        valid = all(isinstance(data.get(key), dict)
                    and data[key].get("calibration_complete") is True for key in snapshots)
        return "calibration", (stable and rows == [] and valid
                               and data.get("complete", True) is True)
    has_rows = isinstance(rows, list) and bool(rows) and all(isinstance(r, dict) for r in rows)
    if suite == "budget":
        return "compilation", (stable and has_rows and data.get("budget_pass") is True
                               and all("error" not in row for row in rows))
    if suite == "defaults":
        # Candidate timings have no numerical or allocation checks.
        return "tuning", False
    valid = (stable and data.get("disturbed") is False and data.get("complete") is True
             and data.get("failures", 0) == 0 and has_rows)
    if not valid:
        return "calibrated_performance", False
    return "calibrated_performance", all(checked_row(data, row) for row in rows)


def retained_records(log, output):
    """The measurement records that a job's log names, with their qualification."""
    records = []
    names = re.findall(r"[Rr]ecord: ([^\r\n]+?\.toml)(?=[;\s]|$)", Path(log).read_text())
    for name in sorted(set(names)):
        path = ROOT / name
        try:
            contents = path.read_bytes()
            data = tomllib.loads(contents.decode("utf-8"))
        except (OSError, UnicodeDecodeError, tomllib.TOMLDecodeError) as error:
            records.append({"path": str(path), "qualified": False, "error": str(error)})
            continue
        # Some tuning scripts write to the shared measurement directory.
        # Keep those bytes with the queue even after the host is released.
        if not path.is_relative_to(output):
            target = output / "records" / hashlib.sha256(contents).hexdigest() / path.name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(contents)
            path = target
        path = path.relative_to(output)
        kind, qualified = record_qualification(data)
        rows = data.get("rows")
        records.append({"path": str(path), "rows": len(rows) if isinstance(rows, list) else 0,
            "kind": kind, "qualified": qualified, "calibration_drift": data.get("calibration_drift"),
            "image_threads": data.get("image_threads"),
            "sha256": hashlib.sha256(contents).hexdigest()})
    return records


def records_intact(entry, output):
    """A job can reuse each retained file only while its bytes match the manifest."""
    if "records" not in entry:
        return False
    if "expected_records" in entry and len(entry["records"]) != entry["expected_records"]:
        return False
    for record in entry["records"]:
        try:
            with open(output / record["path"], "rb") as stream:
                if hashlib.file_digest(stream, "sha256").hexdigest() != record.get("sha256"):
                    return False
        except OSError:
            return False
    return True


def image_threads_failures(records):
    """The records of a timed job that were measured with another image partitioning."""
    return [r["path"] for r in records
            if r.get("kind") in ("calibrated_performance", "calibration", "tuning")
            and r.get("image_threads") != 1]


# Preflight -----------------------------------------------------------------

def read_text(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return None


def command_output(command):
    if shutil.which(command[0]) is None:
        return None
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=60).stdout
    except (OSError, subprocess.TimeoutExpired):
        return None


def sysfs_caches(root=Path("/sys/devices/system/cpu/cpu0/cache")):
    """The cache indices of CPU 0 and whether every one has the four files that the
    calibration reads (bench/machine.jl, linux_cache_levels)."""
    caches, complete = [], root.is_dir()
    for index in sorted(root.glob("index*")) if root.is_dir() else []:
        entry = {name: read_text(index / name) for name in
                 ("level", "type", "size", "shared_cpu_list")}
        complete &= all(value is not None for value in entry.values())
        caches.append(entry)
    return {"indices": caches, "complete": bool(caches) and complete}


def preflight():
    """The state of the machine before any job: cache metadata, clocks, pages, topology."""
    cpu = Path("/sys/devices/system/cpu")
    info = {
        "time_utc": timestamp(), "platform": platform.platform(), "machine": platform.machine(),
        "python": sys.version.split()[0], "caches": sysfs_caches(),
        "cpufreq": {name: read_text(cpu / "cpu0/cpufreq" / name) for name in
                    ("scaling_driver", "scaling_governor", "energy_performance_preference",
                     "scaling_min_freq", "scaling_max_freq", "cpuinfo_max_freq")},
        "boost": read_text(cpu / "cpufreq/boost"),
        "intel_no_turbo": read_text(cpu / "intel_pstate/no_turbo"),
        "amd_pstate_status": read_text(cpu / "amd_pstate/status"),
        "transparent_hugepage": read_text("/sys/kernel/mm/transparent_hugepage/enabled"),
        "smt_control": read_text(cpu / "smt/control"),
        "lscpu": command_output(["lscpu"]),
        "lscpu_caches": command_output(["lscpu", "-C"]),
        "numactl": command_output(["numactl", "-H"]),
        "meminfo_total": next((line for line in (read_text("/proc/meminfo") or "").splitlines()
                               if line.startswith("MemTotal")), None),
        "tools": {tool: shutil.which(tool) is not None for tool in
                  ("nm", "taskset", "numactl", "lscpu", "git")},
        "julia_llvm_args": os.environ.get("JULIA_LLVM_ARGS", ""),
    }
    problems = []
    if platform.system() == "Linux" and not info["caches"]["complete"]:
        lscpu = info["lscpu_caches"] or ""
        if not re.search(r"\b(Data|Unified)\b", lscpu):
            problems.append("no cache metadata in sysfs or lscpu -C: every calibrated "
                            "record would be marked disturbed")
    if not info["tools"]["nm"]:
        problems.append("nm (binutils) is missing: records cannot state image_threads")
    if platform.system() == "Linux" and not info["tools"]["taskset"]:
        problems.append("taskset is missing: timed jobs cannot be pinned")
    info["problems"] = problems
    return info


def register_file():
    """The register file of the study scripts' profile: :neon on AArch64, :avx512 on
    x86 with AVX-512F, and :avx2 otherwise."""
    if platform.machine().lower() in ("aarch64", "arm64"):
        return "neon"
    flags = read_text("/proc/cpuinfo") or ""
    return "avx512" if re.search(r"\bavx512f\b", flags) else "avx2"


# Jobs ----------------------------------------------------------------------

def queue_jobs(args, output, cpu_name):
    """The jobs of the selected phases, in order. A job is a dict with name, phase,
    command, timeout_seconds, and the flags timed (pinned, image partitioning checked),
    online (network allowed), allow_failure (its failure is data) and stop_on_failure
    (a failure of a setup, correctness or digest job stops the queue; a failed
    measurement does not). The runner creates the directories in makedirs before the
    command starts."""
    julia = args.julia
    jobs = []
    phases = set(args.phases)
    records = str(output / "records")
    callers = sorted({1, args.callers})
    caller_list = ",".join(map(str, callers))
    threads = str(max(callers))
    eltypes = ",".join(args.eltypes)
    pin = []
    if args.numa_node is not None:
        pin += ["numactl", f"--cpunodebind={args.numa_node}", f"--membind={args.numa_node}"]
    if args.cpus:
        pin += ["taskset", "-c", args.cpus]

    def add(phase, name, command, timeout=7200, timed=False, online=False, allow_failure=False,
            makedirs=()):
        if phase in phases:
            jobs.append({"name": name, "phase": phase, "makedirs": [str(d) for d in makedirs],
                         "command": (pin if timed else []) + command,
                         "timeout_seconds": timeout, "timed": timed, "online": online,
                         "allow_failure": allow_failure,
                         "stop_on_failure": phase in ("setup", "correctness", "digests")})

    root = [julia, "--startup-file=no", "--project=."]
    bench = [julia, "--startup-file=no", "--project=bench"]
    timed = [julia, "--startup-file=no", "--compiled-modules=existing", "--project=bench"]
    status = "Pkg.status(; mode=Pkg.PKGMODE_MANIFEST)"
    add("setup", "instantiate-root", root + ["-e", f"using Pkg; Pkg.instantiate(); {status}"],
        online=True)
    add("setup", "instantiate-bench", bench + ["-e", "using Pkg; Pkg.instantiate(); "
        f"{status}; Pkg.precompile(); using InnerBLAS"], timeout=5400, online=True)
    # A real test item installs the test dependencies and builds the bounds-checked
    # image; Pkg.test prints the resolved test environment into the log.
    add("setup", "test-environment", root + ["-e", 'using Pkg; Pkg.test(; test_args=["test '
        'metadata"], julia_args=["--check-bounds=yes"])'], timeout=5400, online=True)

    add("correctness", "tests", root + ["-e", 'using Pkg; Pkg.test(; test_args=["--workers='
        f'{args.workers}"], julia_args=["--check-bounds=yes"])'], timeout=6 * 3600)
    add("correctness", "codegen", root + ["-e", 'using Pkg; Pkg.test(; test_args=["--codegen"], '
        'julia_args=["--check-bounds=auto"])'], timeout=3 * 3600, allow_failure=True)

    if "digests" in phases:
        digest = output / "digests" / f"{args.source['commit'][:7]}_{cpu_name}.tsv"
        add("digests", "digests", bench + ["dev/hash_outputs.jl", "--with-source", str(digest)],
            timeout=3 * 3600, makedirs=[digest.parent])
        jobs[-1]["digest_reference_dir"] = str(args.digest_reference_dir)

    add("calibrate", "calibrate", timed + [f"--threads={threads}", "bench/calibrate.jl",
        f"--callers={caller_list}", f"--out={records}"], timeout=3600, timed=True)

    suites = args.suites or COMPARE_SUITES
    for suite in suites:
        add("compare", f"compare-{suite}", timed + ["bench/compare.jl", suite,
            f"--eltypes={eltypes}", f"--backends={','.join(args.backends)}",
            f"--callers={caller_list}", "--passes=2", f"--seconds={args.seconds}",
            "--rounds=20", f"--out={records}"], timeout=6 * 3600, timed=True)

    for job in jobs:
        if job["phase"] == "compare":
            job["expected_records"] = 2 * len(callers) * len(args.backends)

    file = args.register_file
    one = timed + ["--threads=1"]
    two = timed + [f"--threads={threads}"]
    profile = ("using InnerBLAS; for T in (Float32, Float64, ComplexF32, ComplexF64); "
               "t = @elapsed(p = InnerBLAS.measure_gemm_profile(T)); "
               'println(T, " ", round(t; digits=1), " s ", p); end')
    add("tuning", "measure-profiles", one + ["-e", profile], timeout=3600, timed=True)
    for T in args.eltypes:
        add("tuning", f"tune-gemm-{T}", two + ["bench/tune_gemm.jl", T, f"--profile={file}",
            f"--callers={caller_list}", "--quick"], timeout=3 * 3600, timed=True)
    for T in ("Float64", "ComplexF64"):
        for side in ("L", "R"):
            add("tuning", f"trsm-profiles-{T}-{side}", one + ["bench/trsm_profiles.jl", T, side,
                "N", f"--profile={file}"], timeout=3600, timed=True)
    for part in ("reductions", "peeling"):
        add("tuning", f"level1-study-{part}", one + ["bench/level1_study.jl", part, "Float64"],
            timeout=3600, timed=True)
    for part in ("gemv", "symv", "rank", "batch", "peeling"):
        add("tuning", f"level2-study-{part}", one + ["bench/level2_study.jl", part, "Float64"],
            timeout=3600, timed=True)
    for part in ("symv", "triangular", "batch", "gemm", "trsm", "lu", "potri", "qr"):
        add("tuning", f"fast-changes-{part}", one + ["bench/fast_changes.jl", part, "Float64"],
            timeout=3600, timed=True)
    add("tuning", "sweep-defaults", one + ["bench/sweep_defaults.jl", "run"], timeout=4 * 3600,
        timed=True)
    add("tuning", "compilation-budget", one + ["bench/budget.jl", "--repeats=1",
        "--image-threads=1", f"--out={records}"], timeout=3 * 3600, timed=True)
    return jobs


def read_digest(path):
    """Read a nonempty full grid and check the footer written by hash_outputs.jl."""
    cases = {}
    aggregate = hashlib.sha256()
    checksum = hashlib.sha256()
    source = None
    with path.open("rb") as stream:
        for number, raw in enumerate(stream, 1):
            checksum.update(raw)
            line = raw.removesuffix(b"\n").removesuffix(b"\r")
            name, sep, value = line.decode("utf-8").partition("\t")
            if source is not None or not sep or not name:
                raise ValueError(f"{path}:{number}: unexpected row")
            if name == "all":
                fields = value.split("\t")
                if len(fields) != 4:
                    raise ValueError(f"{path}:{number}: full-grid footer required; use --with-source")
                digest, commit, changes, count = fields
                if not re.fullmatch(r"[0-9a-f]{40}|[0-9a-f]{64}", commit) or not re.fullmatch(
                        r"clean|[0-9a-f]{64}", changes):
                    raise ValueError(f"{path}:{number}: invalid source identity")
                if not cases:
                    raise ValueError(f"{path}:{number}: empty case grid")
                if count != f"{len(cases)} cases":
                    raise ValueError(f"{path}:{number}: footer says {count!r}, read {len(cases)} cases")
                if digest != aggregate.hexdigest():
                    raise ValueError(f"{path}:{number}: case checksum mismatch")
                source = (commit, changes)
            else:
                if name in cases:
                    raise ValueError(f"{path}:{number}: duplicate case {name!r}")
                if not re.fullmatch(r"[0-9a-f]{64}|error:[^:\t]+:.*", value):
                    raise ValueError(f"{path}:{number}: invalid result for {name!r}")
                cases[name] = value
                aggregate.update(line + b"\n")
    if source is None:
        raise ValueError(f"{path}: missing full-grid footer")
    return cases, source, checksum.hexdigest()


def verify_digests(entry, commit, *, reuse=False):
    """Check every baseline. Return False if the retained output needs regeneration."""
    path = Path(entry["command"][-1])
    directory = Path(entry["digest_reference_dir"])
    entry["digest_checked"] = timestamp()
    comparisons = {}
    entry["digest_comparison"] = comparisons
    entry.pop("digest_error", None)
    try:
        ours, source, checksum = read_digest(path)
    except (OSError, ValueError) as error:
        entry["status"] = "digest_invalid"
        entry["digest_error"] = str(error)
        return not reuse
    if reuse and checksum != entry["digest_sha256"]:
        return False

    entry["status"] = "passed"
    try:
        if source[0] != commit:
            raise ValueError(f"{path}: digest revision differs from the queue revision")
        entry["digest_sha256"] = checksum
        entry["digest_cases"] = len(ours)
        entry["digest_source"] = {"commit": source[0], "tree": source[1]}
        for reference in sorted(directory.glob(f"{commit[:7]}_*.tsv")):
            if reference.samefile(path):
                raise ValueError(f"{reference}: generated digest cannot serve as its own baseline")
            theirs, baseline_source, checksum = read_digest(reference)
            if baseline_source != source:
                raise ValueError(f"{reference}: baseline source differs from {path}")
            common = ours.keys() & theirs.keys()
            missing = sorted(theirs.keys() - ours.keys())
            extra = sorted(ours.keys() - theirs.keys())
            differ = sorted(k for k in common if ours[k] != theirs[k])
            comparisons[reference.name] = {
                "sha256": checksum, "common": len(common), "differ": len(differ), "first": differ[:50],
                "missing": len(missing), "first_missing": missing[:50],
                "extra": len(extra), "first_extra": extra[:50],
            }
            if differ or missing or extra:
                entry["status"] = "digests_differ"
        if not comparisons:
            entry["status"] = "digest_reference_missing"
            entry["digest_error"] = f"No {commit[:7]}_*.tsv baseline in {directory}"
    except (OSError, ValueError) as error:
        entry["status"] = "digest_invalid"
        entry["digest_error"] = str(error)
    return True


# Runner --------------------------------------------------------------------

def job_environment(job):
    env = dict(os.environ, JULIA_IMAGE_THREADS="1", OPENBLAS_NUM_THREADS="1",
               OMP_NUM_THREADS="1", BLIS_NUM_THREADS="1", MKL_THREADING_LAYER="SEQUENTIAL",
               JULIA_PKG_PRECOMPILE_AUTO="0", RETESTITEMS_NWORKER_THREADS="2",
               RETESTITEMS_MEMORY_THRESHOLD="0.65")
    if job.get("online"):
        env.pop("JULIA_PKG_OFFLINE", None)
    else:
        env["JULIA_PKG_OFFLINE"] = "true"
    return env


# The variables of a job's environment that select threads, libraries, the Julia depot
# and the test workers: a job that passed runs again when one of them differs. They
# include the settings that the harness backends read (backend_config in
# bench/backends.jl): ARMPL_LIB names the library of the ArmPL backend, and
# AOCL_ENABLE_INSTRUCTIONS the code path of AOCL.
ENVIRONMENT_PREFIXES = ("JULIA_", "OPENBLAS_", "OMP_", "MKL_", "BLIS_", "AOCL_", "ARMPL_",
                        "RETESTITEMS_", "VECLIB_", "GOTO_", "LD_", "DYLD_", "INNERBLAS_")
ENVIRONMENT_NAMES = ("PATH",)


def effective_environment(env):
    return {name: value for name, value in sorted(env.items())
            if name.startswith(ENVIRONMENT_PREFIXES) or name in ENVIRONMENT_NAMES}


def run_jobs(jobs, output, resume, identity, extra_state=None, environment=job_environment):
    """Run the jobs in order with the status in output/status.json; return the exit code.
    With resume, a job that passed in an earlier run of the same tree is skipped when
    its definition (command, timeout and flags) and its environment
    (effective_environment) are those that ran; a job whose definition or environment
    changed runs again, and the run is not complete until it has. Each attempt of a job writes its own log, so that the
    records of a failed attempt do not enter the checks of a later one."""
    output.mkdir(parents=True, exist_ok=True)
    status_path = output / "status.json"
    if resume:
        state = json.loads(status_path.read_text())
        if state["source"] != identity:
            raise SystemExit("Source changed; use a new output directory and revalidate.")
    else:
        if status_path.exists():
            raise SystemExit("Output already contains a run; use --resume or a new directory.")
        state = {"source": identity, "started": timestamp(), "jobs": {}, "complete": False}
    if resume and extra_state:
        for key in ("cpu_name", "machine_label", "runtime"):
            if key in extra_state and state.get(key) != extra_state[key]:
                raise SystemExit(f"{key} changed. Start a new queue.")
    state.update(extra_state or {})
    # A resumed run is complete again only when its last job has finished.
    state["complete"] = False

    def save():
        # Replace atomically so an interrupted writer leaves a readable status.
        state["updated"] = timestamp()
        temporary = status_path.with_suffix(".tmp")
        temporary.write_text(json.dumps(state, indent=2, ensure_ascii=False) + "\n")
        temporary.replace(status_path)

    save()
    failed = False
    for job in jobs:
        name = job["name"]
        earlier = state["jobs"].get(name, {})
        job_env = environment(job)
        relevant = effective_environment(job_env)
        if source_identity() != identity:
            state["error"] = "Source changed between jobs; stopped without measuring another tree."
            save()
            return 1
        same_job = (all(earlier.get(key) == value for key, value in job.items()
                        if key != "digest_reference_dir")
                    and earlier.get("environment") == relevant)
        if same_job and "digest_reference_dir" in job:
            # The external baselines may have changed since the previous attempt.
            if earlier.get("digest_sha256") and earlier["status"] in (
                    "passed", "digests_differ", "digest_reference_missing", "digest_invalid"):
                earlier["digest_reference_dir"] = job["digest_reference_dir"]
                if verify_digests(earlier, identity["commit"], reuse=True):
                    if source_identity() != identity:
                        earlier["status"] = "source_changed"
                    save()
                    print(f"{timestamp()} {earlier['status'].upper()} {name} (retained digest)",
                          flush=True)
                    if earlier["status"] != "passed":
                        return 1
                    continue
        elif same_job and earlier["status"] in ("passed", "failed_allowed") and records_intact(earlier, output):
            continue
        # The first attempt writes <name>.log, attempt k writes <name>.attempt<k>.log.
        attempt = earlier.get("attempt", 1 if earlier else 0) + 1
        log_name = f"{name}.log" if attempt == 1 else f"{name}.attempt{attempt}.log"
        earlier_logs = earlier.get("earlier_logs", []) + ([earlier["log"]] if earlier else [])
        entry = dict(job, status="running", started=timestamp(), attempt=attempt,
                     log=str(output / log_name), earlier_logs=earlier_logs,
                     environment=relevant)
        for directory in job.get("makedirs", ()):
            Path(directory).mkdir(parents=True, exist_ok=True)
        state["jobs"][name] = entry
        save()
        print(f"{timestamp()} START {name}", flush=True)
        start = time.monotonic()
        with open(entry["log"], "w") as log:
            process = subprocess.Popen(job["command"], cwd=ROOT, env=job_env,
                                       stdout=log, stderr=subprocess.STDOUT,
                                       start_new_session=True)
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
                entry["status"] = ("timeout" if isinstance(error, subprocess.TimeoutExpired)
                                   else "interrupted")
            entry["seconds"] = time.monotonic() - start
            entry["finished"] = timestamp()
            entry["records"] = retained_records(entry["log"], output)
            if entry["status"] == "passed" and not records_intact(entry, output):
                entry["status"] = "records_invalid"
            if job.get("timed") and entry["status"] == "passed":
                wrong = image_threads_failures(entry["records"])
                if wrong:
                    entry["status"] = "image_threads"
                    entry["image_threads_records"] = wrong
            if "digest_reference_dir" in job and entry["status"] == "passed":
                verify_digests(entry, identity["commit"])
            # Instantiation may create the manifests that later phases consume, also
            # when the job then fails: a resume compares with the manifests it left.
            if job["phase"] == "setup" and "runtime" in state:
                state["runtime"]["manifests"] = manifests()
            if source_identity() != identity:
                entry["status"] = "source_changed"
            if entry["status"] == "failed" and job.get("allow_failure"):
                entry["status"] = "failed_allowed"
            save()
        print(f"{timestamp()} {entry['status'].upper()} {name}", flush=True)
        if entry["status"] == "interrupted":
            return 1
        if entry["status"] not in ("passed", "failed_allowed"):
            failed = True
            if job.get("stop_on_failure", True):
                save()
                return 1
    state["complete"] = not failed
    save()
    return 1 if failed else 0


def julia_value(julia, expression):
    return subprocess.check_output([julia, "--startup-file=no", "-e", f"print({expression})"],
                                   cwd=ROOT, text=True).strip()


def parse(argv=None):
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--julia", required=True, help="absolute path of the julia executable")
    parser.add_argument("--machine-label", required=True,
                        help="a name of the machine for the output directory, such as zen4-c7a")
    parser.add_argument("--out", type=Path, help="default doc/measurements/queue-<label>")
    parser.add_argument("--digest-reference-dir", type=Path, default=ROOT / "dev" / "digests",
                        help="directory of independently generated full-grid digest baselines")
    parser.add_argument("--phases", default=",".join(PHASES),
                        help="comma-separated subset of " + ",".join(PHASES))
    parser.add_argument("--backends", default="innerblas,innerblas-fast,innerblas-tuned,openblas",
                        help="backends of the comparisons (bench/compare.jl)")
    parser.add_argument("--suites", default="", help="comparison suites; default: "
                        + ",".join(COMPARE_SUITES))
    parser.add_argument("--eltypes", default=",".join(BLAS_TYPES))
    parser.add_argument("--workers", type=int, default=2,
                        help="test workers: about RAM_GB/16, at most cores/2")
    parser.add_argument("--callers", type=int, default=2, help="largest caller count")
    parser.add_argument("--seconds", default="0.03", help="time budget per case")
    parser.add_argument("--cpus", default="", help="taskset CPU list of timed jobs, e.g. 2,3")
    parser.add_argument("--numa-node", type=int, help="numactl node of timed jobs")
    parser.add_argument("--register-file", default="",
                        help="profile of the study scripts; default from the CPU")
    parser.add_argument("--allow-preflight-problems", action="store_true")
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args(argv)
    args.phases = [p for p in args.phases.split(",") if p]
    unknown = set(args.phases) - set(PHASES)
    if unknown:
        parser.error(f"unknown phases {sorted(unknown)}; known: {', '.join(PHASES)}")
    args.backends = [b.strip() for b in args.backends.split(",")]
    if not all(args.backends) or len(set(args.backends)) != len(args.backends) or args.callers < 1:
        parser.error("provide unique nonempty backends and a positive caller count")
    args.suites = [s for s in args.suites.split(",") if s]
    args.eltypes = [t for t in args.eltypes.split(",") if t]
    args.register_file = args.register_file or register_file()
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", args.machine_label):
        parser.error("--machine-label may hold letters, digits, '.', '_' and '-' only")
    args.out = (args.out or ROOT / "doc" / "measurements" / f"queue-{args.machine_label}").resolve()
    args.digest_reference_dir = args.digest_reference_dir.resolve()
    if "digests" in args.phases and args.digest_reference_dir == (args.out / "digests").resolve():
        parser.error("the digest baseline and output directories must be separate")
    return args


def manifests():
    return {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest()
            for folder in (ROOT, ROOT / "bench", ROOT / "test")
            for path in folder.glob("*Manifest*.toml")}


def main(argv=None):
    args = parse(argv)
    identity = source_identity()
    args.source = identity
    cpu_name = julia_value(args.julia, "Sys.CPU_NAME")
    jobs = queue_jobs(args, args.out, cpu_name)
    if args.list:
        print(json.dumps(jobs, indent=2, ensure_ascii=False))
        return 0
    check = preflight()
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / f"preflight-{timestamp().replace(':', '')}.json").write_text(
        json.dumps(check, indent=2) + "\n")
    for problem in check["problems"]:
        print(f"preflight: {problem}", flush=True)
    if check["problems"] and not args.allow_preflight_problems:
        print("preflight failed; fix the host or pass --allow-preflight-problems", flush=True)
        return 2

    runtime = {"julia": julia_value(args.julia, "joinpath(Sys.BINDIR, Base.julia_exename())"),
               "version": julia_value(args.julia, "VERSION"), "host": platform.node(),
               "machine": platform.machine()}
    runtime["manifests"] = manifests()
    extra = {"runtime": runtime, "machine_label": args.machine_label, "cpu_name": cpu_name,
             "register_file": args.register_file, "preflight": check,
             "phases": args.phases, "backends": args.backends}
    return run_jobs(jobs, args.out, args.resume, identity, extra)


if __name__ == "__main__":
    raise SystemExit(main())
