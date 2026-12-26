#!/bin/sh
# One process of the measurements of the routes of `trmm!` (`trmm_fit.jl`).
# Run from the repository root on a quiet machine with the bench environment
# precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/trmm_run.sh OUT MODE LABEL PROCESS TYPE [THREADS [FILTER]]
# MODE is `blocks`, `left`, `tile`, `right`, `routes` or `packs`, LABEL names the
# source tree (`before`, `after`), PROCESS numbers the process, TYPE is the
# element type, THREADS the Julia threads (8, or 16 for 16 callers) and
# FILTER selects cases. OUT receives `trmm_MODE_LABEL_TYPE_p<process>.csv`
# and the log of the same name.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
mode=$2
label=$3
process=$4
type=$5
threads=${6:-8}
filter=${7:-}
dir=bench/results/2026-12-24_xeon_caller_remedies
name=trmm_${mode}_${label}_${type}_p$process
{
    echo "# $(date -Is) $name threads=$threads $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
    JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 julia --startup-file=no --project=bench -t "$threads" \
        "$dir/trmm_fit.jl" "$mode" "$out/$name.csv" "$label" "$process" "$type" 12 ${filter:+"$filter"}
    echo "# $(date -Is) end"
} > "$out/$name.log" 2>&1
