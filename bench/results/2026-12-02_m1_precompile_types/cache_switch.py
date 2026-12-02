"""Switch one temporary application's preference and require existing caches."""
from pathlib import Path
import argparse
import json
import subprocess
import tempfile

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path, help="temporary environment with an absolute InnerBLAS source path")
    parser.add_argument("julia")
    args=parser.parse_args()
    code = """using InnerBLAS, SHA
    c = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    lib = Base.ocachefile_from_cachefile(c)
    println(join((join(InnerBLAS.PRECOMPILE_TYPES,","), basename(c), filesize(lib), bytes2hex(open(sha256,lib))), " "))"""
    results=[]
    with tempfile.TemporaryDirectory() as d:
        env=Path(d)
        for name in ("Project.toml","Manifest.toml"):
            (env/name).write_bytes((args.project/name).read_bytes())
        for types in (["Float64"],None,["Float64"],None):
            file=env/"LocalPreferences.toml"
            if types:
                file.write_text('[InnerBLAS]\nprecompile_types = ["Float64"]\n')
            else:
                file.unlink()
            text=subprocess.check_output([args.julia,"--startup-file=no","--compiled-modules=strict",
                 f"--project={env}","-t1","-e",code],text=True).strip()
            selected,cache,size,digest=text.split()
            assert selected.split(",")==(types or ["Float32","Float64","ComplexF32","ComplexF64"])
            results.append(dict(types=selected,cache=cache,image_bytes=int(size),sha256=digest))
    assert results[:2]==results[2:] and results[0]["sha256"]!=results[1]["sha256"]
    print(json.dumps(results,indent=2))
if __name__=="__main__":
    main()
