"""Validate two-caller repeats with one operation and its same-shape control."""
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
repo = next(p for p in here.parents if (p / "bench/study_statistics.py").is_file())
sys.path.insert(0, str(repo / "bench/results/2026-11-29_m1_two_caller_level3"))
from summarize import main

cases = {"gemm64-tn": [("gemm!", "TN", 64)], "solve512": [("trsm!", "LLNN", 512)]}
if __name__ == "__main__":
    main(here, "be3e22b6143c76eb52b6f64f32482702a5f8c824",
         {2687: 2689, 2693: 2699, 2707: 2711}, families=cases,
         cases=cases.__getitem__, driver=here/"focused_pairs.jl")
