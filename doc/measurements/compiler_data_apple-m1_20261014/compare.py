import pathlib,tomllib,statistics,sys
root=pathlib.Path(__file__).parent
base=tomllib.loads((root/'baseline.toml').read_text())['rows']
label=sys.argv[1] if len(sys.argv)>1 else 'lane_loop'
new=tomllib.loads((root/(label+'.toml')).read_text())['rows']
for t in ('Float32','Float64','ComplexF32','ComplexF64'):
 for path in ('packed','unpacked'):
  ratios=[statistics.median(b['seconds'][path])/statistics.median(a['seconds'][path]) for a,b in zip(base,new) if a['type']==t and a['n']>1]
  print(t,path,'median',round(statistics.median(ratios),3),'range',round(min(ratios),3),round(max(ratios),3))
for label,rows in [('baseline',base),(label,new)]:
 print(label,'first-call bytes',sum(c['bytes'] for r in rows for c in r['first_calls']))
