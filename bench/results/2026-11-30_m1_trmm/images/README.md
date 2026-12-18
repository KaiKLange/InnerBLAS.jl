# Compiled package images and first calls

Building the narrower Float32 diagonal tile into InnerBLAS added 3.18–3.19 MiB (0.69%) to the native M1 package image and 233 bytes to its Julia cache. The order-128 Float32 call triggered zero measured JIT compilation across all 20 fresh processes. Each first call ran after package loading, operand preparation and the workspace query. The build and resident-memory measurements varied appreciably even between the two parent builds.

| Build order | Source | Native bytes | Julia cache bytes | Build (min) | Peak RSS (GiB) | Median load (ms) | Median first call (ms) |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | Parent | 483,753,200 | 1,976,704 | 14.44 | 1.77 | 477.64 | 0.304 |
| 2 | Candidate | 487,095,088 | 1,976,937 | 11.85 | 2.64 | 468.02 | 0.280 |
| 3 | Candidate | 487,094,240 | 1,976,937 | 11.95 | 2.74 | 470.79 | 0.287 |
| 4 | Parent | 483,757,088 | 1,976,704 | 11.60 | 2.66 | 468.35 | 0.315 |

Each binary passed 1,974 Level 3 numerical and warm-allocation checks across all four BLAS element types. All four produced the same output digest. Each first-call probe also compared all 128 × 128 output elements with the reference and checked warmed allocation. [Build and probe records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/images/results.json)

## Warm calls on the native images

These ratios divide the candidate time by the parent time. They use a geometric mean over two builds and two input seeds per version. Each process timed its cases in three shuffled passes, using the median of the three per-case times. Rows below use a non-unit lower triangle. Four of the 16 timing processes met the 5% calibration limit. These comparisons across processes complement the adjacent-arm [one-caller trials](../diagonal/README.md).

| Matrix rows × RHS count | One caller, dense | One caller, padded | Two callers, dense | Two callers, padded |
| --- | ---: | ---: | ---: | ---: |
| 65 × 7 | 0.780 | 0.793 | 0.785 | 0.793 |
| 96 × 33 | 0.618 | 0.619 | 0.641 | 0.626 |
| 127 × 95 | 0.654 | 0.658 | 0.661 | 0.657 |
| 128 × 128 | 0.632 | 0.633 | 0.632 | 0.636 |
| 129 × 131 | 0.687 | 0.690 | 0.689 | 0.691 |
| 256 × 256 | 0.720 | 0.733 | 0.734 | 0.734 |
| 512 × 512 | 0.821 | 0.824 | 0.810 | 0.813 |

Unit-diagonal ratios ranged from 0.612 to 0.818 over these shapes, layouts and caller counts. The six order-128 controls using the upper triangle, transpose or right side had ratios from 0.998 to 1.001. Every timed arm passed its numerical and warmed allocation checks. [Per-build times and calibration](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-30_m1_trmm/images/warm.csv)

## Reproduction

To verify the archived runs, retrieve the data with `dev/records.sh` from
the repository root. Then run `python3 -B verify.py | diff warm.csv -`
from this directory. The verifier checks the original builder's checksum,
the inputs, power samples and numerical results before reporting timings.

To build new images, use a full clone and run the commands below from the
repository root. Set `JULIA_DEPOT_PATH` to a depot with the benchmark
dependencies installed. Set `julia_bin` to the Julia executable and `out`
to a new directory path. The copy uses the [public revision](../../revisions.md)
of the recorded parent. Leave the archived builder unchanged.

```sh
study=bench/results/2026-11-30_m1_trmm/images
scratch=$(mktemp -d)
cp "$study/"*.jl "$scratch/"
sed 's/be3e22b6143c76eb52b6f64f32482702a5f8c824/ac59e72f023da1ecfebb22543e59e22135cffa5b/g' \
    "$study/build.py" > "$scratch/build.py"
python3 "$scratch/build.py" "$julia_bin" "$out"
```

The builder extracts the pinned sources, patches each candidate and
compiles each image in a fresh depot. It checks which cache each probe
loads and uses macOS `time -l` to measure build time and peak memory.
The original runs used Julia 1.13.0, native Apple M1 code, one image
thread, AC power and Low Power Mode off.
