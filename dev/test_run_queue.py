"""Tests of the queue runner: the jobs, the checks of records and digests, and the
resumable loop on small commands. Run with `python3 -m unittest dev/test_run_queue.py`
from the repository root."""
import importlib.util
import json
from pathlib import Path
import re
import sys
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("run_queue", Path(__file__).with_name("run_queue.py"))
queue = importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)


def arguments(*extra):
    args = queue.parse(["--julia", "/opt/julia/bin/julia", "--machine-label", "test-host",
                        "--register-file", "avx512", *extra])
    args.source = {"commit": "0123456789abcdef", "diff_sha256": "x"}
    return args


class Jobs(unittest.TestCase):
    def test_phases_order_and_flags(self):
        args = arguments("--cpus", "2,3", "--numa-node", "0", "--backends",
                         "innerblas,innerblas-fast,openblas,aocl")
        jobs = queue.queue_jobs(args, Path("/tmp/out"), "znver4")
        phases = [job["phase"] for job in jobs]
        self.assertEqual(phases, sorted(phases, key=queue.PHASES.index))
        for job in jobs:
            command = job["command"]
            if job["timed"]:
                # Timed jobs are pinned and load only existing package images.
                self.assertEqual(command[:7], ["numactl", "--cpunodebind=0", "--membind=0",
                                               "taskset", "-c", "2,3", "/opt/julia/bin/julia"])
                self.assertIn("--compiled-modules=existing", command)
            else:
                self.assertEqual(command[0], "/opt/julia/bin/julia")
            self.assertEqual(job["online"], job["phase"] == "setup")
        names = [job["name"] for job in jobs]
        self.assertIn("digests", names)
        digest = next(job for job in jobs if job["name"] == "digests")
        self.assertTrue(digest["command"][-1].endswith("digests/0123456_znver4.tsv"))
        self.assertEqual(digest["makedirs"], [str(Path("/tmp/out/digests"))])
        compare = next(job for job in jobs if job["name"] == "compare-level3_focus")
        self.assertIn("--backends=innerblas,innerblas-fast,openblas,aocl", compare["command"])
        trsm = next(job for job in jobs if job["name"] == "trsm-profiles-Float64-L")
        self.assertIn("--profile=avx512", trsm["command"])

    def test_selected_phases(self):
        jobs = queue.queue_jobs(arguments("--phases", "digests,calibrate"), Path("/tmp/out"),
                                "znver4")
        self.assertEqual([job["name"] for job in jobs], ["digests", "calibrate"])

    def test_unknown_phase(self):
        with self.assertRaises(SystemExit):
            arguments("--phases", "setup,timing")


class Checks(unittest.TestCase):
    def test_image_threads(self):
        records = [{"path": "a", "kind": "calibrated_performance", "image_threads": 1},
                   {"path": "b", "kind": "calibrated_performance", "image_threads": 8},
                   {"path": "c", "kind": "compilation", "image_threads": 8}]
        self.assertEqual(queue.image_threads_failures(records), ["b"])

    def test_digest_comparison(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "refs").mkdir()
            (root / "refs" / "0123456_skylake-avx512.tsv").write_text(
                "a\t1\nb\t2\nc\t3\nall\tzz\t3 cases\n")
            (root / "refs" / "9999999_apple-m1.tsv").write_text("a\t9\n")
            ours = root / "0123456_znver4.tsv"
            ours.write_text("a\t1\nb\t5\nd\t4\nall\tyy\t3 cases\n")
            result = queue.compare_digests(ours, root / "refs")
            self.assertEqual(list(result), ["0123456_skylake-avx512.tsv"])
            self.assertEqual(result["0123456_skylake-avx512.tsv"],
                             {"common": 2, "differ": 1, "first": ["b"]})

    def test_sysfs_caches(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for index, (level, kind) in enumerate([("1", "Data"), ("2", "Unified")]):
                d = root / f"index{index}"
                d.mkdir()
                (d / "level").write_text(level)
                (d / "type").write_text(kind)
                (d / "size").write_text("32K")
                (d / "shared_cpu_list").write_text("0")
            self.assertTrue(queue.sysfs_caches(root)["complete"])
            (root / "index1" / "shared_cpu_list").unlink()
            self.assertFalse(queue.sysfs_caches(root)["complete"])
            self.assertFalse(queue.sysfs_caches(root / "missing")["complete"])


class Loop(unittest.TestCase):
    def job(self, name, code, **flags):
        entry = {"name": name, "command": [sys.executable, "-c", code], "timeout_seconds": 60,
                 "phase": "compare"}
        entry.update(flags)
        return entry

    def test_resume_and_failures(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            marker = out / "count"
            count = f"import pathlib; p = pathlib.Path({str(marker)!r}); " \
                    "p.write_text(str(int(p.read_text()) + 1) if p.exists() else '1')"
            jobs = [self.job("first", count),
                    self.job("data", "raise SystemExit(3)", allow_failure=True,
                             stop_on_failure=False),
                    self.job("measure", "raise SystemExit(1)", stop_on_failure=False),
                    self.job("last", "print('ok')")]
            self.assertEqual(queue.run_jobs(jobs, out, False, identity), 1)
            state = json.loads((out / "status.json").read_text())
            statuses = {name: job["status"] for name, job in state["jobs"].items()}
            self.assertEqual(statuses, {"first": "passed", "data": "failed_allowed",
                                        "measure": "failed", "last": "passed"})
            self.assertFalse(state["complete"])
            # A resumed queue reruns only the jobs that did not pass.
            jobs[2] = self.job("measure", "print('fixed')", stop_on_failure=False)
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 0)
            self.assertEqual(marker.read_text(), "1")
            self.assertTrue(json.loads((out / "status.json").read_text())["complete"])
            with self.assertRaises(SystemExit):
                queue.run_jobs(jobs, out, False, identity)

    def test_job_directories(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            target = out / "digests" / "a.tsv"
            write = f"import pathlib; pathlib.Path({str(target)!r}).write_text('a')"
            jobs = [self.job("digests", write, makedirs=[str(target.parent)])]
            self.assertEqual(queue.run_jobs(jobs, out, False, identity), 0)
            self.assertEqual(target.read_text(), "a")

    def test_resume_reruns_a_changed_job(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            jobs = [self.job("same", "print('one')"), self.job("measure", "print('two callers')")]
            self.assertEqual(queue.run_jobs(jobs, out, False, identity), 0)
            jobs[1] = self.job("measure", "print('four callers')")
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 0)
            state = json.loads((out / "status.json").read_text())
            self.assertEqual(state["jobs"]["same"]["attempt"], 1)
            entry = state["jobs"]["measure"]
            self.assertEqual((entry["attempt"], entry["command"][-1]),
                             (2, "print('four callers')"))
            self.assertEqual(Path(entry["log"]).read_text(), "four callers\n")
            self.assertEqual([Path(p).read_text() for p in entry["earlier_logs"]],
                             ["two callers\n"])

    def test_the_environment_identity_holds_the_settings_of_every_backend(self):
        # Every variable that backend_config of bench/backends.jl reads is part of the
        # identity of a job.
        source = (queue.ROOT / "bench" / "backends.jl").read_text()
        start = source.index("function backend_config(")
        names = set(re.findall(r'get\(ENV, "([A-Z0-9_]+)"', source[start:]))
        self.assertTrue({"ARMPL_LIB", "AOCL_ENABLE_INSTRUCTIONS", "BLIS_ARCH_TYPE",
                         "MKL_CBWR", "OPENBLAS_CORETYPE"} <= names)
        kept = queue.effective_environment({name: "x" for name in names})
        self.assertEqual(set(kept), names)

    def test_resume_reruns_a_job_whose_environment_changed(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            jobs = [self.job("measure", "import os; print(os.environ['JULIA_NUM_THREADS'])")]
            threads = {"count": "1"}

            def environment(job):
                return dict(queue.job_environment(job), JULIA_NUM_THREADS=threads["count"],
                            UNRELATED_SETTING=threads["count"])
            self.assertEqual(queue.run_jobs(jobs, out, False, identity,
                                            environment=environment), 0)
            self.assertEqual(queue.run_jobs(jobs, out, True, identity,
                                            environment=environment), 0)
            entry = json.loads((out / "status.json").read_text())["jobs"]["measure"]
            self.assertEqual(entry["attempt"], 1)
            self.assertEqual(entry["environment"]["JULIA_NUM_THREADS"], "1")
            self.assertNotIn("UNRELATED_SETTING", entry["environment"])
            threads["count"] = "4"
            self.assertEqual(queue.run_jobs(jobs, out, True, identity,
                                            environment=environment), 0)
            entry = json.loads((out / "status.json").read_text())["jobs"]["measure"]
            self.assertEqual(entry["attempt"], 2)
            self.assertEqual(Path(entry["log"]).read_text(), "4\n")

    def test_a_rerun_clears_completion_until_it_finishes(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            status = out / "status.json"
            jobs = [self.job("measure", "print('two callers')")]
            self.assertEqual(queue.run_jobs(jobs, out, False, identity), 0)
            self.assertTrue(json.loads(status.read_text())["complete"])
            # The changed job reads the status while it runs, and fails.
            code = (f"import json, sys; "
                    f"sys.exit(1 if json.load(open({str(status)!r}))['complete'] else 3)")
            jobs = [self.job("measure", code)]
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 1)
            state = json.loads(status.read_text())
            self.assertEqual(state["jobs"]["measure"]["exit_code"], 3)
            self.assertFalse(state["complete"])

    def test_retry_ignores_the_records_of_a_failed_attempt(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            good, bad = out / "good.toml", out / "bad.toml"
            for path, threads in ((good, 1), (bad, 8)):
                path.write_text(f"complete = true\ndisturbed = false\nimage_threads = {threads}\n"
                                "[[rows]]\ncheck_passed = true\n")
            jobs = [self.job("measure", f"print('record: {bad}')", timed=True,
                             stop_on_failure=False)]
            self.assertEqual(queue.run_jobs(jobs, out, False, identity), 1)
            state = json.loads((out / "status.json").read_text())
            self.assertEqual(state["jobs"]["measure"]["status"], "image_threads")
            jobs = [self.job("measure", f"print('record: {good}')", timed=True,
                             stop_on_failure=False)]
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 0)
            entry = json.loads((out / "status.json").read_text())["jobs"]["measure"]
            self.assertEqual((entry["status"], entry["attempt"]), ("passed", 2))
            self.assertTrue(entry["log"].endswith("measure.attempt2.log"))

    def test_stop_on_failure(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            jobs = [self.job("setup", "raise SystemExit(1)", stop_on_failure=True),
                    self.job("never", "print('no')")]
            self.assertEqual(queue.run_jobs(jobs, out, False, identity), 1)
            state = json.loads((out / "status.json").read_text())
            self.assertNotIn("never", state["jobs"])


if __name__ == "__main__":
    unittest.main()
