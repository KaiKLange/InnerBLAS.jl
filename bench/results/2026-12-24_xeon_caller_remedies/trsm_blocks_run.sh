#!/bin/sh
# One process of `trsm_blocks_times.jl` with 8 pinned callers and one, on a
# quiet machine with the bench environment of the tree precompiled:
#     sh trsm_blocks_run.sh OUT TREE LABEL PROCESS TYPE GROUPS [FILTER]
# TREE is a checkout that holds this directory. OUT receives
# `trsm_blocks_<LABEL>_<TYPE>_p<PROCESS>.csv` and a line in
# `trsm_blocks.log`. An odd PROCESS times the variants of a cell in the
# order of the script and an even one in the opposite order. The processes
# of two trees run with the same environment and the same working
# directory, OUT; the last argument pads the command line to the same
# length for every TREE of at most 120 characters, because the size of the
# environment and of the arguments moves the stack of the process, and with
# it the time of single cells. `JULIA_DEPOT_PATH` is taken from the
# environment; it must name the depots that hold the package images of
# every tree that is compared.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
tree=$(cd "$2" && pwd)
label=$3
process=$4
type=$5
groups=$6
filter=${7-}
order=forward
[ $((process % 2)) -eq 0 ] && order=reverse
pad=$(printf '%*s' $((2 * (120 - ${#tree}))) '' | tr ' ' x)
dir=bench/results/2026-12-24_xeon_caller_remedies
file="$out/trsm_blocks_${label}_${type}_p$process.csv"
cd "$out"
{
    echo "# start $(date -Is) $label $type p$process $groups $filter: $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
    status=0
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
        JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 julia --startup-file=no -t 8 \
        --project="$tree/bench" "$tree/$dir/trsm_blocks_times.jl" "$file" "$label" "$type" \
        "$groups" "$order" "$filter" "$pad" || status=$?
    echo "# end $(date -Is) $label $type p$process exit $status"
} >> "$out/trsm_blocks.log" 2>&1
