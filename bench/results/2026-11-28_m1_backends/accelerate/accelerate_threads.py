"""Compare the process and caller CPU clocks with and without Accelerate's thread limit."""
import csv
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import tempfile

dest = Path(sys.argv[1])
dest.mkdir(exist_ok=True,parents=True)
source = Path(__file__).with_suffix(".c")
compiler = subprocess.check_output(["xcrun","--find","clang"],text=True).strip()
sdk = subprocess.check_output(["xcrun", "--sdk", "macosx", "--show-sdk-path"], text=True).strip()
metadata = {"sdk":sdk, "source_sha256":hashlib.sha256(source.read_bytes()).hexdigest(),
            "source_commit":subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip(),
            "macos":platform.mac_ver()[0],"arch":platform.machine(),
            "compiler":subprocess.check_output([compiler,"--version"],text=True).splitlines()[0],"runs":[]}
with tempfile.TemporaryDirectory() as tmp:
    binary = str(Path(tmp)/"probe")
    subprocess.run([compiler,"-isysroot",sdk,"-O2","-Wall","-Wextra","-Werror",str(source),"-framework","Accelerate","-o",binary],check=True)
    for n in (512,1024):
        for limit in ("1",None):
            env = os.environ.copy()
            if limit: env["VECLIB_MAXIMUM_THREADS"]=limit
            else: env.pop("VECLIB_MAXIMUM_THREADS",None)
            raw = subprocess.check_output([binary,str(n)],env=env)
            lines = raw.decode().splitlines()
            assert "Accelerate" in lines[0] or "vecLib" in lines[0]
            rows = list(csv.DictReader(lines[1:]))
            assert len(rows)==6 and all(int(r["checked_entries"])==667 for r in rows)
            file = f"dgemm-{n}-{limit or 'unset'}.csv"
            (dest/file).write_bytes(raw)
            metadata["runs"].append(dict(file=file,sha256=hashlib.sha256(raw).hexdigest()))
(dest/"sessions.json").write_text(json.dumps(metadata,indent=2)+"\n")
