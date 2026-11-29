"""Verify the native DGEMM process/thread CPU observations, symbols and input checks."""
import csv
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parent
meta = json.loads((root/"sessions.json").read_text())
assert hashlib.sha256((root/"accelerate_threads.c").read_bytes()).hexdigest() == meta["source_sha256"]
assert meta["arch"]=="arm64" and meta["macos"]=="14.4.1"
expected_files = {f"dgemm-{n}-{limit}.csv" for n in (512,1024) for limit in ("1","unset")}
for run in meta["runs"]:
    filename = run["file"]
    expected_files.remove(filename)
    _, n, limit = filename.removesuffix(".csv").split("-")
    raw = (root/filename).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==run["sha256"]
    lines = raw.decode().splitlines()
    assert "Accelerate.framework/" in lines[0] and "symbol=cblas_dgemm$NEWLAPACK$ILP64" in lines[0]
    assert lines[0].endswith("requested_threads="+limit)
    rows = list(csv.DictReader(lines[1:]))
    keys = {(int(r["transpose"]),int(r["pass"])) for r in rows}
    assert len(rows)==6 and keys=={(t,p) for t in (0,1) for p in (1,2,3)}
    assert all(r["order"]==n and int(r["calls"])>0 and int(r["checked_entries"])==667 and
               float(r["wall_s"])>=0.5 and float(r["caller_cpu_s"])>0 for r in rows)
    outside = max(1-float(r["caller_cpu_s"])/float(r["process_cpu_s"]) for r in rows)
    print(filename, "largest fraction of CPU time outside caller",format(outside,".6%"))
assert not expected_files
