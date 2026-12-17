"""Compare the first stable run of each four-type image in each process order."""
from pathlib import Path
from statistics import median
import sys
import tomllib

raw = Path(sys.argv[1])
assert __debug__


def read(path):
    return tomllib.loads(path.read_text())


def qualified(variant, seed):
    image = read(raw / ("all.toml" if variant == "base" else "shared-image.toml"))
    prior = read(raw / f"{variant}-{seed}.toml")
    assert prior["probe_sha256"] == read(raw.parent/"trsm-build.toml")["probe_sha256"] or variant == "base"
    for path in sorted(raw.glob(f"native-{variant}-{seed}-*.toml")):
        d = read(path)
        assert d["seed"] == seed and d["variant"] == variant
        assert d["image_sha256"] == image["image_sha256"]
        assert len(d["rows"]) == len(prior["rows"]) == 504
        rows = {}
        for row, check in zip(d["rows"], prior["rows"]):
            assert row["case"] == check["case"] and row["bits"] == check["bits"]
            assert row["allocated"] == 0 and len(row["ns"]) == 9
            rows[row["case"]] = median(row["ns"])
        assert len(rows) == 504
        if d["drift"] <= .05 and d["before"]["power_mode"] == d["after"]["power_mode"]:
            print(path.name, "drift", d["drift"], d["before"]["power_mode"])
            return rows, d["before"]["power_mode"]
    raise ValueError(f"No stable measurement of {variant} at seed {seed}")


ratios = []
for seed in (18731, 20118):
    old, a = qualified("base", seed)
    new, b = qualified("shared", seed)
    assert old.keys() == new.keys() and a == b
    pair = {k: new[k]/v for k, v in old.items()}
    ratios.append(pair)
    values = sorted(pair.values())
    print(seed, "median", median(values), "p10", values[50], "p90", values[453])
    for flag in "NTC":
        group = [v for k, v in pair.items() if k.startswith("ComplexF32/") and k.split("/")[4] == flag]
        print("ComplexF32", flag, "median", median(group))
both = sorted(((k, x, ratios[1][k]) for k, x in ratios[0].items()),
              key=lambda row: min(row[1:]), reverse=True)
print("Largest consistent slowdowns", both[:5])
print("Above 1.10 twice", sum(min(x, y) > 1.10 for k, x, y in both))
