"""Summarize paired old/new timing rounds; standard library only."""
import csv
import statistics
from collections import defaultdict
from pathlib import Path
p=Path(__file__).resolve().parent

def summarize(filename, keys, old, new, output):
    groups=defaultdict(dict)
    rows=list(csv.DictReader((p/filename).open()))
    for r in rows:
        groups[tuple(r[k] for k in keys)][int(r['round']),r['version']]=float(r['min_ns'])
    with (p/output).open('w') as f:
        w=csv.writer(f)
        w.writerow((*keys,'baseline','old_ns','new_ns','paired_ratio_median','ratio_min','ratio_max'))
        for key, v in groups.items():
            base=old(key) if callable(old) else old
            rounds=sorted({i for i,name in v if name==new})
            ratios=[v[i,new]/v[i,base] for i in rounds]
            w.writerow((*key,base,statistics.median(v[i,base] for i in rounds),
                        statistics.median(v[i,new] for i in rounds),statistics.median(ratios),min(ratios),max(ratios)))
    print(filename, len(groups),'cases',len(rows),'timings',sum(r['allocated']=='true' for r in rows),'allocation flags')

summarize('reductions.csv',('kernel','type','n','stride','offset','profile'),'old','new','reductions_summary.csv')
summarize('repeat.csv',('kernel','type','n','offset'),lambda k:'historical' if k[0]=='nrm2' else 'previous','current','repeat_summary.csv')
summarize('gemv.csv',('type','m','n','flag','beta','config'),'old','new','gemv_summary.csv')
