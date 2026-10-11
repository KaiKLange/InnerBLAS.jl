## Bitwise checks

| kernel | type | algorithm | checks | failures |
|---|---|---|---:|---:|
| gemm | ComplexF32 | W4R2NR5KU3 | 16038 | 0 |
| gemm | ComplexF32 | W8R3NR4KU2 | 16038 | 0 |
| gemm | ComplexF32 | avx512 | 16038 | 0 |
| gemm | ComplexF32 | before | 16038 | 0 |
| gemm | ComplexF32 | blocks | 432 | 0 |
| gemm | ComplexF32 | blocks+ws | 432 | 0 |
| gemm | ComplexF32 | default | 16038 | 0 |
| gemm | ComplexF32 | default+ws | 16038 | 0 |
| gemm | ComplexF32 | neon | 16038 | 0 |
| gemm | ComplexF64 | W4R2NR5KU3 | 8262 | 0 |
| gemm | ComplexF64 | W4R3NR4KU2 | 8262 | 0 |
| gemm | ComplexF64 | avx512 | 8262 | 0 |
| gemm | ComplexF64 | before | 8262 | 0 |
| gemm | ComplexF64 | blocks | 432 | 0 |
| gemm | ComplexF64 | blocks+ws | 432 | 0 |
| gemm | ComplexF64 | default | 8262 | 0 |
| gemm | ComplexF64 | default+ws | 8262 | 0 |
| gemm | ComplexF64 | neon | 8262 | 0 |
| gemm | Float32 | W16R3NR4KU2 | 14040 | 0 |
| gemm | Float32 | W4R2NR5KU3 | 14040 | 0 |
| gemm | Float32 | avx512 | 14040 | 0 |
| gemm | Float32 | before | 14040 | 0 |
| gemm | Float32 | blocks | 192 | 0 |
| gemm | Float32 | blocks+ws | 192 | 0 |
| gemm | Float32 | default | 14040 | 0 |
| gemm | Float32 | default+ws | 14040 | 0 |
| gemm | Float32 | neon | 14040 | 0 |
| gemm | Float64 | W4R2NR5KU3 | 7128 | 0 |
| gemm | Float64 | W8R3NR4KU2 | 7128 | 0 |
| gemm | Float64 | avx512 | 7128 | 0 |
| gemm | Float64 | before | 7128 | 0 |
| gemm | Float64 | blocks | 192 | 0 |
| gemm | Float64 | blocks+ws | 192 | 0 |
| gemm | Float64 | default | 7128 | 0 |
| gemm | Float64 | default+ws | 7128 | 0 |
| gemm | Float64 | neon | 7128 | 0 |
| syrk | ComplexF32 | herk:W4R2NR5KU2 | 408 | 0 |
| syrk | ComplexF32 | herk:avx512 | 408 | 0 |
| syrk | ComplexF32 | herk:before | 408 | 0 |
| syrk | ComplexF32 | herk:blocks | 72 | 0 |
| syrk | ComplexF32 | herk:blocks+ws | 72 | 0 |
| syrk | ComplexF32 | herk:default | 408 | 0 |
| syrk | ComplexF32 | herk:default+ws | 408 | 0 |
| syrk | ComplexF32 | herk:neon | 408 | 0 |
| syrk | ComplexF32 | syrk:W4R2NR5KU2 | 408 | 0 |
| syrk | ComplexF32 | syrk:avx512 | 408 | 0 |
| syrk | ComplexF32 | syrk:before | 408 | 0 |
| syrk | ComplexF32 | syrk:blocks | 72 | 0 |
| syrk | ComplexF32 | syrk:blocks+ws | 72 | 0 |
| syrk | ComplexF32 | syrk:default | 408 | 0 |
| syrk | ComplexF32 | syrk:default+ws | 408 | 0 |
| syrk | ComplexF32 | syrk:neon | 408 | 0 |
| syrk | ComplexF64 | herk:W4R2NR5KU2 | 216 | 0 |
| syrk | ComplexF64 | herk:avx512 | 216 | 0 |
| syrk | ComplexF64 | herk:before | 216 | 0 |
| syrk | ComplexF64 | herk:blocks | 72 | 0 |
| syrk | ComplexF64 | herk:blocks+ws | 72 | 0 |
| syrk | ComplexF64 | herk:default | 216 | 0 |
| syrk | ComplexF64 | herk:default+ws | 216 | 0 |
| syrk | ComplexF64 | herk:neon | 216 | 0 |
| syrk | ComplexF64 | syrk:W4R2NR5KU2 | 216 | 0 |
| syrk | ComplexF64 | syrk:avx512 | 216 | 0 |
| syrk | ComplexF64 | syrk:before | 216 | 0 |
| syrk | ComplexF64 | syrk:blocks | 72 | 0 |
| syrk | ComplexF64 | syrk:blocks+ws | 72 | 0 |
| syrk | ComplexF64 | syrk:default | 216 | 0 |
| syrk | ComplexF64 | syrk:default+ws | 216 | 0 |
| syrk | ComplexF64 | syrk:neon | 216 | 0 |
| syrk | Float32 | syrk:W4R2NR5KU2 | 408 | 0 |
| syrk | Float32 | syrk:avx512 | 408 | 0 |
| syrk | Float32 | syrk:before | 408 | 0 |
| syrk | Float32 | syrk:blocks | 72 | 0 |
| syrk | Float32 | syrk:blocks+ws | 72 | 0 |
| syrk | Float32 | syrk:default | 408 | 0 |
| syrk | Float32 | syrk:default+ws | 408 | 0 |
| syrk | Float32 | syrk:neon | 408 | 0 |
| syrk | Float64 | syrk:W4R2NR5KU2 | 216 | 0 |
| syrk | Float64 | syrk:avx512 | 216 | 0 |
| syrk | Float64 | syrk:before | 216 | 0 |
| syrk | Float64 | syrk:blocks | 72 | 0 |
| syrk | Float64 | syrk:blocks+ws | 72 | 0 |
| syrk | Float64 | syrk:default | 216 | 0 |
| syrk | Float64 | syrk:default+ws | 216 | 0 |
| syrk | Float64 | syrk:neon | 216 | 0 |
| trsm | ComplexF32 | W2R1NR5KU2 | 7392 | 0 |
| trsm | ComplexF32 | W4R2NR3 | 7392 | 0 |
| trsm | ComplexF32 | avx512 | 7392 | 0 |
| trsm | ComplexF32 | before | 7392 | 0 |
| trsm | ComplexF32 | default | 7392 | 0 |
| trsm | ComplexF32 | default+ws | 7392 | 0 |
| trsm | ComplexF32 | neon | 7392 | 0 |
| trsm | ComplexF64 | W2R1NR5KU2 | 7392 | 0 |
| trsm | ComplexF64 | W4R2NR3 | 7392 | 0 |
| trsm | ComplexF64 | avx512 | 7392 | 0 |
| trsm | ComplexF64 | before | 7392 | 0 |
| trsm | ComplexF64 | default | 7392 | 0 |
| trsm | ComplexF64 | default+ws | 7392 | 0 |
| trsm | ComplexF64 | neon | 7392 | 0 |
| trsm | Float32 | W2R1NR5KU2 | 4928 | 0 |
| trsm | Float32 | W4R2NR3 | 4928 | 0 |
| trsm | Float32 | avx512 | 4928 | 0 |
| trsm | Float32 | before | 4928 | 0 |
| trsm | Float32 | default | 4928 | 0 |
| trsm | Float32 | default+ws | 4928 | 0 |
| trsm | Float32 | neon | 4928 | 0 |
| trsm | Float64 | W2R1NR5KU2 | 4928 | 0 |
| trsm | Float64 | W4R2NR3 | 4928 | 0 |
| trsm | Float64 | avx512 | 4928 | 0 |
| trsm | Float64 | before | 4928 | 0 |
| trsm | Float64 | default | 4928 | 0 |
| trsm | Float64 | default+ws | 4928 | 0 |
| trsm | Float64 | neon | 4928 | 0 |

## gemm! with fewer columns than NR (after / before)

Median over 4 rounds of the paired ratio per case; geometric mean, least and largest over types, algorithms, sizes and flags.

| flags | columns | mean | least | largest | cases |
|---|---:|---:|---:|---:|---:|
| others | 1 | 0.97 | 0.79 | 1.08 | 96 |
| others | 2 | 0.64 | 0.46 | 0.83 | 96 |
| others | 3 | 0.53 | 0.36 | 0.80 | 96 |
| others | 4 | 0.51 | 0.28 | 1.02 | 96 |
| others | 5 | 0.52 | 0.24 | 1.14 | 96 |
| others | 6 | 0.99 | 0.89 | 1.12 | 96 |
| others | 7 | 0.98 | 0.80 | 1.13 | 96 |
| both transposed | 1 | 0.97 | 0.84 | 1.00 | 32 |
| both transposed | 2 | 0.97 | 0.85 | 1.04 | 32 |
| both transposed | 3 | 0.96 | 0.78 | 1.00 | 32 |
| both transposed | 4 | 0.97 | 0.87 | 1.00 | 32 |
| both transposed | 5 | 0.97 | 0.83 | 1.00 | 32 |
| both transposed | 6 | 0.97 | 0.86 | 1.00 | 32 |
| both transposed | 7 | 0.97 | 0.82 | 1.01 | 32 |

By type and algorithm, flags other than both transposed: the column counts that take the new tiles (2 to NR - 1) and those that run the same code as before (NR and more), as a measure of the noise.

| type | algorithm | NR | new tiles: mean | least | largest | same code: mean | least | largest |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Float64 | default | 6 | 0.47 | 0.28 | 0.73 | 0.98 | 0.84 | 1.01 |
| Float64 | neon | 6 | 0.47 | 0.28 | 0.73 | 0.98 | 0.84 | 1.00 |
| Float32 | default | 6 | 0.46 | 0.24 | 0.73 | 0.98 | 0.80 | 1.02 |
| Float32 | neon | 6 | 0.46 | 0.24 | 0.73 | 0.98 | 0.81 | 1.02 |
| ComplexF64 | default | 6 | 0.49 | 0.34 | 0.73 | 0.99 | 0.94 | 1.00 |
| ComplexF64 | neon | 4 | 0.71 | 0.63 | 0.82 | 0.99 | 0.90 | 1.02 |
| ComplexF32 | default | 6 | 0.49 | 0.35 | 0.72 | 0.96 | 0.89 | 1.00 |
| ComplexF32 | neon | 4 | 0.70 | 0.58 | 0.83 | 1.00 | 0.91 | 1.14 |

Median time per call before and after, Float64, default, `A*B`, m = k = 96:

| columns | before | after |
|---:|---:|---:|
| 1 | 1666 ns | 1666 ns |
| 2 | 3333 ns | 2104 ns |
| 3 | 4958 ns | 2416 ns |
| 4 | 6625 ns | 2417 ns |
| 5 | 8250 ns | 3604 ns |
| 6 | 4416 ns | 4396 ns |
| 7 | 11146 ns | 11146 ns |

## syrk! and herk! triangles below max(W, NR) (after / before)

| type | algorithm | op(A) | mean | least | largest | cases | larger orders: mean |
|---|---|---|---:|---:|---:|---:|---:|
| Float64 | default | A | 0.46 | 0.28 | 1.00 | 28 | 0.99 |
| Float64 | default | transposed | 0.79 | 0.37 | 1.04 | 28 | 0.98 |
| Float64 | neon | A | 0.46 | 0.28 | 1.00 | 28 | 0.99 |
| Float64 | neon | transposed | 0.79 | 0.36 | 1.06 | 28 | 0.98 |
| Float32 | default | A | 0.36 | 0.22 | 1.00 | 60 | 0.99 |
| Float32 | default | transposed | 0.76 | 0.34 | 1.02 | 60 | 0.96 |
| Float32 | neon | A | 0.36 | 0.22 | 1.00 | 60 | 0.99 |
| Float32 | neon | transposed | 0.76 | 0.34 | 1.04 | 60 | 0.95 |
| ComplexF64 | default | A | 0.71 | 0.43 | 1.13 | 20 | 0.99 |
| ComplexF64 | default | transposed | 0.90 | 0.38 | 1.52 | 20 | 1.00 |
| ComplexF64 | neon | A | 0.75 | 0.44 | 1.17 | 12 | 0.99 |
| ComplexF64 | neon | transposed | 0.84 | 0.41 | 1.02 | 12 | 0.99 |
| ComplexF32 | default | A | 0.56 | 0.40 | 1.00 | 28 | 0.99 |
| ComplexF32 | default | transposed | 0.66 | 0.30 | 1.04 | 28 | 0.98 |
| ComplexF32 | neon | A | 0.57 | 0.41 | 1.02 | 28 | 0.99 |
| ComplexF32 | neon | transposed | 0.69 | 0.31 | 1.03 | 28 | 0.99 |

## Left trsm! by column count (after / before)

Changed: the columns after the groups of NR took more than one group before.

| type | algorithm | changed: mean | least | largest | cases | unchanged: mean | least | largest |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Float64 | default | 0.40 | 0.25 | 0.69 | 54 | 0.95 | 0.77 | 1.02 |
| Float64 | neon | 0.40 | 0.25 | 0.69 | 54 | 0.95 | 0.81 | 1.03 |
| Float32 | default | 0.52 | 0.19 | 0.86 | 54 | 0.96 | 0.81 | 0.99 |
| Float32 | neon | 0.52 | 0.19 | 0.86 | 54 | 0.96 | 0.82 | 1.00 |
| ComplexF64 | default | 0.58 | 0.34 | 0.80 | 54 | 0.97 | 0.92 | 1.00 |
| ComplexF64 | neon | 0.58 | 0.35 | 0.80 | 54 | 0.97 | 0.93 | 1.00 |
| ComplexF32 | default | 0.65 | 0.32 | 0.89 | 54 | 0.97 | 0.91 | 1.00 |
| ComplexF32 | neon | 0.64 | 0.32 | 0.89 | 54 | 0.97 | 0.77 | 1.00 |

## Small triangles, three versions (focus.jl)

Median of the paired ratios over 6 rounds and both triangles, in one process.

| type | flag | k | n | after JIT / before JIT | after image / before JIT | after image / after JIT | before JIT |
|---|---|---:|---:|---:|---:|---:|---:|
| ComplexF32 | C | 16 | 1 | 1.03 | 1.04 | 1.01 | 46 ns |
| ComplexF32 | C | 96 | 1 | 1.00 | 1.00 | 1.00 | 274 ns |
| ComplexF32 | C | 16 | 2 | 1.01 | 1.01 | 1.00 | 73 ns |
| ComplexF32 | C | 96 | 2 | 1.00 | 1.00 | 1.02 | 573 ns |
| ComplexF32 | C | 16 | 3 | 1.02 | 1.00 | 0.99 | 129 ns |
| ComplexF32 | C | 96 | 3 | 0.45 | 0.43 | 0.96 | 1104 ns |
| ComplexF32 | C | 16 | 4 | 0.96 | 0.94 | 0.98 | 170 ns |
| ComplexF32 | C | 96 | 4 | 0.42 | 0.41 | 0.97 | 1448 ns |
| ComplexF32 | C | 16 | 5 | 0.84 | 0.82 | 0.97 | 229 ns |
| ComplexF32 | C | 96 | 5 | 0.37 | 0.33 | 0.89 | 2042 ns |
| ComplexF32 | C | 16 | 6 | 0.80 | 0.78 | 0.97 | 295 ns |
| ComplexF32 | C | 96 | 6 | 0.33 | 0.31 | 0.95 | 2666 ns |
| ComplexF64 | C | 16 | 1 | 1.01 | 1.48 | 1.46 | 44 ns |
| ComplexF64 | C | 96 | 1 | 1.00 | 1.25 | 1.25 | 286 ns |
| ComplexF64 | C | 16 | 2 | 1.00 | 1.36 | 1.34 | 92 ns |
| ComplexF64 | C | 96 | 2 | 1.00 | 1.14 | 1.16 | 557 ns |
| ComplexF64 | C | 16 | 3 | 0.86 | 0.99 | 1.16 | 151 ns |
| ComplexF64 | C | 96 | 3 | 0.42 | 0.42 | 1.05 | 1104 ns |
| ComplexF64 | C | 16 | 4 | 0.77 | 0.87 | 1.12 | 179 ns |
| ComplexF64 | C | 96 | 4 | 0.37 | 0.38 | 1.04 | 1479 ns |
| ComplexF64 | C | 16 | 5 | 1.30 | 1.37 | 1.07 | 245 ns |
| ComplexF64 | C | 96 | 5 | 0.62 | 0.62 | 1.00 | 2146 ns |
| ComplexF64 | C | 16 | 6 | 1.00 | 1.03 | 1.03 | 561 ns |
| ComplexF64 | C | 96 | 6 | 1.00 | 1.01 | 1.01 | 1583 ns |
| ComplexF64 | N | 16 | 1 | 1.01 | 1.11 | 1.09 | 64 ns |
| ComplexF64 | N | 96 | 1 | 1.00 | 1.00 | 1.00 | 382 ns |
| ComplexF64 | N | 16 | 2 | 0.95 | 0.96 | 1.00 | 122 ns |
| ComplexF64 | N | 96 | 2 | 0.58 | 0.57 | 0.98 | 757 ns |
| ComplexF64 | N | 16 | 3 | 0.64 | 0.63 | 1.00 | 192 ns |
| ComplexF64 | N | 96 | 3 | 0.46 | 0.45 | 1.00 | 1135 ns |
| ComplexF64 | N | 16 | 4 | 0.64 | 0.64 | 0.98 | 234 ns |
| ComplexF64 | N | 96 | 4 | 0.44 | 0.43 | 0.97 | 1500 ns |
| ComplexF64 | N | 16 | 5 | 1.09 | 1.07 | 0.98 | 339 ns |
| ComplexF64 | N | 96 | 5 | 0.70 | 0.68 | 0.97 | 2208 ns |
| ComplexF64 | N | 16 | 6 | 1.00 | 1.00 | 1.00 | 433 ns |
| ComplexF64 | N | 96 | 6 | 1.00 | 0.99 | 1.00 | 1917 ns |
| Float64 | T | 16 | 1 | 1.05 | 1.04 | 0.99 | 27 ns |
| Float64 | T | 96 | 1 | 1.00 | 1.00 | 1.00 | 130 ns |
| Float64 | T | 16 | 2 | 1.02 | 1.01 | 0.99 | 44 ns |
| Float64 | T | 96 | 2 | 1.02 | 1.00 | 0.98 | 266 ns |
| Float64 | T | 16 | 3 | 1.02 | 1.00 | 1.00 | 73 ns |
| Float64 | T | 96 | 3 | 1.01 | 1.00 | 1.00 | 516 ns |
| Float64 | T | 16 | 4 | 1.02 | 1.00 | 0.97 | 98 ns |
| Float64 | T | 96 | 4 | 1.00 | 1.00 | 0.99 | 673 ns |
| Float64 | T | 16 | 5 | 0.88 | 0.86 | 0.98 | 134 ns |
| Float64 | T | 96 | 5 | 0.42 | 0.40 | 0.95 | 948 ns |
| Float64 | T | 16 | 6 | 0.80 | 0.77 | 0.97 | 172 ns |
| Float64 | T | 96 | 6 | 0.39 | 0.36 | 0.92 | 1260 ns |

With the image of eff4a3d in place of that of fbe67a8 (focus_before_image.csv), in another process; the last column divides the after image / before JIT of focus.csv by the before image / before JIT of this one.

| type | flag | k | n | after JIT / before JIT | before image / before JIT | after image / before image | before JIT |
|---|---|---:|---:|---:|---:|---:|---:|
| ComplexF32 | C | 16 | 1 | 1.01 | 0.99 | 1.05 | 47 ns |
| ComplexF32 | C | 96 | 1 | 1.00 | 1.00 | 1.00 | 274 ns |
| ComplexF32 | C | 16 | 2 | 1.00 | 1.00 | 1.01 | 73 ns |
| ComplexF32 | C | 96 | 2 | 1.00 | 1.00 | 1.00 | 573 ns |
| ComplexF32 | C | 16 | 3 | 1.00 | 0.98 | 1.02 | 130 ns |
| ComplexF32 | C | 96 | 3 | 0.44 | 0.99 | 0.44 | 1104 ns |
| ComplexF32 | C | 16 | 4 | 0.94 | 0.98 | 0.96 | 173 ns |
| ComplexF32 | C | 96 | 4 | 0.42 | 0.99 | 0.42 | 1438 ns |
| ComplexF32 | C | 16 | 5 | 0.84 | 0.98 | 0.83 | 229 ns |
| ComplexF32 | C | 96 | 5 | 0.36 | 1.00 | 0.33 | 2041 ns |
| ComplexF32 | C | 16 | 6 | 0.78 | 0.98 | 0.79 | 298 ns |
| ComplexF32 | C | 96 | 6 | 0.33 | 0.98 | 0.32 | 2666 ns |
| ComplexF64 | C | 16 | 1 | 1.00 | 1.45 | 1.02 | 44 ns |
| ComplexF64 | C | 96 | 1 | 1.00 | 1.29 | 0.97 | 286 ns |
| ComplexF64 | C | 16 | 2 | 1.00 | 1.35 | 1.00 | 72 ns |
| ComplexF64 | C | 96 | 2 | 1.00 | 1.11 | 1.03 | 557 ns |
| ComplexF64 | C | 16 | 3 | 0.85 | 1.24 | 0.79 | 130 ns |
| ComplexF64 | C | 96 | 3 | 0.42 | 1.02 | 0.42 | 1094 ns |
| ComplexF64 | C | 16 | 4 | 0.76 | 1.11 | 0.78 | 178 ns |
| ComplexF64 | C | 96 | 4 | 0.37 | 1.01 | 0.37 | 1479 ns |
| ComplexF64 | C | 16 | 5 | 1.27 | 1.06 | 1.29 | 241 ns |
| ComplexF64 | C | 96 | 5 | 0.62 | 1.00 | 0.62 | 2146 ns |
| ComplexF64 | C | 16 | 6 | 1.00 | 1.07 | 0.97 | 345 ns |
| ComplexF64 | C | 96 | 6 | 1.00 | 1.01 | 1.00 | 1583 ns |
| ComplexF64 | N | 16 | 1 | 1.01 | 1.00 | 1.11 | 63 ns |
| ComplexF64 | N | 96 | 1 | 1.00 | 1.00 | 1.00 | 382 ns |
| ComplexF64 | N | 16 | 2 | 0.95 | 0.98 | 0.98 | 122 ns |
| ComplexF64 | N | 96 | 2 | 0.59 | 1.00 | 0.57 | 750 ns |
| ComplexF64 | N | 16 | 3 | 0.64 | 0.97 | 0.65 | 191 ns |
| ComplexF64 | N | 96 | 3 | 0.46 | 0.98 | 0.46 | 1125 ns |
| ComplexF64 | N | 16 | 4 | 0.65 | 0.98 | 0.66 | 238 ns |
| ComplexF64 | N | 96 | 4 | 0.44 | 0.99 | 0.43 | 1500 ns |
| ComplexF64 | N | 16 | 5 | 1.09 | 0.98 | 1.09 | 339 ns |
| ComplexF64 | N | 96 | 5 | 0.70 | 0.99 | 0.69 | 2208 ns |
| ComplexF64 | N | 16 | 6 | 1.02 | 1.00 | 1.00 | 433 ns |
| ComplexF64 | N | 96 | 6 | 1.00 | 1.00 | 0.99 | 1917 ns |
| Float64 | T | 16 | 1 | 1.05 | 0.98 | 1.06 | 27 ns |
| Float64 | T | 96 | 1 | 1.00 | 1.00 | 1.00 | 130 ns |
| Float64 | T | 16 | 2 | 1.02 | 0.98 | 1.04 | 44 ns |
| Float64 | T | 96 | 2 | 1.00 | 0.99 | 1.01 | 266 ns |
| Float64 | T | 16 | 3 | 1.02 | 0.99 | 1.01 | 73 ns |
| Float64 | T | 96 | 3 | 1.00 | 1.00 | 1.00 | 516 ns |
| Float64 | T | 16 | 4 | 1.02 | 0.98 | 1.02 | 97 ns |
| Float64 | T | 96 | 4 | 1.00 | 1.00 | 1.00 | 667 ns |
| Float64 | T | 16 | 5 | 0.88 | 0.98 | 0.88 | 133 ns |
| Float64 | T | 96 | 5 | 0.43 | 1.00 | 0.40 | 944 ns |
| Float64 | T | 16 | 6 | 0.81 | 0.98 | 0.79 | 170 ns |
| Float64 | T | 96 | 6 | 0.38 | 1.00 | 0.36 | 1260 ns |

## Changed default thresholds on the shapes where the choice differs

Time of the choice of fbe67a8 divided by that of eff4a3d (geometric mean), and the share of the shapes where the new choice is the faster algorithm.

| kernel | type | form | shapes | M1: new / old | M1: new faster | Xeon: new / old | Xeon: new faster |
|---|---|---|---:|---:|---:|---:|---:|
| gemm | ComplexF32 | a_columns | 16 | 0.39 | 100% | 0.75 | 100% |
| gemm | ComplexF32 | a_rows | 75 | 0.76 | 75% | 0.85 | 68% |
| gemm | ComplexF64 | a_columns | 59 | 0.59 | 83% | 0.72 | 95% |
| gemm | ComplexF64 | a_rows | 83 | 0.67 | 84% | 0.82 | 83% |
| gemm | ComplexF64 | both | 33 | 0.80 | 73% | 0.89 | 73% |
| gemm | Float64 | a_columns | 27 | 0.62 | 100% | 0.76 | 89% |
| gemm | Float64 | a_rows | 28 | 0.37 | 100% | 0.76 | 89% |
| syrk | Float64 | rank_k | 31 | 0.84 | 97% | 0.92 | 81% |
| syrk | Float64 | rank_k_transposed | 30 | 0.68 | 70% | 0.94 | 63% |

## First call of the profile algorithms (compile.jl)

Seconds of the first call of each kernel with the unpacked algorithm of a profile (for trsm!, its `trsm`), summed over the flags; both sources compiled at run time in a fresh process. Least and largest of the rounds.

| kernel | type | profile | eff4a3d | fbe67a8 | ratio of the least |
|---|---|---|---:|---:|---:|
| gemm | Float64 | neon | 0.88 to 0.89 | 1.79 to 1.91 | 2.03 |
| syrk | Float64 | neon | 0.26 to 0.27 | 0.75 to 0.77 | 2.93 |
| trsm | Float64 | neon | 1.41 to 1.65 | 2.57 to 2.68 | 1.82 |
| gemm | Float64 | avx512 | 3.08 to 3.13 | 6.19 to 6.27 | 2.01 |
| syrk | Float64 | avx512 | 0.26 to 0.32 | 0.92 to 0.95 | 3.52 |
| trsm | Float64 | avx512 | 4.35 to 4.91 | 13.38 to 13.39 | 3.08 |
| gemm | ComplexF64 | neon | 5.94 to 7.91 | 8.92 to 9.10 | 1.50 |
| syrk | ComplexF64 | neon | 0.30 to 0.85 | 0.84 to 0.85 | 2.79 |
| trsm | ComplexF64 | neon | 5.16 to 6.53 | 7.56 to 7.66 | 1.46 |
| gemm | ComplexF64 | avx512 | 9.21 to 9.23 | 18.91 to 18.91 | 2.05 |
| syrk | ComplexF64 | avx512 | 0.40 to 0.56 | 1.76 to 1.92 | 4.39 |
| trsm | ComplexF64 | avx512 | 10.01 to 10.29 | 21.80 to 22.41 | 2.18 |
| all | | | 41.3 | 85.4 | 2.07 |

## Package images

| commit | image | precompile | process | load: median | load: samples |
|---|---:|---:|---:|---:|---|
| eff4a3d | 89.1 MB | 99.4156 s | 102.36 s | 0.205 s | 0.216, 0.206, 0.203, 0.205, 0.207, 0.203, 0.204 |
| fbe67a8 | 124.6 MB | 151.837 s | 154.77 s | 0.230 s | 0.331, 0.230, 0.227, 0.226, 0.231, 0.236, 0.228 |

`using InnerBLAS` at fbe67a8 from the user depot (run.sh), 7 fresh processes: 0.358, 0.336, 0.230, 0.263, 0.228, 0.232, 0.227 s; median 0.232 s.

## Guard pages

| kernel | type | calls without a fault |
|---|---|---:|
| gemm | ComplexF32 | 29952 |
| gemm | ComplexF64 | 29952 |
| gemm | Float32 | 13312 |
| gemm | Float64 | 13312 |
| herk | ComplexF32 | 2112 |
| herk | ComplexF64 | 2112 |
| syrk | ComplexF32 | 2112 |
| syrk | ComplexF64 | 2112 |
| syrk | Float32 | 2112 |
| syrk | Float64 | 2112 |
| trsm | ComplexF32 | 28224 |
| trsm | ComplexF64 | 28224 |
| trsm | Float32 | 28224 |
| trsm | Float64 | 28224 |
| all | | 212096 |
