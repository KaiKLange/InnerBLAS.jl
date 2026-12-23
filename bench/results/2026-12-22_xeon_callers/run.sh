#!/bin/sh
# Build the bench environment of one revision in a private depot and run the
# comparison with 8 and 16 callers. Run from the repository root with the
# packages of the bench environment in the default depot:
#     sh bench/results/2026-12-22_xeon_callers/run.sh OUT REVISION
# OUT is a new directory. It receives a clone of the repository at REVISION
# (`repo`), the depot of the package images (`depot`), `build.log`,
# `driver.log` and the directory `out` with the records, `jobs.csv` and the
# logs of the jobs. The driver waits for a quiet machine before each job and
# repeats a job that other work disturbed (`run.py`); the record took 36
# hours. A second call with the same OUT skips the finished jobs.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
revision=$2
dir=$(cd "$(dirname "$0")" && pwd)
[ -d "$out/repo" ] || git clone -q . "$out/repo"
git -C "$out/repo" checkout -q --detach "$revision"
mkdir -p "$out/depot"
export JULIA_DEPOT_PATH="$out/depot:$HOME/.julia:"
cd "$out/repo"
if [ ! -f "$out/build.log" ]; then
    JULIA_PKG_OFFLINE=true JULIA_IMAGE_THREADS=1 /usr/bin/time -v \
        julia -t1 --startup-file=no --project=bench -e \
        'using Pkg; Pkg.instantiate(); Pkg.precompile(); using InnerBLAS, MKL; println("loaded")' \
        > "$out/build.log" 2>&1
    find "$out/depot/compiled" -name '*.so' -path '*InnerBLAS*' \
        -exec stat -c '%s bytes %n' {} \; >> "$out/build.log"
fi
python3 "$dir/run.py" "$out/out" --rounds 20 \
    --eltypes Float64,ComplexF64,Float32,ComplexF32 >> "$out/driver.log" 2>&1
