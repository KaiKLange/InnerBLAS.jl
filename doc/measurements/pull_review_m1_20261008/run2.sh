#!/bin/sh
# Second chain of the review, after run.sh: compile.jl in two alternating
# rounds per source, then focus.jl. Usage, from the repository root:
#   JULIA=julia sh doc/measurements/pull_review_m1_20261008/run2.sh <eff4a3d snapshot> <fbe67a8 snapshot>
set -u
D=doc/measurements/pull_review_m1_20261008
J=${JULIA:-julia}
stamp() { echo "== $1 $(date +%T) $(sysctl -n vm.swapusage)"; }
rm -f $D/compile.csv
for r in 1 2; do
    stamp "compile-before round $r"
    $J --startup-file=no --project=bench -t 1 $D/compile.jl "$1" eff4a3d
    stamp "compile-after round $r"
    $J --startup-file=no --project=bench -t 1 $D/compile.jl "$2" fbe67a8
done
stamp focus
$J --startup-file=no --project=bench -t 1 $D/focus.jl "$1" "$2"
echo "EXIT=$?"
stamp done
