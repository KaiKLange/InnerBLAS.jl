# Packed GEMM block sizes with concurrent callers on M1

This report describes the recorded sources and settings. See the
[measurement guide](../README.md) for scope and the
[implementation guide](../../implementation_plan.md) for current behavior.


The alternating comparisons support keeping the default blocks for the
1024-square products tested here. For Float64 with `m = k = 1024`,
`n = 2048` and four callers, a 96 KiB A block with `nc = 1024` took 7–9%
less time than the default in two processes. It was 2–3% slower with one
caller. ComplexF64 showed no repeatable benefit from that choice. No kernel,
default or profile parameters were changed.

## Machine and method

Apple M1, macOS 14.4.1, Julia 1.12.7, four Julia threads. The source base was
`67a8cf5`. Each caller requested user-interactive QoS; all requests succeeded.
The [initial](power_start.txt) and [final](power_end.txt) readings show AC
power and a charged battery; the [AC settings](power_settings.txt) show
`lowpowermode 0`. The benchmark processes ran sequentially, before the tests.
Core residency, clock frequency and other processes' activity were not
measured.

Two processes ran the supplied [block grid](../gemm_callers_skylake-avx512_20261005/blocks.jl):
1024-square Float64 and ComplexF64 products, default and NEON tiles, 1, 2
and 4 callers, four A-block capacities and five values of `nc`. Each
configuration had five timed rounds after a warm-up, with private matrices
and workspace for every caller. Aggregate GF/s uses the median span from
the first caller's start to the last caller's finish. The results are
[run A](run_a.tsv), [run B](run_b.tsv) and [summary.csv](summary.csv).

The tiles `(W, R, NR, KU)` were `(8, 1, 6, 1)` for Float64 under both
labels, `(4, 1, 6, 1)` for default ComplexF64, and `(4, 2, 4, 1)` for
NEON ComplexF64. Thus the Float64 labels repeat the same algorithm in
different positions of the fixed-order grid.

At `n = 1024`, `nc = 1024`, `2048` and `4096` all use one block of 1024
columns. The TSV's B-capacity column is nominal `kc * nc * sizeof(T)`;
the active block is clipped to the matrix dimensions and padded to a whole
micro-panel. Its default size is about 2 MiB for Float64 and 4 MiB for
ComplexF64. Four Float64 B blocks occupy about 8 MiB, not 16 MiB. A, C and
other data also use cache space. A 2048-column case is needed to exercise
the full default Float64 B block, about 4 MiB per caller.

## Fixed-order grid

Default-block throughput divided by the best throughput in each grid, as
ranges across the two processes:

| Type and tile label | 1 caller | 2 callers | 4 callers |
| --- | ---: | ---: | ---: |
| Float64 default | 0.957–0.984 | 0.883–0.962 | 0.839–0.891 |
| Float64 NEON, same tile | 0.922–0.963 | 0.967–0.970 | 0.957–0.959 |
| ComplexF64 default | 0.977–0.984 | 0.913–0.951 | 0.887–0.914 |
| ComplexF64 NEON | 0.901–0.990 | 0.928–0.987 | 0.819–0.909 |

The large difference between the identical Float64 tiles shows why the
fastest row is insufficient evidence for changing parameters. The default
ComplexF64 tile was faster than the NEON profile tile in both processes at
the default blocks: 43.0–43.1 versus 35.4–38.8 GF/s with one caller, and
27.2–27.4 versus 20.6–24.0 GF/s per caller with four. This tile comparison
was not interleaved.

## Alternating confirmation

[`confirm.jl`](confirm.jl) compares five choices on the same matrices and
workspace for each caller: `(A KiB, nc)` of `(384, 2048)`, `(96, 256)`,
`(96, 512)`, `(96, 1024)` and `(192, 1024)`. It uses the default tile,
`m = k = 1024`, `n = 1024` or `2048`, and 1 or 4 callers. Before timing,
each caller checks that every candidate gives the same result as the
default. It rotates the candidate order through seven rounds. Both
processes completed all 280 samples and all equality checks.

The raw results are [confirmation A](confirm_a.csv) and
[confirmation B](confirm_b.csv). [confirmation.csv](confirmation.csv)
reports each candidate's median time ratio to the default, paired within
each round. Below one means the candidate is faster. For the most promising
choice, a 96 KiB A block and `nc = 1024`:

| Type | Columns `n` | 1 caller | 4 callers |
| --- | ---: | ---: | ---: |
| Float64 | 1024 | 0.983–1.005 | 1.012–1.016 |
| Float64 | 2048 | 1.020–1.026 | **0.912–0.932** |
| ComplexF64 | 1024 | 1.001–1.030 | 1.003–1.043 |
| ComplexF64 | 2048 | 0.993–1.000 | 1.032–1.047 |

The Float64 2048-column candidate was faster in 12 of 14 paired rounds.
Median wall times were 155 and 150 ms, versus 168 and 158 ms for the
default in the respective processes. The 7–9% figure is the median of the
paired ratios, so it differs slightly from the ratio of median times.
For this workload a caller can explicitly pass
`Packed{8,1,6,1}(48, 256, 1024)` instead of the default
`Packed{8,1,6,1}(192, 256, 2048)` with a suitably sized workspace.
Both use the same `kc` and give the same results in the checks.

Other apparent grid wins did not repeat consistently. For example,
Float64 at 1024 columns and four callers with `(96, 256)` had paired time
ratios of 0.876 and 1.063. For ComplexF64 the small blocks were generally
equal or slower, including the 2048-column case. Total block footprint
alone therefore does not predict the fastest parameters. Some raw rounds
contain large stalls; neither GC events nor hardware counters were
recorded. These measurements support a workload-specific option, not a
general change to the M1 profile or the machine-independent defaults.

## Validation

After all timing runs, the relevant GEMM, profile, harness and assembly-tool
tests passed on this M1 with four Julia threads and bounds checks forced on:
20 test items, 41,620 assertions. The [test log](tests.log) records the run.
Both Python summaries also validated the complete input grids.

```julia
using Pkg
Pkg.test(test_args=["gemm!: BySize", "gemm!: Packed", "gemm profiles",
                    "harness:", "assembly instruction counts"],
         julia_args=["--check-bounds=yes", "--threads=4"])
```

## Reproduction

From the repository root, run each Julia command twice, replacing `a` by
`b` for the second process. Keep benchmark processes sequential:

```sh
julia --startup-file=no --project=bench -t4 \
    doc/measurements/gemm_callers_skylake-avx512_20261005/blocks.jl \
    1,2,4 neon > run_a.tsv
julia --startup-file=no --project=bench -t4 \
    doc/measurements/gemm_callers_m1_20261005/confirm.jl > confirm_a.csv
python3 doc/measurements/gemm_callers_m1_20261005/summarize.py \
    run_a.tsv run_b.tsv > summary.csv
python3 doc/measurements/gemm_callers_m1_20261005/summarize_confirm.py \
    confirm_a.csv confirm_b.csv > confirmation.csv
```
