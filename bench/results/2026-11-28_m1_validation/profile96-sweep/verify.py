"""Compare the retained shard logs with the complete test-item inventory."""
import csv
import gzip
import hashlib
from pathlib import Path
import re

root = Path(__file__).resolve().parent
inventory = (root.parent / "sweep-items.txt").read_text()
item = r'DONE\s+\(\s*\d+/\d+\) test item "(.+?)" [\d.]+ secs'
rows = list(csv.DictReader((root / "shards.csv").open()))
assert len(rows) == len({r["shard"] for r in rows})
for row in rows:
    raw = gzip.decompress((root / row["log"]).read_bytes())
    assert hashlib.sha256(raw).hexdigest() == row["log_sha256"]
    log = raw.decode()
    expected = sorted(re.findall(rf'Shard {row["shard"]}\s+{item}', inventory))
    names = sorted(re.findall(item, log))
    assert names == expected and len(names) == int(row["items"])
    assert "CPU name: apple-m1" in log and "Tests Completed:" in log
    summary = re.findall(r"InnerBLAS\s+\|\s+(\d+)\s+(\d+)\s+", log)
    assert summary == [(row["assertions"], row["assertions"])]
print(f'{len(rows)} shards, {sum(int(r["items"]) for r in rows)} items, '
      f'{sum(int(r["assertions"]) for r in rows)} assertions verified')
