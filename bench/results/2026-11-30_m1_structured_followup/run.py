"""Run each study in a new Julia process with power monitoring."""
from pathlib import Path
import importlib.util
import sys
prior=Path.cwd()/"bench/results/2026-11-30_m1_product_followup/queue.py"
spec=importlib.util.spec_from_file_location("power_queue",prior)
queue=importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)
r=Path(__file__).resolve().parent
out=Path(sys.argv[4]).resolve()
out.mkdir(parents=True,exist_ok=True)
families=[("trmm",1),("symv32",2),("symv64",1),("f32nn",1),("f32tn",1),("f32narrow",1),
          ("f64nn",2),("c32tn",1),("c32tt",1),("trmm",2),("symv32fused",2),("symv64fused",1)]
families.extend((t,1) for t in ("Float32","Float64","ComplexF32","ComplexF64"))
for trial in range(4):
    seed=6211+107*trial
    for family, callers in families:
        if len(sys.argv)>5 and family not in sys.argv[5:]: continue
        iscopy = "Float" in family or "ComplexF" in family
        job=f"{family}-c{callers}-{seed}"
        script="copy.jl" if iscopy else "pairs.jl"
        args=(["triangular",family,str(seed),"both",str((0,-8,8,0)[trial])] if iscopy else [family,str(seed)])
        candidate=family=="trmm"
        # Use the same power and calibration gates for all trials. Each type
        # gets two independent input seeds and both scales before early exit.
        flag=out/(f"{family}-c{callers}.ok")
        if trial>=2 and flag.exists(): continue
        ok=queue.run(job,str(r/script),args,Path(sys.argv[2])/"bench" if candidate else "bench",
                     Path(sys.argv[3]) if candidate else None,callers,out,sys.argv[1])
        if ok: flag.touch()
        print(job, "qualified",ok,flush=True)
