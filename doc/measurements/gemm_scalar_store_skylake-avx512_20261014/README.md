# Complex scalar stores, Xeon W-2145

This GEMM-6 comparison repeats the
[M1 confirmation](../gemm_scalar_store_apple-m1_20261013/CONFIRMATION.md) on
x86: vector indexing, the production complex scalar stores (`store_rows!` in
src/level3/gemm/tile.jl), against tuple indexing, installed as process-local
methods by `confirm.jl`, a copy of the M1 script. Production files are
unchanged.

## Method

The validation and timing protocol is that of the M1 record: 2,432 complete
TT products and 596 direct-store cases per variant with bounds checks forced
on, then five fresh processes, baseline, tuple, baseline, tuple and
baseline, each timing 24 TT cases of `Unpacked{32/sizeof(real(T)),2,3,2}`
with matched NN calls as unchanged controls, StableRNG seed 925. Each case
ratio divides each candidate process median by the mean of the adjacent
baseline process medians and averages the two. Values below one favor
tuple indexing.

Each process ran pinned to core 2 with one thread, `JULIA_IMAGE_THREADS=1`,
turbo off and the performance governor, Julia 1.13.0; `source_sha256` in
the records identifies the GEMM sources. Package
compilation and tests of other work ran on other cores during the runs;
one-minute load averages were 2.3 to 2.9. From the root of the repository:

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
script=doc/measurements/gemm_scalar_store_skylake-avx512_20261014/confirm.jl
for v in baseline tuple; do
  taskset -c 2 julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=yes $script $v validate $v-check
done
for p in "baseline b1" "tuple a1" "baseline b2" "tuple a2" "baseline b3"; do
  set -- $p
  taskset -c 2 julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto $script $1 time $2
done
```

## Results

Both variants pass validation and every timed case passes its bitwise and
warm-allocation checks.

| Type | TT minimum | TT median | TT maximum | NN control minimum | NN control median | NN control maximum |
|---|---:|---:|---:|---:|---:|---:|
| ComplexF32 | 0.922 | 1.003 | 1.012 | 0.952 | 0.990 | 1.010 |
| ComplexF64 | 0.985 | 0.999 | 1.018 | 0.913 | 0.984 | 1.010 |

Tuple indexing has median TT ratios of 1.003 and 0.999, within the spread
of the unchanged NN controls; the largest apparent gain (ComplexF32, 17
columns, depth 16, β = 0.5, 0.922) is one case. As on the M1, the evidence
does not support tuple stores, and vector indexing is kept.

The first TT call of each type in a process, which compiles the kernel,
allocates 141.4 MB (baseline) and 143.7 MB (tuple) for ComplexF32 and
792.5 MB and 790.1 MB for ComplexF64, in 9.1 to 11.1 s; tuple indexing gives
no first-call gain either.

### Per-case ratios

| Type | Columns | Depth | Beta | TT ratio | NN control ratio |
|---|---:|---:|---:|---:|---:|
| ComplexF32 | 7 | 8 | 0 | 1.012 | 0.990 |
| ComplexF32 | 7 | 8 | 0.5 | 1.011 | 1.010 |
| ComplexF32 | 7 | 16 | 0 | 1.005 | 0.991 |
| ComplexF32 | 7 | 16 | 0.5 | 0.984 | 1.006 |
| ComplexF32 | 17 | 8 | 0 | 1.012 | 0.952 |
| ComplexF32 | 17 | 8 | 0.5 | 0.987 | 1.003 |
| ComplexF32 | 17 | 16 | 0 | 0.993 | 0.987 |
| ComplexF32 | 17 | 16 | 0.5 | 0.922 | 0.995 |
| ComplexF32 | 31 | 8 | 0 | 0.990 | 0.966 |
| ComplexF32 | 31 | 8 | 0.5 | 1.006 | 0.979 |
| ComplexF32 | 31 | 16 | 0 | 1.002 | 0.998 |
| ComplexF32 | 31 | 16 | 0.5 | 1.009 | 0.985 |
| ComplexF64 | 7 | 8 | 0 | 1.007 | 0.953 |
| ComplexF64 | 7 | 8 | 0.5 | 0.985 | 0.913 |
| ComplexF64 | 7 | 16 | 0 | 0.992 | 0.985 |
| ComplexF64 | 7 | 16 | 0.5 | 0.986 | 0.974 |
| ComplexF64 | 17 | 8 | 0 | 1.017 | 0.953 |
| ComplexF64 | 17 | 8 | 0.5 | 1.018 | 0.987 |
| ComplexF64 | 17 | 16 | 0 | 1.004 | 0.982 |
| ComplexF64 | 17 | 16 | 0.5 | 0.992 | 0.992 |
| ComplexF64 | 31 | 8 | 0 | 1.003 | 0.954 |
| ComplexF64 | 31 | 8 | 0.5 | 0.995 | 1.010 |
| ComplexF64 | 31 | 16 | 0 | 1.001 | 0.997 |
| ComplexF64 | 31 | 16 | 0.5 | 0.998 | 0.992 |
