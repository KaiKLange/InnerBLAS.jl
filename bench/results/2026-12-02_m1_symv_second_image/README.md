# Lower Float32 SYMV on a second native M1 image

At order 31, fused columns beat Fast on every measured input with one and two callers. Against the overlapping 16-row remainder, fused columns saved 9–14% on padded matrices. On dense matrices the savings were 1–3% with one caller and 0–1.2% with two. The latter difference was within the variation between two measurements of fused columns.

## Order 31

Times are nanoseconds per call. Each range spans the seed and β combinations for that layout and caller count. For two callers the time is that of the slower caller in a synchronized round. The last two columns give the range of within-pass median time ratios. A ratio below one favors fused columns.

| Callers | Matrix layout | Fast | 16-row remainder | Fused columns | Fused / Fast | Fused / remainder |
|--:|:--|--:|--:|--:|--:|--:|
| 1 | Dense | 267–268 | 205–208 | 201–204 | 0.753–0.762 | 0.967–0.990 |
| 1 | Padded, aligned | 301–303 | 207–213 | 179–187 | 0.592–0.620 | 0.862–0.877 |
| 1 | Padded, shifted | 302–303 | 207–213 | 180–185 | 0.596–0.610 | 0.860–0.870 |
| 2 | Dense | 272–274 | 209–218 | 207–217 | 0.756–0.794 | 0.988–1.000 |
| 2 | Padded, aligned | 306–310 | 211–223 | 184–197 | 0.598–0.637 | 0.863–0.896 |
| 2 | Padded, shifted | 306–308 | 211–222 | 187–197 | 0.596–0.639 | 0.867–0.908 |

The first image also favored fused columns over the dense remainder by about 1–3% with one caller. On the second image both invocations of fused columns had lower one-caller medians than the remainder on each matched input and β. With two callers the duplicate fused / fused ratios on dense matrices ranged from 0.981 to 1.001 across four seeds. Several within-session fused / remainder spreads crossed one. A small advantage is plausible, but the dense two-caller results give little reason to prefer either schedule on speed alone. On both padded layouts even the second-highest within-pass fused / remainder ratio stayed below 0.95 in every order-31 session.

## Neighboring orders and limits

On dense matrices at orders 29, 30 and 33, fused columns used respectively 81–86%, 69–75% and 69–71% of Fast time across both caller counts. Order 32 breaks this pattern. Two full 16-row blocks cover the matrix exactly, and dense fused / Fast medians ranged from 0.961 to 1.023. The padded order-32 medians favored fused columns by 4–6%. The evidence supports a lower-triangle choice sensitive to order and layout. The upper triangle and orders above 33 still need crossover measurements before setting a general Fast policy. All measurements here used one physical M1.

All six sessions qualified on their first attempt, with 0.80–3.11% median calibration drift. All 528 arm/case records passed numerical and warmed zero-allocation checks for every caller. The largest error was below 0.058 of the numerical allowance. The 16-row prototype matched Fast bit for bit on every input. [Paired timings and spreads](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_symv_second_image/paired.csv) · [Calibration and image digests](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_symv_second_image/sessions.csv) · [Raw records and power samples](https://github.com/KaiKLange/InnerBLAS.jl/tree/records/bench/results/2026-12-02_m1_symv_second_image/records)

## Inputs and timing

Julia 1.13.0 loaded a fresh single-partition `apple-m1` package image with the default four precompiled types. The measured checkout was `6fdfd831fd32310368f181f968ccea1a0178e6aa`. Its package source matches the [first image study](../2026-12-02_m1_symv_remainder/README.md). Its 484,437,840-byte native library has SHA-256 `b3bd0e1c33c0af33e4e1f1159e2d48d0b3940be9ae0ce148daea12a78db0b38c`. The new benchmark imports the same 16-row prototype, fused schedule and input generator directly from that checkout. Both studies used seeds 61057 and 63031 and the same input index for each order. The focused two-caller repeat at order 31 used additional seeds 68131 and 71261.

Each process used one BLAS thread. One or two Julia threads each called the public lower Float32 SYMV entry on private operands and workspace. The matrix orders were 29–33, α was 0.7 and β was 0 or −0.3. The unstored triangle held NaNs, as did the old output for β = 0. The dense matrix had leading dimension equal to its order. The padded views had leading dimension 64 and started at byte 0 or 4 modulo 64. Caller threads were unpinned.

Each of eight passes shuffled the case order. The four calls for each case were Fast, the 16-row remainder, fused columns and an identical fused-column control. Arm order was randomized and then reversed on the following pass. Each arm ran seven synchronized rounds. Each round timed a batch of calls, with operand construction, restoration and allocation checks outside the clock. The timing statistic is the median across rounds of the slowest caller's time per call. The CSV reports the median of the eight within-pass ratios and the second-lowest and second-highest observations. These are descriptive spreads. The duplicate fused call gives a second comparison to the remainder and measures variation between nominally identical calls.

Full calibrations ran once to settle the process and three times at each timing boundary. A session qualified when the median of every monitored rate changed by at most 5%, at least one of the nine complete calibration pairs met the same limit, and the AC/normal-power samples had no gap of ten seconds or more. The repeat control is reported for assessing close comparisons. It does not select sessions.

## Reproduction

From the reporting checkout on an M1 with Python 3.11+ and Julia 1.13.0, first verify the archive. The two diffs should be empty.

```sh
study="$PWD/bench/results/2026-12-02_m1_symv_second_image"
out=$(mktemp -d)
python3 "$study/analyze.py" "$study/records" "$out/verified"
diff "$study/paired.csv" "$out/verified/paired.csv"
diff "$study/sessions.csv" "$out/verified/sessions.csv"
```

Use a clean checkout of the measured revision, a fresh first depot and the default package preferences. Reuse installed dependencies from later depots. Supply the Julia 1.13.0 executable to the runner. Each process verifies that the native image came from the first depot and has a digest distinct from the first study.

```sh
git worktree add --detach "$out/source" 19d913f5f6e98d3306c080f597d034b5dd8d1f35
cd "$out/source"
export JULIA_DEPOT_PATH="$out/depot:${JULIA_DEPOT_PATH:-$HOME/.julia}"
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
julia --startup-file=no --project=bench -t1 -e 'using Pkg; Pkg.instantiate(;allow_autoprecomp=false); Base.compilecache(Base.identify_package("InnerBLAS")); using InnerBLAS'
python3 "$study/run.py" "$(command -v julia)" "$out/records"
python3 "$study/run.py" "$(command -v julia)" "$out/records" --orders 31 --seeds 68131 71261 --callers 2
python3 "$study/analyze.py" "$out/records" "$out/summary"
```
