#!/bin/sh
# The measurements of the columns without lanes of padded tiles for one
# source tree. Run from the repository root on a quiet machine with the bench
# environment precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/padmask_run.sh OUT LABEL
# LABEL names the build: the tree (`before`, `after`), with a suffix for a
# further build of that tree (`before_pad5` for a clone with padding of
# `bench/placement.jl pad`). OUT receives, for the processes
# 1 and 2, `padmask_callers_LABEL_p<process>.csv` (8 pinned callers and one),
# `padmask_triangle_LABEL_p<process>.csv` (the rank-k products of small
# orders of the record of December 21), `padmask_micro_LABEL_p<process>.csv`,
# for both processes `padmask_first_call_LABEL.csv` (the load and the first
# calls of a tile outside the package image) and the log `padmask_LABEL.log`.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
label=$2
dir=bench/results/2026-12-24_xeon_caller_remedies
quiet() {
    echo "# $(date -Is) $* $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
}
run() {
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
    JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 julia --startup-file=no --project=bench "$@"
}
{
    : > "$out/padmask_first_call_$label.csv"
    for process in 1 2; do
        quiet callers $process
        run -t 8 "$dir/padmask_callers.jl" "$out/padmask_callers_${label}_p$process.csv" "$label"
        quiet triangle $process
        run -t 1 bench/results/2026-12-21_x86_masked_stores/triangle.jl \
            > "$out/padmask_triangle_${label}_p$process.csv"
        quiet micro $process
        run -t 1 "$dir/padmask_micro.jl" > "$out/padmask_micro_${label}_p$process.csv"
        quiet first call $process
        run -t 1 "$dir/padmask_first_call.jl" "$label" >> "$out/padmask_first_call_$label.csv"
    done
    echo "# $(date -Is) end"
} > "$out/padmask_$label.log" 2>&1
