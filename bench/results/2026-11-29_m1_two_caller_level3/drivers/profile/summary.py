"""Verify the archived profiles and count disjoint phases in retained stacks."""
import csv
import gzip
import hashlib
import json
from pathlib import Path
import sys
import tomllib
from collections import Counter
from datetime import datetime

ROOT = Path(__file__).resolve().parent
SOURCE = "8450a3701bb2c40e5cefc7c0ee5ecef8c92d983c"
PHASES = {
    "diagonal": {"trmm_diagonal_groups!", "trmm_diagonal_tiles!", "trmm_left_diagonal!"},
    "update": {"trmm_update_macro!", "trsm_tile_update!"},
    "pack": {"pack_a!", "pack_b_reversed!", "negate_packed!"},
    "scale": {"scale_columns!", "scal_kernel!"},
}


def phase(stack):
    names = {frame.partition("@")[0] for frame in stack.split("|")}
    # Line information may omit an inlined frame. Leave unmatched stacks in other.
    matches = [name for name, frames in PHASES.items() if names & frames]
    assert len(matches) <= 1
    return matches[0] if matches else "other"


def main():
    sessions = json.loads((ROOT / "sessions.json").read_text())
    assert set(sessions) == {"2111", "2113"}
    script_hash = hashlib.sha256((ROOT / "profile_trmm.jl").read_bytes()).hexdigest()
    with (ROOT / "power.csv").open() as power:
        samples = list(csv.DictReader(power))
    out = csv.writer(sys.stdout, lineterminator="\n")
    out.writerow(["seed", "order", "kernel_samples", *PHASES, "other"])
    for seed, session in sorted(sessions.items()):
        rows = [r for r in samples if r["job"] == f"profile-{seed}"]
        assert all(r["ac"] == r["low_power_mode_off"] == "1" for r in rows)
        times = [datetime.fromisoformat(r["utc"]) for r in rows]
        assert times[0] <= datetime.fromisoformat(session["started"])
        assert times[-1] >= datetime.fromisoformat(session["finished"])
        assert all(0 < (b-a).total_seconds() < 7 for a, b in zip(times, times[1:]))
        raw = (ROOT / f"{seed}.toml.gz").read_bytes()
        assert hashlib.sha256(raw).hexdigest() == session["sha256"]
        d = tomllib.loads(gzip.decompress(raw).decode())
        assert d["source"] == SOURCE and d["script_sha256"] == script_hash
        assert d["seed"] == int(seed) and d["cpu"] == d["image"] == "apple-m1"
        assert d["callers"] == 2 and d["image_threads"] == 1 and d["julia"] == "1.13.0"
        assert d["sampling_interval_seconds"] == 0.001 and d["seconds_per_case"] == 3
        assert set(d["cases"]) == {"32", "128", "256", "512"}
        for n, case in sorted(d["cases"].items(), key=lambda item: int(item[0])):
            assert case["checked_callers"] == 2 and case["allocated_bytes"] == 0
            assert len(case["calls"]) == 2 and min(case["calls"]) > 0
            counts = Counter()
            for stack, count in case["kernel_stacks"].items():
                assert isinstance(count, int) and count > 0
                counts[phase(stack)] += count
            total = sum(counts.values())
            assert 500 <= total <= case["total_stacks"]
            out.writerow([seed, n, total, *(counts[k] for k in PHASES), counts["other"]])


if __name__ == "__main__":
    main()
