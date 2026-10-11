#!/bin/sh
# Run from the repository root. Dependencies must already be instantiated.
# Usage: JULIA=/absolute/path/to/julia sh doc/measurements/pull_review_m1_20261009/run.sh TEMP_DIRECTORY
set -eu
ROOT=$(pwd)
OUT="$ROOT/doc/measurements/pull_review_m1_20261009"
TMP="$1"
JULIA=${JULIA:-julia}
mkdir -p "$TMP/before" "$TMP/after" "$TMP/depot"
git archive fbe67a8 src Project.toml bench | tar -x -C "$TMP/before"
git archive 203d1c7 src Project.toml bench | tar -x -C "$TMP/after"
export JULIA_DEPOT_PATH="$TMP/depot:$HOME/.julia"
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
for revision in before after; do
    "$JULIA" --startup-file=no --project="$TMP/$revision/bench" -e 'using InnerBLAS, Chairmarks'
done
for pair in before:1 after:1 after:2 before:2; do
    revision=${pair%:*}
    pass=${pair#*:}
    echo "Starting $revision pass $pass"
    "$JULIA" --startup-file=no --project="$TMP/$revision/bench" \
        "$OUT/benchmark.jl" "$revision" "$pass" "$OUT/${revision}_${pass}.tsv"
done
