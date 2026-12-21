#!/bin/sh
# Build two trees with the full package image and time the scripts.
# Run from the repository root with the root and bench projects instantiated:
#     sh bench/results/2026-12-21_x86_fast_tile/run.sh OUT REVISION
# OUT is a new directory and REVISION the commit in which `Fast()` reads the
# tile choice of the process. The trees are `fast` (0085344b, before it) and
# `tile` (REVISION).
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
revision=$2
root=$(pwd)
. "$root/bench/results/2026-12-20_xeon_projection/builds.sh"
dir=$root/bench/results/2026-12-21_x86_fast_tile
streams=$root/bench/results/2026-12-20_x86_fast_gemm/stream.jl
wrapper=$root/bench/results/2026-12-20_xeon_projection/wrapper.jl

# Two builds can run at once: each depot has its own lock.
tree() {
    name=$1; commit=$2
    d=$out/$name
    mkdir -p "$d/depot"
    git archive "$commit" src ext Project.toml | tar -xf - -C "$d"
    cp Manifest.toml "$d/"
    echo "$commit" > "$d/REVISION"
    (
        JULIA_DEPOT_PATH="$d/depot:$HOME/.julia:" \
            /usr/bin/time -v julia -t1 --startup-file=no --project="$d" \
            -e 'using InnerBLAS' > "$out/build_$name.log" 2>&1
        find "$d/depot/compiled" -name '*.so' -path '*InnerBLAS*' \
            -exec stat -c '%s bytes' {} \; >> "$out/build_$name.log"
    ) &
    builds="$builds $!:$name"
}
tree fast 0085344b
tree tile "$revision"
wait_for_builds

# One process at a time: two threads on two physical cores, address
# randomization off, one thread in the library.
run() {
    name=$1; backend=$2; label=$3; file=$4; shift 4
    JULIA_DEPOT_PATH="$out/$name/depot:$HOME/.julia:" \
    JULIA_LOAD_PATH="@:$root/bench:@stdlib" \
    OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
        setarch x86_64 -R taskset -c 2,3 julia -C native --startup-file=no \
        --compiled-modules=existing --project="$out/$name" -t2,0 "$wrapper" \
        "$backend" "$file" "$@" > "$out/$label.csv" 2> "$out/$label.log"
}
# Fast() with the tile of the process beside the default tile, in one process.
run tile openblas tile1 "$dir/tile.jl" 3101 1
run tile openblas tile2 "$dir/tile.jl" 3102 2
run tile mkl tile1_mkl "$dir/tile.jl" 3101 1
# Small products with one inner step across the trees: the entry points.
run fast openblas small_fast "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
run tile openblas small_tile "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
run tile openblas small_tile2 "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
run fast openblas small_fast2 "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
# The entry point for orders 4 and 8, twice per tree.
for i in 1 2; do
    run fast openblas "entry_fast$i" "$dir/entry.jl" 5101
    run tile openblas "entry_tile$i" "$dir/entry.jl" 5101
done
# The first calls of a process, one process per form.
for name in fast tile; do
    echo "form,description,type,first_ms,second_ms,third_ms,state" > "$out/first_$name.csv"
    for form in 1 2 3 4 5 6; do
        run "$name" openblas first "$dir/first.jl" "$form"
        cat "$out/first.csv" >> "$out/first_$name.csv"
    done
    mv "$out/first.log" "$out/first_$name.log"
    rm "$out/first.csv"
done
# The two tiles as explicit algorithms for products of few rows.
run tile openblas updates "$dir/updates.jl" 4101
