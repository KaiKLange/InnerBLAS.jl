#!/bin/sh
# Run a tenth of the suite `level3_focus` as the record of December 22 ran
# it (16 callers on every logical CPU, not pinned, 20 rounds, `Float64`,
# one backend), RUNS times without and RUNS times with the busy period of
# the rounds, in alternating order. Run from the repository root on a quiet
# machine with the bench environment precompiled:
#     sh bench/results/2026-12-24_xeon_caller_remedies/busy_record.sh OUT [RUNS] [BACKEND] [SHARD]
# OUT receives the records and the logs. The shard 6/10 holds 11 of the 47
# cases of the suite that are held in L1, among them the eight `trmm!` cases
# of order 32.
set -eu
out=$(mkdir -p "$1" && cd "$1" && pwd)
runs=${2:-4}
backend=${3:-innerblas-fast}
shard=${4:-6/10}
mkdir -p "$out/logs"
run=1
while [ "$run" -le "$runs" ]; do
    if [ $((run % 2)) -eq 1 ]; then order="0 0.03"; else order="0.03 0"; fi
    for busy in $order; do
        log=$out/logs/${backend}_busy${busy}_run$run.log
        { echo "# $(date -Is) $(uptime)"
          echo "# other work: $(ps -eo pcpu,comm --sort=-pcpu | awk 'NR > 1 && $1 > 20' | tr '\n' ';')"
        } > "$log"
        OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL OMP_NUM_THREADS=1 \
        BLIS_NUM_THREADS=1 JULIA_PKG_OFFLINE=true JULIA_IMAGE_THREADS=1 \
            julia --startup-file=no --compiled-modules=existing --project=bench -t 16 \
            bench/run.jl level3_focus "$backend" 16 --pass=1 --position=1 \
            --eltypes=Float64 --rounds=20 "--case-shard=$shard" "--busy-seconds=$busy" \
            "--out=$out" >> "$log" 2>&1 || echo "# exit $?" >> "$log"
        echo "# end $(date -Is)" >> "$log"
    done
    run=$((run + 1))
done
gzip -f "$out"/*.toml
