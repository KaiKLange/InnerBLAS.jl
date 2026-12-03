# Rectangular LU, Float32 SYMV, triangular solves and NEON GEMM on Apple M1

The M1 measurements support the explicit NEON profile for the measured Float64 right solves. They also reproduce two cases where a single dimension gives a misleading cutoff. Rectangular LU changes panel preference when rows and columns are exchanged. A Float32 TN GEMM packing rule that helps narrow outputs slows large, shallow products.

Both input seeds qualified for all 460 comparisons. This covers 190 combinations of kernel, type, shape, flags, output scale and layout, with up to four algorithms per case. Preliminary validation checked 650 algorithm and case combinations across 832 caller outputs. Every warm comparison passed its independent numerical and allocation checks. The measured alternatives remain explicit profile or benchmark choices.

Absolute times, paired ratios, GEMM routes and spreads are available by seed and across repeats. [Per-seed table](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_rectangular_kernels/pairs.csv) · [Two-seed table](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_rectangular_kernels/repeats.csv)

Session tables include every accepted and rejected run. The archive contains the numerical checks, calibration records, power samples and pass observations. [Whole-grid sessions](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_rectangular_kernels/sessions.csv) · [Small-batch sessions](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_rectangular_kernels/subset-sessions.csv) · [Raw records](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-12-02_m1_rectangular_kernels/raw.tar.gz)

## Rectangular LU

The portable blocked algorithm switches from its scalar panel to vectors when either dimension exceeds eight. On both seeds the scalar panel had the lower median time for every type at 8×9, 9×8, 9×12 and 12×9. By 20×16 the vector panel was faster for all four types. Transposing the rectangle changed the outcome even when its area and maximum dimension stayed fixed.

| Matrix (rows × columns) | Float32 | Float64 | ComplexF32 | ComplexF64 |
|---|---:|---:|---:|---:|
| 9×8 | 1.91–1.93 | 1.22–1.24 | 1.57–1.67 | 1.24–1.38 |
| 12×16 | 1.54–1.61 | 1.05–1.12 | 1.11–1.14 | 1.11–1.15 |
| 16×12 | 1.07–1.19 | 0.78–0.83 | 0.67–0.68 | 0.92–0.93 |
| 20×16 | 0.91–0.93 | 0.74–0.75 | 0.54–0.55 | 0.80–0.83 |
| 24×16 | 0.76–0.85 | 0.69–0.71 | 0.46–0.47 | 0.75–0.76 |

Entries are vector/scalar time ratios across two seeds. Each forced algorithm uses the public `getrf!` entry and its normal array and algorithm checks. A benchmark-only algorithm fixes the panel choice for a single block. Wide inputs run the same trailing triangular solve in both arms. Plain Fast and explicit Reference run separately as public-entry controls. Both forced panels and Fast returned identical factors and pivots, and all four arms passed the reconstruction bound. A candidate M1 rule should account for row count as well as type. At a maximum dimension of 16, a cutoff based only on that maximum would choose the same panel for two shapes with opposite outcomes in three types.

## Float32 SYMV near order 31

The slowdown in the dense lower triangle persists inside the row driver. At order 31, a direct call took 265–267 ns over both seeds and both output scales. At order 32 it took 166–168 ns despite computing one extra row. At order 33 it rose to 304–308 ns. Bypassing the public Fast checks at order 31 saved at most 1% on dense lower inputs. Alignment of the first matrix element also failed to explain the difference. With leading dimension fixed at 64, the aligned and four-byte-offset row-driver timings at order 31 were 285–288 ns and 285–289 ns. The corresponding values at order 32 were 169–173 ns and 170–173 ns. The evidence points to the row driver's handling of partial blocks. Identifying the responsible instructions requires a separate experiment.

| Relative to public Fast | Upper 31, dense | Lower 31, dense | Lower 31, 64-row aligned | Lower 31, four-byte offset |
|---|---:|---:|---:|---:|
| Direct row driver | 0.972–0.985 | 0.991–0.997 | 0.948–0.954 | 0.949–0.954 |
| Fused columns | 0.939–0.996 | 0.745–0.769 | 0.594–0.610 | 0.593–0.617 |
| Accelerate | 0.802–0.836 | 0.508–0.523 | 0.456–0.470 | 0.455–0.470 |

The ratios span beta zero and −0.3 and both independent seeds. Fused columns saved 23–26% on the dense lower triangle at 31 and only 3–4% at 32. For the dense upper triangle at 32, fused/Fast ranged from 0.990 to 1.070. A single order cutoff would mix these effects. The unused matrix triangle contained NaNs. For beta zero the old output also contained NaNs. The Accelerate measurements used its ILP64 entry with one library thread. Three process-versus-caller CPU-clock trials for each triangle accompanied every session.

## Triangular solves

With two callers, padded Float64 right solves of order 255 consistently favored the explicit NEON profile. At output widths 7, 16 and 48, its time relative to the portable profile was 0.745–0.748, 0.705 and 0.703–0.714, respectively. The matrices were offset views with three extra rows in each leading dimension.

For a one-caller Float64 left solve of order 384, forcing packing cost 69% at eight right-hand sides, 16% at 32 and 2.5% at 96. The portable, NEON and forced-unpacked medians agreed within 0.2% at each width on both seeds. The narrowing penalty as the output widens is consistent with amortizing the setup cost. These are lower, non-unit, non-transposed solves.

With four dense callers, NEON took 0.702–0.746 of portable time at order 255 and 0.683–0.743 at order 513 for Float64 right solves. For ComplexF64 the candidate was the portable profile's unpacked right driver. At order 255 all its median time ratios lay between 0.988 and 1.001 across both seeds and flags. At order 513 with an untransposed triangle it took 0.768–0.771 at width 7 and 0.878–0.936 at width 48. At width 16 it took 1.001–1.030. For transposed order-513 triangles the ratios ranged from 1.001 to 1.043. Use the unpacked complex driver selectively if the application has the measured narrow normal solve.

Ten of 53 whole-grid sessions qualified. All 16 whole-grid four-caller sessions exceeded the 5% calibration limit. Six of ten smaller sessions qualified under the repeated-calibration protocol below, covering every four-caller case on both seeds. Their median calibration drift was 0.57–4.83% across accepted sessions, and at least one complete pair of individual calibrations also met 5% in each. The rejected four-caller runs remain available in the archive.

## Two-caller NEON GEMM

The Float64 NN result repeats on a second native library. Both operands use their stored orientation. The candidate raises the work threshold for packing. At 95×159×139 both policies used the unpacked driver and their times agreed within 0.1%. Increasing only the column count to 161 made the shipped profile pack, while the candidate stayed unpacked and saved 10.6–11.3%. At 127×161×129 the same choice saved 8.2–10.4%. These ranges cover both input seeds and both dense and padded operands. [Earlier native image](../2026-11-30_m1_structured_followup/README.md)

For Float32 TN the left operand is transposed. Varying only the inner dimension separated two competing effects.

| Fixed output | Inner dimensions tested | Shipped → candidate | Candidate/shipped time |
|---|---|---|---:|
| 129×24 | 11, 15, 16, 17, 31 | Unpacked → unpacked | 1.000–1.023 |
| 129×24 | 63, 79 | Unpacked → packed | 0.908–0.932 |
| 511×509 | 11 | Packed → unpacked | 1.444–1.453 |
| 511×509 | 15 | Packed → unpacked | 1.483–1.489 |
| 511×509 | 16, 17, 31, 63, 79 | Packed → packed | 0.999–1.004 |

Ranges span the two seeds and layouts, rounded to three decimals. At 511×509 the regression disappears at the first tested inner dimension that satisfies the candidate's minimum of 16. At 129×24 the candidate also needs 110,592 scalar products, so packing first becomes eligible at inner dimension 36. The timings bracket that cutoff at 31 and 63. The tested rule would penalize large, shallow products. A rule that retains their shipped packing route while admitting thin, deeper products merits held-out tests near the actual switch.

## How to reproduce the measurements

Use an Apple M1, native Julia 1.13.0, one image thread and one BLAS thread. The timed checkout is `37e1b875`. The preliminary numerical runs used `d0ffd27b`, which has identical package and harness source. The recorded image is the four-type native library from the [precompile preference study](../2026-12-02_m1_precompile_types/README.md). Rebuilding may place code at different addresses.

Run the drivers from the published report against a separate, clean checkout of the measured commit. For example, from the repository root:

```sh
study="$PWD/bench/results/2026-12-02_m1_rectangular_kernels"
out=$(mktemp -d)
git worktree add --detach "$out/source" 163678dd
cd "$out/source"
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
julia --project=bench -e 'using Pkg; Pkg.instantiate()'
export JULIA_DEPOT_PATH="$out/depot:${JULIA_DEPOT_PATH:-$HOME/.julia}"
images=bench/results/2026-12-02_m1_precompile_types
python3 "$images/images.py" "$out" julia
python3 "$images/cache_switch.py" "$out/all" julia > "$out/switch.json"
python3 "$study/run.py" check "$out/all" "$out/validation" julia
python3 "$study/run.py" time "$out/all" "$out/records" julia
```

Each whole-grid process tests the residual and warmed allocations first. For LU it also checks equality of factors and pivots between the plain call and both forced panels. For SYMV the direct row driver must return the same vector as Fast. Every caller owns its operands and workspace. Eight shuffled passes use seven synchronized rounds per arm. The arm order reverses on alternate passes for each case. Timings exclude construction and restoration. The measured value in each round is the time of the slowest caller divided by the number of calls. Each reported time ratio is the median across eight paired pass medians. The spread columns are the second lowest and second highest paired ratios, describing observed variation within the session. The two seeds start separate processes.

Each process settles with a full calibration before measuring the beginning and ending rates. Full-grid timings require at most 5% drift in the FMA peaks and last-cache and memory bandwidths, complete cache metadata, and AC power with Low Power Mode off throughout. The M1 reported a 128-byte cache line and a 12 MiB shared performance-core L2. Core residency was unobserved. The SYMV alignment fixture controls a 64-byte boundary at fixed leading dimension 64. Its shifted matrix starts four bytes later. The exact offset within a 128-byte cache line can vary.

For an unresolved group, run the subset driver after the full collection. For example, to repeat the four-caller solves on both seeds:

```sh
python3 "$study/subsets.py" run "$out" --project "$out/all" --julia julia \
    --family right-four --seeds 40177 51329
```

A subset contains at most six cases. Each of its eight passes times the baseline twice and each alternative once, in shuffled order. Temporary fixtures are reclaimed at both boundaries. Every full calibration runs three times at each boundary, with all six records retained. A subset qualifies if the median for every watched rate moves by at most 5%, at least one of the nine complete before/after pairs meets the original 5% gate, the repeated baseline's median ratio is in [0.95, 1.05] for every case, and the power log qualifies. The two protocols appear in the case table.

The comparison and verification scripts require Python 3.11 or newer. To verify the archived results, run from the repository root with the published report available: Pass `--partial` to `combine.py` to list case indices without qualified comparisons.

```sh
study="$PWD/bench/results/2026-12-02_m1_rectangular_kernels"
out=$(mktemp -d)
tar -xzf "$study/raw.tar.gz" -C "$out"
python3 "$study/combine.py" "$out" "$out/summary"
python3 "$study/repeats.py" "$out/summary/pairs.csv" > "$out/summary/repeats.csv"
```
