#!/bin/sh
# The measurements of the busy period of the rounds. Run from the repository
# root on a quiet machine with the bench environment precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/busy_run.sh OUT [BASE]
# OUT receives `busy_idle_c<callers>_p<process>.csv` (8 and 16 pinned
# callers, two processes each) and the directory `busy_record` of
# `busy_record.sh`. BASE is the `bench` directory of a tree whose
# `time_rounds` has no busy period; with it, one process per caller count
# writes `busy_idle_c<callers>_base.csv`.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
base=${2:-}
dir=bench/results/2026-12-24_xeon_caller_remedies
idle() {
    threads=$1; shift
    echo "# $(date -Is) $threads callers $* $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
    JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=1 \
        julia --startup-file=no --project=bench -t "$threads" "$dir/busy_idle.jl" "$@"
}
{
    for threads in 8 16; do
        [ -z "$base" ] || idle $threads "$out/busy_idle_c${threads}_base.csv" 20 "$base"
        for process in 1 2; do
            idle $threads "$out/busy_idle_c${threads}_p$process.csv" 20
        done
    done
} > "$out/busy_idle.log" 2>&1
sh "$dir/busy_record.sh" "$out/busy_record" 4
