#!/bin/sh
# Build three source trees with the full package image and time the studies.
# Run from the repository root with the root and bench projects instantiated:
#     sh bench/results/2026-12-20_xeon_projection/run.sh OUT
# OUT is a new directory. The trees are `base` (4ee38281, before the AArch64
# changes), `new` (b423f08d) and `forced` (b423f08d with the four new
# AArch64 conditions true on every architecture).
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
root=$(pwd)
. "$root/bench/results/2026-12-20_xeon_projection/builds.sh"
dir=$root/bench/results/2026-12-20_xeon_projection
m1=$root/bench/results

tree() {
    name=$1; revision=$2
    d=$out/$name
    mkdir -p "$d/depot"
    git archive "$revision" src ext Project.toml | tar -xf - -C "$d"
    cp Manifest.toml "$d/"
    echo "$revision" > "$d/REVISION"
}
tree base 4ee38281
tree new b423f08d
tree forced b423f08d
sed -i 's/Sys\.ARCH === :aarch64 &&/true \&\&/' \
    "$out/forced/src/fast_level3.jl" "$out/forced/src/level3/gemm/packed.jl"
echo "b423f08d with the four new AArch64 conditions true" > "$out/forced/REVISION"

# The three builds can run at once: each depot has its own lock.
for name in base new forced; do
    (
        export JULIA_DEPOT_PATH="$out/$name/depot:$HOME/.julia:"
        /usr/bin/time -v julia -t1 --startup-file=no --project="$out/$name" \
            -e 'using InnerBLAS' > "$out/build_$name.log" 2>&1
        find "$out/$name/depot/compiled" -name '*.so' -path '*InnerBLAS*' \
            -exec stat -c '%s bytes' {} \; >> "$out/build_$name.log"
    ) &
    builds="$builds $!:$name"
done
wait_for_builds

# One process at a time: two threads on two physical cores, address
# randomization off, one thread in the library.
run() {
    name=$1; backend=$2; file=$3; group=$4; seed=$5; label=$6
    JULIA_DEPOT_PATH="$out/$name/depot:$HOME/.julia:" \
    JULIA_LOAD_PATH="@:$root/bench:@stdlib" \
    OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
        setarch x86_64 -R taskset -c 2,3 julia --startup-file=no \
        --compiled-modules=existing --project="$out/$name" -t2,0 "$dir/wrapper.jl" \
        "$backend" "$file" "$group" "$seed" > "$out/$label.csv" 2> "$out/$label.log"
}
projection=$m1/2026-12-19_m1_projection/study.jl
tall=$m1/2026-12-20_m1_tall_update/study.jl

# The public calls of the three trees, in both orders with different inputs.
for name in base new forced; do
    run $name openblas "$projection" projection,focus,edge,width,related 1981 p1_$name
done
for name in forced new base; do
    run $name openblas "$projection" projection,focus,edge,width,related 1982 p2_$name
done
# The AArch64 kernels against the default schedule within one process.
run forced openblas "$tall" target 2023 t1_forced
run new openblas "$tall" target 2023 t1_new
run new openblas "$tall" target 2026 t2_new
run forced openblas "$tall" target 2026 t2_forced
run forced openblas "$tall" projection 2024 tproj_forced
run forced openblas "$tall" gemm 2025 tgrid_forced
run forced openblas "$tall" gemm 2032 tgrid2_forced
# The same with MKL as the library.
run forced mkl "$tall" target 2023 mkl_t1_forced
run forced mkl "$tall" gemm 2025 mkl_tgrid_forced
run forced mkl "$projection" projection,focus 1981 mkl_p1_forced
# Every column remainder with padded and exact tiles.
run base openblas "$dir/remainder.jl" remainder 3001 rem1
run base openblas "$dir/remainder.jl" remainder 3002 rem2
# The tall update with wider vectors.
run base openblas "$dir/proto.jl" proto 4001 proto1
run base openblas "$dir/proto.jl" proto 4002 proto2
run base mkl "$dir/proto.jl" proto 4001 proto1_mkl
