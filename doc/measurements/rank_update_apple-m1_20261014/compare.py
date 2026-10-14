"""Compare matching rank-update timing records; ratios below one favor candidate."""
import statistics
import sys
import tomllib
from pathlib import Path

root = Path(__file__).parent
baseline, candidate = (tomllib.loads((root / (name + '.toml')).read_text())
                       for name in sys.argv[1:3])
keys = ('type', 'file', 'n', 'k', 'uplo', 'flag')
assert len(baseline['rows']) == len(candidate['rows'])
for a, b in zip(baseline['rows'], candidate['rows']):
    assert tuple(a[k] for k in keys) == tuple(b[k] for k in keys)
for dtype in ('Float32', 'Float64', 'ComplexF32', 'ComplexF64'):
    for profile in ('default', 'neon', 'avx512'):
        for path in ('packed', 'unpacked'):
            ratios = []
            for a, b in zip(baseline['rows'], candidate['rows']):
                if a['type'] != dtype or a['file'] != profile:
                    continue
                x, y = (statistics.median(r['seconds'][path]) for r in (a, b))
                if x > 0 and y > 0:
                    ratios.append(y / x)
            print(dtype, profile, path, len(ratios),
                  *(f'{x:.3f}' for x in (min(ratios), statistics.median(ratios), max(ratios))))
