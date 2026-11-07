"""Recompute accepted measurements: python3 bench/results/2026-11-07_m1_simplification/analyze.py"""
import collections
import csv
import hashlib
import json
import math
from pathlib import Path
import statistics as stats
import tarfile
import tomllib

HERE = Path(__file__).resolve().parent

def accepted(d):
    return (d.get('complete', False) and not d.get('disturbed', True)
            and not d.get('source_changed', False)
            and all(r.get('check_passed', True) and not r.get('error')
                    and not r.get('allocated', False) for r in d['rows']))

def write_csv(name, rows):
    if not rows:
        return
    with (HERE / name).open('w', newline='') as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]), lineterminator="\n")
        w.writeheader(); w.writerows(rows)

def main():
    provenance = json.loads((HERE / 'provenance.json').read_text())
    assert hashlib.sha256((HERE / 'records.tar.gz').read_bytes()).hexdigest() == provenance['archive_sha256']
    with tarfile.open(HERE / 'records.tar.gz') as archive:
        records = [tomllib.loads(archive.extractfile(m).read().decode())
                   for m in archive.getmembers() if m.name.endswith('.toml')]
    write_csv('qualification.csv', [dict(run=d['run_id'], suite=d['suite'],
        backend=d['backend'], callers=d['callers'], accepted=accepted(d),
        drift=d.get('calibration_drift', ''), rows=len(d['rows'])) for d in records])
    triangles=[]; profiles=[]; paired=[]
    for d in records:
        if not accepted(d): continue
        if d['suite'].startswith('simplification'):
            groups=collections.defaultdict(lambda:collections.defaultdict(list))
            triangle=d.get('study_part')=='triangle'
            keys=('eltype','side','trans','order','columns','reuses') if triangle else ('eltype','m','n','k')
            for r in d['rows']: groups[tuple(r[k] for k in keys)][r['variant']].append(r['seconds_median'])
            for key,variants in groups.items():
                t={k:stats.median(v) for k,v in variants.items()}
                row=dict(run=d['run_id'],**dict(zip(keys,key)))
                if triangle:
                    row.update(packed_over_persistent=t['packed']/t['persistent'],
                        fast_over_persistent=t['fast']/t['persistent'])
                    triangles.append(row)
                else:
                    row.update(micro_over_weighted=t['micro_panel']/t['weighted_shapes'],
                               neon_over_weighted=t['neon']/t['weighted_shapes'])
                    profiles.append(row)
        elif d['suite']=='paired-fast':
            groups=collections.defaultdict(lambda:collections.defaultdict(dict))
            for r in d['rows']: groups[r['pair']][r['block']][r['variant']]=r['seconds_median']
            for label,blocks in groups.items():
                variants=sorted(next(iter(blocks.values())))
                ratios=[b[variants[0]]/b[variants[1]] for b in blocks.values()]
                paired.append(dict(run=d['run_id'],pair=label,numerator=variants[0],
                    denominator=variants[1],median=stats.median(ratios),minimum=min(ratios),maximum=max(ratios)))
    write_csv('triangle.csv',triangles);write_csv('row_shapes.csv',profiles);write_csv('paired_fast.csv',paired)
    comparisons=collections.defaultdict(dict)
    for d in records:
        if d.get('compare_id') and accepted(d):
            comparisons[d['compare_id'],d['callers'],d['pass']][d['backend']]=d
    libraries=[]
    for (cid,callers,repeat),backends in comparisons.items():
        if set(backends)!= {'innerblas','openblas'}:continue
        a,b=backends['innerblas'],backends['openblas']
        other={r['input_index']:r for r in b['rows']}
        groups=collections.defaultdict(list)
        for r in a['rows']:
            s=other[r['input_index']]
            for k in ('kernel','eltype','m','n','k','trans','transA','transB','side','uplo','diag','stride','offset','alpha','beta'):
                assert r.get(k)==s.get(k),(k,r,s)
            if not r['m'] and not r['n']:continue
            if min(r['seconds_median'],s['seconds_median']) < max(a['t_min'],b['t_min']):continue
            groups[r['kernel'],r['eltype']].append(s['seconds_median']/r['seconds_median'])
        for (kernel,element),ratios in groups.items():
            libraries.append(dict(compare_id=cid,suite=a['suite'],callers=callers,pass_number=repeat,
                kernel=kernel,eltype=element,cases=len(ratios),
                openblas_over_innerblas=math.exp(stats.mean(map(math.log,ratios))),
                minimum=min(ratios),maximum=max(ratios)))
    write_csv('libraries.csv',libraries)
    print('records',len(records),'accepted performance',sum(accepted(d) for d in records),
          'paired library passes',sum(set(v)=={'innerblas','openblas'} for v in comparisons.values()))
    for label,rows,key in [('triangle packed',triangles,'packed_over_persistent'),
                           ('triangle fast',triangles,'fast_over_persistent'),
                           ('weighted shapes',profiles,'micro_over_weighted')]:
        vals=[r[key] for r in rows];print(label,len(vals),min(vals),stats.median(vals),max(vals))
    print('paired',paired)
    for suite in ('level1_focus','level2_focus','level3_focus'):
        print(suite,sorted(set((r['eltype'],r['callers']) for r in libraries if r['suite']==suite)))
if __name__=='__main__':main()
