# Real right-side TRSM tiles with AVX2 and AVX-512 code, Xeon W-2145

The real `:avx2` and `:neon` profiles solve the right side of `trsm!` with
their GEMM tile, one 64-byte vector by six columns (`Unpacked{W,1,6,1}`); the
portable default uses two vectors by three columns (`TRSM_RIGHT_TILES`,
`Unpacked{W,2,3,1}`). This record compares the two tiles with AVX2 code, the
target of the `:avx2` profile, and with AVX-512 code. The
[M1 tile sweep](../tuning_calibration_apple-m1_20261014/README.md) covers NEON.

## Method

`probe.jl` times both tiles on the same inputs for Float32 and Float64,
`B` of 7×7, 32×32, 64×64, 129×65, 64×192, 256×256 and 16×512, lower and upper
triangles, `N`, `T` and `C`, α = 0.75 and a diagonal of `2n + 2`, StableRNG
seed 952. Each case checks both tiles bitwise against `Reference` and for
zero allocation, then takes seven rounds in alternating order of the minimum
of a 4-ms Chairmarks sample of 8 evaluations; a line holds the case and the
median over rounds of the 1x6 and of the 2x3 time in seconds.

`avx2.tsv` comes from a package image compiled with `-C haswell` in a
separate clone and depot, so that the loaded image holds AVX2 code;
`avx512.tsv` from the native (`skylake-avx512`) image. Both ran pinned to core
2 with one thread, `JULIA_IMAGE_THREADS=1`, turbo off and the performance
governor, Julia 1.13.0. From the root of a clone, for the AVX2 run with a
depot that holds no image of this clone:

```sh
export JULIA_LOAD_PATH="@:$PWD/bench:@stdlib" JULIA_IMAGE_THREADS=1
taskset -c 2 julia -C haswell --project=. doc/measurements/trsm_right_tile_skylake-avx512_20261014/probe.jl > avx2.tsv
taskset -c 2 julia --project=. doc/measurements/trsm_right_tile_skylake-avx512_20261014/probe.jl > avx512.tsv
```

## Results

Ratios of the 1x6 to the 2x3 time, ranges over triangles and flags; values
below one favor 1x6.

| Code | Type | 7×7 | 32×32 | 64×64 | 129×65 | 64×192 | 256×256 | 16×512 | Geometric mean |
|---|---|---|---|---|---|---|---|---|---:|
| AVX2 | Float32 | 0.52–0.53 | 0.94–0.96 | 0.82–0.83 | 0.58–0.59 | 0.77–0.83 | 0.80–0.88 | 0.13–0.19 | 0.599 |
| AVX2 | Float64 | 0.58–0.61 | 0.83–0.85 | 0.74–0.75 | 0.68–0.70 | 0.72–0.77 | 0.73–0.78 | 0.73–0.89 | 0.734 |
| AVX-512 | Float32 | 0.65–0.83 | 1.25–1.36 | 1.20–1.21 | 1.00–1.02 | 1.11–1.25 | 1.13–1.27 | 0.47–0.67 | 1.001 |
| AVX-512 | Float64 | 0.75–0.86 | 1.38–1.41 | 1.25–1.29 | 1.17–1.20 | 1.24–1.29 | 1.10–1.24 | 1.18–1.40 | 1.178 |

With AVX2 code, 1x6 is faster in all 84 cases, as on the M1 for real NEON
right solves, which supports the right tile of the `:avx2` profile. With
AVX-512 code, 2x3 is faster for most shapes of more than one row block. The
`:avx512` profile uses its own GEMM tile on the right, which this record does
not time.
