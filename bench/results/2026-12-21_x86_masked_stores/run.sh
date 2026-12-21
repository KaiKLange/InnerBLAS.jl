#!/bin/sh
# Build the trees with the full package image and time the scripts.
# Run from the repository root with the root and bench projects instantiated:
#     sh bench/results/2026-12-21_x86_masked_stores/run.sh OUT BEFORE AFTER
# OUT is a new directory, BEFORE the commit before the tile orders its masked
# stores, and AFTER the commit that does. The trees are `tile` (BEFORE),
# `store` (AFTER), and AFTER with one patch of this directory each for the
# orders not taken: `columns`, `first` and `branch`.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
root=$(pwd)
. "$root/bench/results/2026-12-20_xeon_projection/builds.sh"
dir=$root/bench/results/2026-12-21_x86_masked_stores
calls=$root/bench/results/2026-12-21_x86_fast_tile
streams=$root/bench/results/2026-12-20_x86_fast_gemm/stream.jl
wrapper=$root/bench/results/2026-12-20_xeon_projection/wrapper.jl

# A build takes 10 GB; each depot has its own lock.
tree() {
    name=$1; commit=$2; patch=${3:-}
    d=$out/$name
    mkdir -p "$d/depot"
    git archive "$commit" src ext Project.toml | tar -xf - -C "$d"
    [ -z "$patch" ] || (cd "$d" && patch -p1 < "$dir/$patch.patch")
    cp Manifest.toml "$d/"
    echo "$commit $patch" > "$d/REVISION"
    (
        JULIA_DEPOT_PATH="$d/depot:$HOME/.julia:" \
            /usr/bin/time -v julia -t1 --startup-file=no --project="$d" \
            -e 'using InnerBLAS' > "$out/build_$name.log" 2>&1
        find "$d/depot/compiled" -name '*.so' -path '*InnerBLAS*' \
            -exec stat -c '%s bytes' {} \; >> "$out/build_$name.log"
    ) &
    builds="$builds $!:$name"
}
tree tile "$2"
tree store "$3"
tree columns "$3" columns
tree first "$3" first
tree branch "$3" branch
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
# The orders of a masked store, without the package.
JULIA_DEPOT_PATH="$out/store/depot:$HOME/.julia:" setarch x86_64 -R taskset -c 2 \
    julia --startup-file=no --project="$out/store" "$dir/stores.jl" > "$out/stores.csv"
# The registers of the edge tiles.
for name in tile store columns; do
    JULIA_DEPOT_PATH="$out/$name/depot:$HOME/.julia:" julia -C native --startup-file=no \
        --compiled-modules=existing --project="$out/$name" "$dir/registers.jl" \
        > "$out/registers_$name.csv"
done
# The two tiles as explicit algorithms for products of few rows, twice per
# tree, with scalars of the element type and with real scalars.
for i in 1 2; do
    run tile openblas "updates_tile$i" "$calls/updates.jl" 4101
    run store openblas "updates_store$i" "$calls/updates.jl" 4101
    run tile openblas "real_tile$i" "$calls/updates.jl" 4101 real
    run store openblas "real_store$i" "$calls/updates.jl" 4101 real
done
# The same for the orders not taken, each beside the tree before.
for i in 1 2; do
    run tile openblas "columns_tile$i" "$calls/updates.jl" 4101
    run columns openblas "columns_store$i" "$calls/updates.jl" 4101
    run tile openblas "columns_real_tile$i" "$calls/updates.jl" 4101 real
    run columns openblas "columns_real_store$i" "$calls/updates.jl" 4101 real
done
for i in 1 2; do
    run tile openblas "first_tile$i" "$calls/updates.jl" 4101
    run first openblas "first_store$i" "$calls/updates.jl" 4101
    run branch openblas "branch_store$i" "$calls/updates.jl" 4101
done
# Updates of orders 4 and 8: one masked vector of the default tile for the
# real types of order 4.
for i in 1 2; do
    run tile openblas "entry_tile$i" "$calls/entry.jl" 5101
    run store openblas "entry_store$i" "$calls/entry.jl" 5101
done
# Fast() beside the default tile in one process, and the BLAS libraries.
run store openblas calls1 "$calls/tile.jl" 3101 1
run store openblas calls2 "$calls/tile.jl" 3102 2
run store mkl calls1_mkl "$calls/tile.jl" 3101 1
# Rank-one updates of 4 to 15 rows across the trees.
run tile openblas small_tile "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
run store openblas small_store "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
run store openblas small_store2 "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
run tile openblas small_tile2 "$streams" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
# Rank-k products of small orders, twice per tree.
for i in 1 2; do
    for name in tile store; do
        JULIA_DEPOT_PATH="$out/$name/depot:$HOME/.julia:" setarch x86_64 -R taskset -c 2,3 \
            julia -C native --startup-file=no --compiled-modules=existing \
            --project="$out/$name" -t2,0 "$dir/triangle.jl" > "$out/triangle_$name$i.csv"
    done
done
