# syrk! and herk! with the packed driver, Skylake-AVX512

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Machine: Xeon W-2145 (AVX-512, 8 cores, private 1 MiB L2), one thread,
pinned with `taskset -c 2`, OpenBLAS at one thread. `compare.jl` times
`syrk!` (lower triangle, α = 1, β = 0.5) with the default algorithm and a
workspace, `gemm!` on the same operands with `B = A` without and with a
workspace (unpacked and packed drivers), and OpenBLAS `syrk!`;
`compare.txt` holds its output. Times are the best of several calls.

- Float64: 0.85 to 1.44 times the time of OpenBLAS, 1.44 at
  `n = k = 1024`; 0.53 to 0.67 of the time of the packed `gemm!`.
- ComplexF64: 1.4 to 2.2 times the time of OpenBLAS, about half the time
  of the packed `gemm!`, whose own distance from OpenBLAS comes from the
  32-byte complex default tile.
- Against the unpacked version (`../syrk_first_skylake-avx512_20261005`),
  Float64 at `n = k = 1024` went from 97.7 ms to 18.1 ms, and at
  `n = k = 64` from 0.017 ms to 0.008 ms.
