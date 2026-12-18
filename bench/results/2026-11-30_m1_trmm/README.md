# Float32 triangular multiplication on Apple M1

For a 128 × 128 left, lower, non-transposed triangular multiply with a supplied workspace, changing only the packed diagonal tile reduced the full call from 65.65 to 41.65 µs on dense inputs and from 66.21 to 42.19 µs on padded inputs. Both single-caller sessions passed calibration. Two concurrent callers saw a similar reduction, from 66.78 to 42.43 µs on dense inputs in the earlier study. Each caller had its own output and workspace. [Single-caller pairs](diagonal/README.md) · [Two-caller pairs](../2026-11-29_m1_two_caller_level3/drivers/diagonal-tile/README.md)

**For a caller using the stock package**, explicit `Packed{4,2,6,1}` cut warm time by 32.3–32.6% at order 128. Its first call took 2.244 s on the stock image. With one caller saving about 21 µs per call, recovering that compilation cost takes about 105,000 more calls of the measured shape in the same process. A calibrated single-caller repeat measured 21.42 µs saved per call and gave the same break-even estimate. The experimental diagonal-only tile built into the package added 3.18–3.19 MiB (0.69%) to the native image and incurred zero measured first-call JIT time for this shape. [Public API example and first-call costs](public/README.md) · [Warm confirmation](public128/README.md) · [Independent image builds](images/README.md)

## What changes with the shape

Single-threaded OpenBLAS still took 29.04 µs where the narrow-diagonal candidate took 41.65 µs in a calibrated dense order-128 session. At order 512 OpenBLAS took 87–88% of the candidate time across one and two callers. [Matched OpenBLAS comparisons](library/README.md)

The candidate keeps the six-column grouping and gives each diagonal tile two four-lane row vectors in place of one 16-lane vector. It also reduces the number of rows per tile from 16 to eight. At order 512 the diagonal-only candidate still saved 18–19% on square matrices across native builds, but the public packed algorithm, which changes the rectangular tile as well, saved only 1–2% in the paired sessions. The narrow-diagonal mechanism was restricted to the left, lower, non-transposed Float32 path. The warmed packed-call times include packing, in-place updates and final scaling.

With seven right-hand sides, every stock Fast point estimate from order 65 through 256 favored the unpacked path. Individual intervals at 128 and 192 included equal time. With four right-hand sides at order 65, packing took 67–71% longer. With 32 right-hand sides, packing paid at order 96 and lost at order 80. With 96 right-hand sides it paid as early as order 80. These comparisons cover one and two callers and dense and padded column-major inputs. The timing baseline was the explicit vectorized algorithm without a workspace. [Packing crossover and held-out sizes](crossover/README.md) · [Narrow right-hand sides](thin/README.md)

Reducing the diagonal block order to 32 saved a further 2.5–3.0% at 128 × 128 for one caller, but cost 4.6–5.8% at 127 × 95. Four changes to the rectangular update gave no repeatable order-512 improvement beyond a few percent. The following comparisons isolate those choices in the packed driver. Each study includes complete input and measurement-order seeds, power samples, source patches, per-process estimates and compressed timing records.

| Driver choice | Measurements |
| --- | --- |
| Unroll the rectangular inner loop fourfold | [Unroll comparison](unroll/README.md) |
| Split its 16 rows between two shorter vectors | [Rectangular tile comparison](rowtile/README.md) |
| Reuse each packed row panel across column groups | [Panel traversal](rowfirst/README.md) |
| Add products directly using positive packed factors | [Rectangular arithmetic](addition/README.md) |
| Reduce the order of the diagonal blocks from 64 to 32 | [Diagonal block comparison](block32/README.md) |

## Interpreting and reproducing the measurements

All measurements used one Apple M1, Julia 1.13.0, a native M1 package image, one image-compilation thread and one BLAS thread. The package kernels ran on their calling threads. The machine was on AC power with Low Power Mode off. Other processes could use the laptop. The calibration probes before and after each session quantify the resulting variation. Tables retain the paired effect size and interval for each session, and identify sessions exceeding 5% drift. Absolute times come from sessions within that limit unless stated otherwise.

All 45,600 timed arms passed numerical and warm-allocation checks. Of the 56 paired sessions, 24 were within the 5% calibration limit. Nine repository test items passed 125,691 assertions for the diagonal-only candidate. The paired studies used 30 adjacent pairs per comparison in randomized, balanced order (15 AB and 15 BA). Each arm restored the inputs outside the timer and measured 12 rounds. With two callers, each round contributes the slower caller's time, and the arm reports the median of those 12 times. A ratio below one favors the second arm. The 95% interval describes the log ratios in that process. The four-build native-image measurements and fresh-process first calls have separate protocols. [Timing statistics](../2026-11-29_m1_two_caller_level3/summarize.py) · [Candidate regression checks](validation/README.md)

To repeat a paired comparison, copy the study directory outside the checkout.
Use a clean checkout of public commit `ac59e72f` and instantiate its benchmark
project. In the copy of `compare.jl`, change the source check from the
recorded prefix `be3e22b6` to `ac59e72f`. Keep the original script in the
results checkout for verification of its [archived digest](../revisions.md). Use the recorded native Julia configuration, a fresh output filename, and the caller count, layout and seeds in the study's `sessions.json`. The packing studies also take the corresponding grid name after the layout. For example, with `study` set to the absolute path of the copied `diagonal` directory:

```sh
export JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1
julia --startup-file=no --compiled-modules=existing --project=bench -t1 \
    "$study/compare.jl" dense 2207 2213 /tmp/trmm-diagonal-dense-2207.toml
```

To verify the archived data, run these commands from this report directory in the results checkout. Python 3.11 or later is required. The verifiers check record and source identities, shapes, paired execution order, numerical results, allocations, timing resolution, calibration and power samples before emitting the estimates.

```sh
for study in diagonal public crossover thin unroll rowtile rowfirst addition block32 library public128; do
    python3 -B verify_pairs.py "$study" | diff "$study/comparisons.csv" - || exit 1
done
(cd images && python3 -B verify.py | diff warm.csv -)
(cd public && python3 -B verify_cold.py)
(cd thin && python3 -B boundaries.py | diff boundaries.csv -)
```
