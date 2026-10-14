"""Compare separate-process diagnostics; ratios are not paired measurements."""
import statistics as stats
import sys
import tomllib
from pathlib import Path
root = Path(__file__).parent
baseline = tomllib.loads((root / 'baseline.toml').read_text())
candidate = tomllib.loads((root / (sys.argv[1] + '.toml')).read_text())
key = lambda r: (r['type'], r['profile'], r['form'], r['n'])
base = {key(r): r for r in baseline['rows']}
ratios = []
for row in candidate['rows']:
    reference = base[key(row)]
    assert row['output_sha256'] == reference['output_sha256'], key(row)
    ratios.append((key(row), stats.median(row['seconds']) / stats.median(reference['seconds'])))
print('Matching output hashes:', len(ratios))
for t in ('Float32', 'Float64', 'ComplexF32', 'ComplexF64'):
    values = [v for k, v in ratios if k[0] == t]
    print(t, 'median / min / max:', stats.median(values), min(values), max(values))
for label, record in [('baseline', baseline), (sys.argv[1], candidate)]:
    print(label, 'first-call bytes', sum(r['bytes'] for r in record['first_calls']),
          'compressed bytes', record['inferred_code']['unique_compressed_bytes'])
print('Slowest relative cases:', sorted(ratios, key=lambda p: -p[1])[:8])
