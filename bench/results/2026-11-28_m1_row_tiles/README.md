# Row-panel loads in a Float32 GEMM tile on Apple M1

A row panel reads the transposed left operand of an unpacked matrix product.
Its inner block size, KB, controls how many consecutive elements the tile
loads from each row. In a warm Float32 tile, KB = 1 took 0.776 times the
default time at inner dimension 63 and 0.790 times at 129. The register tile,
input layout, dimensions and scalar arguments were identical across candidates.

| KB | Stack references | Vector FMAs | Time/default at 63 | Time/default at 129 |
|---:|---:|---:|---:|---:|
| 1 | 0 | 24 | 0.776 | 0.790 |
| 2 | 30 | 48 | 0.956 | 0.970 |
| 4 | 61 | 96 | 0.921 | 0.929 |
| 16 (default) | 363 | 384 | 1.000 | 1.000 |

The instruction counts are static counts in the innermost loop with the
most vector FMAs. The amount of unrolling differs. The elapsed times include
the full tile, its loop remainder and its output stores. The experiment
cannot isolate the cost of a single stack reference or predict the full
matrix product, which also includes dispatch, panel traversal and edge tiles.

## Checks and timing

Julia 1.13.0 on native Apple M1 compiled the specializations at revision
32161da with one image partition. Every variant overwrote a NaN-filled tile
with the exact product of small signed integer-valued operands. All 336 rows
passed the numerical and zero-allocation checks. The scripts kept all backing
arrays alive across the pointer calls.

Short single-call samples on the approximately 41 ns timer included Float64
medians of just four ticks. The reported timings use 128 independent
overwrites per sample. Each ratio is the geometric mean of three shuffled
within-pass median time ratios on inputs from seed 1213. Float32 drift was
2.64%. The other three batched sessions exceeded 5%. All attempts, including
the single-call sessions, are in the archive. Whole-call measurements and
fresh accepted inputs are needed before setting an M1 code-generation limit.

## Reproduction

Extract experiments.tar.gz into a checkout of revision 32161da. Use the
benchmark environment, one image partition and the Julia arguments from
sessions.json, replacing REPO with the checkout directory. The final path
selects the output directory for the compiler listings. Run
`python3 verify.py` in this report directory to verify every raw-record
checksum and reproduce each ratio. The compressed listings contain the
assembly of the batched-session tile specializations.
