#!/bin/sh
set -eu
# Run from the repository root. JULIA may name an absolute Julia 1.13 executable.
JULIA=${JULIA:-julia}
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
out=doc/measurements/gemm_row_blocks_m1_20261010
"$JULIA" --project=bench doc/measurements/gemm_row_blocks_20261010/blocks.jl > "$out/blocks.txt" 2> "$out/blocks.stderr"
"$JULIA" --project=bench "$out/paired.jl" > "$out/paired.tsv" 2> "$out/paired.stderr"
"$JULIA" --startup-file=no --project=. -e 'using Pkg; Pkg.test(test_args=["blocks of steps from the rows of A", "gemm profiles", "gemm!: quick paths and errors"], julia_args=["--check-bounds=yes"])' > "$out/tests.log" 2>&1
python3 "$out/analyze.py" > "$out/summary.txt"
