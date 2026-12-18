"""Validate both images and paired measurements. Run from the repository root."""
from hashlib import sha256
from itertools import product
from math import isfinite
from pathlib import Path
from statistics import median
import sys
import tomllib

assert __debug__
here = Path(__file__).resolve().parent
raw = Path(sys.argv[1]) / "raw"
probe = Path("bench/results/2026-12-17_m1_compilation_followup/probe.jl")
sources = {"base": "005cf13fecd39df6785fd47f65d00829a5661bb580757c69be0222564db04aee",
           "nt": "c358c9ca60b681dd074b23d7c7aab88ff49b70db40119e759c0bac36a7dae035"}
types = ("ComplexF32", "ComplexF64")
entries = ("driver", "fast", "packed")
cases = {"/".join(map(str, row)) for row in product(
    entries, types, (33, 37, 96), (2, 3, 4, 5, 6, 7, 11), "UL", "NTC", "UN")}


def read(name):
    return tomllib.loads((raw / (name + ".toml")).read_text())


images = {"grid": [read("all"), read("nt")], "cold": [read("none"), read("nt-none")]}
for mode, (a, b) in images.items():
    assert a["image_sha256"] != b["image_sha256"]
    for img in (a, b):
        assert img["source_tree"] == "19b18e2d1bab149fcc2b77fc38ed4f92134acf80"
        assert img["coverage"] == (["Float32", "Float64", *types] if mode == "grid" else [])
        assert (img["julia"], img["target"], img["threads"]) == ("1.13.0", "apple-m1", 1)
a, b = images["grid"]
for k in ("library", "metadata", "debug", "serialized", "ir_bytes", "text", "code_instances"):
    print(k, a[k], b[k], b[k] - a[k])
for name in ("trsm_solve_left!", "trsm_tile_sum", "trsm_tile_accumulate"):
    print(name, [(img["references"]["InnerBLAS." + name], img["by_method"]["InnerBLAS." + name])
                 for img in (a, b)])


def load(mode, arm, seed):
    variant = ("base", "nt")[arm]
    prefix = f"{mode}-{variant}-{seed}"
    folders = [raw]
    if mode == "grid":
        folders = sorted(raw.parent.glob(f"rejected-{variant}-{seed}-*")) + folders
    files = [folder / f"{prefix}-{i}.toml" for folder in folders for i in range(1, 6)]
    for path in files:
        d = tomllib.loads(path.read_text())
        assert (d["mode"], d["variant"], d["seed"]) == (mode, variant, seed)
        assert d["source_sha256"] == sources[variant] and d["julia"] == "1.13.0"
        assert d["image_sha256"] == images[mode][arm]["image_sha256"]
        assert d["script_sha256"] == sha256((here / "measure.jl").read_bytes()).hexdigest()
        assert d["probe_sha256"] == sha256(probe.read_bytes()).hexdigest()
        if mode == "cold":
            assert len(d["rows"]) == 6 and not d["initial_panels"]
            assert all(r["second"][1] == 0 for r in d["rows"])
            assert [(r["type"], r["flag"]) for r in d["rows"]] == list(
                product(types, "NTC" if seed % 2 else "CTN"))
            return d
        for c in (d["before"], d["after"]):
            assert c["power_mode"] == "normal" and c["calibration_complete"]
        assert len(d["rows"]) == len(cases) and {r["case"] for r in d["rows"]} == cases
        for r in d["rows"]:
            assert r["allocated"] == 0 and len(r["bits"]) == 64 and isfinite(r["error"])
            assert len(r["ns"]) == 9 and all(isfinite(t) and t > 0 for t in r["ns"])
        print(path.relative_to(raw.parent), "drift", round(d["drift"], 4))
        if 0 <= d["drift"] <= 0.05:
            assert path.parent == raw
            return d
    raise ValueError(f"No stable run for {variant} at seed {seed}")


def check_panels(a, b, key):
    assert a["settings"] == b["settings"]
    old, new = a[key], b[key]
    conj = [p for p in old if "/conj/" in p]
    assert conj and conj == [p for p in new if "/conj/" in p]
    assert all(p.endswith("/TransposedPanel") for p in conj)
    shapes = [p.split("/conj/")[0] for p in conj]
    assert len(set(shapes)) == 13
    assert old == sorted(conj + [f"{s}/plain/{p}" for s in shapes
                                 for p in ("ColumnPanel", "TransposedPanel")])
    assert new == sorted(conj + [f"{s}/plain/ColumnAddress" for s in shapes])
    print(key, len(old), len(new), "conjugated", len(conj))


def summary(ratios):
    x = sorted(ratios)
    return tuple(round(y, 4) for y in (x[len(x)//10], median(x), x[-1-len(x)//10]))


pairs = []
for seed in (18731, 20118, 31415, 27182):
    a, b = [load("grid", arm, seed) for arm in (0, 1)]
    check_panels(a, b, "initial_panels")
    assert all(d["initial_panels"] == d["panels"] for d in (a, b))
    for t in ("Float32", "Float64"):
        def peak(d):
            return median(d[stage]["fma"][t]["peak_gflops"] for stage in ("before", "after"))
        print(t, "peak ratio", peak(b) / peak(a))
    by_shape = {}
    times = []
    for d in (a, b):
        times.append({r["case"]: median(r["ns"]) for r in d["rows"]})
        for r in d["rows"]:
            shape = r["case"].split("/", 1)[1]
            assert by_shape.setdefault(shape, r["bits"]) == r["bits"]
        print("max relative errors", [max(r["error"] for r in d["rows"]
                                            if r["case"].split("/")[1] == t) for t in types])
    pair = {k: times[1][k] / times[0][k] for k in cases}
    pairs.append(pair)
    for entry in entries:
        group = {k: v for k, v in pair.items() if k.startswith(entry + "/")}
        print(seed, entry, "p10/median/p90", summary(group.values()))
        for flags in ("NT", "N", "T", "C"):
            print(flags, summary(v for k, v in group.items() if k.split("/")[5] in flags))
        if entry == "fast":
            # Stored ComplexF64 with two or three columns, and 96 x 4, uses TRSV.
            eligible = [v for k, v in group.items() if k.split("/")[5] == "N"
                        and not ("/ComplexF64/" in k and
                                 (k.split("/")[3] in ("2", "3") or "/96/4/" in k))]
            assert len(eligible) == 140
            print("N without TRSV", summary(eligible))
        for m in (33, 37):
            k = f"{entry}/ComplexF32/{m}/6/L/C/N"
            print(k, *(round(t[k], 1) for t in times), round(pair[k], 4))
        if entry != "packed":
            print("Two-column ComplexF32 T/C", summary(v for k, v in group.items()
                  if "/ComplexF32/" in k and k.split("/")[3] == "2" and k.split("/")[5] in "TC"))
for entry in entries:
    rows = [(k, [pair[k] for pair in pairs]) for k in sorted(cases) if k.startswith(entry + "/")]
    print(entry, "over 3% in at least two pairs", sum(sum(v > 1.03 for v in x) >= 2 for _, x in rows))
    print("Largest median ratio", max(rows, key=lambda r: median(r[1])))

for seed in (18731, 20118, 31415, 27182):
    a, b = [load("cold", arm, seed) for arm in (0, 1)]
    check_panels(a, b, "panels")
    for d in (a, b):
        cache = d["cache_after"]
        print(seed, d["variant"], cache["trsm_solve_left!"], sum(x["ir_bytes"] for x in cache.values()))
        for t in types:
            print(t, sum(r["first"][1] for r in d["rows"] if r["type"] == t))
