# Float32 TRMM diagonal tile at order 128 on Apple M1

With two concurrent callers multiplying dense 128 × 128 matrices, changing the diagonal tile cut the full `trmm!` call from 66.78 to 42.43 µs in the session that passed calibration. The paired time ratio was 0.634 (95% interval 0.630–0.638), a 36.6% reduction or 1.58× speedup. The operation was a left, lower, non-transposed Float32 triangular multiply with a stored diagonal, a supplied workspace and α = 0.7.

Current `Fast()` uses one 16-lane vector per column of the packed driver's diagonal tile. The candidate uses two four-lane vectors, covering eight rows per tile, with the same six-column grouping. A four-lane Float32 vector fits in one NEON register. Shortening the vector reduces the number of steps that need lane masks along the diagonal. This comparison measures the combined change to vector width and row count. Both paths use the same public entry point, packing, rectangular update, scaling and workspace size. The [candidate patch](candidate.patch) applies to a temporary copy of the measured source.

## Order-128 results

The two time columns give the median across 30 blocks. Each block reports the median of the slower caller's time in each round. The ratio and its interval use the log of each matched pair. A ratio below one favors the candidate.

| Layout | Input seed | Fast (µs) | Candidate (µs) | Paired ratio (95% interval) | Candidate wins | Calibration drift |
| --- | ---: | ---: | ---: | --- | ---: | ---: |
| Dense | 2137 | 66.78 | 42.43 | 0.634 (0.630–0.638) | 30/30 | 3.57% |
| Dense | 2143 | 66.67 | 42.49 | 0.637 (0.637–0.638) | 30/30 | 10.48% |
| Padded | 2137 | 70.42 | 45.57 | 0.591 (0.518–0.674) | 29/30 | 5.52% |
| Padded | 2143 | 67.73 | 42.91 | 0.634 (0.631–0.638) | 30/30 | 10.62% |

The padded cases used leading dimensions of 131 for both matrices. All four order-128 intervals favored the candidate, and so did both measurement orders in each session. Three sessions exceeded the 5% calibration drift limit. The first padded session had particularly wide intervals, including for two copies of the original code. Its median paired candidate/Fast ratio was 0.640. All sampled power states showed AC power and Low Power Mode off.

Each process also measured an unchanged copy compiled from source in the same way as the candidate. At order 128 its geometric mean time was within 2% of the installed package in each session. The candidate beat this control in all 120 pairs. With ragged dimensions, candidate/Fast ratios ranged from 0.629 to 0.663 for a 127 × 95 right-hand side and from 0.687 to 0.729 for 129 × 131. [Full comparisons](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-29_m1_two_caller_level3/drivers/diagonal-tile/comparisons.csv)

## Correctness and scope

On each timed shape, the candidate and control gave the same Float32 bits as the installed package for every output element before timing. All 1,200 timed arms passed the numerical checks on both callers and allocated zero bytes in warmed kernel calls. A separate bounds-checked run compared whole outputs with `Reference()` across 480 cases covering row and column tails, padded outputs, unit and stored diagonals, signed zero, infinities and NaNs. [Reference comparisons](check.jl)

The [one-caller and native-image measurements](../../../2026-11-30_m1_trmm/README.md) report the cost of the extra specialization and compare rectangular updates at order 512. Choosing a portable profile still requires measurements on other CPUs. [Earlier TRMM stack samples](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-29_m1_two_caller_level3/drivers/profile/counts.csv)

## Reproduction

For a new run, use public commit `2c7d3d2d` and replace the recorded
prefix `5754592f` in the **copy** of `compare.jl` with `2c7d3d2d`.
The archived results retain the original prefix. See the
[revision index](../../../revisions.md).

Use Julia 1.13.0 on an Apple M1 with two Julia threads and a native M1 InnerBLAS package image built with one image thread. Copy this directory outside the checkout, set `study` to the copy's absolute path and run from clean revision `5754592f` with its benchmark manifest. Each command needs a fresh output filename.

```sh
export JULIA_IMAGE_THREADS=1 OPENBLAS_NUM_THREADS=1
for layout in dense padded; do
    julia --startup-file=no --compiled-modules=existing --project=bench -t2 "$study/compare.jl" "$layout" 2137 2141 "/tmp/trmm-$layout-2137.toml"
    julia --startup-file=no --compiled-modules=existing --project=bench -t2 "$study/compare.jl" "$layout" 2143 2153 "/tmp/trmm-$layout-2143.toml"
done
julia --startup-file=no --compiled-modules=existing --check-bounds=yes --project=bench -t2 "$study/check.jl"
```

The benchmark interleaves the five comparisons and balances the order of the two arms (15 AB, 15 BA). Each arm restores private inputs outside the timer and measures 12 synchronized rounds. Each interval describes one process. An exploratory run with incomplete cache calibration was excluded before the four confirmation sessions. Run `python3 -B summarize_diagonal.py | diff comparisons.csv -` in this directory of the results checkout to verify the archived records and reproduce the table.
