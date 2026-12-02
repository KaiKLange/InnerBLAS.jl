"""Collect serial Julia processes and retain their full calibrations and power logs."""
import argparse
import gzip
import importlib.util
from pathlib import Path
from statistics import median
import sys
import tomllib

HERE = Path(__file__).resolve().parent
REPORTS = Path.cwd() / "bench/results"
sys.path.insert(0, str(REPORTS / "2026-12-02_m1_rectangular_kernels"))
from subsets import drift, power_ok, rates


def qualification(path):
    data = tomllib.loads(gzip.decompress(path.read_bytes()).decode())
    before, after = data["before"], data["after"]
    assert len(before) == len(after) == 3
    assert all(c["levels"] == before[0]["levels"] and c["threads"] == data["callers"]
               and str(data["callers"]) in c["level_bandwidth"] for c in before + after)
    first, last = ([rates(c) for c in trials] for trials in (before, after))

    def center(trials):
        assert all(s.keys() == trials[0].keys() for s in trials)
        return {k: median(s[k] for s in trials) for k in trials[0]}

    change = drift(center(first), center(last))
    pairs = sum(drift(a, b) <= 0.05 for a in first for b in last)
    power = power_ok(path.with_name(path.name.removesuffix(".toml.gz") + "-power.csv"))
    return data, (power and change <= 0.05 and pairs >= 1, change, pairs, power)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("julia")
    parser.add_argument("output", type=Path)
    parser.add_argument("--orders", default="29,30,31,32,33")
    parser.add_argument("--callers", type=int, nargs="+", default=[1, 2])
    parser.add_argument("--seeds", type=int, nargs="+", default=[61057, 63031])
    parser.add_argument("--attempts", type=int, default=3)
    args = parser.parse_args()
    spec = importlib.util.spec_from_file_location("power_queue", REPORTS / "2026-11-30_m1_product_followup/queue.py")
    queue = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(queue)
    args.output.mkdir(parents=True, exist_ok=True)
    for attempt in range(args.attempts):
        for seed in args.seeds:
            for callers in args.callers:
                name = f"symv-c{callers}-{seed}-{args.orders.replace(',', '_')}"
                if any(qualification(p)[1][0] for p in args.output.glob(name + "-*.toml.gz")):
                    continue
                job = f"{name}-{attempt}"
                queue.run(job, str(HERE / "compare.jl"), [str(seed), args.orders],
                          "bench", None, callers, args.output, args.julia)
                print(job, qualification(args.output / (job + ".toml.gz"))[1], flush=True)


if __name__ == "__main__":
    main()
