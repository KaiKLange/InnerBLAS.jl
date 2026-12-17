"""Repeat probes in fresh processes. Run from the repository root on macOS."""
from itertools import product
from pathlib import Path
import argparse
import os
import subprocess
import tomllib

here = Path(__file__).resolve().parent
results = Path.cwd() / "bench/results"
cold = results / "2026-12-17_m1_compilation/cold.jl"
ad_env = results / "2026-11-28_m1_ad_budgets/environment"
types = ("Float64", "ComplexF64")


def measure(args, script, *case, compressed=False, repeat=None):
    name = "-".join((script.stem, *case))
    depot = args.root / "depot"
    if repeat is not None:
        name += f"-{'compressed' if compressed else 'plain'}-{repeat}"
    if compressed:
        depot = args.root / "compressed/depot"
    print(name, flush=True)
    env = os.environ.copy()
    env["JULIA_DEPOT_PATH"] = str(depot) + ":" + env["JULIA_DEPOT_PATH"].split(":", 1)[1]
    flags = ["--project=bench", "--compiled-modules=strict"]
    if script.stem == "ad":
        env["JULIA_LOAD_PATH"] = f"@:{ad_env}:@stdlib"
        flags = ["--project=.", "--compiled-modules=existing"]
    cmd = [args.julia, "--startup-file=no", "-t1", *flags, script, *case]
    folder = args.root / "raw"
    with (folder / f"{name}.log").open("x") as log:
        try:
            raw = subprocess.check_output(cmd, env=env, stderr=log, timeout=args.timeout)
        except subprocess.TimeoutExpired:
            print(f"Process exceeded {args.timeout} seconds", file=log)
            if script.stem != "ad":
                raise
            print("timed out", name, flush=True)
            return None
    with (folder / f"{name}.toml").open("xb") as f:
        f.write(raw)
    row = tomllib.loads(raw.decode())
    if not compressed:
        info = tomllib.loads((folder / "all.toml").read_text())
        assert row["image_sha256"] == info["image_sha256"]
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("julia")
    parser.add_argument("steps", nargs="+", choices=["plain", "compressed", "loads", "views", "ad"])
    parser.add_argument("--timeout", type=int, default=480)
    parser.add_argument("--modes", nargs="+", default=["forward", "reverse"])
    parser.add_argument("--types", nargs="+", default=types)
    parser.add_argument("--variants", nargs="+", default=["barrier", "original"])
    args = parser.parse_args()
    args.root = args.root.resolve()
    assert __debug__ and Path(os.environ["JULIA_DEPOT_PATH"].split(":")[0]).resolve() == args.root/"depot"
    for step in args.steps:
        if step == "views":
            for op, t, order in product(("gemm", "syrk", "gemmt"), types, ("rows", "both")):
                d = measure(args, here/"views.jl", op, t, order)
                print([(r["name"], round(r["first"][1], 4)) for r in d["rows"]], flush=True)
        elif step in ("plain", "compressed"):
            for i in range(2):
                for op, t in [("gemm", "Float64"), ("split", "Float64"), ("split", "ComplexF64")]:
                    d = measure(args, cold, op, t, compressed=step == "compressed", repeat=i)
                    print(d["first"], d["error"], flush=True)
        elif step == "loads":
            images = {True: set(), False: set()}
            for i in range(8):
                for variant in (i % 2 == 1, i % 2 == 0):
                    d = measure(args, here/"load.jl", compressed=variant, repeat=i)
                    images[variant].add(d["image_sha256"])
                    print(d["load"], d["rss_after"], d["load_peak"], flush=True)
            assert all(len(h) == 1 for h in images.values()) and images[True] != images[False]
            for variant in images:
                kind = "compressed" if variant else "plain"
                files = list((args.root/"raw").glob(f"cold-*-{kind}-*.toml"))
                assert len(files) == 6
                assert all(tomllib.loads(p.read_text())["image_sha256"] in images[variant] for p in files)
        else:
            for mode, t in product(args.modes, args.types):
                data = []
                for variant in args.variants:
                    d = measure(args, here/"ad.jl", variant, mode, t)
                    if d:
                        print(d["first_s"], d["warm"][-1]["bytes"], flush=True)
                        data.append(d)
                assert len({d["result_sha256"] for d in data}) <= 1


if __name__ == "__main__":
    main()
