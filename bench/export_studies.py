# Export clean-source Level 1, Level 2 and current Fast study records.
# Python 3.11+: python3 bench/export_studies.py COMMIT OUTPUT_DIR PREFIX
# Retain calibration failures; flag zero minima and timed intervals below
# the latency floor. Level 1 intervals contain batch calls, so their floor
# applies before division by batch. Ratios require all passes to resolve.
import pathlib,tomllib,csv,json,hashlib,gzip,io,sys,collections,statistics,math
from study_statistics import ratio_interval
root=pathlib.Path(__file__).resolve().parent.parent
commit=sys.argv[1];out=pathlib.Path(sys.argv[2]);prefix=sys.argv[3]
out.mkdir(exist_ok=True,parents=True)
records=[];rows=[];comparisons=[]
def resolved(x,r):
 return x['seconds_min']>0 and x['seconds_min']*x.get('batch',1)>=r['t_min']
def rel(a,b):
 return abs(a-b)/max(abs(a),abs(b)) if a!=b else 0.0
def drift(r):
 a,b=r['calibration_before'],r['calibration_after'];values=[]
 for typ,d in a['fma'].items():
  values.append(rel(d['peak_gflops'],b['fma'][typ]['peak_gflops']))
  for c,v in d.get('peak_gflops_per_caller',{}).items():values.append(rel(v,b['fma'][typ]['peak_gflops_per_caller'][c]))
 for c,ls in a['level_bandwidth'].items():
  for level in [a['levels'][-1]['name'],'memory']:
   for kind,v in ls[level].items():values.append(rel(v,b['level_bandwidth'][c][level][kind]))
 return max(values)
keys=('pair','kernel','m','n','k','uplo','side','trans','transA','transB','diag','alpha','beta','stride','offset','workspace','layout','y_stride','alignment_offset')
for p in sorted((root/'doc/measurements').glob('*.toml')):
 if not p.name.startswith(('fast-changes-','fast-confirm-','level1-','level2-','paired-fast_')):continue
 raw=p.read_bytes();r=tomllib.loads(raw.decode())
 if not r.get('innerblas_commit','').startswith(commit) or not r.get('complete'):continue
 assert math.isclose(drift(r),r['calibration_drift'],abs_tol=1e-14)
 assert not r['source_changed'] and not r['innerblas_dirty']
 assert all(x.get('check_passed',True) and not x.get('allocated',False) and x.get('allocated_bytes',0)==0 for x in r['rows'])
 assert all(math.isfinite(x['seconds_min']) and x['seconds_min']>=0 for x in r['rows'])
 assert all(x.get('error_ratio',0)<=1 for x in r['rows']),p
 summary={k:v for k,v in r.items() if k!='rows'}
 summary.update(file=p.name,sha256=hashlib.sha256(raw).hexdigest(),row_count=len(r['rows']),below_t_min_rows=sum(not resolved(x,r) for x in r['rows']))
 # Retain every metric watched by the full calibration gate.
 for phase in ('calibration_before','calibration_after'):
  c=r[phase];last=c['levels'][-1]['name']
  summary[phase]={k:c[k] for k in ('load_before','load_after','power_mode','machine_settings','levels','core_class')}
  summary[phase]['fma']={t:{k:d[k] for k in ('peak_gflops','peak_gflops_per_caller')} for t,d in c['fma'].items()}
  summary[phase]['level_bandwidth']={n:{k:v for k,v in d.items() if k in (last,'memory')} for n,d in c['level_bandwidth'].items()}
 records.append(summary)
 for x in r['rows']:rows.append(dict(x,run_id=r['run_id'],suite=r['suite'],eltype=r.get('eltype',x.get('eltype','')),calibration_drift=r['calibration_drift'],disturbed=r['disturbed'],above_t_min=resolved(x,r)))
 print(r['suite'],r['run_id'][:8],len(r['rows']),round(100*r['calibration_drift'],2),'CALIBRATION FLAG' if r['disturbed'] else 'CALIBRATION OK')
 groups=collections.defaultdict(lambda:collections.defaultdict(dict))
 paired=r['suite']=='paired-fast'
 replication='block' if paired else 'pass'
 for x in r['rows']:
  key=tuple(x.get(k,'') for k in keys)
  assert x[replication] not in groups[key][x['variant']], (p,key,x['variant'])
  groups[key][x['variant']][x[replication]]=x
 for key,vs in groups.items():
  base='unpeeled' if 'unpeeled' in vs else 'default'
  if base not in vs:continue
  ids=sorted(vs[base])
  assert ids==list(range(1,(30 if paired else 3)+1))
  for name,ts in vs.items():
   if name==base:continue
   assert sorted(ts)==ids
   for metric in ('seconds_min','seconds_median'):
    a=[vs[base][i][metric] for i in ids];b=[ts[i][metric] for i in ids]
    item=dict(zip(keys,key),run_id=r['run_id'],suite=r['suite'],
      eltype=r.get('eltype',ts[ids[0]].get('eltype','')),baseline=base,variant=name,
      metric=metric,calibration_drift=r['calibration_drift'],disturbed=r['disturbed'],
      evidence='within-session-paired' if paired else 'exploratory-three-pass')
    # Keep unresolved comparisons as well as raw rows. Do not turn a
    # quantized zero minimum into an infinite or zero speedup.
    timed=[vs[base][i][metric]*vs[base][i].get('batch',1) for i in ids]
    timed += [ts[i][metric]*ts[i].get('batch',1) for i in ids]
    item['above_t_min']=min(timed)>=r['t_min'] and min(timed)>0
    item['near_timer_floor']=min(timed)<10*r['t_min']
    if item['above_t_min']:
     item.update(ratio_interval(a,b))
     if paired:
      orders=[ts[i]['order'] for i in ids]
      assert orders.count('AB')==orders.count('BA')==15
      for order in ('AB','BA'):
       item['ratio_'+order]=math.exp(statistics.mean(math.log(b[j]/a[j]) for j in range(30) if orders[j]==order))
      item['ratio_first_half']=math.exp(statistics.mean(math.log(b[j]/a[j]) for j in range(15)))
      item['ratio_second_half']=math.exp(statistics.mean(math.log(b[j]/a[j]) for j in range(15,30)))
    else:item['direction']='unresolved-timer'
    comparisons.append(item)
if rows:
 fields=sorted(set().union(*(x.keys() for x in rows)));s=io.StringIO();w=csv.DictWriter(s,fields);w.writeheader();w.writerows(rows)
 (out/f'{prefix}_studies.csv.gz').write_bytes(gzip.compress(s.getvalue().encode(),mtime=0))
(out/f'{prefix}_runs.json').write_text(json.dumps(records,indent=2,allow_nan=False)+'\n')
if comparisons:
 fields=sorted(set().union(*(x.keys() for x in comparisons)));s=io.StringIO();w=csv.DictWriter(s,fields);w.writeheader();w.writerows(comparisons)
 (out/f'{prefix}_ratios.csv.gz').write_bytes(gzip.compress(s.getvalue().encode(),mtime=0))
print('TOTAL',len(records),'runs',len(rows),'rows',sum(not r['disturbed'] for r in records),'without calibration flag')
