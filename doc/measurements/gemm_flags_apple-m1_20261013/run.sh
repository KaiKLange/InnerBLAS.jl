#!/bin/sh
# Run from the repository root. JULIA may name a specific Julia executable.
set -eu
for dtype in Float64 ComplexF64; do
    for mode in character wrapper cached_tuned; do
        JULIA_NUM_THREADS=1 JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 \
            "${JULIA:-julia}" --startup-file=no --compiled-modules=existing \
            --project=bench doc/measurements/gemm_flags_apple-m1_20261013/probe.jl \
            "$dtype" "$mode"
    done
done
