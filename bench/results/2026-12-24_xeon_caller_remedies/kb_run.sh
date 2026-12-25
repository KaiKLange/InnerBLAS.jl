#!/bin/sh
# One process of the measurements of the blocks of the rows of `A`. Run from
# the repository root on a quiet machine with the bench environment
# precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/kb_run.sh OUT MODE LABEL PROCESS [FILTER [TAG]]
# MODE is `fit` or `profile` (`kb_fit.jl`), LABEL names the source tree
# (`before`, `after`), PROCESS numbers the process and FILTER selects cases,
# for example the element type `Float32`; TAG, by default FILTER, names the
# selection in the file names. OUT receives
# `kb_MODE_LABEL[_TAG]_p<process>.csv` and the log of the same name.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
mode=$2
label=$3
process=$4
filter=${5:-}
tag=${6:-$filter}
dir=bench/results/2026-12-24_xeon_caller_remedies
name=kb_${mode}_${label}${tag:+_$tag}_p$process
{
    echo "# $(date -Is) $name $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
    JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 julia --startup-file=no --project=bench -t 8 \
        "$dir/kb_fit.jl" "$mode" "$out/$name.csv" "$label" 20 ${filter:+"$filter"}
    echo "# $(date -Is) end"
} > "$out/$name.log" 2>&1
