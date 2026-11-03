# Reusing outer operands in triple products on M1

Persistent packing is a plausible explicit option for repeated triple products,
but these measurements do not justify replacing Fast's ordinary selection.
On this grid the two-sided prototype usually saves a few percent for larger
matrices. Small complex cases benefit more; small Float64 cases remain faster
with Fast. Caching only the right operand captures some of the benefit and
already uses a public API. At ComplexF64 (256,128), two-sided storage is
1,065,149 bytes, about 1 MiB, in addition to per-call scratch and intermediates.

## Implementation and scope

`bench/triple_reuse.jl` compares `Vᵀ*A*U` and `Vᴴ*A*U` with eight changing dense
A matrices and fixed, distinct V and U. Both outer matrices are m by n; A is
m by m and the full output is n by n. The association is always right-first.
Variants are public `gemm3!` with the default packed algorithm, the same
composition with persistent `PackedB` for U, a dense two-sided prototype,
and public `gemm3!` with Fast.

The left prototype packs V's transpose or adjoint into existing left
micro-panels and calls the existing macro-kernel with packed blocks of the
changing intermediate. It introduces no arithmetic schedule. It is benchmark
code, not a public PackedA or prepared-triple-product API. Unlike the ordinary
variants, its second multiply has no public validation, so its speedup includes
that saved entry cost. This particularly limits conclusions for small cases.
It handles only the dense fixtures, alpha=1 and beta=0. No claims are made for
triangle-only congruences, other scalar values, precision policies, strided
layouts, derivatives, concurrent callers or other machines. Equal U and V is
not separately measured. The two packed layouts are distinct even in that case.

## Method and validation

Run each batch in a separate process:

```sh
JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 caffeinate -i julia +1.13 -t1 --startup-file=no --compiled-modules=existing --project=bench bench/triple_reuse.jl Float64 T
# Replace the final arguments with ComplexF64 C or ComplexF64 T.
```

Apple M1, Julia 1.13.0, one caller, AC power, low-power mode off. Base commit
ad86d85 with the benchmark script added. The metadata records source hashes,
settings and full before/after calibration. Inputs use Xoshiro seed 73 and
one BLAS thread for independent references. All variants are warmed before
calibration. Three shuffled passes time nine traversals of eight A matrices,
retaining the fastest traversal per pass and dividing by eight. The table
reports the median of those three per-product times, in microseconds. Setup
columns time packing into already allocated buffers; allocation is excluded.
Persistent bytes include alignment slack for both operands. The older
right-only pilot CSV rows report only the right operand's persistent bytes.

Every fixture is checked against independent LinearAlgebra products with
rtol=100*m*eps(real(T)); cached variants must additionally equal the ordinary
packed result bit for bit. Every variant has a zero warmed-allocation assertion.
All five executed batches passed these checks; these are benchmark validation
checks, not production API coverage or a full package test run.

The right-only Float64 pilot passed calibration at 1.44% drift. The final
Float64 batch passed at 1.20%, ComplexF64 C at 1.40%, and the ComplexF64 T
repeat at 2.02%. The first ComplexF64 T batch failed the 5% gate at 6.29% and
is retained as disturbed data, excluded from the table. Source stayed unchanged
within each batch. Passing calibration does not remove per-case noise: some
individual passes vary substantially, and differences of 1–3% need repeats.

## Results

| Type / left flag | m, n | Packed μs | Cached right μs | Cached both μs | Fast μs | Both packing μs | Persistent bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| ComplexF64-C | 32, 16 | 6.745 | 6.312 | 6.021 | 6.786 | 0.499 | 17534 |
| ComplexF64-C | 128, 32 | 142.526 | 139.984 | 138.266 | 142.521 | 3.082 | 139390 |
| ComplexF64-C | 256, 64 | 1012.609 | 985.469 | 991.807 | 1007.958 | 15.375 | 532606 |
| ComplexF64-C | 256, 128 | 2346.203 | 2335.297 | 2318.625 | 2370.573 | 28.834 | 1065149 |
| ComplexF64-T | 32, 16 | 6.885 | 6.339 | 6.036 | 7.078 | 0.499 | 17534 |
| ComplexF64-T | 128, 32 | 142.760 | 140.057 | 138.365 | 142.979 | 3.124 | 139390 |
| ComplexF64-T | 256, 64 | 995.922 | 998.000 | 992.693 | 1016.542 | 15.458 | 532606 |
| ComplexF64-T | 256, 128 | 2381.766 | 2331.453 | 2327.958 | 2376.979 | 29.000 | 1065149 |
| Float64-T | 32, 16 | 2.469 | 2.193 | 1.974 | 1.609 | 0.291 | 8830 |
| Float64-T | 128, 32 | 39.276 | 38.031 | 37.734 | 32.755 | 1.458 | 69758 |
| Float64-T | 256, 64 | 257.719 | 271.698 | 249.542 | 257.401 | 7.416 | 266366 |
| Float64-T | 256, 128 | 611.167 | 586.927 | 577.688 | 592.365 | 14.020 | 532606 |

Packing into existing storage costs roughly 0.3–29 μs here. Using setup time
and the difference of the median steady-state times suggests amortization in
one or a few products where the candidate wins. That is an optimistic estimate,
not a measured end-to-end break-even: allocation and public prepared-API checks
are absent, and the fastest existing alternative must be the comparison. Where
Fast is faster, reuse alone has no break-even against it on this evidence.

The CSV preserves all passes and the disturbed batch. The metadata JSON contains
the calibration and environment records. No production kernel or default changed.
