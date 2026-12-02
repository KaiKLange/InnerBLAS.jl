"""Run two M1 input seeds serially, retaining calibration and power exclusions."""
import importlib.util
from pathlib import Path
import sys

here=Path(__file__).resolve().parent
repo=Path.cwd()
sys.path.insert(0,str(repo/"bench/results/2026-12-01_m1_seven"))
from verify import power_ok
spec=importlib.util.spec_from_file_location("power_queue",repo/"bench/results/2026-11-30_m1_product_followup/queue.py")
queue=importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)
julia,project,output=sys.argv[1:]
folder=Path(output)
folder.mkdir(parents=True,exist_ok=True)
for seed in (61057,63031):
    for attempt in range(8):
        name=f"lower-{seed}-{attempt}"
        if queue.run(name,str(here/"measure.jl"),[str(seed)],project,None,1,folder,julia) and power_ok(folder/(name+"-power.csv")):
            print("Qualified",name,flush=True)
            break
    else:
        print("Unresolved",seed,flush=True)
