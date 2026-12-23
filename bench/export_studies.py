# Export clean-source Level 1, Level 2, Fast and cache-block study records.
# Python 3.11+: python3 bench/export_studies.py COMMIT OUTPUT_DIR PREFIX
# Retain calibration failures; flag zero minima and timed intervals below
# the latency floor. Level 1 intervals contain batch calls, so their floor
# applies before division by batch. Ratios require all passes to resolve.
# Confidence intervals use the supported 3-pass or 30-block sample counts.
# Other counts retain descriptive ratios and mark the interval unavailable.
import collections
import csv
import gzip
import hashlib
import io
import json
import math
import pathlib
import statistics
import sys
import tomllib
from tempfile import TemporaryDirectory
from study_statistics import ratio_interval
from record_checks import checked_row

root = pathlib.Path(__file__).resolve().parent.parent


def require(condition, message):
    if not condition:
        raise ValueError(message)


def validate(r, path):
    require(any(math.isclose(drift(r,skip), r['calibration_drift'], abs_tol=1e-14) for skip in (True, False)), path)
    require(r['source_changed'] is False and r['innerblas_dirty'] is False, path)
    require(r['rows'] or r['suite'] == 'calibration-stability', path)
    for row in r['rows']:
        require(checked_row(r, row, bounded=True), (path, 'missing or failed checks'))
        for metric in ('seconds_min', 'seconds_median'):
            value = row.get(metric, row['seconds_min'])
            require(type(value) in (int, float) and math.isfinite(value) and value >= 0, path)


def resolved(x,r):
    return x['seconds_min']>0 and x['seconds_min']*x.get('batch',1)>=r['t_min']


def rel(a,b):
    if not math.isfinite(a) or not math.isfinite(b):return math.inf
    return abs(a-b)/max(abs(a),abs(b)) if a!=b else 0.0


def drift(r, skip_unmeasured=True):
    # bench/calibration.jl, calibration_drift: a bandwidth of the last cache
    # level that both calibrations report unmeasured (NaN) is not compared.
    # Records written before that rule store infinite drift for it.
    a, b = r['calibration_before'], r['calibration_after']
    version = a.get('calibration_version', 1)
    levels = a.get('levels', [])
    if version != b.get('calibration_version', 1) or levels != b.get('levels', []):
        return math.inf
    # Older records without cache discovery compared memory alone.
    if (version >= 2 and not levels) or (levels and 'name' not in levels[-1]):
        return math.inf
    watched = [levels[-1]['name'], 'memory'] if levels else ['memory']
    fa, fb = a.get('fma', {}), b.get('fma', {})
    ba, bb = a.get('level_bandwidth', {}), b.get('level_bandwidth', {})
    if not fa or not ba or fa.keys() != fb.keys() or ba.keys() != bb.keys():
        return math.inf
    largest = 0.0
    for typ, peaks in fa.items():
        other = fb[typ]
        largest = max(largest, rel(peaks.get('peak_gflops', math.nan),
                                   other.get('peak_gflops', math.nan)))
        pa = peaks.get('peak_gflops_per_caller', {})
        pb = other.get('peak_gflops_per_caller', {})
        if pa.keys() != pb.keys() or (version >= 2 and pa.keys() != ba.keys()):
            return math.inf
        for callers, v in pa.items():
            largest = max(largest, rel(v, pb[callers]))
    for callers, readings in ba.items():
        for level in watched:
            left = readings.get(level, {})
            right = bb[callers].get(level, {})
            if not left or left.keys() != right.keys():
                return math.inf
            for kind, v in left.items():
                w = right[kind]
                if skip_unmeasured and level != 'memory' and math.isnan(v) and math.isnan(w):
                    continue
                largest = max(largest, rel(v, w))
    return largest


def json_safe(value):
    if isinstance(value,float) and not math.isfinite(value):return None
    if isinstance(value,dict):return {k:json_safe(v) for k,v in value.items()}
    if isinstance(value,list):return [json_safe(v) for v in value]
    return value


def descriptive_ratio(a,b):
    ratios=[y/x for x,y in zip(a,b)]
    return dict(pairs=len(ratios),ratio=math.exp(statistics.mean(map(math.log,ratios))),
        ratio_median=statistics.median(ratios),ratio_min=min(ratios),ratio_max=max(ratios),
        baseline_median_seconds=statistics.median(a),candidate_median_seconds=statistics.median(b),
        direction='unresolved-replication',interval_unavailable=True,
        interval_unavailable_reason='supported_sample_counts_are_3_and_30')
keys=('pair','kernel','m','n','k','uplo','side','trans','transA','transB','diag','alpha','beta','stride','offset','workspace','layout','y_stride','alignment_offset','batch_columns')


def write_table(path, observations, empty_fields):
    fields = sorted({field for row in observations for field in row}) if observations else empty_fields
    buffer = io.StringIO()
    writer = csv.DictWriter(buffer, fields)
    writer.writeheader()
    writer.writerows(observations)
    path.write_bytes(gzip.compress(buffer.getvalue().encode(), mtime=0))


def baseline_for(variants, path, key):
    declared = {row['baseline'] for series in variants.values()
                for row in series.values() if 'baseline' in row}
    require(len(declared) <= 1, (path, key, 'conflicting baselines'))
    if declared:
        return declared.pop()

    # Older producers identified the reference only by its variant name.
    profiles = [name for name in variants if name.startswith('baseline-')]
    require(len(profiles) <= 1, (path, 'multiple baseline profiles'))
    names = ('portable-fast', 'unpeeled', 'default', 'default-workspace',
             'default-no-workspace', 'gemv-batch', *profiles)
    return next((name for name in names if name in variants), None)


def pair_record(r, p):
    comparisons = []
    # Keep pass and block IDs local to one session.
    groups = collections.defaultdict(lambda: collections.defaultdict(dict))
    paired = r['suite'] in ('paired-fast', 'fast-selections') or r['suite'].startswith('audit-')
    replication = 'block' if paired else 'pass'
    count = r.get('blocks', 30) if paired else r.get('passes', 3)
    require(type(count) is int and count >= 1, (p, 'invalid replication count'))
    if paired:
        require(count >= 2 and count % 2 == 0, (p, 'unbalanced block count'))
    for row in r['rows']:
        key = tuple(row.get(k, '') for k in keys)
        series = groups[key][row['variant']]
        require(row[replication] not in series, (p, key, row['variant']))
        series[row[replication]] = row
    for key, vs in groups.items():
        base = baseline_for(vs, p, key)
        if base not in vs or len(vs) < 2:
            print(f'{p}: unpaired group {key}', file=sys.stderr)
            continue
        ids = sorted(vs[base])
        require(ids == list(range(1, count + 1)), (p, key, 'incomplete baseline'))
        for name, ts in vs.items():
            if name == base:
                continue
            require(sorted(ts) == ids, (p, key, name, 'incomplete candidate'))
            if paired:
                orders=[ts[i]['order'] for i in ids]
                require(orders==[vs[base][i]['order'] for i in ids], p)
                require(orders.count('AB')==orders.count('BA')==count//2, p)
            rounds=any(ts[i].get('policy')=='rounds' for i in ids)
            metrics=('seconds_min','seconds_median')+ (('seconds_slowest_min','seconds_slowest_median') if rounds else ())
            for metric in metrics:
                a=[vs[base][i][metric] for i in ids];b=[ts[i][metric] for i in ids]
                item=dict(zip(keys,key),run_id=r['run_id'],suite=r['suite'],
                        eltype=r.get('eltype',ts[ids[0]].get('eltype','')),baseline=base,variant=name,
                        metric=metric,metric_scope='synchronized-round' if 'slowest' in metric else 'individual-call',
                        headline=metric==('seconds_slowest_min' if rounds else 'seconds_min'),calibration_drift=r['calibration_drift'],disturbed=r['disturbed'],
                        evidence='within-session-paired' if paired else 'exploratory-three-pass' if count==3 else
                                                            f'exploratory-{count}-pass')
                # Keep unresolved comparisons as well as raw rows. Do not turn a
                # quantized zero minimum into an infinite or zero speedup.
                timed=[vs[base][i][metric]*vs[base][i].get('batch',1) for i in ids]
                timed += [ts[i][metric]*ts[i].get('batch',1) for i in ids]
                item['above_t_min']=min(timed)>=r['t_min'] and min(timed)>0
                item['near_timer_floor']=min(timed)<10*r['t_min']
                if count not in (3,30):
                    item.update(pairs=count,interval_unavailable=True,
                        interval_unavailable_reason='supported_sample_counts_are_3_and_30')
                if item['above_t_min']:
                    item.update(ratio_interval(a,b) if count in (3,30) else descriptive_ratio(a,b))
                    if paired:
                        for order in ('AB','BA'):
                            item['ratio_'+order]=math.exp(statistics.mean(math.log(b[j]/a[j]) for j in range(count) if orders[j]==order))
                        item['ratio_first_half']=math.exp(statistics.mean(math.log(b[j]/a[j]) for j in range(count//2)))
                        item['ratio_second_half']=math.exp(statistics.mean(math.log(b[j]/a[j]) for j in range(count//2,count)))
                else:item['direction']='unresolved-timer'
                comparisons.append(item)
    return comparisons


def main(argv):
    commit, directory, prefix = argv
    out = pathlib.Path(directory)
    out.mkdir(exist_ok=True, parents=True)
    records, rows, comparisons = [], [], []
    for p in sorted((root/'doc/measurements').glob('*.toml')):
        if not p.name.startswith(('fast-changes-','fast-confirm-','level1-','level2-','paired-fast_',
            'calibration-stability','audit-','fast-selections-','fast-selections_','symv-focus-','gemm-cache-sweep-','gemm-cache-sweep_')):continue
        raw=p.read_bytes();r=tomllib.loads(raw.decode())
        if not r.get('innerblas_commit', '').startswith(commit) or r.get('complete') is not True:
            continue
        validate(r,p)
        summary={k:v for k,v in r.items() if k!='rows'}
        summary.update(file=p.name,sha256=hashlib.sha256(raw).hexdigest(),row_count=len(r['rows']),below_t_min_rows=sum(not resolved(x,r) for x in r['rows']))
        # Retain spectra so classification can be checked without local raw files.
        complete=bool(r['calibration_before']['levels']) and r['calibration_before']['levels']==r['calibration_after']['levels']
        summary['recorded_disturbed']=r['disturbed']
        summary['calibration_complete']=complete
        summary['disturbed']=r['disturbed'] or not complete
        r['disturbed']=summary['disturbed']
        for phase in ('calibration_before','calibration_after'):
            c=r[phase]
            summary[phase]={k:c[k] for k in ('load_before','load_after','power_mode','machine_settings',
                'levels','core_class','fma','level_bandwidth','bandwidth','latency','cache_line',
                'cache_discovery','calibration_version','calibration_complete') if k in c}
        records.append(summary)
        for x in r['rows']:rows.append(dict(x,run_id=r['run_id'],suite=r['suite'],eltype=r.get('eltype',x.get('eltype','')),calibration_drift=r['calibration_drift'],disturbed=r['disturbed'],above_t_min=resolved(x,r)))
        print(r['suite'],r['run_id'][:8],len(r['rows']),round(100*r['calibration_drift'],2),'CALIBRATION FLAG' if r['disturbed'] else 'CALIBRATION OK')
        comparisons.extend(pair_record(r,p))
    # Finish serialization before replacing any previous output for this prefix.
    with TemporaryDirectory(dir=out) as temporary:
        staging = pathlib.Path(temporary)
        write_table(staging / 'studies.csv.gz', rows,
                    ('run_id', 'suite', 'eltype', 'kernel', 'variant', 'seconds_min', 'seconds_median'))
        write_table(staging / 'ratios.csv.gz', comparisons,
                    ('run_id', 'suite', 'eltype', 'kernel', 'baseline', 'variant', 'metric', 'ratio'))
        (staging / 'runs.json').write_text(json.dumps(json_safe(records), indent=2, allow_nan=False) + '\n')
        for name in ('studies.csv.gz', 'ratios.csv.gz', 'runs.json'):
            (staging / name).replace(out / f'{prefix}_{name}')
    print('TOTAL',len(records),'runs',len(rows),'rows',sum(not r['disturbed'] for r in records),'without calibration flag')


if __name__ == "__main__":
    main(sys.argv[1:])
