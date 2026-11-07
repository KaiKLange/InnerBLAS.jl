import importlib.util
from pathlib import Path
root=Path.cwd()
spec=importlib.util.spec_from_file_location('audit', root/'dev/run_m1_audit.py')
audit=importlib.util.module_from_spec(spec); spec.loader.exec_module(audit)
def jobs(julia, output):
    result=[]
    for repeat in (1,2):
        for part in ('triangle','row_shapes'):
            for element in ('Float64','ComplexF64','Float32','ComplexF32'):
                for shape in (('small','medium','large') if part=='triangle' else ('all',)):
                    result.append(dict(name=f'{part}-{element}-{shape}-{repeat}',
                        command=[julia,'--startup-file=no','--project=bench','--threads=1',
                                 str(output/'split_study.jl'),part,element,shape],timeout_seconds=1800))
    for seed in (713,714):
        result.append(dict(name=f'paired-fast-{seed}', command=[julia,'--startup-file=no',
            '--project=bench','--threads=1','bench/paired_fast.jl',str(seed),'0.05'],timeout_seconds=1800))
    return result
audit.audit_jobs=jobs
raise SystemExit(audit.main())
