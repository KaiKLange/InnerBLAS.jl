# Apple M1 arithmetic digest and weekly sweeps

On an eight-core Apple M1, revision `c41506964e2ec8f1944561b93b36dad2d3305559`
produced 152,026 distinct arithmetic digests with zero exceptions. The three
targeted test selections and all eight weekly sweep shards passed. The run used
Julia 1.13.0 and LLVM 20.1.8. Each job ran alone.

## Arithmetic digest

The [compressed baseline](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/c415069_apple-m1.tsv.gz) contains one SHA-256 per
named case and a footer identifying the clean source tree. The uncompressed
TSV is 18,816,225 bytes and its SHA-256 is
`f24744ceb752d9f71312b8cecad1158ae123f09c285904eae8ab547d35f041d7`.
The gzip archive is 1,334,629 bytes. Decompression reproduced the full TSV
byte for byte. The digest reader verified the case count, unique names,
source identity and aggregate checksum. A cross-machine comparison still
requires independent results from the same revision.

To compare a new host, save the archive outside the checkout before selecting
the measured revision. Unpack it into a separate reference directory and run
the full catalogue with the committed benchmark manifest and one Julia thread.
The [digest instructions](../../../dev/digests/README.md) describe generation
and comparison by case name. The M1 run used one BLAS thread and
`JULIA_IMAGE_THREADS=1`.

## Validation

The targeted selections ran in the test process with two Julia threads and forced bounds
checks. QR factorization passed 20,907 assertions in 12
items, QR pullbacks and Enzyme rules passed 1,189 in five items, and IAMAX
passed 307,208 in six items.

The weekly sweep passed 580,456 assertions across 312 distinct items. The
completed names matched the checkout's sweep inventory exactly once. Each
shard used one worker with two Julia threads and one BLAS thread. Times
include test discovery, worker startup and compilation with the available
package images. They exclude environment installation and package-image
construction. They establish local durations only.

| Shard | Items | Assertions passed | Minutes |
| ---: | ---: | ---: | ---: |
| 1 | 38 | 46,818 | 67.9 |
| 2 | 41 | 52,640 | 50.3 |
| 3 | 39 | 46,627 | 40.1 |
| 4 | 28 | 32,501 | 42.0 |
| 5 | 40 | 191,441 | 53.9 |
| 6 | 33 | 78,202 | 45.1 |
| 7 | 47 | 56,015 | 70.7 |
| 8 | 46 | 76,212 | 46.6 |

The longest single item took 741.6 seconds and checked allocations with
reinterpreted ComplexF64 operands. Two ComplexF32 TRSM candidate tests took
575.0 and 554.8 seconds, respectively. Both spent over 99% of their time
compiling. Changing the number of matrix sizes alone would leave most of
that cost in place. The [per-item timings](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/sweep-items.txt) retain the
ReTestItems compilation and GC figures. To recompute the shard totals from
the individual item durations, run the following from the repository root.

```sh
julia dev/shard_loads.jl 8 bench/results/2026-11-28_m1_validation/sweep-items.txt
```

To repeat the sweep with the package test environment, run each of the eight
shards in order. The recorded run used a prepared test environment pointing
to this checkout and passed `--compiled-modules=existing` to the test driver.

```julia
using Pkg
for shard in 1:8
    Pkg.test(; test_args=["--sweep", "--workers=1", "--shard=$shard/8"],
             julia_args=["--check-bounds=yes", "--threads=2"])
end
```

The [NEON profile sweep](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-11-28_m1_validation/profile96-sweep/shards.csv) passed all 312 items and 580,456 assertions across eight shards after the ComplexF32 packing threshold changed in `43070462`. The completed item names in each shard match the baseline inventory. The test, kernel and extension sources matched the profile revision for every shard. The table retains each checkout revision, its elapsed time and its log checksum.

macOS recorded battery use during shard 4. Shard 5 ran during interactive laptop use. These elapsed times include test discovery, compilation and memory-triggered worker restarts. The final three shards ran serially on one M1 with forced bounds checks, one worker and two Julia threads.

| Shard | Items | Assertions | Elapsed minutes | Memory-triggered worker restarts |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 38 | 46,818 | 69.5 | 38 |
| 2 | 41 | 52,640 | 70.7 | 41 |
| 3 | 39 | 46,627 | 65.5 | 39 |
| 4 | 28 | 32,501 | 69.6 | 28 |
| 5 | 40 | 191,441 | 101.8 | 40 |
| 6 | 33 | 78,202 | 65.3 | 33 |
| 7 | 47 | 56,015 | 103.3 | 47 |
| 8 | 46 | 76,212 | 90.3 | 46 |

The eight jobs occupied the machine for 10.60 hours in total. Shard 7 was longest at 103.3 minutes. The range across local runs was 65.3–103.3 minutes. Linux CI has its own memory limits, package-image costs and runner load.

Run `python3 profile96-sweep/verify.py` here to verify the retained item names, assertion totals and log hashes.
