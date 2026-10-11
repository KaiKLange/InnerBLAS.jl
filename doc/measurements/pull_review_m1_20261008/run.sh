#!/bin/sh
# Runs the measurements of this review one process at a time, from the
# repository root: run.sh <eff4a3d snapshot> <fbe67a8 snapshot>
set -u
R=doc/measurements/pull_review_m1_20261008
J=${JULIA:-julia}
B=$1
A=$2
stamp() { echo "== $1 $(date +%H:%M:%S) swap: $(sysctl -n vm.swapusage)"; }
for s in narrow syrk trsm; do
    stamp pairs-$s
    $J --startup-file=no --project=bench -t 1 $R/pairs.jl $B $s
done
stamp thresholds
$J --startup-file=no --project=bench -t 1 $R/thresholds.jl $B
rm -f $R/compile.csv
stamp compile-before
$J --startup-file=no --project=bench -t 1 $R/compile.jl $B eff4a3d
stamp compile-after
$J --startup-file=no --project=bench -t 1 $R/compile.jl $A fbe67a8
stamp guard
$J --startup-file=no --project=bench -t 1 $R/guard.jl ComplexF32 trsm
stamp load
for i in 1 2 3 4 5 6 7; do
    $J --startup-file=no --project=bench -e 't = time_ns(); using InnerBLAS; println("load_seconds ", (time_ns() - t) / 1e9)'
done
stamp done
