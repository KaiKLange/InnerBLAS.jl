#!/bin/sh
# The guard measurements of the fields `triangle_orders` and `a_copy` of
# `BySize`: the tree before and the tree after in alternating processes
# with the same environment. Run from the repository root, the tree after,
# on a quiet machine with the bench environment of both trees precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/route_fields_run.sh OUT BEFORE DEPOT [PROCESSES [REPLICATES [FILTER]]]
# BEFORE is a checkout of the tree before that holds this directory, and
# DEPOT a depot that holds its package image. Both trees run with the same
# `JULIA_DEPOT_PATH`, DEPOT in front of the depot of the user, which holds
# the image of the tree after; only the working directory differs. For each
# process of PROCESSES ("1 2 3 4 5 6" by default) OUT receives
# `route_fields_guard_before_p<process>.csv` and
# `route_fields_guard_after_p<process>.csv` (8 pinned callers and one), for
# the cells that match the regular expression FILTER, all by default. For
# each replicate of REPLICATES ("1 2" by default) the first calls of the
# four BLAS types, each in a process of its own, are appended to
# `route_fields_first_call_before.csv` and
# `route_fields_first_call_after.csv`. The log is `route_fields.log`; the
# run is complete when its last line starts with `# end`.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
before=$2
depot=$3
processes=${4-1 2 3 4 5 6}
replicates=${5-1 2}
filter=${6-}
after=$(pwd)
dir=bench/results/2026-12-24_xeon_caller_remedies
run() {
    tree=$1
    shift
    (cd "$tree" && JULIA_DEPOT_PATH="$depot:$HOME/.julia:" OPENBLAS_NUM_THREADS=1 \
        MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
        JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 julia --startup-file=no --project=bench "$@")
}
{
    echo "# $(date -Is) $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
    for process in $processes; do
        run "$before" -t 8 "$dir/route_fields_guard.jl" \
            "$out/route_fields_guard_before_p$process.csv" before 25 "$filter"
        run "$after" -t 8 "$dir/route_fields_guard.jl" \
            "$out/route_fields_guard_after_p$process.csv" after 25 "$filter"
        echo "# $(date -Is) process $process"
    done
    for replicate in $replicates; do
        for type in Float64 Float32 ComplexF32 ComplexF64; do
            run "$before" -t 1 "$dir/route_fields_first_call.jl" before $type \
                >> "$out/route_fields_first_call_before.csv"
            run "$after" -t 1 "$dir/route_fields_first_call.jl" after $type \
                >> "$out/route_fields_first_call_after.csv"
        done
        echo "# $(date -Is) first calls $replicate"
    done
    echo "# end $(date -Is)"
} >> "$out/route_fields.log" 2>&1
