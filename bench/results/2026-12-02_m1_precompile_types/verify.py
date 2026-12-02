"""Verify recorded cache reuse, first-use probes and numerical results."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import tomllib

HERE = Path(__file__).resolve().parent
TYPES = ("Float32", "Float64", "ComplexF32", "ComplexF64")
COLD = (("trsm","Float64"),("trsm","Float32"),("potrf","Float64"),("potrf","ComplexF64"),
        ("hecong","ComplexF32"),("hecong","ComplexF64"))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_caches(root):
    switches = json.loads((root/"switch.json").read_text())
    assert len(switches) == 4 and switches[:2] == switches[2:]
    narrow, full = switches[:2]
    assert narrow["types"] == "Float64" and full["types"].split(",") == list(TYPES)
    assert narrow["image_bytes"] < full["image_bytes"] and narrow["sha256"] != full["sha256"]
    for arm, cache in (("all", full), ("f64", narrow)):
        for trial in (0, 1):
            for op, typ in COLD:
                path = root/"cold"/f"{trial}-{arm}-{op}-{typ}.toml"
                d = tomllib.loads(path.read_text())
                assert (d["operation"], d["type"]) == (op, typ)
                assert d["coverage"] == cache["types"].split(",")
                assert d["image_sha256"] == cache["sha256"] and d["image_bytes"] == cache["image_bytes"]
                assert d["target"] == "apple-m1" and d["script_sha256"] == sha(HERE/"cold.jl")
                assert d["second_s"][1] == 0 and all(math.isfinite(x) and x >= 0 for x in d["first_s"]+d["second_s"])
                eps = 2**(-23 if typ in ("ComplexF32","Float32") else -52)
                assert 0 <= d["relative_error"] <= 12*37*eps
    return switches



if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path, nargs="?", default=HERE)
    args = parser.parse_args()
    narrow, full, _, _ = check_caches(args.root)
    print(f"Verified 4 cache loads and 24 numerical probes. Saved {full['image_bytes']-narrow['image_bytes']:,} native-library bytes.")
