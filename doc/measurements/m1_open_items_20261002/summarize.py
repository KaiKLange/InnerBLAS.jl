"""Summarize paired round minima. Python standard library only."""
import collections
import csv
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parent


def ratios(filename, keys, baseline):
    rounds = collections.defaultdict(dict)
    with (ROOT / filename).open() as stream:
        for row in csv.DictReader(stream):
            key = tuple(row[k] for k in keys)
            rounds[key + (row["round"],)][row["variant"]] = float(row["min_ns"])
    paired = collections.defaultdict(list)
    for key, times in rounds.items():
        for variant, time in times.items():
            paired[key[:-1] + (variant,)].append(time / times[baseline])
    return {key: median(values) for key, values in paired.items()}


def main():
    for name in ("nrm2.csv", "nrm2_groups.csv", "nrm2_sequential.csv", "nrm2_paired.csv"):
        print("\n", name, "time / historical, n=16384")
        for key, value in ratios(name, ("type", "n", "profile"), "historical").items():
            if key[1] == "16384":
                print(",".join(key), f"{value:.3f}")
    print("\nShort strided nrm2: time / current")
    for key, value in ratios("nrm2_short.csv", ("type", "n", "stride"), "current").items():
        print(",".join(key), f"{value:.3f}")
    keys = ("kernel", "type", "m", "n", "flag", "offset", "scalar")
    for base in ("U1", "OpenBLAS"):
        print("\nComplex kernels: time /", base)
        for key, value in ratios("complex.csv", keys, base).items():
            if key[-1] == "U2":
                print(",".join(key), f"{value:.3f}")
    print("\nSmall GEMV: U2 / U1")
    for key, value in ratios("complex_short.csv", ("type", "m", "flag", "beta"), "U1").items():
        if key[-1] == "U2":
            print(",".join(key), f"{value:.3f}")
    print("\nHistorical and current dot: U2 / U1")
    with (ROOT / "dot_history.csv").open() as stream:
        rows = list(csv.DictReader(stream))
    # This sweep records the source separately from the unroll parameter.
    groups = collections.defaultdict(dict)
    for row in rows:
        key = tuple(row[k] for k in ("type", "n", "source", "round"))
        groups[key][row["U"]] = float(row["min_ns"])
    values = collections.defaultdict(list)
    for key, times in groups.items():
        values[key[:-1]].append(times["2"] / times["1"])
    for key, values in values.items():
        print(",".join(key), f"{median(values):.3f}")


if __name__ == "__main__":
    main()
