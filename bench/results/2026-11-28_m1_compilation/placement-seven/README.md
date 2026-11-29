# Apple M1 image with padding 7

The rebuilt image from 3340f1f9 matched the reference and allocated zero bytes on all 1,974 public Level 3 cases. The SHA-256 digest of the restored outputs was `ebf523ca60efa985b55701b74e8bfa4020706111f9fd401f10eaebab0b6d7a0d`. 1 of 4 full timing processes on this image met the 5% calibration limit.

| Process | Calibration drift | Qualified |
|---:|---:|---|
| 1 | 6.68% | No |
| 2 | 14.01% | No |
| 3 | 3.32% | Yes |
| 4 | 12.58% | No |

The largest calibration changes in process order were memory sum, memory sum, memory sum, memory fill.


The full-grid process repeated the 1,974 cases in shuffled and reverse order. The shorter follow-ups retained the same seeded operands, memory offsets and relative order for each type. Each follow-up ran in a fresh process against the same binary.

| Type | First drift | Second drift |
|---|---:|---:|
| Float32 | 9.26% | 11.97% |
| Float64 | 6.98% | 3.15% |
| ComplexF32 | 3.30% | 12.65% |
| ComplexF64 | 2.17% | 1.66% |

The native image occupied 483,739,280 bytes and used one image partition. The full grid covers seven orders from 2 to 128. These observations quantify process variation on this binary. Estimating the M1 placement limits requires comparisons across distinct padded images.

From the repository root on Apple M1 with Julia 1.13.0 and the benchmark environment installed, run `python3 bench/results/2026-11-28_m1_compilation/placement-seven/placement.py /absolute/path/to/julia 7 OUTPUT --source 6cdf41fd47bc7af612c9096c4bf624f18292ab91` with JULIA_IMAGE_THREADS=1 and the active Julia depot in JULIA_DEPOT_PATH. The script builds and validates a temporary pinned checkout. Run `python3 verify.py` in this directory to recheck all archived rows, output and file hashes and calibration decisions.

## Comparison with the unpadded image

The two images produced the same output digest. Each row compares the minimum per-case times from two processes that met the calibration limit. Full-grid processes are paired with full grids, and type-specific processes with slices of the same type. The percentiles describe variation across cases within one process pair.

| Grid | Unpadded run | Padded run | Cases | 10th percentile | Median padded/unpadded | 90th percentile |
|---|---|---|---:|---:|---:|---:|
| ComplexF32 | slice-ComplexF32-1.csv | slice-ComplexF32-1.csv | 609 | 0.9978 | 0.9997 | 1.0010 |
| ComplexF32 | slice-ComplexF32-2.csv | slice-ComplexF32-1.csv | 609 | 0.9970 | 0.9997 | 1.0009 |
| ComplexF64 | slice-ComplexF64-1.csv | slice-ComplexF64-1.csv | 609 | 0.9984 | 0.9998 | 1.0014 |
| ComplexF64 | slice-ComplexF64-1.csv | slice-ComplexF64-2.csv | 609 | 0.9983 | 0.9998 | 1.0015 |
| Float64 | slice-Float64-1.csv | slice-Float64-2.csv | 378 | 0.9971 | 0.9998 | 1.0025 |
| all | run-2.csv | run-3.csv | 1974 | 0.9971 | 1.0000 | 1.0021 |

Run `python3 compare.py` from this directory to verify the paired timings against the [unpadded image records](../placement-zero-repeat/README.md).
