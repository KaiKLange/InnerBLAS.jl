# Lower Float32 SYMV remainders on Apple M1

At order 31, ending with an overlapping 16-row block saved 23% of the dense Fast call time while preserving the row driver's bits. Fused columns had the lowest median time on all three layouts. On dense matrices their lead over the new row block was small. With a padded leading dimension the lead grew. A general end-block rule would regress near other boundaries, so both prototypes remain in the benchmark.

## Order 31

Times are nanoseconds per warmed public call. Each range spans two independent input seeds and both output scalars (β = 0 and −0.3). The last two columns give the range of paired median time ratios for the 16-row candidate. A ratio below one favors the candidate.

| Matrix layout | Fast | Fused columns | 8-row end block | 16-row end block | 16-row / Fast | 16-row / fused |
|:--|--:|--:|--:|--:|--:|--:|
| Dense, leading dimension 31 | 268–269 | 200–205 | 229–233 | 206–208 | 0.767–0.772 | 1.010–1.025 |
| Leading dimension 64, 64-byte aligned | 300–302 | 180–187 | 233–236 | 207–213 | 0.689–0.705 | 1.137–1.159 |
| Leading dimension 64, shifted by four bytes | 300–303 | 179–191 | 233–237 | 207–213 | 0.689–0.704 | 1.122–1.168 |

The dense 16-row / Fast ratio was 0.847–0.858 at order 29 and 0.852–0.860 at 30. It rose to 1.148–1.152 at 24 and 1.089–1.096 at 33. Order 32 is a control where the prototype calls the stock driver. Its ratio was 1.005–1.006. The dense order-31 advantage over Fast repeated on both inputs. The 1–3% gap to fused columns at that order warrants a second image before using it to choose a dispatch boundary. The padded views have a fixed leading dimension and distinct matrix types from the dense case. Their timings cannot isolate an alignment effect relative to dense matrices.

## Arithmetic and checks

Fast uses the row driver at order 31. It computes 16, 8, 4, 2 and 1 rows in succession. The 16-row prototype computes rows 1–16 and 16–31, duplicating one row. Each lane visits columns in the usual order. The final block reads the old output before the prefix writes any shared lane. This preserves the β term on the overlap and skips the old output when β is zero. The 8-row alternative uses rows 1–16, 17–24 and 24–31. Just after a block boundary the same method can duplicate nearly an entire block.

The five arms were Fast, explicit stock rows, fused columns and both end blocks. Each used the public entry with caller-owned workspace, α = 0.7, and contiguous input and output vectors. The grid covered orders 24, 25, 27–33, 35 and 39. It used the same input matrix and vector across layouts for each order and seed. The unstored triangle contained NaNs. At β = 0 the old output also contained NaNs.

All 660 arm/case records passed the numerical and warmed zero-allocation checks. The largest error was 0.092 of the harness allowance. The stock rows and both candidates matched Fast bit for bit on each timed fixture. Independently, the edge checks passed 1,916 assertions across orders 0–63, including both signs of zero for β, zero α, exceptional stored data and poisoned unused storage. Fused columns can reassociate products under the Fast contract.

## Measurement and reproduction

Julia 1.13.0 used one caller on an Apple M1 and one BLAS thread. The measured package revision was `e2e026b4c9f50f5b037345547d0baf01fde15857`. Both processes loaded the same native package image (SHA-256 `4177b72830dcbe32d63ac0f0960db9c0b35c8f22dd31720f7db6a6215d38a36f`). The drivers warmed all five arms before timing. Eight randomized passes per seed used seven rounds per arm and reversed arm order on alternate passes. Each time ratio is the median of eight within-pass ratios. The second-lowest and second-highest ratios describe within-session variation.

Both processes ran on AC with Low Power Mode off. The maximum changes in the full calibration rates were 4.54% and 3.92%, within the 5% limit on the first attempt for each seed. These measurements cover a single native image and caller count. They establish warmed call times only. [Paired timings](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_symv_remainder/paired.csv) · [Session checks](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_symv_remainder/sessions.csv) · [Raw records and power samples](https://github.com/KaiKLange/InnerBLAS.jl/tree/records/bench/results/2026-12-02_m1_symv_remainder/records)

To verify the archive with Python 3.11 or later, run from the repository root.

```sh
study="$PWD/bench/results/2026-12-02_m1_symv_remainder"
out=$(mktemp -d)
python3 "$study/verify_results.py" "$study/records" "$out/summary"
diff "$study/paired.csv" "$out/summary/paired.csv"
diff "$study/sessions.csv" "$out/summary/sessions.csv"
```

To repeat the timings on an M1, keep the study scripts in the reporting checkout and run them with the measured revision as the working directory. Use Julia 1.13.0 and a fresh output directory.

```sh
git worktree add --detach "$out/source" ecf77206cb708e7bd9ef77ddc7018a83446f320e
cd "$out/source"
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
julia --startup-file=no --project=bench -t1 -e 'using Pkg; Pkg.instantiate(); using InnerBLAS'
julia --startup-file=no --compiled-modules=existing --project=bench -t1 "$study/check.jl"
python3 "$study/run.py" "$(command -v julia)" "$PWD/bench" "$out/records"
python3 "$study/verify_results.py" "$out/records" "$out/repeat-summary"
```
