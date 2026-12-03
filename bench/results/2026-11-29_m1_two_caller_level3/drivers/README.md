# Packing and tile selection for Float32 left TRMM on Apple M1

Portable Fast's packed driver helped on square left, lower, non-transposed products at orders 128, 256 and 512. Without workspace the vectorized driver took 9–10% longer at 128 and 44–47% longer at 512. At order 65 the same driver used zero workspace and saved 4–6% across dense and padded inputs. This brackets a local crossover between 65 and 128. The square cases do not determine a cutoff for rectangular operands.

The table gives alternative-driver time divided by portable Fast time. Each range spans two input seeds. For the padded layout, both A and B have a leading dimension three elements larger than their row count.

| Order | Alternative | Dense ratio | Padded ratio | Fast workspace per caller |
| ---: | --- | ---: | ---: | ---: |
| 32 | Explicit Packed | 1.004–1.007 | 0.997–0.999 | 27,325 bytes |
| 64 | Explicit Packed | 1.000–1.003 | 0.988–0.997 | 51,901 bytes |
| 65 | Vectorized, no workspace | 0.958–0.960 | 0.944–0.954 | 56,581 bytes |
| 128 | Vectorized, no workspace | 1.095–1.098 | 1.086–1.096 | 151,741 bytes |
| 256 | Vectorized, no workspace | 1.245–1.258 | 1.248–1.262 | 544,957 bytes |
| 512 | Vectorized, no workspace | 1.469–1.469 | 1.439–1.448 | 940,221 bytes |

Portable Fast uses the unpacked path through order 64. At 32 and 64, explicitly selecting Packed still leaves the whole triangle inside a single diagonal block. The driver has no off-diagonal panel to pack there. The byte counts are workspace-query results. They describe how much the call requires the caller to supply and can exceed the bytes written for these flags.

Passing the NEON profile to Fast gave no consistent saving of 5% or more at any measured order across both layouts and seeds. At order 128, the four NEON/Fast ratios were 1.000–1.018. Changing between these existing policies does little to close that gap. The [backend comparisons](../README.md) used independent inputs and timed both libraries in the same process.

Each process timed 30 balanced pairs per alternative and an additional Fast/Fast control at order 128. All four control intervals were within 2% of equal time. Each process passed the bitwise comparison of the alternative outputs on the seeded finite inputs before timing. All 3,120 timed arms passed allocation and numerical checks for both callers. The [per-case data](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-29_m1_two_caller_level3/drivers/comparisons.csv) include paired 95% intervals, absolute times, workspace bytes, order and time splits, and counts of blocks favoring the candidate.

Calibration drift was 9.61% (trmm-dense-2081), 6.80% (trmm-padded-2081), 6.12% (trmm-dense-2087), 10.43% (trmm-padded-2087). All four sessions exceeded the 5% drift limit. Every sampled power state showed AC and Low Power Mode off. Timing differences at order 65 need measurements at neighboring dimensions and right-hand-side counts before changing a profile.

## Where Fast spends its time

Two further Julia processes sampled the dense Fast path. Each of two application threads repeatedly restored its own inputs and called TRMM for three seconds per order. The sampler retained stacks inside the call and classified each by its Julia frames, including inlined frames. The denominator excludes input restoration and stacks outside the call. The table gives the range across input seeds 2111 and 2113.

| Order | Diagonal tile groups | Packed rectangular update | Panel packing and negation | Input scaling |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 93.8–94.3% | 0% | 0% | 5.0–5.4% |
| 128 | 75.9–76.9% | 17.9–18.4% | 2.5–2.6% | 2.6–3.0% |
| 256 | 55.6–56.5% | 38.8–39.7% | 2.7–3.0% | 1.7–2.1% |
| 512 | 35.2–36.6% | 58.5–59.9% | 3.8% | 1.0–1.1% |

At order 128, shortening the vectors in the diagonal tiles reduced the full call time by 36.6% in a calibrated dense run. [Diagonal tile comparison](diagonal-tile/README.md) At order 512 the rectangular update is the larger target. These shares describe the InnerBLAS call alone. Estimating a speedup requires timing an implementation. Each distribution contains 3,449–3,610 retained stacks. Frames outside the four named groups account for at most 0.9%. [Profile sample counts](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-29_m1_two_caller_level3/drivers/profile/counts.csv)

## Reproduction

Copy `trmm_drivers.jl` outside the checkout and use revision `8450a370` with the benchmark manifest, native M1 Julia 1.13.0 and an InnerBLAS image built with one image thread. Set `script` to that copy's absolute path. Run the layout and seed pairs in separate processes from the measured checkout root.

```sh
for layout in dense padded; do
    JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --compiled-modules=existing --project=bench -t2 "$script" "$layout" 2081 2083
    JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --compiled-modules=existing --project=bench -t2 "$script" "$layout" 2087 2089
done
```

Run `python3 driver_summary.py | diff comparisons.csv -` in this directory to verify the records and reproduce the paired summaries.


To repeat the sampling on the same checkout and environment, copy `profile/profile_trmm.jl` outside the checkout. With `script` set to its absolute path, run from the checkout root.

```sh
for seed in 2111 2113; do
    JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1 julia --startup-file=no --compiled-modules=existing --project=bench -t2 "$script" "$seed" "/tmp/trmm-profile-$seed.toml"
done
```

Run `python3 profile/summary.py | diff profile/counts.csv -` from this directory to verify the archived profiles and reproduce the counts.
