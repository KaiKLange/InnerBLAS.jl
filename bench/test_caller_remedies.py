"""Regression tests for the Xeon caller study, without a Julia or MKL installation."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


STUDY = Path(__file__).resolve().parent / "results" / "2026-12-24_xeon_caller_remedies"


class CallerRemedies(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.data = Path(tmp.name)

    def script(self, name, *args, check=True):
        return subprocess.run([sys.executable, STUDY / name, *args],
                              check=check, capture_output=True, text=True)

    def test_repeated_shapes_have_independent_timings_and_digests(self):
        path = self.data / "trsm_rows_final_Float32_p1.csv"
        header = "type,group,kernel,case,callers,variant,slowest_min_us,digest,allocated"
        for archived in (False, True):
            lines = [header + ("" if archived else ",input_index")]
            for i, group in enumerate(("columns", "columns", "guard"), 1):
                for variant in ("fast", "favx"):
                    row = f"Float32,{group},trsm,768x192 LLNN,1,{variant},{i},hash{i},false"
                    lines.append(row if archived else f"{row},{i}")
            path.write_text("\n".join(lines))
            script = "trsm_rows_summarize.py"
            ratios = self.script(script, self.data, "ratio", "final:fast", "final:favx")
            self.assertIn("3 cases, geometric mean 1.000", ratios.stdout)
            rules = self.script(script, self.data, "rules", "final:fast", "final:favx")
            self.assertIn("3 cases", rules.stdout)
            digest = self.script(script, self.data, "digests", "final")
            self.assertIn("3 cases, 0 with more than one output", digest.stdout)
            lines[-1] = lines[-1].replace("hash3", "wrong")
            path.write_text("\n".join(lines))
            digest = self.script(script, self.data, "digests", "final")
            self.assertIn("3 cases, 1 with more than one output", digest.stdout)

    def test_inputs_must_match_and_indices_must_be_unique(self):
        path = self.data / "trsm_rows_final_Float32_p1.csv"
        header = "type,group,kernel,case,callers,variant,slowest_min_us,digest,allocated,input_index"
        row = "Float32,columns,trsm,768x192 LLNN,1,fast,2,hash,false,1"
        path.write_text("\n".join([header, row, row.replace("fast", "favx")[:-1] + "2"]))
        args = ("trsm_rows_summarize.py", self.data, "ratio", "final:fast", "final:favx")
        self.assertNotIn("768x192", self.script(*args).stdout)
        path.write_text("\n".join([header, row, row]))
        result = self.script(*args, check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("duplicate timing", result.stderr)

    def runner(self, name, *args, status=0):
        julia = self.data / "julia"
        julia.write_text("""#!/bin/sh
case "$5" in
    */thin_gemm_times.jl) file=$7; label=$8 ;;
    *) file=$6; label=$7 ;;
esac
echo 'case,callers,variant,label,slowest_min_us' > "$file"
[ "$STATUS" = 0 ] || exit "$STATUS"
echo "8x8x8 NN,8,profile,$label,2" >> "$file"
echo "8x8x8 NN,8,mkl,$label,4" >> "$file"
""")
        julia.chmod(0o755)
        env = dict(os.environ, PATH=f"{self.data}{os.pathsep}{os.environ['PATH']}",
                   STATUS=str(status), THREADS="8")
        return subprocess.run(["sh", STUDY / f"{name}_run.sh", self.data, STUDY, *args],
                              env=env, capture_output=True, text=True)

    def test_failed_runs_publish_no_partial_data(self):
        for name, args, output in (
            ("trsm_blocks", ("trees", "1", "Float32", "thin"), "trsm_blocks_trees_Float32_p1"),
            ("trsm_rows", ("trees", "1", "Float32", "columns"), "trsm_rows_trees_Float32_p1"),
            ("thin_gemm", ("eight", "b1", "1", "Float32", "", "v"), "thin_gemm_eight_b1_Float32_v_t8_p1"),
        ):
            with self.subTest(name=name):
                path = self.data / (output + ".csv")
                self.assertEqual(self.runner(name, *args, status=7).returncode, 7)
                self.assertFalse(path.exists())
                self.assertIn("exit 7", (self.data / f"{name}.log").read_text())
                self.assertEqual(self.runner(name, *args).returncode, 0)
                saved = path.read_text()
                self.assertIn("8x8x8 NN", saved)
                self.assertEqual(self.runner(name, *args, status=9).returncode, 9)
                self.assertEqual(path.read_text(), saved)
                self.assertEqual(list(self.data.glob(f".{name}.*")), [])

    def test_eight_column_verification_reads_tagged_runs(self):
        args = ("thin_gemm_verify.py", "callers", self.data, "Float64", "8", "profile", "c")
        empty = self.script(*args, check=False)
        self.assertNotEqual(empty.returncode, 0)
        self.assertIn("No measurement files", empty.stderr)
        for label in ("b1", "c1"):
            run = self.runner("thin_gemm", "eight", label, "1", "Float64", "", "v")
            self.assertEqual(run.returncode, 0)
        self.assertIn("1.000  1.000   0.50 rule", self.script(*args).stdout)
