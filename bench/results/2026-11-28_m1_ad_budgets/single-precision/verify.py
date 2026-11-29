"""Verify the archived Enzyme measurements and print one allocation summary per case."""
import gzip
import hashlib
import itertools
import json
import math
from pathlib import Path
import sys
import tomllib

def verify(root):
    manifest = json.loads((root / "sessions.json").read_text())
    expected = set(itertools.product(("trsm", "sycong"), ("forward", "reverse"),
                                     ("Float32", "ComplexF32")))
    for rec in manifest:
        raw = gzip.decompress((root / rec["file"]).read_bytes())
        assert hashlib.sha256(raw).hexdigest() == rec["toml_sha256"]
        data = tomllib.loads(raw.decode())
        case = tuple(data[key] for key in ("workload", "mode", "eltype"))
        expected.remove(case)
        assert data["reference_eltype"]==("Float64" if case[2]=="Float32" else "ComplexF64")
        assert math.isclose(data["check_tolerance"],8*65*2**-23,rel_tol=1e-14)
        assert data["validated"] and (data["n"], data["r"]) == (65, 17)
        assert data["source"] == dict(commit=rec["source"], dirty=False, diff_hash="")
        assert data["settings"]["threads"] == 1 and data["settings"]["cpu_target"] == "native"
        phases = {}
        for row in data["rows"]:
            assert math.isfinite(row["seconds"]) and row["seconds"] >= 0
            phases.setdefault(row["phase"], []).append(row)
        for phase in ("package_load", "ad_load", "primal_prepare", "ad_first"):
            assert len(phases[phase]) == 1 and phases[phase][0]["compile_seconds"] >= 0
        samples = ["ad_warm", "inner_copied", "inner_readonly"]
        if case[:2] == ("sycong", "forward"):
            samples.append("shared_intermediates_forward")
            setup, = phases["shared_intermediates_setup"]
            assert setup["intermediate_bytes"] > 0 and setup["workspace_bytes"] >= 0
        bounds = []
        for phase in samples:
            rows = phases[phase]
            assert sorted(r["sample"] for r in rows) == list(range(1, 11))
            values = [r["allocated_bytes"] for r in rows]
            assert min(values) >= 0
            bounds.append((min(values), max(values)))
        print(*case, round(phases["ad_first"][0]["seconds"], 2), *bounds)
    assert not expected and len({r["source"] for r in manifest}) == 1
    assert len({r["environment_manifest_sha256"] for r in manifest}) == 1

if __name__ == "__main__":
    verify(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent)
