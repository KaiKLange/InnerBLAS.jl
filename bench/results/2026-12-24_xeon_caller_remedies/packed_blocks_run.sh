#!/bin/sh
# One process of the measurements of the block rules `triangle_blocks` and
# `symmetric_blocks` of the `:avx512` profile. Run from the repository root
# on a quiet machine with the bench environment precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT fit MODE PROCESS TYPE [THREADS [FILTER]]
#     sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT guard LABEL PROCESS [FILTER]
#     sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT first LABEL
#     sh bench/results/2026-12-24_xeon_caller_remedies/packed_blocks_run.sh OUT compositions LABEL PROCESS|route [FILTER]
# `fit` runs `packed_blocks_fit.jl`: MODE is `orders`, `shapes`, `large`, `confirm`, `verify` or `forms`, TYPE the
# element type, THREADS the Julia threads (8, or 16 for 16 callers) and
# FILTER selects cases; OUT receives
# `packed_blocks_MODE_TYPE_t<threads>_p<process>.csv`. `guard` runs
# `packed_blocks_guard.jl` with 8 threads: LABEL names the source tree
# (`before`, `after`) and OUT receives
# `packed_blocks_guard_LABEL_p<process>.csv`. `first` appends the first
# calls of the four BLAS types (`packed_blocks_first_call.jl`), each in a
# process of its own, to `packed_blocks_first_call_LABEL.csv`.
# `compositions` runs `packed_blocks_compositions.jl`: with a process
# number its mode `time` with 8 threads, and OUT receives
# `packed_blocks_compositions_p<process>.csv` and the routes of its cases
# in a file of that name with `.route` appended; with `route` its mode
# `route` with one thread, and OUT receives
# `packed_blocks_compositions_route.csv.route`. Each run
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
    name=packed_blocks_${mode}_${type}_t${threads}_p$process
    {
        head_lines "$name"
        julia_run -t "$threads" "$dir/packed_blocks_fit.jl" "$mode" "$out/$name.csv" \
            "$process" "$type" ${filter:+"$filter"}
        echo "# $(date -Is) end"
    } >> "$out/$name.log" 2>&1
    ;;
guard)
    label=$3; process=$4; filter=${5:-}
    name=packed_blocks_guard_${label}_p$process
    {
        head_lines "$name"
        julia_run -t 8 "$dir/packed_blocks_guard.jl" "$out/$name.csv" "$label" 25 \
            ${filter:+"$filter"}
        echo "# $(date -Is) end"
    } >> "$out/$name.log" 2>&1
    ;;
first)
    label=$3
    name=packed_blocks_first_call_$label
    {
        head_lines "$name"
        for type in Float64 Float32 ComplexF32 ComplexF64; do
            julia_run -t 1 "$dir/packed_blocks_first_call.jl" "$label" $type >> "$out/$name.csv"
        done
        echo "# $(date -Is) end"
    } >> "$out/$name.log" 2>&1
    ;;
compositions)
    label=$3; process=$4; filter=${5:-}
    if [ "$process" = route ]; then
        name=packed_blocks_compositions_route; mode=route; threads=1
    else
        name=packed_blocks_compositions_p$process; mode=time; threads=8
    fi
    {
        head_lines "$name"
        julia_run -t "$threads" "$dir/packed_blocks_compositions.jl" "$out/$name.csv" "$label" \
            "$mode" ${filter:+"$filter"}
        echo "# $(date -Is) end"
    } >> "$out/$name.log" 2>&1
    ;;
*)
    echo "unknown kind $kind" >&2
    exit 2
    ;;
esac
