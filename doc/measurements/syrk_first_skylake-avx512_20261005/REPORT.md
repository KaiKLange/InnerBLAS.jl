# syrk! and herk! on the unpacked tiles, Skylake-AVX512

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


Machine: Xeon W-2145 (AVX-512, 8 cores, private 1 MiB L2), one thread,
OpenBLAS at one thread. `compare.jl` times `syrk!` (lower triangle, α = 1,
β = 0.5) with the default algorithm, `gemm!` on the same operands with
`B = A` without and with a workspace (unpacked and packed drivers), and
OpenBLAS `syrk!`; `compare.txt` holds its output. Times are the best of
several calls.

- `syrk!` has no packed driver. For `n = k = 1024` it takes 0.52 to 0.67 of
  the time of the unpacked `gemm!`, near the half that the triangle allows,
  but 3.7 to 7.8 times the time of OpenBLAS, and about 3 times that of the
  packed `gemm!` in Float64.
- At `n = 64` in Float64 with `op(A) = A`, `syrk!` takes 1.56 times the time
  of `gemm!` on the whole matrix: the diagonal blocks of 6 × 6 elements are
  computed one element at a time.

Implementation plan, section 3.11, states the remedies: tiles with a store
masked per column on the diagonal blocks, and a packed driver.
