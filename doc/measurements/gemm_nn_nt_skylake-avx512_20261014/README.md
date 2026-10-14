# GEMM NN and NT layouts, Xeon W-2145

This GEMM-7 comparison repeats the M1
[two-row candidates](../gemm_nn_nt_apple-m1_20261013/CANDIDATES.md) and the
[NN/NT probe](../gemm_nn_nt_apple-m1_20261013/README.md) on x86. The
scripts are copies of the M1 scripts and write their records beside
themselves. `candidates.jl` overrides the real NN complete-row accumulation
of `Unpacked{64 ÷ sizeof(T),2,3,KU}` in its own process with row-first
scheduling (`rowfirst`) or advancing B-column pointers (`advancing`);
production files are unchanged.

## Method

Validation, with bounds checks forced on, checks 48,840 cases per variant
bitwise against `Reference` (StableRNG seed 922). Six fresh processes then
run baseline, row-first, advancing, advancing, row-first and baseline; each
times NN and NT products of identical logical operands, Float32 and Float64,
KU = 1 and 2, orders 64 and 96, B with one padding element per column
(StableRNG seed 923), in six alternating NN/NT pairs of 80-ms Chairmarks
trials. A ratio divides the mean of the two candidate process medians by the
mean of the two baseline process medians; NT is an unchanged control.

Each process ran pinned to core 2 with one thread, `JULIA_IMAGE_THREADS=1`,
turbo off and the performance governor, Julia 1.13.0. Package compilation
and tests of other work ran on other cores; one-minute load averages were
2.0 to 3.0. From the root of the repository:

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
script=doc/measurements/gemm_nn_nt_skylake-avx512_20261014/candidates.jl
for v in baseline rowfirst advancing; do
  taskset -c 2 julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=yes $script $v validate $v-check
done
for p in "baseline b1" "rowfirst r1" "advancing a1" "advancing a2" "rowfirst r2" "baseline b2"; do
  set -- $p
  taskset -c 2 julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto $script $1 time $2
done
```

## Two-row candidates

All variants pass validation, and every timed case passes its bitwise and
warm-allocation checks. Values below one favor the candidate; the baseline
column divides the baseline NN time by its NT time.

| Type | KU | Order | Baseline NN/NT | Row-first NN | Advancing NN | Row-first NT control | Advancing NT control |
|---|---:|---:|---:|---:|---:|---:|---:|
| Float32 | 1 | 64 | 0.830 | 1.049 | 1.259 | 1.000 | 0.923 |
| Float32 | 1 | 96 | 0.872 | 1.013 | 1.147 | 0.996 | 0.911 |
| Float32 | 2 | 64 | 0.956 | 1.012 | 1.019 | 0.991 | 0.988 |
| Float32 | 2 | 96 | 0.982 | 1.009 | 0.993 | 0.981 | 0.981 |
| Float64 | 1 | 64 | 0.944 | 1.025 | 1.001 | 1.105 | 0.968 |
| Float64 | 1 | 96 | 0.966 | 1.021 | 1.008 | 1.132 | 1.018 |
| Float64 | 2 | 64 | 0.960 | 1.016 | 1.024 | 1.032 | 1.012 |
| Float64 | 2 | 96 | 0.958 | 1.022 | 1.026 | 1.045 | 1.004 |

On this x86 host the two-row NN products take 0.83 to 0.98 of the NT time,
unlike the M1, where NN costs more. Neither candidate is faster: row-first
takes 1.01 to 1.05 of the baseline NN time and advancing pointers 0.99 to
1.26, while the M1 favored row-first at KU = 1 and advancing pointers at
KU = 2. Some NT controls move by up to 13%, so differences below that size
are not attributed to the candidates. The candidates add 0.9 to 4.0% to the
compiler allocations of the first call. The schedules are target-specific,
and the production loop is kept.

## Default and two-row NN/NT products

`probe.jl` (`default.toml`, `two-row.toml`) times complete unpacked
products `C = A B` with B in NN and transposed (NT) storage, orders 8 to 128,
B with zero or one padding element per column, StableRNG seed 917, six
alternating NN/NT pairs of 25-ms trials; a case gives the median of its six
NN/NT ratios. The default is the unpacked tile of the default algorithm, one
64-byte vector by six columns; two-row is `Unpacked{W,2,3,2}`.

| Tile | Type | Padding | Minimum | Median | Maximum |
|---|---|---:|---:|---:|---:|
| default | Float32 | 0 | 0.811 | 1.293 | 1.384 |
| default | Float32 | 1 | 1.061 | 1.325 | 1.370 |
| default | Float64 | 0 | 0.771 | 1.220 | 1.370 |
| default | Float64 | 1 | 1.067 | 1.300 | 1.364 |
| two-row | Float32 | 0 | 0.809 | 0.989 | 1.016 |
| two-row | Float32 | 1 | 0.928 | 0.988 | 1.063 |
| two-row | Float64 | 0 | 0.749 | 0.959 | 0.995 |
| two-row | Float64 | 1 | 0.832 | 0.962 | 1.015 |

With the default tile, NN takes 1.10 to 1.38 times the NT time from
order 17 to 96 on this host, against 8–15% on the M1; at order 128 without
padding NN is faster. The two-row tile has no NN cost.

`pointers.jl` (`pointers.toml`, `native-*.s`) replaces the B column addresses
of the NN tile loop by precomputed pointers indexed by the step (`indexed`)
or advanced after each step (`advancing`), StableRNG seed 918. At depths 31,
64 and 127 they take 0.99 to 1.07 of the baseline time for both tiles. The
saved default Float64 loop has, per step, one vector load of A and six FMAs
with embedded broadcasts of B, without spills. The default-tile NN cost on
this host therefore does not come from the B addressing of the tile loop;
its cause is not isolated.

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
D=doc/measurements/gemm_nn_nt_skylake-avx512_20261014
taskset -c 2 julia --startup-file=no --project=bench --check-bounds=auto $D/probe.jl default two-row
taskset -c 2 julia --startup-file=no --project=bench --check-bounds=auto $D/pointers.jl
```
