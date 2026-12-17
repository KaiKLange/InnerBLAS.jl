"""Use the repository's benchmark manifest and an isolated first depot on an M1."""
import argparse
import json
import os
from pathlib import Path
import statistics
import subprocess
import tomllib

here = Path(__file__).resolve().parent
repo = Path.cwd()
types = {"all": ["Float32", "Float64", "ComplexF32", "ComplexF64"],
         "real": ["Float32", "Float64"], "none": []}
cases = [("gemm", "Float32"), ("gemm", "Float64"), ("gemm", "ComplexF64"),
         ("stepped", "Float64"), ("stepped", "ComplexF64"),
         ("split", "Float64"), ("split", "ComplexF64"), ("hecong", "ComplexF64")]


def project(root, kind):
    if kind == "all":
        return repo / "bench"
    folder = root / kind
    folder.mkdir(exist_ok=True)
    for name in ["Project.toml", "Manifest.toml"]:
        src = (repo / "bench" / name).read_text()
        assert src.count('path = ".."') == 1
        (folder / name).write_text(src.replace('path = ".."', f'path = "{repo}"'))
    (folder / "LocalPreferences.toml").write_text(
        f"[InnerBLAS]\nprecompile_types = {json.dumps(types[kind])}\n")
    return folder


def invoke(args, kind, name, *cmd):
    out = args.root / "raw" / name
    if out.exists():
        raise FileExistsError(out)
    print(name, flush=True)
    julia = [args.julia, f"--project={project(args.root, kind)}", "--startup-file=no", "-t1"]
    if name.endswith(".log"):
        with out.open("x") as f:
            subprocess.run(["/usr/bin/time", "-p", "caffeinate", "-is", *julia, *cmd],
                           stdout=f, stderr=subprocess.STDOUT, check=True)
    else:
        raw = subprocess.check_output([*julia, "--compiled-modules=strict", *cmd])
        record = tomllib.loads(raw.decode())
        if "coverage" in record:
            assert record["coverage"] == types[kind]
        else:
            image = tomllib.loads((out.parent / f"{kind}.toml").read_text())
            assert record["image_sha256"] == image["image_sha256"]
        out.write_bytes(raw)


def report(raw):
    for kind in types:
        img = tomllib.loads((raw / f"{kind}.toml").read_text())
        assert img["coverage"] == types[kind]
        print(kind, {k: v for k,v in img.items() if not isinstance(v, dict)})
        for key in ["by_file", "by_method"]:
            print(sorted(img[key].items(), key=lambda kv: -kv[1])[:10])
        rows = []
        for op, t in cases if kind != "none" else cases[1:2]:
            pair = [tomllib.loads((raw / f"{kind}-{op}-{t}-{i}.toml").read_text())
                    for i in range(2)]
            for row in pair:
                assert (row["operation"], row["type"]) == (op, t)
                assert row["image_sha256"] == img["image_sha256"]
                assert row["allocated"] == 0 and row["second"][1] == 0
            print(op, t, [r["first"] for r in pair])
            rows.extend(pair)
        print("loads", len(rows), "median s", statistics.median(r["load"][0] for r in rows),
              "median peak bytes", statistics.median(r["load_peak"] for r in rows),
              "max relative error", max(r["error"] for r in rows))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("julia")
    parser.add_argument("steps", nargs="+", choices=["build", "census", "cold", "report"])
    parser.add_argument("--images", nargs="+", choices=types, default=list(types))
    args = parser.parse_args()
    args.root = args.root.resolve()
    (args.root / "raw").mkdir(parents=True, exist_ok=True)
    assert Path(os.environ["JULIA_DEPOT_PATH"].split(":")[0]).resolve() == args.root / "depot"
    for step in args.steps:
        if step == "report":
            report(args.root / "raw")
        elif step == "cold":
            for i in range(2):
                for k, (op, t) in enumerate(cases):
                    kinds = args.images if (i+k)%2 == 0 else reversed(args.images)
                    for kind in kinds:
                        if kind == "none" and (op, t) != ("gemm", "Float64"):
                            continue
                        invoke(args, kind, f"{kind}-{op}-{t}-{i}.toml", here/"cold.jl", op, t)
        else:
            for kind in args.images:
                if step == "build":
                    invoke(args, kind, f"{kind}.log", "-e",
                           'Base.compilecache(Base.identify_package("InnerBLAS")); using InnerBLAS; '
                           '@show InnerBLAS.PRECOMPILE_TYPES Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath')
                else:
                    invoke(args, kind, f"{kind}.toml", here/"census.jl")


if __name__ == "__main__":
    main()
