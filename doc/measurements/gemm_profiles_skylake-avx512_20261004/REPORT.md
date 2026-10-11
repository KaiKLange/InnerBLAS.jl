# Profiles of gemm!, Xeon W-2145

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Date: 2026-10-04. Source: the commit that adds this directory and
`src/tuning.jl`. Julia 1.13.0 on an Intel Xeon W-2145 (Skylake-SP, two
AVX-512 FMA units), pinned to core 6 with `taskset` on an otherwise idle
machine. AVX2 code is compiled in the process with `-C haswell
--compiled-modules=no`.

`profile_compare.jl` compares the profiles of `gemm!` with the
machine-independent default (plan, section 3.10), and records the choice of
`measure_gemm_profile` with AVX-512 and with AVX2 code. The commands, from the
repository root, were:

```sh
D=doc/measurements/gemm_profiles_skylake-avx512_20261004
taskset -c 6 julia --project=bench $D/profile_compare.jl choose > $D/choose.txt
taskset -c 6 julia -C haswell --compiled-modules=no --project=bench \
    $D/profile_compare.jl choose > $D/choose_haswell.txt
taskset -c 6 julia --project=bench $D/profile_compare.jl compare > $D/compare.txt
```

## The measured choice

`measure_gemm_profile` times every tile of `GEMM_TILES` alone and chooses the
least time per multiply-add (`choose.txt`, `choose_haswell.txt`):

| type | AVX-512 code | AVX2 code |
|---|---|---|
| Float64 | 32 × 6, 18.5 ps (budget 8 × 6: 25.0 ps) | 8 × 6, 37.6 ps (32 × 6: 99.7 ps) |
| Float32 | 64 × 6, 9.0 ps | 16 × 6, 18.2 ps |
| ComplexF64 | 16 × 6, 75.4 ps (budget 4 × 6: 170 ps) | 4 × 6 |
| ComplexF32 | 16 × 12, 37.4 ps, and 32 × 6 at 37.9 ps | 8 × 6 |

With AVX-512 code it chooses the tiles of the `:avx512` entries, and with
AVX2 code those of the `:avx2` entries, on the same machine: the choice
follows the code that runs, which a test of the host's instruction set would
not see. Where two tiles are within about 2%, as for ComplexF32, either can
be chosen; the bits are the same. The measurement took 0.7 to 1.4 s on its
first call, most of it compiling the tiles, and 6 to 11 ms after.

## Tuned against default

`compare.txt`: `C = A*B + 0.5*C` on square matrices, for the default
`Unpacked`, `Packed` with the default tile, and the unpacked and packed
algorithms of `gemm_profile(T, :avx512)`; both packed algorithms with
`kc = PROFILE_KC` and the `mc` and `nc` of the profiles. GF/s at 2 flops per
real and 8 per complex multiply-add:

| type | n | default | default tile packed | profile unpacked | profile packed |
|---|---|---|---|---|---|
| Float64 | 16 | 20.4 | 17.3 | 30.5 | 17.9 |
| Float64 | 64 | 38.8 | 45.1 | 83.9 | 68.1 |
| Float64 | 256 | 45.0 | 59.8 | 81.1 | 83.6 |
| Float64 | 1024 | 21.2 | 64.6 | 30.4 | 89.2 |
| Float32 | 16 | 34.5 | 24.6 | 36.4 | 19.7 |
| Float32 | 64 | 85.2 | 81.2 | 178 | 116 |
| Float32 | 256 | 103 | 124 | 185 | 175 |
| Float32 | 1024 | 47.3 | 137 | 66.6 | 188 |
| ComplexF64 | 16 | 22.0 | 20.3 | 50.8 | 40.6 |
| ComplexF64 | 64 | 31.6 | 37.4 | 81.5 | 79.2 |
| ComplexF64 | 256 | 20.8 | 41.3 | 49.7 | 91.5 |
| ComplexF64 | 1024 | 6.28 | 42.3 | 15.5 | 91.9 |
| ComplexF32 | 16 | 42.2 | 35.7 | 76.9 | 40.5 |
| ComplexF32 | 64 | 59.5 | 74.4 | 164 | 147 |
| ComplexF32 | 256 | 56.3 | 86.1 | 144 | 184 |
| ComplexF32 | 1024 | 24.6 | 89.3 | 55.1 | 192 |

- **The tile.** The unpacked algorithm of the profile is 1.8 to 2.8 times as
  fast as the default from `n = 64` to 256 (2.4 to 2.8 for the complex
  types), and 1.05 to 2.3 times at `n = 16`. Packed, the profile's tile is
  1.4 times as fast as the default tile at `n = 1024` for real types and 2.2
  times for complex ones.
- **Packing.** At `n = 1024` the default, unpacked, reaches 6 to 47 GF/s; the
  packed profile 89 to 192 GF/s, 0.76 to 0.81 of the FMA peak (118 GF/s
  for Float64, 236 for Float32). Below `n = 64` packing costs more than it
  gains. Which algorithm a call should take by size is the threshold that
  the plan proposes with the sweep of section 3.10.
- **First calls.** The first call of `gemm!` with an algorithm of a profile
  compiles it: 0.8 to 1.9 s for the packed and 1.5 to 3.1 s for the unpacked
  algorithm, against 10 to 33 µs for the second call at `n = 64`. The
  default algorithms are in the package image and do not compile.
