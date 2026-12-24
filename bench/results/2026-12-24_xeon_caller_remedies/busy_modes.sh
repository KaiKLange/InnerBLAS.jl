#!/bin/sh
# The measurements of the busy period beyond `busy_run.sh`: callers that are
# not pinned, `gemm!` of order 128 by busy period, and the time of a round
# against the time since the callers started. Run from the repository root
# on a quiet machine with the bench environment precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/busy_modes.sh OUT [SCRIPT]
# OUT receives, with two processes each, `busy_idle_u16_p<process>.csv` (16
# callers that are not pinned), `busy_idle_u8_p<process>.csv` (8 callers
# that are not pinned on the CPUs 0 to 7, one per core),
# `busy_case_<layout>_p<process>.csv` for the layouts `c8` and `c16` (8 and
# 16 pinned callers) and `u16`, and `busy_series_<layout>_p<process>.csv`
# and `busy_frequency_<layout>_p<process>.csv` for `c8` and `c16`. With
# SCRIPT, one of `busy_idle.jl`, `busy_case.jl`, `busy_series.jl` and
# `busy_frequency.jl`, only the processes of that script run. The log
# `busy_modes.log` grows with each run.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
only=${2:-}
dir=bench/results/2026-12-24_xeon_caller_remedies
run() {
    layout=$1; script=$2; file=$3; shift 3
    [ -z "$only" ] || [ "$only" = "$script" ] || return 0
    case $layout in
        c8) threads=8; pin=1; prefix= ;;
        c16) threads=16; pin=1; prefix= ;;
        u8) threads=8; pin=0; prefix="taskset -c 0-7" ;;
        u16) threads=16; pin=0; prefix= ;;
    esac
    echo "# $(date -Is) $layout $script $(uptime)"
    echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
    OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL MKL_NUM_THREADS=1 OMP_NUM_THREADS=1 \
    JULIA_IMAGE_THREADS=1 JULIA_EXCLUSIVE=$pin \
        $prefix julia --startup-file=no --project=bench -t "$threads" "$dir/$script" \
        "$out/$file" "$@"
}
{
    for process in 1 2; do
        for layout in u16 u8; do
            run $layout busy_idle.jl "busy_idle_${layout}_p$process.csv" 20
        done
        for layout in c8 c16 u16; do
            run $layout busy_case.jl "busy_case_${layout}_p$process.csv" 10
        done
        for layout in c8 c16; do
            run $layout busy_series.jl "busy_series_${layout}_p$process.csv" 4
            run $layout busy_frequency.jl "busy_frequency_${layout}_p$process.csv" 3
        done
    done
    echo "# end $(date -Is)"
} >> "$out/busy_modes.log" 2>&1
