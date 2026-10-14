"""Fit a NEON Float32 transposed rank-k cutoff without using holdout shapes."""
import itertools
import json
import math
import statistics
import tomllib
from pathlib import Path

root = Path(__file__).parent
rows = tomllib.loads((root / 'neon_threshold.toml').read_text())['rows']
sets = {name: [r for r in rows if r['set'] == name]
        for name in ('train', 'validate', 'holdout')}
old = (128, 0, 160**3)
steps = (0, 8, 16, 24, 32, 48, 64, 80, 96, 112, 128, 160, 192, 256)
depths = (0, 4, 8, 12, 16, 24, 32, 48, 64, 96, 128)
work = (0,) + tuple(x**3 for x in (16, 24, 32, 48, 64, 96, 128, 160, 192, 256, 384))
candidates = list(itertools.product(steps, depths, work))


def cost(threshold, row):
    n, k, w = threshold
    packed = row['n'] >= n and row['k'] >= k and row['n']**2 * row['k'] >= w
    return statistics.median(row['packed' if packed else 'unpacked'])


def score(threshold, data):
    relative = [cost(threshold, r) / cost(old, r) for r in data]
    return {'geomean_relative_to_old': math.exp(statistics.mean(map(math.log, relative))),
            'worst_relative_to_old': max(relative)}


def fit(data):
    scores = [(score(t, data), t) for t in candidates]
    eligible = [(s, t) for s, t in scores if s['worst_relative_to_old'] <= 1.10]
    best = min(s['geomean_relative_to_old'] for s, t in eligible)
    near = [(s, t) for s, t in eligible if s['geomean_relative_to_old'] <= best * 1.0025]
    return min(near, key=lambda st: (sum(x != 0 for x in st[1]),
                                   st[0]['worst_relative_to_old'], st[0]['geomean_relative_to_old'],
                                   st[1]))[1]


train = fit(sets['train'])
validate = fit(sets['validate'])
combined = fit(sets['train'] + sets['validate'])
checks = [score(train, sets['validate']), score(validate, sets['train']),
          score(combined, sets['holdout'])]
accept = all(s['geomean_relative_to_old'] <= 0.99 and s['worst_relative_to_old'] <= 1.10
             for s in checks)
report = {'old_n_k_work': old, 'train_candidate': train, 'validate_candidate': validate,
          'combined_candidate': combined, 'cross_checks_and_holdout': checks,
          'scores': {name: score(combined, data) for name, data in sets.items()},
          'accept': accept}
(root / 'threshold_fit.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps(report, indent=2))
