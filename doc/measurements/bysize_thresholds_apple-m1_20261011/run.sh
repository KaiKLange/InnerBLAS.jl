#!/bin/sh
# Run from the repository root with Julia 1.13 on mains power, Low Power Mode off.
set -eu
JULIA=${JULIA:-julia}
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
D=doc/measurements/bysize_thresholds_apple-m1_20261011
for kernel in gemm syrk; do
    for dataset in sample validate; do
        "$JULIA" --startup-file=no --project=bench "$D/sweep.jl" "$kernel" "$dataset" \
            > "$D/${kernel}_${dataset}.tsv" 2> "$D/${kernel}_${dataset}.stderr"
    done
done
for kernel in gemm syrk; do
    "$JULIA" --startup-file=no --project=. "$D/search.jl" \
        "$D/${kernel}_sample.tsv" "$D/${kernel}_validate.tsv" "$D/baseline.tsv" \
        > "$D/${kernel}_search.tsv" 2> "$D/${kernel}_search.stderr"
done
python3 "$D/summarize.py" > "$D/summary.txt"
"$JULIA" --startup-file=no --project=bench "$D/probe.jl" \
    > "$D/probe.tsv" 2> "$D/probe.stderr"
python3 "$D/refine.py" > "$D/refine.log"
for kernel in gemm syrk; do
    "$JULIA" --startup-file=no --project=. "$D/search.jl" \
        "$D/${kernel}_sample_refined.tsv" "$D/${kernel}_validate_refined.tsv" \
        "$D/baseline.tsv" finite \
        > "$D/${kernel}_refined_search.tsv" 2> "$D/${kernel}_refined_search.stderr"
done
python3 "$D/summarize.py" refined > "$D/summary_refined.txt"
