"""Reproduce the first-use cost and single-caller amortization estimate."""
import csv
from pathlib import Path
import statistics

here = Path(__file__).resolve().parent
with (here/"first_calls.csv").open() as stream:
    rows = list(csv.DictReader(stream))
assert len(rows)==12 and len({r["image_sha256"] for r in rows})==len({r["digest"] for r in rows})==1
assert len(rows[0]["image_sha256"])==len(rows[0]["digest"])==64
elapsed={"fast":[],"packed":[]}
for pair in range(1,7):
    a,b=rows[2*pair-2:2*pair]
    assert a["pair"]==b["pair"]==str(pair) and (a["position"],b["position"])==("1","2")
    assert (a["mode"],b["mode"]) == (("fast","packed") if pair%2 else ("packed","fast"))
    for r in (a,b):
        assert float(r["compiled_seconds"])>=0 and r["workspace_bytes"]=="151741"
        elapsed[r["mode"]].append(float(r["elapsed_seconds"]))
fast,packed=(statistics.median(elapsed[m]) for m in ("fast","packed"))
warm = []
for study, expected in ((here, 2), (here.parent/"public128", 4)):
    with (study/"comparisons.csv").open() as stream:
        rows = [r for r in csv.DictReader(stream)
                if (r["m"],r["n"],r["callers"],r["pair"]) == ("128","128","1","fast-public")]
    assert len(rows) == expected
    warm.extend(rows)
print(f"Median first call: Fast {fast*1000:.3f} ms; explicit Packed {packed:.3f} s")
for r in warm:
    saved=(float(r["baseline_us"])-float(r["alternative_us"]))*1e-6
    assert saved>0
    print(f'{r["session"]}: {saved*1e6:.2f} us saved per warm call; {(packed-fast)/saved:.0f} further calls to recover the cold cost')
