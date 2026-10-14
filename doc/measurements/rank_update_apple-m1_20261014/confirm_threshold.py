"""Score the fixed conservative cutoff on the untouched confirmation sample."""
import json
import math
import statistics
import tomllib
from pathlib import Path

root = Path(__file__).parent
old = (128, 0, 160**3)
candidate = (64, 0, 96**3)

def cost(threshold, row):
    n, k, w = threshold
    packed = row['n'] >= n and row['k'] >= k and row['n']**2 * row['k'] >= w
    return statistics.median(row['packed' if packed else 'unpacked'])

records = tomllib.loads((root / 'neon_threshold.toml').read_text())['rows']
records += tomllib.loads((root / 'neon_threshold_confirm.toml').read_text())['rows']
scores = {}
for name in ('train', 'validate', 'holdout', 'confirm'):
    rows = [r for r in records if r['set'] == name]
    ratios = [cost(candidate, r) / cost(old, r) for r in rows]
    scores[name] = {'cases': len(rows), 'geomean_relative_to_old': math.exp(statistics.mean(map(math.log, ratios))),
                    'worst_relative_to_old': max(ratios)}
accept = all(s['geomean_relative_to_old'] <= 0.99 and s['worst_relative_to_old'] <= 1.10
             for s in scores.values())
report = {'old_n_k_work': old, 'candidate_n_k_work': candidate, 'scores': scores, 'accept': accept}
(root / 'threshold_confirmation.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps(report, indent=2))
