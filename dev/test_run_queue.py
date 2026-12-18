"""Tests of the queue runner: the jobs, the checks of records and digests, and the
resumable loop on small commands. Run with `python3 -m unittest dev/test_run_queue.py`
from the repository root."""
import math
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import sys
import tempfile
import tomllib
import unittest
from unittest.mock import patch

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
        self.assertEqual(digest["command"][-3:-1], ["dev/hash_outputs.jl", "--with-source"])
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

    def test_digest_directory_must_be_independent(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaises(SystemExit):
                arguments("--phases", "digests", "--out", directory, "--digest-reference-dir",
                          str(Path(directory) / "digests"))

    def test_unknown_phase(self):
        with self.assertRaises(SystemExit):
            arguments("--phases", "setup,timing")


def digest_text(rows, commit, changes="clean"):
    data = "".join(f"{name}\t{value}\n" for name, value in rows)
    checksum = hashlib.sha256(data.encode()).hexdigest()
    return data + f"all\t{checksum}\t{commit}\t{changes}\t{len(rows)} cases\n"


class Digests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.refs = self.root / "references"
        self.refs.mkdir()
        self.commit = "0123456789" * 4
        self.ours = self.root / "0123456_m1.tsv"
        self.baseline = self.refs / "0123456_xeon.tsv"
        self.rows = [("a", "1" * 64), ("b", "error:ArgumentError:expected a vector")]
        self.ours.write_text(digest_text(self.rows, self.commit))
        self.entry = {"command": [str(self.ours)], "digest_reference_dir": str(self.refs)}

    def check(self):
        queue.verify_digests(self.entry, self.commit)
        return self.entry["status"]

    def test_source_and_coverage(self):
        (self.refs / "01234560_other.tsv").write_text("unrelated revision")
        self.assertEqual(self.check(), "digest_reference_missing")
        self.baseline.write_text(digest_text(self.rows[::-1], self.commit))
        self.assertEqual(self.check(), "passed")
        stats = self.entry["digest_comparison"][self.baseline.name]
        self.assertEqual((stats["common"], stats["differ"]), (2, 0))
        for rows, expected in [([("x", "0" * 64)], (0, 2, 1, 0)),
                               ([("a", "0" * 64), ("x", "1" * 64)], (1, 1, 1, 1))]:
            self.baseline.write_text(digest_text(rows, self.commit))
            self.assertEqual(self.check(), "digests_differ")
            stats = self.entry["digest_comparison"][self.baseline.name]
            self.assertEqual(tuple(stats[k] for k in ("common", "extra", "missing", "differ")), expected)
        for commit, changes in [(self.commit, "2" * 64), (self.commit[:7] + "a" * 33, "clean")]:
            self.baseline.write_text(digest_text(self.rows, commit, changes))
            self.assertEqual(self.check(), "digest_invalid")
        self.baseline.unlink()
        self.baseline.symlink_to(self.ours)
        self.assertEqual(self.check(), "digest_invalid")

    def test_invalid_files(self):
        valid = self.ours.read_text()
        malformed = [digest_text([], self.commit), digest_text([self.rows[0]] * 2, self.commit),
                     digest_text([("a", "short")], self.commit), valid.split("all\t")[0],
                     valid.replace("2 cases", "3 cases"), valid.replace("1" * 64, "2" * 64),
                     valid + "trailing row\n", valid.replace(self.commit + "\tclean\t", "")]
        for data in malformed:
            with self.subTest(data=data):
                self.baseline.write_text(data)
                self.assertEqual(self.check(), "digest_invalid")
                self.assertIn(str(self.baseline), self.entry["digest_error"])
        self.ours.write_text("")
        self.assertEqual(self.check(), "digest_invalid")
        self.assertIn(str(self.ours), self.entry["digest_error"])


class Checks(unittest.TestCase):
    def test_untracked_identity(self):
        with tempfile.TemporaryDirectory() as directory, patch.object(queue, "ROOT", Path(directory)):
            def fingerprint(name, content, link=False):
                path = queue.ROOT / name
                if link:
                    path.symlink_to(content)
                else:
                    path.write_text(content)
                with patch.object(queue.subprocess, "check_output",
                                  side_effect=[b"", name.encode() + b"\0", b"commit"]):
                    result = queue.source_identity()
                path.unlink()
                return result

            self.assertNotEqual(fingerprint("a", "bc"), fingerprint("ab", "c"))
            self.assertNotEqual(fingerprint("a", "bc"), fingerprint("a", "bc", link=True))

    def test_portable_records(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            bundle = root / "bundle"
            source = root / "study.toml"
            source.write_text("suite = 'defaults'")
            log = root / "log"
            log.write_text(f"Record: {source}")
            records = queue.retained_records(log, bundle)
            source.unlink()
            moved = root / "retrieved"
            bundle.rename(moved)
            entry = {"records": records, "expected_records": 1}
            self.assertTrue(queue.records_intact(entry, moved))
            self.assertFalse(queue.records_intact(dict(entry, records=[]), moved))
            (moved / records[0]["path"]).write_text("changed")
            self.assertFalse(queue.records_intact(entry, moved))

    def test_host_identity(self):
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            identity = queue.source_identity()
            queue.run_jobs([], out, False, identity, {"runtime": {"version": "a"}})
            with self.assertRaises(SystemExit):
                queue.run_jobs([], out, True, identity, {"runtime": {"version": "b"}})

    def test_qualification(self):
        fixture = queue.ROOT / "test/fixtures/comparison_checks.toml"
        header = {"complete": True, "disturbed": False}
        for case in tomllib.loads(fixture.read_text())["case"]:
            data = dict(header, rows=[case["row"]])
            self.assertEqual(queue.record_qualification(data),
                             ("calibrated_performance", case["valid"]), case)
        good = dict(header, rows=[{"check_passed": True, "allocated": False}])
        # bench/check.jl passes an inconclusive or diagnostic bound with an undefined
        # ratio or a ratio above one. The ratio decides for a justified bound, and an
        # infinite ratio always fails.
        for flag, ratio, valid in (("inconclusive", math.nan, True), ("diagnostic", 1.5, True),
                                   ("ok", 1.0, True), ("ok", 1.5, False), ("loose", math.nan, False),
                                   (None, math.nan, False), ("inconclusive", math.inf, False),
                                   ("diagnostic", -1.0, False), ("diagnostic", "1", False)):
            row = good["rows"][0] | {"error_ratio": ratio} | ({"check_flag": flag} if flag else {})
            self.assertEqual(queue.record_qualification(dict(header, rows=[row]))[1], valid, row)
        for changes in ({"rows": []}, {"rows": [{}]}, {"rows": "invalid"}, {"rows": [42]},
                        {"failures": 1}, {"disturbed": True}, {"source_changed": True}):
            self.assertFalse(queue.record_qualification(good | changes)[1], changes)
        study = dict(header, suite="level1-dot-Float64", backend_config="explicit study variants",
                     rows=[{"check_passed": True, "allocated_bytes": 0}])
        self.assertTrue(queue.record_qualification(study)[1])
        study["rows"][0]["allocated_bytes"] = 16
        self.assertFalse(queue.record_qualification(study)[1])
        budget = dict(suite="budget", budget_pass=True, rows=[{"quantity": "image_size"}])
        self.assertEqual(queue.record_qualification(budget), ("compilation", True))
        self.assertFalse(queue.record_qualification(budget | {"disturbed": True})[1])
        cal = dict(suite="calibration", calibration_before={"calibration_complete": True}, rows=[])
        self.assertEqual(queue.record_qualification(cal), ("calibration", True))
        self.assertFalse(queue.record_qualification(cal | {"calibration_before": {}})[1])
        self.assertFalse(queue.record_qualification(cal | {"suite": "calibration-stability"})[1])

    def test_image_threads(self):
        records = [{"path": "a", "kind": "calibrated_performance", "image_threads": 1},
                   {"path": "b", "kind": "calibrated_performance", "image_threads": 8},
                   {"path": "c", "kind": "compilation", "image_threads": 8}]
        self.assertEqual(queue.image_threads_failures(records), ["b"])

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

    def test_digest_gate_and_resume(self):
        identity = queue.source_identity()
        commit = identity["commit"]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            refs = root / "refs"
            refs.mkdir()
            out = root / "run"
            path = out / f"{commit[:7]}_m1.tsv"
            reference = refs / f"{commit[:7]}_xeon.tsv"
            text = digest_text([("kernel", "0" * 64)], commit)
            write = f"from pathlib import Path; Path({str(path)!r}).write_text({text!r})"
            job = self.job("digests", write, digest_reference_dir=str(refs))
            job["command"].append(str(path))
            jobs = [job, self.job("next", "pass")]
            def state():
                return json.loads((out / "status.json").read_text())
            self.assertEqual(queue.run_jobs(jobs, out, False, identity), 1)
            self.assertEqual(state()["jobs"]["digests"]["status"], "digest_reference_missing")
            self.assertNotIn("next", state()["jobs"])
            reference.write_text(text)
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 0)
            self.assertEqual(state()["jobs"]["digests"]["attempt"], 1)
            reference.write_text(digest_text([("other", "0" * 64)], commit))
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 1)
            self.assertFalse(state()["complete"])
            self.assertEqual(state()["jobs"]["digests"]["status"], "digests_differ")
            reference.write_text(text)
            path.write_text("incomplete")
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 0)
            self.assertEqual(state()["jobs"]["digests"]["attempt"], 2)
            self.assertEqual(path.read_text(), text)
            moved = out / "moved-baselines"
            refs.rename(moved)
            job["digest_reference_dir"] = str(moved)
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 0)
            self.assertEqual(state()["jobs"]["digests"]["attempt"], 2)
            path.write_text(digest_text([("a", "1" * 64)], commit))
            self.assertEqual(queue.run_jobs(jobs, out, True, identity), 0)
            self.assertEqual(state()["jobs"]["digests"]["attempt"], 3)

    def test_resume_verifies_record_bytes(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory)
            record = out / "timing record.toml"
            contents = ("complete=true\ndisturbed=false\n[[rows]]\n"
                        "check_passed=true\nallocated=false\n")
            job = self.job("measure", f"from pathlib import Path; "
                           f"Path({str(record)!r}).write_text({contents!r}); "
                           f"print('Record: {record} drift=0.01')")
            def run(resume):
                self.assertEqual(queue.run_jobs([job], out, resume, identity), 0)
                entry = json.loads((out / "status.json").read_text())["jobs"]["measure"]
                saved, = entry["records"]
                self.assertTrue(saved["qualified"])
                self.assertEqual(saved["sha256"], hashlib.sha256(contents.encode()).hexdigest())
                return entry["attempt"]

            self.assertEqual(run(False), 1)
            self.assertEqual(run(True), 1)
            record.write_text(contents + "# changed")
            self.assertEqual(run(True), 2)
            record.unlink()
            self.assertEqual(run(True), 3)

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

    def test_resume_after_a_failed_setup_job_that_wrote_a_manifest(self):
        identity = queue.source_identity()
        with tempfile.TemporaryDirectory() as directory:
            out = Path(directory) / "queue"
            written = Path(directory) / "written"
            job = self.job("instantiate", f"open({str(written)!r}, 'w').close(); "
                           "raise SystemExit(1)", phase="setup", stop_on_failure=True)
            found = lambda: {"Manifest.toml": "new"} if written.exists() else {}
            with patch.object(queue, "manifests", found):
                state = {"runtime": {"version": "a", "manifests": queue.manifests()}}
                self.assertEqual(queue.run_jobs([job], out, False, identity, state), 1)
                job = self.job("instantiate", "print('ok')", phase="setup")
                state = {"runtime": {"version": "a", "manifests": queue.manifests()}}
                self.assertEqual(queue.run_jobs([job], out, True, identity, state), 0)
                # A manifest that changed outside the queue still ends the resume.
                state = {"runtime": {"version": "a", "manifests": {"Manifest.toml": "other"}}}
                with self.assertRaises(SystemExit):
                    queue.run_jobs([job], out, True, identity, state)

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
