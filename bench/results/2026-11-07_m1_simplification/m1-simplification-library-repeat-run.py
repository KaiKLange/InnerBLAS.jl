import importlib.util
from pathlib import Path
root=Path.cwd()
spec=importlib.util.spec_from_file_location('audit',root/'dev/run_m1_audit.py')
audit=importlib.util.module_from_spec(spec);spec.loader.exec_module(audit)
def jobs(julia,output):
    return [dict(name=f'{suite}-{element}',command=[julia,'--startup-file=no','--project=bench',
        '--threads=1','bench/compare.jl',suite,f'--eltypes={element}',
        '--backends=innerblas,openblas','--callers=1,2','--passes=2','--seconds=0.05',
        '--rounds=20',f'--out={output / "records"}'],timeout_seconds=7200)
        for suite in ('level1_focus','level3_focus')
        for element in ('Float64','ComplexF64','Float32','ComplexF32')]
audit.audit_jobs=jobs
raise SystemExit(audit.main())
