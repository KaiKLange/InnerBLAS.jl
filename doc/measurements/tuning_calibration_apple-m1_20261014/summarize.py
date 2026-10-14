import tomllib, statistics, math, pathlib
root=pathlib.Path(__file__).parent
for filename in ('tiles','repeat','confirm','confirm_profiles','right_profiles'):
    path=root/(filename+'.toml')
    if not path.exists(): continue
    rows=tomllib.loads(path.read_text())['rows']
    print(filename)
    for kind in ('trsm','gemm'):
        for typ in sorted({r['type'] for r in rows if r['kind']==kind}):
            selected=[r for r in rows if r['kind']==kind and r['type']==typ]
            base='1x6' if kind=='trsm' and filename!='right_profiles' else '2x4'
            def key(r): return tuple(r.get(k) for k in ('m','n','k','flag','uplo'))
            refs={key(r):r for r in selected if r['candidate']==base}
            for candidate in sorted({r['candidate'] for r in selected}-{base}):
                ratios=[statistics.median(a/b for a,b in zip(r['seconds'],refs[key(r)]['seconds'])) for r in selected if r['candidate']==candidate]
                print(kind,typ,candidate,'geomean',round(math.exp(statistics.mean(map(math.log,ratios))),4),'range',round(min(ratios),3),round(max(ratios),3))
for filename in ('loads','loads_repeat'):
    path=root/(filename+'.toml')
    if not path.exists(): continue
    rows=tomllib.loads(path.read_text())['rows']; print(filename)
    for typ in ('Float32','Float64'):
        for width in (16,32,64):
            selected=[r for r in rows if r['type']==typ and r['bytes']==width]
            base=next(r for r in selected if r['chains']==8 and not r['integer'])
            print(typ,width,[(r['chains'],r['integer'],round(statistics.median(r['seconds'])/statistics.median(base['seconds']),3)) for r in selected])

path=root/'calibration.toml'
if path.exists():
    print('production calibration')
    for r in tomllib.loads(path.read_text())['rows']:
        print(r['type'],r['bytes'],'chains',r['calibration']['chains'],
              'median paired ratio',round(r['median_paired_ratio'],4))
