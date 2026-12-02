# M1 package images with a precompile type preference

The `precompile_types = ["Float64"]` preference reduced the Apple M1 native library from 484,455,440 to 89,170,912 bytes, a saving of 395.28 MB (81.6%, decimal MB). Both images shared one Julia depot. A temporary application switched from Float64 to the four-type default, then repeated the switch. Each of the four processes required an existing cache. Both pairs reused the original file and native-library SHA-256. The package-image reuse and preference tests passed with both configurations. Aqua passed with the default configuration.

Each cell below gives the range of Julia compilation time across two fresh processes. Every call used dense inputs of order 37. The left lower triangular solve had nine right-hand sides. The Cholesky factorization and congruence used the lower triangle. The complex congruence computes `U*A*U'`. The oracle checked the solve residual, the reconstructed Cholesky product or the congruence against matrix multiplication. All 24 processes passed. Each second call, after restoring the inputs, added zero compilation. Both power observations bracketing each pair of calls reported AC and normal power mode.

| Public call | Type | Default image, seconds | Float64-only image, seconds |
|---|---|---:|---:|
| `trsm!` | Float64 | 0 | 0 |
| `potrf!` | Float64 | 0 | 0 |
| `trsm!` | Float32 | 0 | 16.94–17.28 |
| `potrf!` | ComplexF64 | 0 | 17.47–17.73 |
| `hecong!` | ComplexF32 | 4.67–4.90 | 42.98–44.14 |
| `hecong!` | ComplexF64 | 4.50–4.93 | 31.79–31.86 |

The first call excludes package loading, fixture construction and explicit workspace sizing. Even the full image compiles some complex congruence methods. A Float64-only application using either measured Float64 entry can take the smaller image without paying first-call compilation here. An application that regularly starts new processes for complex matrix operations pays the additional compilation in each process. Build time under mixed power conditions was excluded.

## Reproduction

The package source is `d0ffd27b`. Checkout `37e1b875` also contains the reproduction scripts and has the same package source. Use Julia 1.13.0 and a native Apple M1 target. Run from the repository root with Python 3.11 or later. Both applications must use the same first depot. The four loads in the cache check allow only existing compiled modules. The input seed is 7729 and the second trial reverses the order of the two images for every signature.

```sh
study=bench/results/2026-12-02_m1_precompile_types
out=$(mktemp -d)
julia --project=bench -e 'using Pkg; Pkg.instantiate()'
export JULIA_DEPOT_PATH="$out/depot:${JULIA_DEPOT_PATH:-$HOME/.julia}"
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1
python3 "$study/images.py" "$out" julia
python3 "$study/cache_switch.py" "$out/all" julia > "$out/switch.json"
python3 "$study/cold.py" "$out" julia
python3 "$study/verify.py" "$out"
```

To verify the archived trials, run `python3 bench/results/2026-12-02_m1_precompile_types/verify.py` from the repository root. Each record includes both wall and compilation time, the relative residual, power observations, target, and SHA-256 digests of the image and probe. Library sizes exclude Julia metadata and debugging symbols. The first-call timer excludes package startup.
