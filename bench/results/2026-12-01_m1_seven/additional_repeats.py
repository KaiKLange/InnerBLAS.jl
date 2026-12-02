"""Complete missing independent M1 repeats and measure held-out QR and triangle cases."""
import argparse
from contextlib import chdir
import fcntl
import gzip
from pathlib import Path
import sys
import time
import tomllib

GROUPS = (("batch", 1), ("batch", 2), ("qr", 1), ("tri", 1), ("small", 1),
          ("precision", 1), ("qr_refine", 1), ("tri_refine", 1))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("study", type=Path, help="directory containing pairs.jl and run.py")
    parser.add_argument("checkout", type=Path)
    parser.add_argument("initial", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("julia")
    parser.add_argument("--qr-window", action="store_true", help="scan orders 69 through 164 in both QR layouts")
    opts = parser.parse_args()
    study, tree, initial, out = (p.resolve() for p in
                                 (opts.study, opts.checkout, opts.initial, opts.output))
    out.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(study))
    from run import queue, power_ok

    wrapper = Path(__file__).with_name("qr_window.jl" if opts.qr_window else "settled.jl").resolve()
    groups = (("qr_window", 1),) if opts.qr_window else GROUPS
    missing = []
    with (out / "queue.lock").open("a") as lock, chdir(tree):
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        for family, callers in groups:
            passes = 0
            for path in initial.glob(f"{family}-{callers}-*.toml.gz"):
                record = tomllib.loads(gzip.decompress(path.read_bytes()).decode())
                power = initial / (path.name.removesuffix(".toml.gz") + "-power.csv")
                passes += record["calibration_drift"] <= 0.05 and power_ok(power)
            for seed in range(11417, 13437, 101):
                if passes >= 2:
                    break
                name = f"{family}-{callers}-{seed}"
                while not all(queue.power()):
                    time.sleep(30)
                ok = queue.run(name, str(wrapper), [str(study / "pairs.jl"), family, str(seed)],
                               str(tree / "bench"), None, callers, out, opts.julia)
                passes += ok and power_ok(out / (name + "-power.csv"))
            if passes < 2:
                missing.append((family, callers, passes))
    if missing:
        raise RuntimeError(f"Missing qualified repeats: {missing}")


if __name__ == "__main__":
    main()
