# Right-side TRSM packing, Xeon W-2145

For an order of `A` above `kc`, the `BySize` algorithm of `trsm!` packs a
right solve only for `B` of at least 32 rows and
`TRSM_RIGHT_ORDER_ELEMENTS(T)` elements: 1 MiB of a real type and 16384
elements of a complex type (src/level3/trsm/packed.jl). Smaller `B` takes the
unpacked tiles unless a `TrsmThreshold` selects packing; a power-of-two column
stride still packs by the stride thresholds of `TRSM_THRESHOLDS`. Both
algorithms give the bits of `Reference`, so the rule changes the speed only.

## Method

Each script times the packed and the unpacked component of the same `BySize`
algorithm for lower nonunit right solves, α = 0.75, with a diagonal of
`2k + 2`. A call restores `B` from a copy before the solve. Each case checks
both algorithms bitwise against `Reference` (`narrow.jl`) or against each
other (`large.jl`, `profile.jl`) and for zero allocation, then takes four
alternating pairs of 25-ms Chairmarks samples; the tables use the ratio of
the median packed to the median unpacked sample medians. Values above one
favor the unpacked tiles.

- `narrow.jl` (`narrow.toml`): the default algorithm, four BLAS types,
  orders `k` 300, 600 and 1200, rows `m` 1, 2, 4, 8, 16, 32, 64 and 128,
  `N`, `T` and `C`, and `B` dense or a view of a parent with 1024 rows.
  StableRNG seed 934.
- `large.jl` (`large.toml`): the default algorithm, orders 300, 600, 1200
  and 2400, rows 64 to 1024, dense `B`. StableRNG seed 935.
- `profile.jl` (`profile.toml`): the `:avx512` profile
  (`gemm_profile(T, :avx512).trsm`), orders 300, 600 and 1200, rows 16 to
  512, `N` and `T`, dense `B`. StableRNG seed 936.

Each process ran pinned to core 2 with one thread, a package image of one
partition (`JULIA_IMAGE_THREADS=1`), turbo off and the performance governor,
Julia 1.13.0, automatic bounds checks. Package compilation and tests of
other work ran on other cores during parts of the runs; the paired
alternation within each case limits, but does not remove, their effect.
From the root of the repository:

```sh
export JULIA_LOAD_PATH="@:$PWD/bench:@stdlib" JULIA_IMAGE_THREADS=1
D=doc/measurements/trsm_right_packing_skylake-avx512_20261014
taskset -c 2 julia --project=. $D/narrow.jl narrow.toml
taskset -c 2 julia --project=. $D/large.jl large.toml
taskset -c 2 julia --project=. $D/profile.jl profile.toml
```

## Default algorithm

Ranges of packed/unpacked over orders and flags, by rows of `B`:

| Type | B | m=1 | m=4 | m=16 | m=32 | m=64 | m=128 | m=256 | m=512 | m=1024 |
|---|---|---|---|---|---|---|---|---|---|---|
| Float32 | dense | 1.30–2.06 | 1.30–2.08 | 1.29–1.91 | 1.30–1.84 | 0.99–1.37 | 0.47–1.35 | 0.31–1.29 | 0.25–1.31 | 0.23–0.88 |
| Float32 | ld 1024 | 0.54–0.82 | 0.45–0.84 | 0.46–0.88 | 0.48–0.99 | 0.46–0.92 | 0.39–0.84 |  |  |  |
| Float64 | dense | 1.23–2.07 | 1.23–2.06 | 1.27–2.10 | 1.14–1.52 | 0.39–1.25 | 0.27–1.20 | 0.23–1.17 | 0.21–0.76 | 0.15–0.72 |
| Float64 | ld 1024 | 0.69–0.93 | 0.70–0.94 | 0.73–1.00 | 0.53–0.81 | 0.45–0.84 | 0.36–0.88 |  |  |  |
| ComplexF32 | dense | 0.97–1.11 | 0.97–1.13 | 1.01–1.24 | 0.85–1.06 | 0.53–1.02 | 0.42–0.97 | 0.33–0.94 | 0.27–0.73 | 0.20–0.69 |
| ComplexF32 | ld 1024 | 0.55–0.79 | 0.55–0.78 | 0.61–0.80 | 0.52–0.75 | 0.46–0.74 | 0.41–0.76 |  |  |  |
| ComplexF64 | dense | 1.03–1.36 | 1.06–1.43 | 0.91–1.23 | 0.72–1.03 | 0.24–0.97 | 0.21–0.90 | 0.17–0.72 | 0.14–0.56 | 0.10–0.61 |
| ComplexF64 | ld 1024 | 0.47–0.74 | 0.51–0.74 | 0.36–0.60 | 0.29–0.62 | 0.19–0.71 | 0.20–0.64 |  |  |  |

With a dense `B`, the gain from packing grows with both the rows and the
order. Of the rules tried, the number of elements of `B`, `m k`, with at
least 32 rows separates the cases best; the work `m k²` with 32 rows does
not (geometric means of 1.012 to 1.058 and maxima of 1.48 to 2.67 of the
faster time over thresholds of 2·10⁷ to 2·10⁸). Real types gain from about
1 MiB of `B`, and complex types, with four times the operations per element,
from about 16384 elements. Below 32 rows no dense case gains by more than 9%.
A leading dimension of 1024 elements, a power of two, favors packing at
every row count; the stride thresholds of the defaults select packing for
these cases.

Over the 528 dense cases, the time of the selected algorithm divided by the
faster of the two has a geometric mean of 1.004 and a maximum of 1.18 with
the rule (Float64, 128 × 600, `T` and `C`, which do not pack), against 1.131
and 2.10 when every order above `kc` packs. Real thresholds of 512 KiB or
2 MiB give maxima of 1.37 and 2.54, and a complex threshold of 32768
elements a maximum of 1.35.

## AVX-512 profile

With the `:avx512` profile (144 cases), packing gains later than with the
default tiles: from 512 × 600 for Float32 (0.73–0.84), and for `T` from
128 × 600 for Float64 and ComplexF32 and 64 × 600 for ComplexF64, where `N`
is near parity (1.03–1.08). The rule, which is shared by all
algorithms, puts the selected algorithm within a geometric mean of 1.022 and
a maximum of 1.67 of the faster one (ComplexF32, 32 × 1200, `N`), against
1.160 and 2.10 when every order above `kc` packs. A profile-specific rule
would need its own thresholds; a caller can supply them as a
`TrsmThreshold`.
