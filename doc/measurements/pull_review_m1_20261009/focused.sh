#!/bin/sh
# Use the source snapshots and depot already built by run.sh.
set -eu
OUT="$(pwd)/doc/measurements/pull_review_m1_20261009"
TMP="$1"
JULIA=${JULIA:-julia}
export JULIA_DEPOT_PATH="$TMP/depot:$HOME/.julia"
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
for pair in before:1 after:1 after:2 before:2; do
    revision=${pair%:*}
    pass=${pair#*:}
    echo "Starting focused $revision pass $pass"
    "$JULIA" --startup-file=no --project="$TMP/$revision/bench" \
        "$OUT/focused.jl" "$revision" "$pass" "$OUT/focused_${revision}_${pass}.tsv"
done
