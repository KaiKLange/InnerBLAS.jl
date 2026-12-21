#!/bin/sh
# Build the trees with the full package image and time the scripts.
# Run from the repository root with the root and bench projects instantiated:
#     sh bench/results/2026-12-20_x86_fast_gemm/run.sh OUT REVISION
# OUT is a new directory and REVISION the commit with the x86-64 rules. The
# trees are `new` (b423f08d, before the rules) and `fast` (REVISION), each
# also built for the CPU target `haswell`, which gives AVX2 code.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
revision=$2
root=$(pwd)
. "$root/bench/results/2026-12-20_xeon_projection/builds.sh"
dir=$root/bench/results/2026-12-20_x86_fast_gemm
wrapper=$root/bench/results/2026-12-20_xeon_projection/wrapper.jl
projection=$root/bench/results/2026-12-19_m1_projection/study.jl

# The depots of a tree and its Julia flags. A `haswell` tree needs images
# of that target for its dependencies too, so its depot shares only the
# package sources with the user's depot; the trailing colon adds the depots
# of the Julia installation.
depots() {
    case $1 in
        *_hsw) echo "$out/$1/depot:" ;;
        *) echo "$out/$1/depot:$HOME/.julia:" ;;
    esac
}
target() {
    case $1 in
        *_hsw) echo haswell ;;
        *) echo native ;;
    esac
}

# Four builds can run at once: each depot has its own lock.
tree() {
    name=$1; commit=$2
    d=$out/$name
    mkdir -p "$d/depot"
    git archive "$commit" src ext Project.toml | tar -xf - -C "$d"
    cp Manifest.toml "$d/"
    echo "$commit $(target "$name")" > "$d/REVISION"
    if [ "$(target "$name")" = haswell ]; then
        ln -s "$HOME/.julia/packages" "$d/depot/packages"
        ln -s "$HOME/.julia/artifacts" "$d/depot/artifacts"
    fi
    (
        JULIA_DEPOT_PATH=$(depots "$name") JULIA_CPU_TARGET=$(target "$name") \
            /usr/bin/time -v julia -t1 --startup-file=no --project="$d" \
            -e 'using InnerBLAS' > "$out/build_$name.log" 2>&1
        find "$d/depot/compiled" -name '*.so' -path '*InnerBLAS*' \
            -exec stat -c '%s bytes' {} \; >> "$out/build_$name.log"
    ) &
    builds="$builds $!:$name"
}
tree new b423f08d
tree fast "$revision"
tree new_hsw b423f08d
tree fast_hsw "$revision"
wait_for_builds

# One process at a time: two threads on two physical cores, address
# randomization off, one thread in the library.
run() {
    name=$1; backend=$2; label=$3; file=$4; shift 4
    JULIA_DEPOT_PATH=$(depots "$name") \
    JULIA_LOAD_PATH="@:$root/bench:@stdlib" \
    OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
        setarch x86_64 -R taskset -c 2,3 julia -C "$(target "$name")" --startup-file=no \
        --compiled-modules=existing --project="$out/$name" -t2,0 "$wrapper" \
        "$backend" "$file" "$@" > "$out/$label.csv" 2> "$out/$label.log"
}
rows="(8,15,16,24,32,48,64,100,256,1000,4096,16384,65536)"
columns="(1,2,3,4,7,16,30,64)"

# The public calls of both trees, in both orders with different inputs.
groups=projection,focus,edge,width,related
run new openblas p1_new "$projection" $groups 1981
run fast openblas p1_fast "$projection" $groups 1981
run fast openblas p2_fast "$projection" $groups 1982
run new openblas p2_new "$projection" $groups 1982
run new_hsw openblas p1_new_hsw "$projection" $groups 1981
run fast_hsw openblas p1_fast_hsw "$projection" $groups 1981
# One inner step: the stream against the default schedule in one process.
run fast openblas stream1 "$dir/stream.jl" 8001 1 "$rows" "$columns"
run fast openblas stream2 "$dir/stream.jl" 8002 2 "(16,64,256,4096,16384,65536)" "(1,4,16,64)"
run fast_hsw openblas stream1_hsw "$dir/stream.jl" 8003 1 "$rows" "$columns"
# The same calls below the stream thresholds on both trees.
run new openblas small_new "$dir/stream.jl" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
run fast openblas small_fast "$dir/stream.jl" 8004 1 "(4,8,12,15)" "(1,4,16,64)" public
# The last columns of the packed schedule with padded and exact tiles.
run new openblas edges1 "$dir/edges.jl" 7001 1
run new openblas edges2 "$dir/edges.jl" 7002 2
run new_hsw openblas edges1_hsw "$dir/edges.jl" 7003 1
run fast openblas edges1_fast "$dir/edges.jl" 7001 1
# Thin outputs: packed against unpacked default tiles.
thin_rows="(256,1024,2048,4096,8192,16384,32768)"
run fast openblas thin1 "$dir/thin.jl" 9001 1 C "(Float64,Float32)" "$thin_rows" \
    "(8,13,16,18,24,32)" "(4,8,16,24,32,48,64)" "(0,3)"
run fast openblas thin2 "$dir/thin.jl" 9002 2 C "(Float64,Float32)" "$thin_rows" \
    "(8,13,16,18,24,32)" "(4,8,16,24,32,48,64)" "(0,3)"
# Complex outputs of fewer than 12 columns, which the default thresholds
# never pack.
run fast openblas thin3 "$dir/thin.jl" 9003 1 C "(ComplexF64,ComplexF32)" \
    "(256,1024,4096,16384)" "(4,8,10,13)" "(8,16,32,64)" "(0,3)"
# The Fast call beside the plain call and the libraries.
run fast openblas land1 "$dir/landscape.jl" 6001 1
run fast openblas land2 "$dir/landscape.jl" 6002 2
run fast mkl land1_mkl "$dir/landscape.jl" 6001 1
