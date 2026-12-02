"""Combine the independent seeds without pooling observations from different sessions."""
import argparse
from collections import defaultdict
import csv
from pathlib import Path
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pairs",type=Path,help="CSV written by report.py")
    args = parser.parse_args()
    groups = defaultdict(dict)
    keys = ("family","index","type","m","n","k","flags","beta","layout","baseline","arm","base_route","route")
    with args.pairs.open() as stream:
        for row in csv.DictReader(stream):
            case = tuple(row[key] for key in keys)
            seed = int(row["seed"])
            assert seed not in groups[case]
            groups[case][seed] = row
    writer = csv.writer(sys.stdout,lineterminator="\n")
    writer.writerow((*keys,"seeds","ratio_low","ratio_high","spread_low","spread_high"))
    for case, repeats in groups.items():
        ratios = [float(v["median_ratio"]) for v in repeats.values()]
        low = min(float(v["second_fastest_ratio"]) for v in repeats.values())
        high = max(float(v["second_slowest_ratio"]) for v in repeats.values())
        writer.writerow((*case,len(repeats),min(ratios),max(ratios),low,high))


if __name__ == "__main__":
    main()
