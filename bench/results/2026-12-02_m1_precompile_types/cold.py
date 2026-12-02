"""Probe one first call per fresh process, reversing image order on the second trial."""
import argparse
import os
from pathlib import Path
import subprocess

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root",type=Path, help="contains all/ and f64/ Julia environments")
    parser.add_argument("julia")
    args = parser.parse_args()
    script = Path(__file__).with_name("cold.jl").resolve()
    out = args.root/"cold"
    out.mkdir(exist_ok=True)
    cases = [("trsm","Float64"),("trsm","Float32"),("potrf","Float64"),("potrf","ComplexF64"),
             ("hecong","ComplexF32"),("hecong","ComplexF64")]
    for trial in (0,1):
        for i,(op,t) in enumerate(cases):
            for arm in (("all","f64") if (trial+i)%2==0 else ("f64","all")):
                p=out/f"{trial}-{arm}-{op}-{t}.toml"
                if p.exists():
                    continue
                print(p.name,flush=True)
                raw = p.with_suffix(".running")
                subprocess.run([args.julia,"--startup-file=no","--compiled-modules=strict",
                                f"--project={args.root/arm}","-t1",str(script),op,t,str(raw)],check=True)
                raw.rename(p)
if __name__=="__main__":
    main()
