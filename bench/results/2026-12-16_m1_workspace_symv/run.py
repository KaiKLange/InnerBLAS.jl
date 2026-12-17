"""Run one fresh measurement at a time with AC sampling and full calibration."""
from pathlib import Path
import importlib.util
import sys

root = Path.cwd() / "bench/results"
here = Path(__file__).resolve().parent
sys.path.insert(0, str(root / "2026-12-02_m1_symv_second_image"))
from run import qualification

spec = importlib.util.spec_from_file_location("power", root / "2026-11-30_m1_product_followup/queue.py")
power = importlib.util.module_from_spec(spec)
spec.loader.exec_module(power)

if __name__ == "__main__":
    julia, dest, *jobs = sys.argv[1:]
    folder = Path(dest)
    folder.mkdir(parents=True, exist_ok=True)
    for job in jobs:
        kind, count, seed, attempt = job.split("-")
        power.run(job, str(here / (kind + ".jl")), [seed], "bench", None, int(count), folder, julia)
        data, status = qualification(folder / (job + ".toml.gz"))
        print(job, len(data["rows"]), max(r["ratio"] for r in data["rows"]), status, flush=True)
