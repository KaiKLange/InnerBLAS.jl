#!/bin/sh
# Repeat the whole first pass after the original run has finished.
# The original pass is retained: its OpenBLAS controls showed large drift.
set -eu
OUT="$(pwd)/doc/measurements/pull_review_m1_20261010"
TMP="$1"
JULIA=${JULIA:-julia}
export JULIA_DEPOT_PATH="$TMP/depot:$HOME/.julia"
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
for label in preblocks before after; do
    echo "Starting $label pass 3"
    "$JULIA" --startup-file=no --project="$TMP/$label/bench" \
        "$OUT/benchmark.jl" "$label" 3 "$OUT/${label}_3.tsv"
done
