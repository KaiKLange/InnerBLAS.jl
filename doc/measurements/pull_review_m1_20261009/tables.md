# M1 timing summary

Ratios are after/before; below 1 is faster.

| Kernel | Type | Flags | Mode | Cases | Geometric mean | Min | Max |
|---|---|---|---|---:|---:|---:|---:|
| gemm | ComplexF32 | CC | default | 15 | 1.025 | 1.008 | 1.098 |
| gemm | ComplexF32 | CC | neon | 15 | 1.018 | 1.001 | 1.073 |
| gemm | ComplexF32 | CC | openblas | 15 | 1.008 | 1.000 | 1.027 |
| gemm | ComplexF32 | CC | packed | 15 | 1.015 | 1.000 | 1.090 |
| gemm | ComplexF32 | CC | workspace | 15 | 1.011 | 1.000 | 1.095 |
| gemm | ComplexF32 | CN | default | 15 | 1.025 | 1.000 | 1.044 |
| gemm | ComplexF32 | CN | neon | 15 | 1.021 | 0.997 | 1.091 |
| gemm | ComplexF32 | CN | openblas | 15 | 1.004 | 0.949 | 1.056 |
| gemm | ComplexF32 | CN | packed | 15 | 1.008 | 0.952 | 1.083 |
| gemm | ComplexF32 | CN | workspace | 15 | 1.011 | 1.000 | 1.048 |
| gemm | ComplexF32 | NN | default | 15 | 1.011 | 0.942 | 1.154 |
| gemm | ComplexF32 | NN | neon | 15 | 1.097 | 0.941 | 1.474 |
| gemm | ComplexF32 | NN | openblas | 15 | 1.010 | 0.999 | 1.070 |
| gemm | ComplexF32 | NN | packed | 15 | 1.020 | 1.000 | 1.140 |
| gemm | ComplexF32 | NN | workspace | 15 | 1.012 | 0.939 | 1.159 |
| gemm | ComplexF64 | CC | default | 15 | 1.014 | 0.993 | 1.097 |
| gemm | ComplexF64 | CC | neon | 15 | 0.943 | 0.907 | 1.001 |
| gemm | ComplexF64 | CC | openblas | 15 | 1.011 | 0.999 | 1.072 |
| gemm | ComplexF64 | CC | packed | 15 | 1.012 | 0.992 | 1.080 |
| gemm | ComplexF64 | CC | workspace | 15 | 1.014 | 0.989 | 1.076 |
| gemm | ComplexF64 | CN | default | 15 | 1.276 | 0.995 | 1.367 |
| gemm | ComplexF64 | CN | neon | 15 | 0.995 | 0.983 | 1.001 |
| gemm | ComplexF64 | CN | openblas | 15 | 1.001 | 0.996 | 1.006 |
| gemm | ComplexF64 | CN | packed | 15 | 1.005 | 0.987 | 1.030 |
| gemm | ComplexF64 | CN | workspace | 15 | 1.011 | 0.988 | 1.163 |
| gemm | ComplexF64 | NN | default | 15 | 1.010 | 1.000 | 1.154 |
| gemm | ComplexF64 | NN | neon | 15 | 1.046 | 0.999 | 1.283 |
| gemm | ComplexF64 | NN | openblas | 15 | 1.009 | 0.999 | 1.121 |
| gemm | ComplexF64 | NN | packed | 15 | 1.010 | 0.988 | 1.054 |
| gemm | ComplexF64 | NN | workspace | 15 | 1.013 | 0.993 | 1.162 |
| gemm | Float32 | NN | default | 15 | 0.993 | 0.931 | 1.008 |
| gemm | Float32 | NN | neon | 15 | 0.999 | 0.938 | 1.014 |
| gemm | Float32 | NN | openblas | 15 | 0.995 | 0.934 | 1.029 |
| gemm | Float32 | NN | packed | 15 | 0.992 | 0.920 | 1.007 |
| gemm | Float32 | NN | workspace | 15 | 0.994 | 0.939 | 1.008 |
| gemm | Float32 | TN | default | 16 | 1.002 | 0.609 | 1.292 |
| gemm | Float32 | TN | neon | 16 | 1.005 | 0.613 | 1.293 |
| gemm | Float32 | TN | openblas | 16 | 1.001 | 0.986 | 1.027 |
| gemm | Float32 | TN | packed | 16 | 1.001 | 0.994 | 1.010 |
| gemm | Float32 | TN | workspace | 16 | 0.825 | 0.184 | 1.061 |
| gemm | Float32 | TT | default | 15 | 0.972 | 0.937 | 1.014 |
| gemm | Float32 | TT | neon | 15 | 0.969 | 0.937 | 1.022 |
| gemm | Float32 | TT | openblas | 15 | 0.998 | 0.984 | 1.007 |
| gemm | Float32 | TT | packed | 15 | 0.998 | 0.987 | 1.004 |
| gemm | Float32 | TT | workspace | 15 | 0.981 | 0.941 | 1.002 |
| gemm | Float64 | NN | default | 15 | 1.020 | 1.000 | 1.244 |
| gemm | Float64 | NN | neon | 15 | 1.017 | 0.994 | 1.221 |
| gemm | Float64 | NN | openblas | 15 | 1.003 | 0.991 | 1.011 |
| gemm | Float64 | NN | packed | 15 | 1.007 | 0.991 | 1.059 |
| gemm | Float64 | NN | workspace | 15 | 1.017 | 0.998 | 1.212 |
| gemm | Float64 | TN | default | 18 | 1.159 | 0.891 | 1.461 |
| gemm | Float64 | TN | neon | 18 | 1.165 | 0.893 | 1.467 |
| gemm | Float64 | TN | openblas | 18 | 1.014 | 0.994 | 1.157 |
| gemm | Float64 | TN | packed | 18 | 1.025 | 1.000 | 1.158 |
| gemm | Float64 | TN | workspace | 18 | 0.980 | 0.726 | 1.198 |
| gemm | Float64 | TT | default | 18 | 1.002 | 0.890 | 1.473 |
| gemm | Float64 | TT | neon | 18 | 1.002 | 0.886 | 1.465 |
| gemm | Float64 | TT | openblas | 18 | 1.007 | 0.987 | 1.092 |
| gemm | Float64 | TT | packed | 18 | 1.007 | 0.980 | 1.173 |
| gemm | Float64 | TT | workspace | 18 | 1.024 | 0.635 | 1.428 |
| syrk | ComplexF32 | C | default | 6 | 1.040 | 1.030 | 1.054 |
| syrk | ComplexF32 | C | neon | 6 | 1.064 | 1.034 | 1.135 |
| syrk | ComplexF32 | C | openblas | 6 | 1.010 | 1.000 | 1.033 |
| syrk | ComplexF32 | C | packed | 6 | 1.012 | 1.002 | 1.034 |
| syrk | ComplexF32 | C | workspace | 6 | 1.055 | 1.002 | 1.153 |
| syrk | ComplexF32 | N | default | 6 | 1.013 | 1.000 | 1.044 |
| syrk | ComplexF32 | N | neon | 6 | 1.044 | 1.016 | 1.096 |
| syrk | ComplexF32 | N | openblas | 6 | 1.011 | 1.000 | 1.036 |
| syrk | ComplexF32 | N | packed | 6 | 1.025 | 1.003 | 1.067 |
| syrk | ComplexF32 | N | workspace | 6 | 1.027 | 1.002 | 1.119 |
| syrk | ComplexF64 | C | default | 6 | 1.129 | 0.968 | 1.466 |
| syrk | ComplexF64 | C | neon | 6 | 0.988 | 0.965 | 0.999 |
| syrk | ComplexF64 | C | openblas | 6 | 1.009 | 0.978 | 1.066 |
| syrk | ComplexF64 | C | packed | 6 | 0.998 | 0.967 | 1.056 |
| syrk | ComplexF64 | C | workspace | 6 | 1.083 | 0.956 | 1.484 |
| syrk | ComplexF64 | N | default | 6 | 1.004 | 1.000 | 1.007 |
| syrk | ComplexF64 | N | neon | 6 | 1.024 | 1.001 | 1.098 |
| syrk | ComplexF64 | N | openblas | 6 | 0.997 | 0.987 | 1.007 |
| syrk | ComplexF64 | N | packed | 6 | 1.003 | 0.988 | 1.026 |
| syrk | ComplexF64 | N | workspace | 6 | 0.999 | 0.990 | 1.007 |
| syrk | Float32 | N | default | 6 | 1.071 | 1.007 | 1.270 |
| syrk | Float32 | N | neon | 6 | 1.065 | 1.008 | 1.230 |
| syrk | Float32 | N | openblas | 6 | 1.061 | 1.006 | 1.187 |
| syrk | Float32 | N | packed | 6 | 1.021 | 1.000 | 1.060 |
| syrk | Float32 | N | workspace | 6 | 1.065 | 1.007 | 1.251 |
| syrk | Float32 | T | default | 7 | 1.045 | 0.841 | 1.227 |
| syrk | Float32 | T | neon | 7 | 1.048 | 0.837 | 1.238 |
| syrk | Float32 | T | openblas | 7 | 1.041 | 1.005 | 1.169 |
| syrk | Float32 | T | packed | 7 | 1.021 | 1.005 | 1.069 |
| syrk | Float32 | T | workspace | 7 | 0.653 | 0.345 | 1.012 |
| syrk | Float64 | N | default | 6 | 1.077 | 1.005 | 1.297 |
| syrk | Float64 | N | neon | 6 | 1.083 | 1.005 | 1.329 |
| syrk | Float64 | N | openblas | 6 | 1.041 | 1.003 | 1.157 |
| syrk | Float64 | N | packed | 6 | 1.029 | 1.000 | 1.089 |
| syrk | Float64 | N | workspace | 6 | 1.072 | 1.006 | 1.290 |
| syrk | Float64 | T | default | 6 | 1.160 | 1.079 | 1.358 |
| syrk | Float64 | T | neon | 6 | 1.171 | 1.095 | 1.386 |
| syrk | Float64 | T | openblas | 6 | 1.039 | 1.000 | 1.168 |
| syrk | Float64 | T | packed | 6 | 1.043 | 1.007 | 1.115 |
| syrk | Float64 | T | workspace | 6 | 1.108 | 0.921 | 1.368 |
| trsm | ComplexF32 | LN | default | 4 | 1.019 | 1.014 | 1.022 |
| trsm | ComplexF32 | LN | neon | 4 | 1.023 | 1.014 | 1.033 |
| trsm | ComplexF32 | LN | openblas | 4 | 1.013 | 1.001 | 1.023 |
| trsm | ComplexF32 | LN | packed | 4 | 1.016 | 1.000 | 1.033 |
| trsm | ComplexF32 | LN | workspace | 4 | 1.021 | 1.014 | 1.033 |
| trsm | ComplexF32 | RN | default | 4 | 1.037 | 1.006 | 1.068 |
| trsm | ComplexF32 | RN | neon | 4 | 1.018 | 1.008 | 1.035 |
| trsm | ComplexF32 | RN | openblas | 4 | 1.036 | 1.001 | 1.070 |
| trsm | ComplexF32 | RN | packed | 4 | 1.044 | 1.004 | 1.080 |
| trsm | ComplexF32 | RN | workspace | 4 | 1.043 | 1.006 | 1.065 |
| trsm | ComplexF64 | LN | default | 4 | 0.994 | 0.939 | 1.023 |
| trsm | ComplexF64 | LN | neon | 4 | 1.015 | 1.001 | 1.026 |
| trsm | ComplexF64 | LN | openblas | 4 | 1.010 | 1.000 | 1.017 |
| trsm | ComplexF64 | LN | packed | 4 | 1.007 | 1.000 | 1.016 |
| trsm | ComplexF64 | LN | workspace | 4 | 0.989 | 0.938 | 1.013 |
| trsm | ComplexF64 | RN | default | 4 | 1.042 | 1.000 | 1.097 |
| trsm | ComplexF64 | RN | neon | 4 | 1.049 | 0.999 | 1.112 |
| trsm | ComplexF64 | RN | openblas | 4 | 1.035 | 0.998 | 1.081 |
| trsm | ComplexF64 | RN | packed | 4 | 1.043 | 1.001 | 1.090 |
| trsm | ComplexF64 | RN | workspace | 4 | 1.033 | 1.000 | 1.081 |
| trsm | Float32 | LN | default | 4 | 0.981 | 0.868 | 1.024 |
| trsm | Float32 | LN | neon | 4 | 1.013 | 1.001 | 1.032 |
| trsm | Float32 | LN | openblas | 4 | 0.995 | 0.939 | 1.021 |
| trsm | Float32 | LN | packed | 4 | 1.006 | 1.000 | 1.015 |
| trsm | Float32 | LN | workspace | 4 | 1.014 | 0.999 | 1.032 |
| trsm | Float32 | RN | default | 4 | 1.169 | 1.002 | 1.266 |
| trsm | Float32 | RN | neon | 4 | 1.051 | 1.001 | 1.113 |
| trsm | Float32 | RN | openblas | 4 | 1.029 | 1.005 | 1.042 |
| trsm | Float32 | RN | packed | 4 | 1.063 | 1.002 | 1.100 |
| trsm | Float32 | RN | workspace | 4 | 1.120 | 1.002 | 1.186 |
| trsm | Float64 | LN | default | 4 | 1.052 | 1.033 | 1.069 |
| trsm | Float64 | LN | neon | 4 | 1.041 | 1.001 | 1.070 |
| trsm | Float64 | LN | openblas | 4 | 1.008 | 1.001 | 1.017 |
| trsm | Float64 | LN | packed | 4 | 1.003 | 1.000 | 1.009 |
| trsm | Float64 | LN | workspace | 4 | 1.038 | 1.001 | 1.061 |
| trsm | Float64 | RN | default | 4 | 1.112 | 1.003 | 1.172 |
| trsm | Float64 | RN | neon | 4 | 1.057 | 1.001 | 1.101 |
| trsm | Float64 | RN | openblas | 4 | 1.020 | 1.001 | 1.037 |
| trsm | Float64 | RN | packed | 4 | 1.043 | 1.004 | 1.058 |
| trsm | Float64 | RN | workspace | 4 | 1.103 | 1.001 | 1.162 |

## Largest repeatable regressions

Both pass ratios exceed 1.10. This filter does not establish statistical significance.

| Kernel | Type | Flags | m,n,k | Mode | Before ns | After ns | Ratio | Pass 1 | Pass 2 |
|---|---|---|---|---|---:|---:|---:|---:|---:|
| syrk | ComplexF64 | C | 5,5,96 | workspace | 1375.0 | 2041.0 | 1.484 | 1.484 | 1.485 |
| gemm | ComplexF32 | NN | 9,24,96 | neon | 7125.0 | 10500.0 | 1.474 | 1.474 | 1.474 |
| gemm | Float64 | TN | 33,24,96 | neon | 7625.0 | 11187.5 | 1.467 | 1.276 | 1.668 |
| syrk | ComplexF64 | C | 5,5,96 | default | 1364.5 | 2000.0 | 1.466 | 1.477 | 1.469 |
| gemm | Float64 | TN | 33,24,96 | default | 7645.5 | 11167.0 | 1.461 | 1.273 | 1.562 |
| gemm | ComplexF32 | NN | 12,8,96 | neon | 2541.0 | 3667.0 | 1.443 | 1.443 | 1.451 |
| syrk | Float64 | T | 5,5,16 | neon | 142.0 | 196.8 | 1.386 | 1.380 | 1.393 |
| gemm | ComplexF32 | NN | 15,24,96 | neon | 8104.0 | 11125.0 | 1.373 | 1.375 | 1.370 |
| syrk | Float64 | T | 5,5,16 | workspace | 152.2 | 208.3 | 1.368 | 1.398 | 1.344 |
| gemm | ComplexF64 | CN | 96,96,96 | default | 283833.0 | 388083.0 | 1.367 | 1.367 | 1.368 |
| gemm | ComplexF64 | CN | 32,24,96 | default | 23562.5 | 32125.0 | 1.363 | 1.364 | 1.363 |
| gemm | Float64 | TN | 64,64,256 | neon | 102145.5 | 139250.0 | 1.363 | 1.276 | 1.459 |
| gemm | Float64 | TT | 15,262,3 | workspace | 2875.0 | 3916.5 | 1.362 | 1.384 | 1.358 |
| gemm | ComplexF64 | CN | 16,24,96 | default | 11833.0 | 16083.5 | 1.359 | 1.361 | 1.362 |
| syrk | Float64 | T | 5,5,16 | default | 144.2 | 195.9 | 1.358 | 1.372 | 1.384 |
| gemm | Float64 | TN | 64,64,256 | default | 102604.0 | 139333.0 | 1.358 | 1.277 | 1.459 |
| gemm | ComplexF64 | CN | 8,24,96 | default | 5937.5 | 8062.0 | 1.358 | 1.361 | 1.354 |
| gemm | Float64 | TT | 15,505,3 | workspace | 5520.5 | 7458.0 | 1.351 | 1.367 | 1.331 |
| gemm | ComplexF64 | CN | 256,256,64 | default | 1376041.5 | 1844437.0 | 1.340 | 1.339 | 1.341 |
| gemm | ComplexF64 | CN | 33,24,96 | default | 25250.0 | 33812.0 | 1.339 | 1.339 | 1.339 |
| gemm | ComplexF64 | CN | 64,64,256 | default | 344437.5 | 460604.5 | 1.337 | 1.335 | 1.339 |
| syrk | Float64 | N | 5,5,16 | neon | 141.0 | 187.5 | 1.329 | 1.323 | 1.323 |
| gemm | ComplexF64 | CN | 17,24,96 | default | 13458.0 | 17750.0 | 1.319 | 1.319 | 1.315 |
| gemm | Float64 | TN | 32,24,96 | neon | 6812.5 | 8958.0 | 1.315 | 1.311 | 1.316 |
| gemm | ComplexF64 | CN | 31,24,96 | default | 24020.5 | 31562.5 | 1.314 | 1.314 | 1.319 |
| gemm | Float64 | TN | 96,96,96 | neon | 82353.5 | 107833.5 | 1.309 | 1.310 | 1.310 |
| gemm | Float64 | TN | 96,96,96 | default | 82375.0 | 107854.0 | 1.309 | 1.309 | 1.310 |
| gemm | Float64 | TN | 16,24,96 | neon | 3437.0 | 4500.0 | 1.309 | 1.315 | 1.303 |
| gemm | Float64 | TN | 16,24,96 | default | 3437.5 | 4479.0 | 1.303 | 1.315 | 1.297 |
| gemm | Float64 | TN | 8,24,96 | default | 1750.0 | 2270.5 | 1.297 | 1.309 | 1.286 |
