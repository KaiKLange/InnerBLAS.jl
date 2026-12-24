#!/bin/sh
# The guard measurements of the block rules of `BySize` for one source tree.
# Run from the repository root on a quiet machine with the bench environment
# precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/block_rules_run.sh OUT LABEL [PROCESSES]
# LABEL names the tree (`before`, `after`). OUT receives, for each process
# (two unless PROCESSES lists others, as "3 4"),
# `block_rules_guard_LABEL_p<process>.csv` (8 pinned callers and one), for
# all of them `block_rules_first_call_LABEL.csv` (the bytes of the package
# image, the load and the first calls) and the log `block_rules_LABEL.log`.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
label=$2
processes=${3:-1 2}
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
    for process in $processes; do
        quiet first call $process
        run -t 1 "$dir/block_rules_first_call.jl" "$label" >> "$out/block_rules_first_call_$label.csv"
        quiet guard $process
        run -t 8 "$dir/block_rules_guard.jl" "$out/block_rules_guard_${label}_p$process.csv" "$label"
    done
    echo "# $(date -Is) end"
} >> "$out/block_rules_$label.log" 2>&1
