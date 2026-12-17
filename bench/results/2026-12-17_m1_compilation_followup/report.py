"""Validate paired process records and print elapsed-time ratios for the shared solve."""
from collections import defaultdict
from itertools import product
from pathlib import Path
from statistics import median
import math
import sys
import tomllib


def read(path):
    with Path(path).open('rb') as f:
        r = tomllib.load(f)
    assert r['threads'] == 1 and r['target'] == r['cpu']
    assert not any(t.startswith('Complex') for t in r['precompiled'])
    assert len(r['cold']) == 6
    for c in r['cold']:
        assert c['second'][1] == 0 and c['first'][1] > 0
    ts = ('ComplexF32', 'ComplexF64')
    cases = product(ts, (33, 37, 96), (2, 3, 4, 5, 6, 7, 11), 'UL', 'NTC', 'UN')
    keys = {'/'.join(map(str, c)) for c in cases}
    rows = {d['case']: d for d in r['rows']}
    assert rows.keys() == keys and len(r['rows']) == len(keys)
    for k, d in rows.items():
        assert d['allocated'] == 0 and len(d['ns']) == 9
        assert all(math.isfinite(t) and t > 0 for t in d['ns'])
        assert d['error'] <= 8*int(k.split('/')[1])*2**(-23 if k.startswith('ComplexF32') else -52)
    print(path, 'drift %.2f%%' % (100*r['drift']), 'max error %.3g' % max(d['error'] for d in rows.values()))
    print('  power', r['before']['power_mode'], r['after']['power_mode'])
    for T in ts:
        cold = {row['flag']: row['first'][1] for row in r['cold'] if row['type'] == T}
        assert cold.keys() == set('NTC')
        print(' ', T, 'compilation %.3fs' % sum(cold.values()), cold)
    for names in [('trsm_solve_left!', 'probe_solve!'), ('trsm_tile_left!',),
                  ('trsm_tile_sum',), ('trsm_tile_accumulate',), tuple(r['cache_after'])]:
        diff = {k: sum(r['cache_after'][n][k] - r['cache_before'][n][k]
                       for n in names if n in r['cache_after']) for k in ('cached', 'strings', 'ir_bytes')}
        print(' ', names[0] if len(names) < 3 else 'all measured helpers', diff)
    return r, rows


def summary(values):
    a = sorted(values)
    return ('n=%d median %.3f p10 %.3f p90 %.3f >1.10 %d <0.90 %d' %
            (len(a), median(a), a[len(a)//10], a[9*len(a)//10],
             sum(v > 1.10 for v in a), sum(v < 0.90 for v in a)))


def main(paths):
    assert __debug__ and paths and len(paths) % 2 == 0
    common = None
    observed = defaultdict(list)
    for left, right in zip(paths[::2], paths[1::2]):
        a, before = read(left)
        b, after = read(right)
        assert a['variant'] == 'base' and b['variant'] in ('shared', 'outline')
        assert a['seed'] == b['seed']
        for row in (a, b):
            identity = [row[k] for k in ('julia', 'settings', 'source_sha256', 'script_sha256',
                                         'image_sha256', 'target', 'precompiled')]
            if common is None:
                common = identity
            assert common == identity
        times = defaultdict(list)
        for key, d in before.items():
            assert d['bits'] == after[key]['bits']
            ratio = median(after[key]['ns']) / median(d['ns'])
            T, m, n, u, t, diag = key.split('/')
            observed[b['variant'], key].append(ratio)
            for group in ('overall', T+'/'+t, 'nrhs='+n):
                times[group].append(ratio)
        print(b['variant'], '/', a['variant'], 'elapsed ns, seed', a['seed'])
        for group in sorted(times):
            print(' ', group, summary(times[group]))
    for v in sorted({v for v, k in observed}):
        pairs = [(k, r) for (sv, k), r in observed.items() if sv == v]
        if max(len(r) for k, r in pairs) < 2:
            continue
        assert all(len(r) >= 2 for k, r in pairs)
        print(v, 'slower by >10% on all runs', sum(min(r) > 1.1 for k, r in pairs),
              'faster by >10% on all runs', sum(max(r) < .9 for k, r in pairs))
        print('  largest repeatable slowdowns', sorted(pairs, key=lambda x: min(x[1]), reverse=True)[:5])


if __name__ == '__main__':
    main(sys.argv[1:])
