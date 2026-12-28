#!/bin/sh
# One process of the measurements of the route of `triangle_orders`. Run
# from the repository root on a quiet machine with the bench environment
# precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT fit MODE PROCESS TYPE [THREADS [FILTER]]
#     sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT guard LABEL PROCESS [FILTER]
#     sh bench/results/2026-12-24_xeon_caller_remedies/triangle_route_run.sh OUT first LABEL
# `fit` runs `triangle_route_fit.jl`: MODE is `orders` or `strides`, TYPE the
# element type, THREADS the Julia threads (8, or 16 for 16 callers) and
# FILTER selects cases; OUT receives
# `triangle_route_MODE_TYPE_t<threads>_p<process>.csv`. `guard` runs
# `triangle_route_guard.jl` with 8 threads: LABEL names the source tree
# (`before`, `after`) and OUT receives
# `triangle_route_guard_LABEL_p<process>.csv`. `first` appends the first
# calls of the four BLAS types (`route_fields_first_call.jl`), each in a
# process of its own, to `triangle_route_first_call_LABEL.csv`. Each run
# appends to a log of the same name, complete when its last line ends with
# `end`.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
kind=$2
dir=bench/results/2026-12-24_xeon_caller_remedies
julia_run() {
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
    JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 julia --startup-file=no --project=bench "$@"
}
head_lines() {
    echo "# $(date -Is) $1 $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
}
case $kind in
fit)
    mode=$3; process=$4; type=$5; threads=${6:-8}; filter=${7:-}
    name=triangle_route_${mode}_${type}_t${threads}_p$process
    {
        head_lines "$name"
        julia_run -t "$threads" "$dir/triangle_route_fit.jl" "$mode" "$out/$name.csv" \
            "$process" "$type" ${filter:+"$filter"}
        echo "# $(date -Is) end"
    } >> "$out/$name.log" 2>&1
    ;;
guard)
    label=$3; process=$4; filter=${5:-}
    name=triangle_route_guard_${label}_p$process
    {
        head_lines "$name"
        julia_run -t 8 "$dir/triangle_route_guard.jl" "$out/$name.csv" "$label" 25 \
            ${filter:+"$filter"}
        echo "# $(date -Is) end"
    } >> "$out/$name.log" 2>&1
    ;;
first)
    label=$3
    name=triangle_route_first_call_$label
    {
        head_lines "$name"
        for type in Float64 Float32 ComplexF32 ComplexF64; do
            julia_run -t 1 "$dir/route_fields_first_call.jl" "$label" $type >> "$out/$name.csv"
        done
        echo "# $(date -Is) end"
    } >> "$out/$name.log" 2>&1
    ;;
*)
    echo "unknown kind $kind" >&2
    exit 2
    ;;
esac
