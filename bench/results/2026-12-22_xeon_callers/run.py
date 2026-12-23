#!/usr/bin/env python3
"""Run `level3_focus` with concurrent callers for several backends on a shared machine.

    python3 run.py OUT [--callers 8,16] [--backends a,b,...] [--eltypes T,...]
                       [--rounds 30] [--quick] [--limit CORES]

Run from the repository root with the bench environment precompiled. The
jobs are those of `bench/compare.jl`: one process of `bench/run.jl` per
backend, element type, caller count and pass, one at a time, with the
backend order reversed in the second pass and one comparison identifier per
element type and caller count. The processes of 8 callers are restricted to
one logical CPU of each physical core (`taskset -c 0-7` on the Xeon W-2145);
those of 16 callers run on every logical CPU.

Other work on the machine invalidates a job. The script reads `/proc/stat`
and the CPU time of the job every five seconds. A job starts only after the
CPU time of everything else stayed below LIMIT cores for a minute, and a
job during which it exceeds LIMIT cores in a window of 15 seconds is stopped
and repeated from its start. `jobs.csv` in OUT lists every attempt with its
start, duration, the largest foreign load and the record; a finished job is
skipped when the script runs again with the same OUT.
"""
import argparse
import csv
import os
from pathlib import Path
import signal
import subprocess
import sys
import time
import uuid

TICK = os.sysconf("SC_CLK_TCK")
CPUS = os.cpu_count()


def busy_ticks():
    """CPU time of the machine that is not idle, in clock ticks."""
    with open("/proc/stat") as file:
        fields = [int(x) for x in file.readline().split()[1:]]
    # user nice system idle iowait irq softirq steal; guest times are in user.
    return sum(fields[:8]) - fields[3] - fields[4]


def tree_ticks(root):
    """CPU time of a process and its descendants, in clock ticks."""
    children = {}
    ticks = {}
    for entry in os.listdir("/proc"):
        if not entry.isdigit():
            continue
        try:
            with open(f"/proc/{entry}/stat") as file:
                text = file.read()
        except OSError:
            continue
        fields = text[text.rindex(")") + 2:].split()
        children.setdefault(int(fields[1]), []).append(int(entry))
        ticks[int(entry)] = int(fields[11]) + int(fields[12])
    total, stack = 0, [root]
    while stack:
        pid = stack.pop()
        total += ticks.get(pid, 0)
        stack.extend(children.get(pid, []))
    return total


class Load:
    """The CPU time of everything but one process tree, in cores per interval."""

    def __init__(self, root=None):
        self.root = root
        self.dead = 0
        self.last = self.sample()

    def sample(self):
        own = tree_ticks(self.root) if self.root else 0
        # The time of a child that has exited leaves the tree: keep the largest value.
        self.dead = max(self.dead, own)
        return time.monotonic(), busy_ticks(), self.dead

    def cores(self):
        now = self.sample()
        seconds = now[0] - self.last[0]
        foreign = (now[1] - self.last[1]) - (now[2] - self.last[2])
        self.last = now
        return max(0.0, foreign / TICK / seconds) if seconds > 0 else 0.0


def wait_quiet(limit, log):
    """Return after twelve consecutive intervals of five seconds below the limit."""
    load, quiet, told = Load(), 0, False
    while quiet < 12:
        time.sleep(5)
        cores = load.cores()
        quiet = quiet + 1 if cores < limit else 0
        if cores >= limit and not told:
            log(f"waiting: {cores:.1f} cores of other work")
            told = True
    return


def run_job(command, env, cpus, limit, logfile):
    """Run one job. Return (status, seconds, largest window load, record path)."""
    if cpus:
        command = ["taskset", "-c", cpus] + command
    start = time.monotonic()
    with open(logfile, "w") as out:
        process = subprocess.Popen(command, env=env, stdout=out, stderr=subprocess.STDOUT,
                                   start_new_session=True)
        load, window, worst, status = Load(process.pid), [], 0.0, None
        while process.poll() is None:
            time.sleep(5)
            window = (window + [load.cores()])[-3:]
            mean = sum(window) / len(window)
            worst = max(worst, mean if len(window) == 3 else 0.0)
            if len(window) == 3 and mean > limit:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
                status = "disturbed"
        if status is None:
            status = "ok" if process.returncode == 0 else f"exit {process.returncode}"
    record = ""
    with open(logfile) as out:
        for line in out:
            if line.startswith("record: "):
                record = line[8:].strip()
    return status, time.monotonic() - start, worst, record


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--callers", default="8,16")
    parser.add_argument("--backends", default="innerblas-fast,innerblas-tuned,openblas,mkl")
    parser.add_argument("--eltypes", default="Float64,Float32,ComplexF64,ComplexF32")
    parser.add_argument("--rounds", type=int, default=30)
    parser.add_argument("--passes", type=int, default=2)
    parser.add_argument("--quick", action="store_true")
    parser.add_argument("--limit", type=float, default=0.75,
                        help="cores of other work that invalidate a job")
    parser.add_argument("--attempts", type=int, default=6)
    args = parser.parse_args()
    out = args.out.resolve()
    (out / "logs").mkdir(parents=True, exist_ok=True)
    jobs_file = out / "jobs.csv"
    done, ids = set(), {}
    if jobs_file.exists():
        with open(jobs_file) as file:
            for row in csv.DictReader(file):
                ids[(row["callers"], row["eltype"])] = row["compare_id"]
                if row["status"] == "ok":
                    done.add((row["callers"], row["eltype"], row["pass"], row["backend"]))
    else:
        with open(jobs_file, "w") as file:
            file.write("callers,eltype,pass,position,backend,attempt,start,seconds,"
                       "foreign_cores,status,compare_id,record\n")

    def log(text):
        print(time.strftime("%H:%M:%S"), text, flush=True)

    env = dict(os.environ, OPENBLAS_NUM_THREADS="1", MKL_THREADING_LAYER="SEQUENTIAL",
               OMP_NUM_THREADS="1", BLIS_NUM_THREADS="1", JULIA_PKG_OFFLINE="true",
               JULIA_IMAGE_THREADS="1")
    backends = args.backends.split(",")
    failed = 0
    for callers in args.callers.split(","):
        # One logical CPU per physical core while the callers fit the cores.
        cpus = f"0-{CPUS // 2 - 1}" if int(callers) <= CPUS // 2 else ""
        for eltype in args.eltypes.split(","):
            compare_id = ids.setdefault((callers, eltype), str(uuid.uuid4()))
            for npass in range(1, args.passes + 1):
                order = backends if npass == 1 else backends[::-1]
                for position, backend in enumerate(order, 1):
                    if (callers, eltype, str(npass), backend) in done:
                        continue
                    command = ["julia", "--startup-file=no", "--compiled-modules=existing",
                               "--project=bench", "-t", callers, "bench/run.jl",
                               "level3_focus", backend, callers, f"--compare-id={compare_id}",
                               f"--pass={npass}", f"--position={position}",
                               f"--eltypes={eltype}", f"--rounds={args.rounds}",
                               f"--out={out}"] + (["--quick"] if args.quick else [])
                    name = f"c{callers}_{eltype}_p{npass}_{backend}"
                    for attempt in range(1, args.attempts + 1):
                        wait_quiet(args.limit, log)
                        started = time.strftime("%Y-%m-%dT%H:%M:%S")
                        logfile = out / "logs" / f"{name}.attempt{attempt}.log"
                        status, seconds, worst, record = run_job(command, env, cpus,
                                                                 args.limit, logfile)
                        relative = os.path.relpath(record, out) if record else ""
                        with open(jobs_file, "a") as file:
                            file.write(f"{callers},{eltype},{npass},{position},{backend},"
                                       f"{attempt},{started},{seconds:.0f},{worst:.2f},"
                                       f"{status},{compare_id},{relative}\n")
                        log(f"{name} attempt {attempt}: {status}, {seconds:.0f} s, "
                            f"other work {worst:.2f} cores")
                        if status != "disturbed":
                            break
                    failed += status != "ok"
    log(f"done, {failed} job(s) without a valid record")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
