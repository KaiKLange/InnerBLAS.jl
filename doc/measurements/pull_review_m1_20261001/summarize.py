"""Summarize paired old/new timing rounds; Python standard library only."""
import csv
import statistics
from collections import defaultdict
from pathlib import Path

root = Path(__file__).resolve().parent
rows = list(csv.DictReader((root / 'compare.csv').open()))
groups = defaultdict(dict)
columns = ('kernel', 'type', 'n', 'stride', 'offset', 'profile')
for row in rows:
    key = tuple(row[k] for k in columns)
    groups[key][int(row['round']), row['version']] = float(row['min_ns'])
with (root / 'summary.csv').open('w') as out:
    writer = csv.writer(out)
    writer.writerow((*columns, 'old_ns', 'new_ns', 'median_ratio', 'min_ratio', 'max_ratio'))
    for key, vals in groups.items():
        rounds = sorted({r for r, _ in vals})
        ratios = [vals[r, 'new'] / vals[r, 'old'] for r in rounds]
        writer.writerow((*key, statistics.median(vals[r,'old'] for r in rounds),
                         statistics.median(vals[r,'new'] for r in rounds),
                         statistics.median(ratios), min(ratios), max(ratios)))
print(f'{len(groups)} cases, {len(rows)} timings; allocation flags: '
      f'{sum(r["allocated"] == "true" for r in rows)}')
checks = list(csv.DictReader((root / 'compare_checks.csv').open()))
print(f'{len(checks)} output comparisons; mismatches: '
      f'{sum(r["bits_match"] != "true" for r in checks)}')
