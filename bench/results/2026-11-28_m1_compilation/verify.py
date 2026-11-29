"""Check the archived cold-image and first-call budgets and summarize all four types."""
import gzip
import hashlib
import json
import math
from pathlib import Path
import tomllib

root = Path(__file__).resolve().parent
session = json.loads((root / "session.json").read_text())
raw = gzip.decompress((root / "budget.toml.gz").read_bytes())
assert hashlib.sha256(raw).hexdigest() == session["sha256"]
d = tomllib.loads(raw.decode())
assert d["innerblas_commit"] == d["source_end_commit"] == session["source"]
assert not d["innerblas_dirty"] and not d["source_changed"] and not d["disturbed"]
assert d["image_threads_verified"] and d["image_threads"] == d["image_threads_requested"] == 1
assert d["image_target"] == d["cpu"] == "apple-m1"
assert d["budget_pass"] and not d["budget_violations"] and d["repeats"] == 3
rows = d["rows"]
load, = [r for r in rows if r["quantity"]=="load"]
precompile, = [r for r in rows if r["quantity"]=="precompile"]
assert len(load["seconds_all"]) == 3 and min(load["seconds_all"]) == load["seconds_min"] > 0
assert precompile["seconds"] > 0
image = {r["file_type"]:r["bytes"] for r in rows if r["quantity"]=="image"}
assert image[".dylib"] > 0 and image[".ji"] > 0
first = [r for r in rows if r["quantity"]=="first_call"]
expected = {(k,t) for k in d["first_call_cases"] for t in d["eltypes"]}
for r in first:
    expected.remove((r["kernel"],r["eltype"]))
    assert all(math.isfinite(r[k]) and r[k] >= 0 for k in (
        "seconds_first","seconds_second","compile_seconds_first","compile_seconds_second","seconds_setup","compile_seconds_setup"))
assert not expected and set(d["eltypes"]) == {"Float32","Float64","ComplexF32","ComplexF64"}
print("Fresh build seconds", precompile["seconds"], "image bytes", image, "loads", load["seconds_all"])
print("Verified", len(first), "fresh-process first calls.")
for t in d["eltypes"]:
    worst = max((r for r in first if r["eltype"]==t),key=lambda r:r["seconds_first"])
    print(t, worst["kernel"], worst["seconds_first"], worst["compile_seconds_first"])
