"""Run the M1 review studies serially from the repository root."""
import argparse
import importlib.util
import itertools
import os
from pathlib import Path
import random
import subprocess

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
PREVIOUS = HERE.parent / "2026-11-30_m1_product_followup"
STRUCTURED = HERE.parent / "2026-11-30_m1_structured_followup"
ORDERS = (112, 128, 132, 135, 136, 137, 140, 144)
REVISIONS = ("e02cdb99", "e447ef96")


def module(path):
    spec = importlib.util.spec_from_file_location(path.stem + "_study", path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


def checkout(root, rev):
    tree = root / rev
    if not tree.exists():
        subprocess.run(["git", "clone", "-q", "--local", str(REPO), tree], check=True)
        subprocess.run(["git", "checkout", "-q", rev], cwd=tree, check=True)
    actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=tree, text=True)
    changes = subprocess.check_output(["git", "status", "--porcelain"], cwd=tree)
    if changes or not actual.startswith(rev):
        raise ValueError(f"expected clean checkout of {rev} at {tree}")
    return tree


def trmm_script(root):
    old = "(88,112,136,176,208)"
    source = (STRUCTURED / "pairs.jl").read_text()
    assert source.count(old) == 1
    path = root / "pairs.jl"
    path.write_text(source.replace(old, str(ORDERS).replace(" ", "")))
    return path


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("study", choices=("trmm", "latency", "small", "batch", "unchanged", "indexed"))
    p.add_argument("julia")
    p.add_argument("scratch", type=Path)
    p.add_argument("--candidate-revision", help="revision with the indexed-view fix")
    p.add_argument("--candidate", type=Path)
    p.add_argument("--candidate-depot", type=Path)
    args = p.parse_args()
    root = args.scratch.resolve()
    out = root / args.study
    out.mkdir(parents=True, exist_ok=True)
    runner = module(PREVIOUS / "queue.py")
    if not all(runner.power()):
        raise RuntimeError("requires AC power with Low Power Mode off")

    def run(tree, env, *command):
        if not all(runner.power()):
            raise RuntimeError("power settings changed")
        subprocess.run(["caffeinate", "-is", args.julia, "--startup-file=no",
                        "--project=bench", "-t1", *command], cwd=tree, env=env, check=True)
        if not all(runner.power()):
            raise RuntimeError("power settings changed")

    if args.study == "trmm":
        if not (args.candidate and args.candidate_depot):
            p.error("trmm requires --candidate and --candidate-depot")
        project, depot = args.candidate.resolve() / "bench", args.candidate_depot.resolve()
        os.chdir(checkout(root, "ac48a369"))
        script = trmm_script(root)
        qualified = {1: 0, 2: 0}
        for seed in range(7331, 7937, 101):
            for callers in qualified:
                if qualified[callers] < 2:
                    qualified[callers] += runner.run(f"trmm-c{callers}-{seed}", str(script),
                        ["trmm", str(seed)], project, depot, callers, out, args.julia)
            if min(qualified.values()) >= 2:
                break
        print("Qualified sessions by caller count", qualified)
        if min(qualified.values()) < 2:
            raise RuntimeError("fewer than two qualified TRMM sessions per caller count")
        return
    if args.study == "indexed":
        if not args.candidate_revision:
            p.error("indexed requires --candidate-revision")
        for rev in ("23d21f6d", args.candidate_revision):
            tree = checkout(root, rev)
            os.chdir(tree)
            runner.run("indexed-"+rev, str(HERE/"indexed.jl"), [], tree/"bench", None, 1, out, args.julia)
        return
    warm_studies = {"small": ("55774b30", "small_symm.jl", (8653,8754)),
                    "unchanged": ("55774b30", "unchanged.jl", (8653,8754)),
                    "batch": ("23d21f6d", "batch.jl", (8451,8552))}
    if args.study in warm_studies:
        rev, script, seeds = warm_studies[args.study]
        tree = checkout(root, rev)
        os.chdir(tree)
        qualified = 0
        for seed in range(seeds[0], seeds[0]+6*101, 101):
            qualified += runner.run(f"{args.study}-{seed}", str(HERE/script), [str(seed)],
                                    tree/"bench", None, 1, out, args.julia)
            if qualified == 2:
                break
        print(args.study, "qualified sessions", qualified)
        if qualified < 2:
            raise RuntimeError(f"{args.study} had fewer than two qualified sessions")
        return

    cases = {}
    for rev in REVISIONS:
        tree = checkout(root, rev)
        depot = root / ("depot-" + rev)
        depot.mkdir(exist_ok=True)
        env = dict(os.environ, JULIA_CPU_TARGET="native",
                   JULIA_DEPOT_PATH=str(depot) + ":" + os.environ.get("JULIA_DEPOT_PATH", ""))
        run(tree, env, "-e", "using InnerBLAS")
        cases[rev] = (tree, env)
    rng = random.Random(7141)
    for trial in range(3):
        order = list(itertools.product(REVISIONS, ("integer", "native"), ("axpy", "syr", "gemmw")))
        rng.shuffle(order)
        for rev, scalar, family in order:
            path = out / f"{rev}-{scalar}-{family}-{trial}.toml"
            if not path.exists():
                run(*cases[rev], "--compiled-modules=existing", HERE/"first_call.jl",
                    family, scalar, path)


if __name__ == "__main__":
    main()
