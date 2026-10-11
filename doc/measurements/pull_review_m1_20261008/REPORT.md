# Review of eff4a3d to fbe67a8 on Apple M1

## Findings

### P2: the new widths double the first call of the profile algorithms

The three tile commits compile code for every width below the tile's:
`gemm_narrow!` (`src/level3/gemm/unpacked.jl:188–198`) and
`rank_k_small_last!` (`src/level3/syrk/unpacked.jl:162–170`) a tile for each
width from NR − 1 to 1, and `last_group` (`src/level3/trsm/unpacked.jl:78–88`)
a whole group solve for each width, for every pair of flags. Their messages
state the cost as package-image size only: 91.4 → 106.0 → 110.4 → 124.2 MB
on the Xeon. The specialization budget of the plan
(`doc/implementation_plan.md:937–942`) asks after such changes also for the
precompilation time, the load time and the time of the first call of each
kernel, "and a change that adds many states its cost in these quantities".
The latest budget record is from 2026-10-05.

The first call is where callers of the profiles pay. The image holds the
default algorithms only (`doc/implementation_plan.md:1631–1632`), so an
algorithm of `gemm_profile` or `Tuned()` compiles at its first call. With
both sources compiled at run time in fresh processes, these first calls took
2.07 times as long in total, 41.3 → 85.4 s over the 12 measured:

| First call, all flags | eff4a3d | fbe67a8 | Ratio |
| --- | ---: | ---: | ---: |
| gemm!, Float64, `:neon` | 0.88 s | 1.79 s | 2.03 |
| syrk!, Float64, `:neon` | 0.26 s | 0.75 s | 2.93 |
| trsm!, Float64, `:neon` | 1.41 s | 2.57 s | 1.82 |
| gemm!, ComplexF64, `:neon` | 5.94 s | 8.92 s | 1.50 |
| trsm!, ComplexF64, `:neon` | 5.16 s | 7.56 s | 1.46 |
| trsm!, Float64, `:avx512` | 4.35 s | 13.38 s | 3.08 |
| gemm!, ComplexF64, `:avx512` | 9.21 s | 18.91 s | 2.05 |
| trsm!, ComplexF64, `:avx512` | 10.01 s | 21.80 s | 2.18 |

The other quantities of the budget, with each commit built the same way in a
temporary depot on this machine: the image grew from 89.1 to 124.6 MB, its
precompilation from 99 to 152 s, and loading it from 0.205 to 0.230 s
(median of 7 processes in alternating order).

Record the budget (`bench/budget.jl`) for afa1260, 2ddf90d and fbe67a8, and
state the first-call cost next to the image growth in the plan. Whether
every width needs its own specialization, a tile for gemm! and syrk! and a
whole group solve for trsm!, is then a trade-off that the record can show.

### P3: on the M1 the tiles slow ComplexF64 triangles of 5 rows with a short inner dimension

`small_tiles` (`src/level3/syrk/unpacked.jl:180–182`) sends a ComplexF64
triangle of 5 rows to `rank_k_small!` with either form of `op(A)`; with the
4 elements of the default complex vector it takes two pieces of rows. The
rule was measured on the Xeon. On the M1, with both sources compiled at run
time in one process, `herk!` with `op(A)` transposed and an inner dimension
of 16 takes 1.30 times as long (245 → about 320 ns), and with `op(A) = A`
1.09 times (339 → about 370 ns); image against image gives 1.29 and 1.09.
With an inner dimension of 96 they take 0.62 and 0.70 of the time. In the
Xeon record of 2ddf90d the transposed case took 311 → 255 ns. Every other
order from 1 to 6 in the same comparison takes 0.33 to 1.05 of the time.
Since the default is the same on every machine, this is a trade-off to state
in the comment of `small_tiles`, or to settle by a condition on the inner
dimension for orders above `W`.

### P3: the gemm! docstring keeps the thresholds that b2c9ab4 replaced

`src/level3/gemm.jl:42–44` documents Float64 packing "from 12 rows of `C`
and `64^3` multiply-adds" with `op(A) = A` and "from 6 rows, 2 columns and
`16^3` multiply-adds" with `op(A)` transposed. b2c9ab4 changed these to 24
rows, 16 columns and `64^3`, and to 6 rows, 6 columns and `16^3`
(`src/tuning.jl:245`), and updated the plan
(`doc/implementation_plan.md:1539–1541`) but not the docstring. Nearby,
`src/level3/syrk/unpacked.jl:11–12` and `:107–108` still say that the
columns after the groups of NR are taken one at a time, "as in `gemm!`".
Neither driver does so now: `rank_k_tiles!` (line 109) takes them by tiles
of NR columns that end at column n, and since afa1260 `gemm!` takes fewer
than NR columns by one tile of that many.

### P3: the tests reach few of the new widths

In `test/gemm_tests.jl:95` the tiles of several vectors take n in
`(0, 1, NR, 3NR + 1)`, and a product of NR columns or more never reaches
`gemm_narrow!` (`src/level3/gemm/unpacked.jl:173–178`). The tiles of 2 to
NR − 1 columns therefore run in the tests with the default tile of one
vector (the accuracy test, line 43) and, with two vectors, for 3 columns
only (`small` of `test/gemm_bysize_tests.jl:31–35`); widths 2, 4 and 5 with
several vectors, as the `:avx512` tile (R = 4) takes them, do not run. The
left trsm! test (`test/trsm_tests.jl:162`) takes 1, 6 and 9 columns: with the
default NR = 6 the last group has 1 or 3 columns, which the halving groups
also had, and of the widths that fbe67a8 changed only 4 columns with NR = 5
runs. The bit checks of this review covered all of these widths without a
failure; n in `2:(NR - 1)` in the first loop and 1 to `2NR + 1` columns in
the second would keep them covered.

## Improvements and previous findings

The reviewed paths give the bits of the reference kernel on this machine:
505,348 comparisons over the four BLAS types, the default with and without
a workspace, the `:neon` and `:avx512` algorithms and extra tiles, with
unread operands NaN, found no difference, and the previous source gave the
same bits. None of 212,096 calls read or wrote outside its arrays or
workspace, each placed against an inaccessible page at its start or at its
end.

On this M1 the new tiles take a large share of the time off (paired with
the previous source, median of 4 rounds, geometric mean over types,
algorithms, sizes and flags):

| Change | New code: mean (range) | Unchanged sizes: mean |
| --- | ---: | ---: |
| gemm!, 2 to NR − 1 columns (afa1260) | 0.46–0.71 (0.24–0.83) | 0.96–1.00 |
| syrk!/herk!, small orders, `op(A) = A` (2ddf90d) | 0.36–0.75 | 0.99 |
| syrk!/herk!, small orders, transposed | 0.66–0.90 | 0.95–1.00 |
| left trsm!, changed column counts (fbe67a8) | 0.40–0.65 (0.19–0.89) | 0.95–0.97 |

For example, Float64 `A*B` with m = k = 96 and 4 columns took 2417 ns
against 6625. Products with both operands transposed do not take the new
tiles and are unchanged (0.96–0.97). The transposed ComplexF64 group
(0.84–0.90) includes the image effect described under Evidence and limits.

The retuned thresholds of b2c9ab4, chosen on the Xeon, also suit this
machine. On the 382 shapes of the Xeon record where the old and new
thresholds choose differently, the new choice took 0.72 of the time in total
(29.1 → 21.0 ms) and was the faster one on 70% to 100% of the shapes of each
group; by group the geometric mean is 0.37 to 0.84 (Xeon 0.72 to 0.94). The
largest losses are ComplexF32 products with `op(A)` transposed and few rows
that the new `a_rows` threshold packs, up to 1.79 times as long (m = 6,
n = 30, k = 21: 1.20 → 2.15 µs). In that group the new choice is the faster
one on 75% of the shapes (0.76 overall), so a `:neon` entry measured on this
machine could do better than `:default` for it.

a81e178 resolves `Sided` and `Tuned` algorithms of a side of trsm!, with
tests of nested `Sided` and of `Tuned` as a side. The scoring scripts that
bb5e6d9 and 84b55cf repair run on this machine, and those of
`trsm_left_skylake-avx512_20261008` and `trsm_right_skylake-avx512_20261008`
reproduce the rows of their READMEs (12 of 12 and 5 of 5, one printed with
a digit less), as 84b55cf intends for a host other than the Xeon
(`score_trsm_*.txt`).

The 2026-10-02 findings were addressed before eff4a3d: 130051f repeats the
gemv! remainder blocks for every unroll count and validates the workspace
dimensions with checked arithmetic (`src/level2/gemv.jl:115–119`), 6ab3f8d
keeps unaligned loads in asum and realigns dot from 64 KiB only, and 8360dc9
sweeps the defaults as candidates and seeds the inputs by workload. The nrm2
changes since then were not measured again here.

Review dimensions: correctness holds on every checked path; performance has
the gains above and the M1 crossover of `small_tiles`; maintainability needs
the budget record, the docstring and the coverage of the new widths. No
security issue was identified.

## Evidence and limits

Source baseline: eff4a3d. Current source: fbe67a8 (7 commits: afa1260,
2ddf90d, a81e178, bb5e6d9, 84b55cf, b2c9ab4, fbe67a8). Apple M1 MacBook Air
with 8 GB of memory, macOS 14.4.1, Julia 1.12.7, one Julia thread, one BLAS
thread, native target, Low Power Mode on, on battery, unpinned and with the
desktop active. Memory was short throughout: 16.3 to 19.1 GB of swap in use,
with two Julia language servers of the editor running. The Xeon records use
Julia 1.13.0, which the compat entry of the package asks for; this machine
runs 1.12.7 from its existing manifest. These are paired regression
measurements, not peak rates.

- Paired timings (`pairs.jl`): eff4a3d as a module compiled at run time and
  fbe67a8 from its package image in one process, on the shapes of the Xeon
  records of the three tile commits, with the unpacked algorithms of the
  default and of `:neon`, 4 rounds in alternating order. Each timing is the
  least of the Chairmarks samples (12 ms) of batches of calls restored before
  each batch; the statistic is the median of the per-round ratios. All
  3,112 output pairs agreed bit for bit (`*_checks.csv`), and no timed call
  allocated.
- Small triangles (`focus.jl`): both sources compiled at run time and one
  package image in the same process, orders 1 to 6, 6 rounds in rotating
  order; once with the image of fbe67a8 (`focus.csv`) and once, in another
  process, with that of eff4a3d (`focus_before_image.csv`), the images
  compared through the shared run-time baseline. In both images,
  transposed ComplexF64 `herk!` of 1 to 3 rows with an inner dimension of 16
  runs 1.16 to 1.46 times as long as the same source compiled at run time.
  This gap is older than the reviewed commits, and it is why `syrk.csv`
  shows orders 1 and 2, whose code is unchanged, slower (up to 1.52); image
  against image they take 0.97 to 1.03 of the time. It may deserve a look of
  its own. `focus_v1.csv` is a first run whose closures looked the kernel
  up at each call, which added about 60 ns per call; it is kept but not
  used.
- First calls (`compile.jl`): each source included as a module in a fresh
  process, after a call with the reference kernel; two rounds per source in
  alternating order, the least kept, summed over the flags of a kernel. The
  absolute times are inflated by the swapping; the ratios are the result.
- Images (`run3.sh`): the package of each commit built by `using InnerBLAS`
  in a temporary depot in front of the user's, with the default image
  threads (the Xeon figures of the commit messages are for one partition),
  then `using InnerBLAS` in 7 fresh processes per commit in alternating
  order. The image of fbe67a8 that the pull built in the user depot took
  326 s under heavier swapping.
- Bits (`bits.jl`): every algorithm against its reference kernel on every
  number of rows up to two tiles and up to 8 columns (gemm!), every order up
  to two tiles (syrk!, herk!), orders and columns up to 33 (trsm!), every
  pair of flags; the previous default against the same reference, and the
  defaults of both sources against each other for inner dimensions of 300
  and 513.
- Guard pages (`guard.jl`): gemm! products of up to 8 columns, syrk! and
  herk! triangles up to 33, trsm! up to 33 columns and rows, with the default
  with and without a workspace and the `:neon` and `:avx512` unpacked
  algorithms. The first run stalled while compiling at its third ComplexF32
  trsm! call when swap ran out and was stopped; those calls were run again
  separately.
- Thresholds (`thresholds.jl`): the shapes of the Xeon record where the
  thresholds of eff4a3d and fbe67a8 disagree, the unpacked fallback and the
  packed algorithm with a workspace, 2 rounds in alternating order, the least
  of each, Chairmarks with 0.02 s.

CI passed (Linux) on every pushed head: afa1260 (run 37844523649), 2ddf90d
(37851394968), a81e178 (37853831240), b2c9ab4 (37856323819) and fbe67a8
(37859216641). Tests were not run locally. The first `git pull` hung and
was stopped; a `.git/index.lock` from 16:54, about four hours old and held by
no git process, was removed, and `origin/main` was then merged fast-forward.
No production code was edited or committed.

## Reproduce

From the repository root at fbe67a8, one Julia process at a time:

```sh
R=doc/measurements/pull_review_m1_20261008
before=$(mktemp -d); after=$(mktemp -d)
git archive fd65912 src | tar -x -C "$before"
git archive 4652ca7 src | tar -x -C "$after"
for k in gemm syrk trsm; do
    julia --startup-file=no --project=bench -t 1 $R/bits.jl "$before" $k
done
julia --startup-file=no --project=bench -t 1 $R/guard.jl
JULIA=julia sh $R/run.sh "$before" "$after"
JULIA=julia sh $R/run2.sh "$before" "$after"
# Package directories for the images: Project.toml of the commit, the
# untracked Manifest.toml of the repository root, and src.
for c in eff4a3d fbe67a8; do
    mkdir -p /tmp/pkg_$c && git show $c:Project.toml > /tmp/pkg_$c/Project.toml
    cp Manifest.toml /tmp/pkg_$c/ && git archive $c src | tar -x -C /tmp/pkg_$c
done
JULIA=julia sh $R/run3.sh /tmp/pkg_eff4a3d /tmp/pkg_fbe67a8 "$before" "$after" "$(mktemp -d)"
julia --startup-file=no $R/summarize.jl > $R/tables.md
```

`run.sh` runs the paired timings, the thresholds, the guard pages of
ComplexF32 trsm! and the load time of the image in the user depot; its
first-call steps failed with the first version of `compile.jl` and were run
again by `run2.sh`. `tables.md` holds every table of this report,
`metadata.toml` the revisions and the environment, and `run*.log` the
progress of each chain with the swap in use.
