"""Collect serial, AC-powered native-image probes on an Apple M1."""
import argparse
from contextlib import chdir
import fcntl
import importlib.util
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("experiments", type=Path, help="contains the variant checkouts and their -depot directories")
    parser.add_argument("base_depot", type=Path)
    parser.add_argument("julia")
    parser.add_argument("mode", choices=["cold", "split", "dots"])
    opts = parser.parse_args()
    base, root, base_depot = (p.resolve() for p in (opts.base,opts.experiments,opts.base_depot))
    # Reuse the machine power sampler and continuous power check from the earlier M1 studies.
    prior = base / "bench/results/2026-12-01_m1_seven"
    spec = importlib.util.spec_from_file_location("previous_run", prior / "run.py")
    prev = importlib.util.module_from_spec(spec)
    sys.path.insert(0, str(prior))
    spec.loader.exec_module(prev)
    output = root / "records"
    output.mkdir(exist_ok=True)
    mode = opts.mode
    variant = "f64" if mode == "cold" else mode
    def session(arm, param, idx):
        tree = base if arm == "base" else root / arm
        depot = base_depot if arm == "base" else root / (arm + "-depot")
        name = f"{mode}-{idx}-{arm}-{param}"
        if not (output / (name + ".toml.gz")).exists() and not all(prev.queue.power()):
            raise SystemExit("Measurements need AC power and Low Power Mode off.")
        with chdir(tree):
            ok = prev.queue.run(name, str(HERE/"probe.jl"), [mode,arm,str(param)],
                                str(tree/"bench"),depot,1,output,opts.julia)
        return ok and prev.power_ok(output / (name + "-power.csv"))

    with (output/"queue.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        if mode == "cold":
            for trial in range(2):
                for index,t in enumerate(("Float64","ComplexF32","Float32","ComplexF64")):
                    order = ("base", variant) if (trial + index) % 2 == 0 else (variant, "base")
                    for arm in order:
                        if not session(arm,t,trial):
                            raise RuntimeError("cold session lost power qualification")
        else:
            # Independently qualify each arm at each seed. Retry only the disturbed arm.
            for trial,seed in enumerate((18731,20117)):
                order = ("base", variant) if trial == 0 else (variant, "base")
                for arm in order:
                    for attempt in range(8):
                        if session(arm,seed,attempt):
                            break
                    else:
                        raise RuntimeError(f"missing qualified {mode} {arm} seed {seed}")

if __name__ == "__main__":
    main()
