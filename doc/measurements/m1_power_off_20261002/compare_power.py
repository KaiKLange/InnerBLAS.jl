"""Compare the two desktop runs; this is not a controlled power-mode experiment."""
import collections
import csv
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parent
OLD = ROOT.parent / "m1_open_items_20261002"
IGNORED = {"round", "min_ns", "median_ns", "allocated", "bits_match"}


def samples(path):
    groups = collections.defaultdict(list)
    with path.open() as stream:
        reader = csv.DictReader(stream)
        keys = [k for k in reader.fieldnames if k not in IGNORED]
        for row in reader:
            groups[tuple(row[k] for k in keys)].append(float(row["min_ns"]))
    return keys, {key: median(values) for key, values in groups.items()}


def main():
    for filename in ("complex.csv", "complex_short.csv", "dot_history.csv",
                     "nrm2.csv", "nrm2_groups.csv", "nrm2_sequential.csv",
                     "nrm2_paired.csv", "nrm2_short.csv"):
        keys, old = samples(OLD / filename)
        newkeys, new = samples(ROOT / filename)
        if keys != newkeys or old.keys() != new.keys():
            raise ValueError(f"Case mismatch: {filename}")
        output = ROOT / (Path(filename).stem + "_power_comparison.csv")
        with output.open("w") as stream:
            writer = csv.writer(stream)
            writer.writerow(keys + ["saving_on_ns", "saving_off_ns", "off_over_on"])
            for key in new:
                writer.writerow((*key, old[key], new[key], new[key] / old[key]))
        ratios = [new[key] / old[key] for key in new]
        print(filename, len(ratios), "cases; median off/on:", f"{median(ratios):.3f}")


if __name__ == "__main__":
    main()
