#!/bin/sh
# Run from the repository root with the benchmark dependencies installed.
set -eu
OUT="$(pwd)/doc/measurements/pull_review_m1_20261010"
TMP="$1"
JULIA=${JULIA:-julia}
export JULIA_DEPOT_PATH="$TMP/depot:$HOME/.julia"
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
mkdir -p "$TMP/depot"
for pair in preblocks:4382a43 before:203d1c7 after:e367781; do
    label=${pair%:*}
    revision=${pair#*:}
    mkdir -p "$TMP/$label"
    git archive "$revision" src Project.toml bench | tar -x -C "$TMP/$label"
    echo "Building $label ($revision)"
    "$JULIA" --startup-file=no --project="$TMP/$label/bench" -e 'using InnerBLAS, Chairmarks'
done
# Reverse both process order and case order on the second pass.
for pair in preblocks:1 before:1 after:1 after:2 before:2 preblocks:2; do
    label=${pair%:*}
    pass=${pair#*:}
    echo "Starting $label pass $pass"
    "$JULIA" --startup-file=no --project="$TMP/$label/bench" \
        "$OUT/benchmark.jl" "$label" "$pass" "$OUT/${label}_${pass}.tsv"
done
