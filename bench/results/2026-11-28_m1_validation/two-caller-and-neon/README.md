# Two-caller Level 3 and frozen Float32 NEON thresholds on the M1

All 3,332 recorded rows passed their result and allocation checks.
Calibration drift exceeded 5% in every session. These runs establish
coverage of the listed inputs. The performance choice remains open.

| Measurement | Sessions | Rows | Calibration drift |
|---|---:|---:|---:|
| Two-caller Float32 Level 3, five backends or algorithm choices | 10 | 2,340 | 5.67–65.50% |
| Two-caller Fast and OpenBLAS, shard 1 of 4 | 4 | 236 | 32.82–65.95% |
| Public Float32 NEON GEMM, three threshold choices | 4 | 756 | 12.11–40.98% |

The first two batches used two passes per backend. Shard 1 covered input
indices 1, 5, …, 233 on each pass, with input seed 1277 and order seed 1283.
The four frozen-threshold sessions used 21 fresh shapes, including short
inner dimensions and widths near 24. They exercised the shipped, fitted
and conservative profiles with dense and padded operands and one and two
callers. Each combination ran in three passes.

The commands and source revisions are in `sessions.json`. For the NEON
runs, extract `experiments.tar.gz` into a checkout of the recorded revision.
Use a native Julia 1.13.0 image with one image thread and one BLAS thread.
Run `python3 verify.py .` here to verify the archive hashes, source,
case coverage and numerical/allocation flags and to recompute calibration
drift from the original FMA and bandwidth measurements.

The [second Float32 Level 3 shard](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/two-caller-and-neon/library-shard-2/sessions.json) verified 59 cases in each of four processes. Fast had 15.91% and 1.90% drift, and OpenBLAS had 7.20% and 7.67% drift. The [first Float64 long-vector shard](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/two-caller-and-neon/streaming-shard/sessions.json) verified 22 cases in each of four processes. Both OpenBLAS passes met the 5% limit (3.05% and 2.73%). Both Fast passes exceeded it (6.53% and 7.07%). Neither shard yielded a same-pass timing comparison. From this directory, run `python3 verify_shards.py library-shard-2` and `python3 verify_shards.py streaming-shard` to check both results.

The [third long-vector shard](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/two-caller-and-neon/streaming-third/sessions.json) verified another 22 cases in all four processes. Fast had 7.73% and 5.24% drift. OpenBLAS had 11.42% and 0.86% drift. Both same-pass comparisons exceeded the limit in at least one process. Reproduce with `python3 verify_shards.py streaming-third`.

The [third Float32 Level 3 shard](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/two-caller-and-neon/library-shard-3/sessions.json) passed all 232 numerical and allocation checks. Fast qualified in one pass (4.90% drift). OpenBLAS exceeded 5% in both passes, so the shard yielded no paired timings. Run `python3 verify_shards.py library-shard-3` from this directory.

A [same-process comparison](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/two-caller-and-neon/paired-level3/sessions.json) paired Fast and OpenBLAS across three shuffled passes per case. It covered eight square GEMMs (NN and TN, orders 32, 64, 128 and 256) and eight left lower normal triangular products and solves (orders 32, 128, 256 and 512), all with two callers. All 96 rows passed result and allocation checks. The GEMM session had 5.40% drift and the triangular session 17.57%, above the 5% limit. Extract the experiments archive at revision `43070462` and run the recorded commands. Run `python3 paired-level3/verify.py` here to check the records.

The [four-case batches](paired-level3-halves/README.md) obtained a calibrated two-caller comparison for Float32 NN and TN GEMM at orders 128 and 256. OpenBLAS took 0.909 to 0.955 times the Fast time. The smaller GEMMs and triangular cases exceeded the drift limit.

The [fourth library shard](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/two-caller-and-neon/library-shard-4/sessions.json) passed checks on all 232 rows. OpenBLAS qualified once at 1.92% drift. Fast exceeded 5% in both passes. Across the four shards, the 59, 59, 58 and 58 cases cover input indices 1 through 234 exactly once per backend and pass. All 936 rows passed numerical and allocation checks. None of the four shards yielded a same-pass pair with both processes inside the drift limit. Run `python3 verify_shards.py library-shard-4` here to verify the fourth archive.
