# M1 workspace reuse and Float32 SYMV

## Rectangular SYMM and HEMM

Borrowing a warm buffer helped every dense case with the other dimension twice the order. At one eighth of the order the typical dense call slowed down. Stepped views behaved differently. All 12 stepped cases of order 16 and width 2 lost with reuse. All 228 other stepped cases gained. Test a separate rule for stepped views before expanding the dense policy.

Each cell is the median of 60 case ratios against the direct path, pooling both sides, all orders and the six type and operation combinations. Lower is faster. The last column gives the full range of warm case medians.

| Layout | Other dimension / order | Reuse | First growth | Reuse range |
|---|---:|---:|---:|---:|
| Dense | 1/8 | 1.198 | 1.810 | 0.526–2.165 |
| Dense | 1/2 | 0.817 | 1.101 | 0.377–1.554 |
| Dense | 1 | 0.715 | 0.890 | 0.327–1.180 |
| Dense | 2 | 0.658 | 0.781 | 0.250–0.899 |
| Step two | 1/8 | 0.255 | 0.400 | 0.097–1.568 |
| Step two | 1/2 | 0.128 | 0.159 | 0.045–0.501 |
| Step two | 1 | 0.101 | 0.133 | 0.036–0.332 |
| Step two | 2 | 0.090 | 0.106 | 0.031–0.263 |

For dense left Float32 SYMM of order 32 and width 16, the median call took 2.56 μs direct, 2.83 μs on first growth and 1.21 μs with reuse. For stepped right ComplexF64 HEMM of order 48 and height 24, the corresponding times were 92.8, 17.1 and 13.6 μs. First growth allocated 1,664–458,816 bytes across the grid. Both warm paths allocated zero bytes. The duplicate direct ratio ranged from 0.973 to 1.017. The second-highest reuse ratio stayed below one in 59 of 60 dense double-width cases and all 180 stepped cases of at least half width.

The first session had 5.23% calibration drift. The repeat qualified at 4.56% and supplies the table. The first session gave the same direction for every group median of warm reuse, including 1.185 for dense one-eighth width and 0.646 for dense double width. First-growth timings were more variable. These are repeats on the same inputs.

## Float32 SYMV

Fused columns had lower median times than forced row blocks in all 336 sampled cases above order 32. The second-highest paired ratio stayed below one in 334. The two exceptions were dense upper inputs at 33 with two callers and β = 0, and at 48 with one caller and β = −0.3. The former was effectively tied. The smallest tested order above the mixed full-block result at 32 was 33. Use 33 as a candidate for the next comparison. The sparse grid cannot establish a universal cutoff.

The table pools eight cases per row across one and two callers, dense and padded inputs, and both β values. Times are medians in nanoseconds. Each ratio column gives the median of the eight paired case ratios.

| Triangle | Order | Fast | Fused | Fused / Fast | Fused / rows | Fused / final 16 |
|---|---:|---:|---:|---:|---:|---:|
| Upper | 31 | 351 | 194 | 0.564 | 0.558 | 1.043 |
| Lower | 31 | 502 | 200 | 0.407 | 0.398 | 0.909 |
| Upper | 32 | 194 | 190 | 0.974 | 0.978 | 0.955 |
| Lower | 32 | 181 | 182 | 1.017 | 1.013 | 0.999 |
| Upper | 33 | 233 | 199 | 0.866 | 0.876 | 0.737 |
| Lower | 33 | 349 | 213 | 0.613 | 0.618 | 0.601 |
| Upper | 48 | 336 | 296 | 0.875 | 0.873 | 0.862 |
| Lower | 48 | 315 | 285 | 0.903 | 0.901 | 0.900 |
| Upper | 64 | 579 | 398 | 0.687 | 0.691 | 0.685 |
| Lower | 64 | 571 | 389 | 0.686 | 0.685 | 0.678 |
| Upper | 80 | 519 | 519 | 1.002 | 0.650 | 0.646 |
| Lower | 80 | 857 | 504 | 0.584 | 0.582 | 0.575 |

At order 31 the upper final-block prototype took a median 186 ns. Fused / prototype ranged from 1.021 to 1.051. The lower prototype took 225 ns and the corresponding range was 0.836–0.976. The duplicate fused comparison ranged from 0.977 to 1.023 over all 400 cases. The smaller upper margins warrant a repeat. At order 32 the lower fused / Fast ratios straddled one at 0.948–1.078. Above 32 fused columns also beat the prototype on every sampled case median. Keep the prototype in the benchmark.

The one-caller session had 7.90% drift and its repeat qualified at 2.47%. The two-caller session qualified at 1.25%. The table uses only qualified sessions. The largest error was below 0.006 of the allowance. Every warmed arm allocated zero bytes. The lower order-31 margin against Fast was substantially larger here than in the [earlier package image](../2026-12-02_m1_symv_second_image/README.md). The revision, timing method, inputs and generated code differ, so the measurements do not isolate the cause.

## Scope and method

One Apple M1 ran Julia 1.13.0 at revision `ce0a51c06c3b0f0f505e42476b7f8e647b214924`, with one BLAS thread and unpinned Julia callers. Julia compiled the kernels for the native target at startup and first use. No matching InnerBLAS package image was loaded. The measurements exclude compilation. These results apply to this JIT configuration. Repeat them with the release image before changing the shared AArch64 policy.

Each process checked the source before and after measurement, warmed all operand types, checked numerical results and required zero bytes allocated for each warm algorithm. Each result had to agree with a LinearAlgebra structured product within eight times the order times machine epsilon in relative norm. One full calibration preceded three full calibrations at each boundary. We used the [second-image qualification procedure](../2026-12-02_m1_symv_second_image/run.py). Every monitored rate must drift by at most 5% between the two sets of medians, at least one complete pair must pass that limit, and AC and normal power must hold with sample gaps below ten seconds. The paired table preserves flagged sessions separately. Each ratio is the median of within-pass time ratios. The low and high values drop the smallest and largest observation. They describe variation within a process.

### Workspace

One caller ran lower-triangle SYMM in all four BLAS types and HEMM in both complex types with α = 1 and β = 0. The order was 16, 32, 48, 64 or 96. The other dimension was 1/8, 1/2, 1 or 2 times the order. Both sides used dense arrays or views stepping by two along both axes of all three matrices. Each of the 480 cases compares two forced Fast paths. The direct path enters the checked kernel with no buffer. The borrowing path looks up task storage, queries the size and uses the workspace entry. These timings estimate the cost of each choice regardless of current dispatch.

Twelve passes alternated the order of the two warm batches. Each pass then timed one call after removing the task's buffer outside the timer, followed by a second direct batch. Growth includes allocation of a new buffer in an existing task, with no charge for creating a task. Garbage collection and timer overhead can affect individual calls. The allocation check for growth records bytes separately.

### Float32 SYMV

The 25 orders were 29–35, 39, 40, 47–49, 55, 63–65, 71, 79–81, 95–97, 111 and 112. Each caller had private operands and workspace. Each order and caller used the same random input across triangles, β and layouts. Dense matrices had leading dimension equal to the order. Padded matrices started at row two with leading dimension 128. The unused triangle and the initial output for β = 0 held NaNs. The other β was −0.3 and α was 0.7.

Each of ten passes compared Fast, explicit row blocks, a final overlapping 16-row block, fused columns and a duplicate fused call. The prototype transposes complete prefix blocks for the upper triangle and gathers remaining prefix entries. It finishes the overlapping block before any store to preserve the old output. Both prototypes matched the ordinary row result bit for bit. Fast matched row blocks through order 64 upper and 80 lower, and fused columns above those cutoffs.

Arm order was shuffled on odd passes and reversed on even passes. Callers synchronized before each batch. Each restored the output outside the individual call timer. We used the slower caller's average time per call, including timer overhead. A ratio against forced rows still compares schedules above the Fast cutoffs, where the Fast comparison instead measures two entries into fused columns.

## Reproduction

Use a clean checkout of the measured revision and point `study` to this report directory outside that checkout. Instantiate the bench environment with automatic precompilation disabled. Use Julia 1.13.0 with no matching cached InnerBLAS image and Python 3.11 or later. Run from the checkout root. The last letter distinguishes fresh processes.

```sh
study=/path/to/bench/results/2026-12-16_m1_workspace_symv
out=$(mktemp -d)
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
julia --project=bench -e 'using Pkg; Pkg.instantiate(; allow_autoprecomp=false)'
python3 "$study/run.py" "$(command -v julia)" "$out/raw" \
  study-1-61301-a symv-1-61301-a symv-2-61301-a study-1-61301-b symv-1-61301-b
python3 "$study/analyze.py" "$out/raw" > "$out/paired.csv"
```

The local `records` branch holds the raw TOML archives, power samples and paired CSV beside this report. From the reporting checkout, run `dev/records.sh fetch bench/results/2026-12-16_m1_workspace_symv` and use the analyzer on its `raw` directory to check the archived measurements.
