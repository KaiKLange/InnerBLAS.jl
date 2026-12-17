"""Run the process-local experiments after collecting the package image records."""
from pathlib import Path
import argparse
import os
import subprocess
import tomllib

here = Path(__file__).resolve().parent


def run(args, name, flags, script, *extra, timeout=180):
    raw = args.root / "raw"
    cmd = [args.julia, "--startup-file=no", "-t1", *flags, here/script, *extra]
    print(name, flush=True)
    with (raw/f"{name}.log").open("x") as log:
        try:
            data = subprocess.check_output(cmd, stderr=log, timeout=timeout)
        except subprocess.TimeoutExpired:
            print(f"Exceeded {timeout} seconds", file=log)
            print(name, "timed out", flush=True)
            return None
    result = tomllib.loads(data.decode())
    (raw/f"{name}.toml").write_bytes(data)
    print(result, flush=True)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("julia")
    parser.add_argument("mode", choices=["split", "full", "ad"])
    args = parser.parse_args()
    raw = args.root / "raw"
    if args.mode != "ad":
        empty = args.mode == "split"
        cache = "none.toml" if empty else "all.toml"
        image = tomllib.loads((raw/cache).read_text())
        project = args.root/"none" if empty else Path("bench")
        flags = [f"--project={project}", "--compiled-modules=strict"]
        for t in ("Float64", "ComplexF64"):
            hashes = set()
            for i in range(2):
                for v in (("symbol", "tag") if i == 0 else ("tag", "symbol")):
                    name = f"{args.mode}-{v}-{t}-{i}"
                    result = run(args, name, flags, "split.jl", v, "split", t)
                    assert result and result["image_sha256"] == image["image_sha256"]
                    stats = dict(line.split() for line in (raw/f"{name}.log").read_text().splitlines())
                    assert int(stats["split_congruence!"]) > 0
                    # The full image already contains some of these methods.
                    if empty:
                        for f in ("panel_congruence!", "small_congruence!", "congruence_panel!"):
                            assert (int(stats[f]) == 0) == (v == "tag")
                    hashes.add(stats["output"])
            assert len(hashes) == 1
    else:
        image = tomllib.loads((raw/"all.toml").read_text())
        test = Path.cwd()/"bench/results/2026-11-28_m1_ad_budgets/environment"
        os.environ["JULIA_LOAD_PATH"] = f"@:{test}:@stdlib"
        flags = ["--project=.", "--compiled-modules=existing"]
        barrier = run(args, "barrier", flags, "ad.jl", "barrier")
        assert barrier and barrier["image_sha256"] == image["image_sha256"]
        original = run(args, "original", flags, "ad.jl", "original")
        if original:
            assert original["image_sha256"] == image["image_sha256"]
            assert original["result_sha256"] == barrier["result_sha256"]


if __name__ == "__main__":
    main()
