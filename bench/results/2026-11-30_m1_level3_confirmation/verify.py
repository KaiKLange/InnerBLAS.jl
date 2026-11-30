"""Use the same checks as the original two-caller study with independent seeds."""
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
repo = next(p for p in here.parents if (p / "bench/study_statistics.py").is_file())
sys.path.insert(0, str(repo / "bench/results/2026-11-29_m1_two_caller_level3"))
from summarize import main

if __name__ == "__main__":
    main(here, "be3e22b6143c76eb52b6f64f32482702a5f8c824",
         {2657: 2659, 2663: 2671, 2677: 2683})
