"""Retry only failed calibration blocks, with the original inputs."""
import sys
from pathlib import Path

here = Path(sys.argv[1]).resolve()
sys.path.insert(0,str(here))
from session import power, qualification

julia, output, *jobs = sys.argv[2:]
folder = Path(output)
folder.mkdir(parents=True,exist_ok=True)
jobs = jobs or ["symv-1-75133","symv-2-75407","triangle-1-76373","study-1-75319","pull-1-76729"]
for attempt in range(5):
    for name in jobs:
        if any(qualification(p)[1][0] for p in folder.glob(name+"-*.toml.gz")):
            continue
        kind,count,seed = name.split("-")
        job = f"{name}-{attempt}"
        if (folder/(job+"-power.csv")).exists():
            continue
        power.run(job,str(here/(kind+".jl")),[seed],"." if kind=="pull" else "bench",
                  None,int(count),folder,julia)
        data,status = qualification(folder/(job+".toml.gz"))
        print(job,len(data["rows"]),max(r["ratio"] for r in data["rows"]),status,flush=True)
        if not status[-1]:
            raise RuntimeError("Check power sampling")

for name in jobs:
    if not any(qualification(p)[1][0] for p in folder.glob(name+"-*.toml.gz")):
        raise SystemExit(f"No qualified run for {name}")
