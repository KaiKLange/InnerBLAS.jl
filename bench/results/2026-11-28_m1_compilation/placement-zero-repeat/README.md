# Apple M1 image with padding 0

The rebuilt image from 3340f1f9 matched the reference and allocated zero bytes on all 1,974 public Level 3 cases. The SHA-256 digest of the restored outputs was `ebf523ca60efa985b55701b74e8bfa4020706111f9fd401f10eaebab0b6d7a0d`. 1 of 4 full timing processes on this image met the 5% calibration limit.

| Process | Calibration drift | Qualified |
|---:|---:|---|
| 1 | 19.88% | No |
| 2 | 1.78% | Yes |
| 3 | 10.45% | No |
| 4 | 18.34% | No |

The largest calibration changes in process order were memory update, memory sum, memory sum, memory copy.


The full-grid process repeated the 1,974 cases in shuffled and reverse order. The shorter follow-ups retained the same seeded operands, memory offsets and relative order for each type. Each follow-up ran in a fresh process against the same binary.

| Type | First drift | Second drift |
|---|---:|---:|
| Float32 | 7.67% | 1.32% |
| Float64 | 3.47% | 15.08% |
| ComplexF32 | 4.95% | 0.94% |
| ComplexF64 | 1.60% | 6.21% |

The native image occupied 483,723,248 bytes and used one image partition. The full grid covers seven orders from 2 to 128. These observations quantify process variation on this binary. Estimating the M1 placement limits requires comparisons across distinct padded images.

From a checkout of the repository on Apple M1 with Julia 1.13.0 and the benchmark environment installed, run `python3 placement.py /absolute/path/to/julia 0 OUTPUT --source 6cdf41fd47bc7af612c9096c4bf624f18292ab91` with JULIA_IMAGE_THREADS=1 and the active Julia depot in JULIA_DEPOT_PATH. The script builds and validates a temporary pinned checkout. Run `python3 verify.py` in this directory to recheck all archived rows, output and file hashes and calibration decisions.
