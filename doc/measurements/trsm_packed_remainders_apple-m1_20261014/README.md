# Packed TRSM remainder groups on Apple M1

The packed update applies one exact-width tile to the final column group.
The broadcast panel keeps its original NR-element packed stride; changing
the tile width does not change the panel layout. Partial row panels retain
masked stores. Every output receives the same operations in the same order.

## Measurement

`probe.jl` uses StableRNG seed 931, four BLAS types, left/lower/N/nonunit
solves, orders 300 and 600, and 1/2/4/5/6/7/11/12 right-hand sides. Diagonals
are 2k+2 and alpha is 0.75. Each process validates 128 packed/unpacked cases
against Reference bitwise and checks zero warm allocation. Timed calls include
copying the same right-hand side before solving. Six alternating pairs of
20-ms Chairmarks trials supply median sample times. Bounds checks are automatic.

`baseline.toml` and `grouped.toml` retain every trial and source/script hashes;
`grouped.patch` describes the production change relative to the baseline.
The following candidate/baseline ratios cover partial groups wider than one
(2/4/5/11 columns); values below one favor grouping.

| Type | Minimum | Median | Maximum |
|---|---:|---:|---:|
| Float32 | 0.709 | 0.867 | 0.940 |
| Float64 | 0.644 | 0.833 | 0.945 |
| ComplexF32 | 0.644 | 0.838 | 0.953 |
| ComplexF64 | 0.575 | 0.790 | 0.946 |

Cases with 1/6/7/12 columns retain one-column or full-width remainder work.
Their median ratios are 1.004/1.001/1.009/1.000 by type, with extrema
0.973–1.082. Shared-host noise and changed code placement remain possible;
these controls do not demonstrate a universal speedup. Packing remains slower
than unpacked execution on every narrow case in this N-form sample, so packing
selection needs its own measurements after grouping.

Julia 1.13.0, Apple M1, one Julia thread. One-minute load snapshots are
4.15→4.06 for baseline and 3.36→2.62 for grouped, including compilation.
No test or separate compilation process ran concurrently with these timings.
There is no affinity, thermal control or x86 measurement. CPU name describes
the host, not an identified package-image variant. No hostname is collected.

## Reproduction

From the repository root with the benchmark environment instantiated:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto \
  doc/measurements/trsm_packed_remainders_apple-m1_20261014/probe.jl grouped-repeat
```

The label selects the output filename, not the implementation. Reverse the
saved patch in a separate checkout to reproduce baseline; verify the recorded
source hashes. Preserve records before rerunning. This comparison measures
whole solves; it does not isolate each update tile's throughput.

## Compilation cost

The one-partition, bounds-checked package image grows from 114,034,400 to
116,167,856 native-file bytes (1.87%). Serialized cache-file bytes change from
609,750 to 609,213. These are entire file sizes, not executable-text sizes;
debug bundles are excluded. The baseline is the existing cache on the same
Julia build and environment; the grouped image is rebuilt. No precompile-time
comparison is claimed. The fresh-process precompiled-call reuse item passes.
The recorded image sizes describe this change on the preceding working tree,
not a clean release or the cost of other pending changes.

All 278,484 assertions in seven TRSM items pass with forced bounds and four
threads, including 7,680 dedicated remainder/guard assertions and allocation
analysis. Test bodies run in isolated modules outside ReTestItems; this does
not certify its orchestration. Use `Pkg.test(test_args=["^trsm!"],
julia_args=["--check-bounds=yes", "--threads=4"])` for the supported runner.

The combined production TRSM choices pass all nine TRSM item bodies (303,483
assertions) with bounds checks forced on, including allocation analysis. The
protected-memory child passes 69,728 assertions. These are local checks on the
combined tree, separate from each candidate's timing-process validation.
