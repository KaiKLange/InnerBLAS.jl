"""Measure the first calls in fresh processes, alternating which algorithm runs first."""
import csv
import re
from pathlib import Path
import subprocess
import sys
import tomllib

root=Path(__file__).resolve().parent
def check_power():
    assert "'AC Power'" in subprocess.check_output(["pmset","-g","batt"],text=True)
    assert re.search(r"^\s*lowpowermode\s+0\s*$",subprocess.check_output(["pmset","-g","live"],text=True),re.M)

with (root/"first_calls.csv").open("x") as stream:
    writer=csv.writer(stream,lineterminator="\n")
    writer.writerow(["pair","position","mode","elapsed_seconds","compiled_seconds","workspace_bytes","digest","image_sha256"])
    reference=None
    for pair in range(1,7):
        for pos,mode in enumerate(("fast","packed") if pair%2 else ("packed","fast"),1):
            command=[sys.argv[1],"--startup-file=no","--compiled-modules=existing","--project=bench",
                     "-t1",str(root/"first_public.jl"),mode]
            check_power()
            result=tomllib.loads(subprocess.check_output(command,text=True))
            assert result["mode"]==mode and result["reference_bits"] and result["source"]=="be3e22b6143c76eb52b6f64f32482702a5f8c824"
            check_power()
            reference=reference or result["digest"]
            assert result["digest"]==reference and result["image_threads"]==1
            writer.writerow([pair,pos,mode,result["first_seconds"],result["compiled_seconds"],result["workspace_bytes"],reference,result["image_sha256"]])
            stream.flush()
