#!/bin/sh
# One process of the measurements of the thin and small `gemm!` routes. Run
# on a quiet machine with the bench environment of the source tree TREE
# precompiled:
#     sh thin_gemm_run.sh OUT TREE MODE LABEL PROCESS TYPE [FILTER [TAG]]
# MODE is `rows`, `copy`, `columns`, `eight` or `check` (`thin_gemm_times.jl`), LABEL
# names the source tree (`before`, `after`), PROCESS numbers the process,
# TYPE is an element type or `all`, and FILTER selects cases; TAG names the
# selection in the file names. The environment variable THREADS sets the
# Julia threads, by default 8, each a pinned caller. OUT receives
# `thin_gemm_MODE_LABEL_TYPE[_TAG]_t<threads>_p<process>.csv` and one line
# per process in `thin_gemm.log`. The last argument of the Julia process
# pads the command line, so that processes of trees with paths of different
# lengths have environments of the same size.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
tree=$(cd "$2" && pwd)
mode=$3
label=$4
process=$5
type=$6
filter=${7-}
tag=${8-}
threads=${THREADS-8}
pad=$(printf '%*s' $((2 * (120 - ${#tree}))) '' | tr ' ' x)
dir=bench/results/2026-12-24_xeon_caller_remedies
file="$out/thin_gemm_${mode}_${label}_${type}${tag:+_$tag}_t${threads}_p$process.csv"
cd "$out"
# Keep partial data out of the CSV globs. A fixed-length path keeps the
# size of Julia's argument list independent of the process id.
tmp=$(mktemp "$out/.thin_gemm.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
{
    echo "# start $(date -Is) $mode $label $type $tag t$threads p$process: $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
    status=0
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
        JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 julia --startup-file=no -t "$threads" \
        --project="$tree/bench" "$tree/$dir/thin_gemm_times.jl" "$mode" "$tmp" "$label" \
        "$type" 20 "$filter" "$pad" || status=$?
    if [ "$status" -eq 0 ]; then
        mv "$tmp" "$file" || status=$?
    fi
    echo "# end $(date -Is) $mode $label $type $tag t$threads p$process exit $status"
} >> "$out/thin_gemm.log" 2>&1
exit "$status"
