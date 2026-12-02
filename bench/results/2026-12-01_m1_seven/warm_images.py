"""Bracket warm timings in a fresh process with two timings of the other image."""
import argparse
from contextlib import chdir
import fcntl
import os
from pathlib import Path
import sys
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for field in ("study", "baseline", "candidate", "candidate_depot", "patch", "output"):
        parser.add_argument(field, type=Path)
    parser.add_argument("julia")
    opts = parser.parse_args()
    study, base, cand, depot, patch, output = (getattr(opts, k).resolve() for k in
        ("study", "baseline", "candidate", "candidate_depot", "patch", "output"))
    sys.path.insert(0, str(study))
    from run import queue, power_ok
    driver = str(Path(__file__).with_name("warm_image.jl").resolve())
    output.mkdir(exist_ok=True, parents=True)
    with (output / "queue.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        for block in range(8):
            seed = 14327 + block * 101
            arms = ("baseline", "candidate", "baseline") if block % 2 == 0 else (
                    "candidate", "baseline", "candidate")
            for pos, arm in enumerate(arms):
                tree = cand if arm == "candidate" else base
                os.environ["INNERBLAS_WORKLOAD_PATCH"] = str(patch) if arm == "candidate" else ""
                while not all(queue.power()):
                    time.sleep(30)
                name = f"warm-{block}-{pos}-{arm}"
                with chdir(tree):
                    queue.run(name, driver, [str(seed)], str(tree / "bench"),
                              depot if arm == "candidate" else None, 1, output, opts.julia)
                if not power_ok(output / (name + "-power.csv")):
                    raise RuntimeError(f"Power changed during block {block}. Repeat the block in a fresh directory.")


if __name__ == "__main__":
    main()
