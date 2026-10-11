# M1 timing summary

Ratios are after/before; below 1 is faster.

| Kernel | Type | Flags | Mode | Cases | Geometric mean | Min | Max |
|---|---|---|---|---:|---:|---:|---:|
| gemm | ComplexF32 | NN | default | 2 | 1.080 | 1.006 | 1.160 |
| gemm | ComplexF32 | NN | neon | 2 | 1.647 | 1.450 | 1.871 |
| gemm | ComplexF32 | NN | openblas | 2 | 1.133 | 1.019 | 1.260 |
| gemm | ComplexF32 | NN | packed | 2 | 1.048 | 1.029 | 1.068 |
| gemm | ComplexF32 | NN | workspace | 2 | 1.083 | 1.011 | 1.159 |
| gemm | ComplexF64 | CN | default | 2 | 1.364 | 1.361 | 1.367 |
| gemm | ComplexF64 | CN | neon | 2 | 1.001 | 1.000 | 1.002 |
| gemm | ComplexF64 | CN | openblas | 2 | 1.001 | 1.000 | 1.001 |
| gemm | ComplexF64 | CN | packed | 2 | 1.000 | 0.999 | 1.000 |
| gemm | ComplexF64 | CN | workspace | 2 | 0.999 | 0.998 | 1.000 |
| gemm | Float32 | TN | default | 1 | 0.609 | 0.609 | 0.609 |
| gemm | Float32 | TN | neon | 1 | 0.609 | 0.609 | 0.609 |
| gemm | Float32 | TN | openblas | 1 | 1.018 | 1.018 | 1.018 |
| gemm | Float32 | TN | packed | 1 | 1.000 | 1.000 | 1.000 |
| gemm | Float32 | TN | workspace | 1 | 0.182 | 0.182 | 0.182 |
| gemm | Float64 | NN | default | 1 | 1.091 | 1.091 | 1.091 |
| gemm | Float64 | NN | neon | 1 | 1.068 | 1.068 | 1.068 |
| gemm | Float64 | NN | openblas | 1 | 1.107 | 1.107 | 1.107 |
| gemm | Float64 | NN | packed | 1 | 1.103 | 1.103 | 1.103 |
| gemm | Float64 | NN | workspace | 1 | 1.103 | 1.103 | 1.103 |
| gemm | Float64 | TN | default | 1 | 0.889 | 0.889 | 0.889 |
| gemm | Float64 | TN | neon | 1 | 0.891 | 0.891 | 0.891 |
| gemm | Float64 | TN | openblas | 1 | 1.006 | 1.006 | 1.006 |
| gemm | Float64 | TN | packed | 1 | 1.002 | 1.002 | 1.002 |
| gemm | Float64 | TN | workspace | 1 | 0.832 | 0.832 | 0.832 |
| gemm | Float64 | TT | default | 3 | 0.949 | 0.882 | 1.063 |
| gemm | Float64 | TT | neon | 3 | 0.954 | 0.884 | 1.078 |
| gemm | Float64 | TT | openblas | 3 | 1.002 | 0.996 | 1.011 |
| gemm | Float64 | TT | packed | 3 | 0.992 | 0.985 | 1.000 |
| gemm | Float64 | TT | workspace | 3 | 1.233 | 1.021 | 1.368 |
| syrk | ComplexF64 | C | default | 1 | 1.477 | 1.477 | 1.477 |
| syrk | ComplexF64 | C | neon | 1 | 0.986 | 0.986 | 0.986 |
| syrk | ComplexF64 | C | openblas | 1 | 1.000 | 1.000 | 1.000 |
| syrk | ComplexF64 | C | packed | 1 | 0.989 | 0.989 | 0.989 |
| syrk | ComplexF64 | C | workspace | 1 | 1.496 | 1.496 | 1.496 |
| syrk | Float32 | T | default | 1 | 1.206 | 1.206 | 1.206 |
| syrk | Float32 | T | neon | 1 | 1.207 | 1.207 | 1.207 |
| syrk | Float32 | T | openblas | 1 | 1.005 | 1.005 | 1.005 |
| syrk | Float32 | T | packed | 1 | 1.003 | 1.003 | 1.003 |
| syrk | Float32 | T | workspace | 1 | 0.343 | 0.343 | 0.343 |

## Largest repeatable regressions

Both pass ratios exceed 1.10. This filter does not establish statistical significance.

| Kernel | Type | Flags | m,n,k | Mode | Before ns | After ns | Ratio | Pass 1 | Pass 2 |
|---|---|---|---|---|---:|---:|---:|---:|---:|
| gemm | ComplexF32 | NN | 9,24,96 | neon | 7083.0 | 13249.5 | 1.871 | 2.506 | 1.379 |
| syrk | ComplexF64 | C | 5,5,96 | workspace | 1364.5 | 2041.0 | 1.496 | 1.496 | 1.481 |
| syrk | ComplexF64 | C | 5,5,96 | default | 1354.0 | 2000.0 | 1.477 | 1.492 | 1.477 |
| gemm | ComplexF32 | NN | 12,8,96 | neon | 2500.0 | 3625.0 | 1.450 | 1.450 | 1.442 |
| gemm | Float64 | TT | 15,262,3 | workspace | 2833.0 | 3875.0 | 1.368 | 1.368 | 1.368 |
| gemm | ComplexF64 | CN | 96,96,96 | default | 283791.5 | 387937.5 | 1.367 | 1.367 | 1.367 |
| gemm | ComplexF64 | CN | 32,24,96 | default | 23541.0 | 32042.0 | 1.361 | 1.361 | 1.361 |
| gemm | Float64 | TT | 15,505,3 | workspace | 5458.0 | 7333.0 | 1.344 | 1.343 | 1.344 |
| syrk | Float32 | T | 9,9,570 | neon | 6042.0 | 7292.0 | 1.207 | 1.293 | 1.203 |
| syrk | Float32 | T | 9,9,570 | default | 6062.5 | 7312.5 | 1.206 | 1.205 | 1.207 |
