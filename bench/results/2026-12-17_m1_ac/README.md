# M1 Fast dispatch and rank-update derivatives on AC power

The updated paths reduced median time across all five qualified grids
on this M1. Keep the AArch64 cutoffs and the dense double-precision
derivative path. For dense symmetric products a task that uses scratch
only once can pay more than a direct call.

## Paired results

Each ratio is the median of the per-case median time ratios. Smaller is
faster. The last column counts cases where the second-largest paired
ratio was below one. It measures consistency across passes.

| Timed path / baseline | Cases | Median | Range of case medians | Consistent |
|---|---:|---:|---:|---:|
| Float32 SYMV Fast / rows, changed orders | 640 | 0.608 | 0.422–0.975 | 637 |
| Float32 SYMV Fast / overlapping final block, changed orders | 640 | 0.660 | 0.471–0.966 | 636 |
| Float32 TRMV / previous copy rule | 88 | 0.545 | 0.468–0.709 | 88 |
| Float64 TRMV / previous copy rule | 80 | 0.812 | 0.700–0.896 | 80 |
| TRSV / previous copy rule, four types | 384 | 0.882 | 0.762–0.972 | 378 |
| Warm SYMM or HEMM / direct, dense double width | 60 | 0.640 | 0.224–0.965 | 60 |
| Same, dense triple width | 48 | 0.590 | 0.196–0.879 | 48 |
| Same, row step two and column step two | 372 | 0.150 | 0.047–0.476 | 372 |
| Same, row step two and column step three | 372 | 0.150 | 0.046–0.472 | 372 |
| Rank updates, one product / two products | 432 | 0.831 | 0.444–0.944 | 422 |

**SYMV.** Both triangles, dense and padded matrices, β equal to zero or
−0.3 and every order from 29 through 80 ran with one and two callers.
The changed orders are 33–64 upper and 33–80 lower. Across all orders
above 32 the median Fast / rows ratio was 0.602 with one caller and
0.600 with two, using the slower caller's time. At 31 explicit fused
columns beat rows in all 16 cases. At 32 the lower ratio ranged from
0.948 to 1.039. A single lower cutoff would also change complete blocks.

**Triangular operations.** The control uses the checked driver with the
previous copy cutoffs of 511, 193 and 95. Both paths take the queried
workspace. The table includes sampled Float32 multiplies at 256–510,
Float64 at 143–192 and all solves at 87–94 with steps ±2 and ±3.
Forcing a copy on complex TRMV gave median ratios of 0.997 for ComplexF32
and 1.221 for ComplexF64 against current Fast. Keep those paths unchanged.

**Workspace.** The public Fast entry competes with a direct call to the
checked kernel without scratch. The table selects orders from 16 below
the general work threshold and widths of at least half the order for
stepped inputs. Width is the other dimension on either side. The first
call after deleting the task buffer won 45/60 dense double-width and
35/48 triple-width cases. The worst ratio was 4.736. All 744 selected
stepped cases gained even on first growth. Each warm call allocated
zero bytes. The 862 unselected cases below the threshold at orders from
16 had a median public / direct ratio of 1.002.

**Rank updates.** The measurement includes the augmented primal and
reverse rules for SYR and SYR2 on Float64 and ComplexF64 and HER and HER2
on ComplexF64. It includes conjugation and, in half the cases, copying
active vectors to the tape. Scalars are constant. It excludes compilation
and the surrounding Enzyme transformation. The control uses the same
rules with the generic two-product helper. The median ratio was 0.830
without tape copies and 0.832 with them. Every case saved 64–16,512 bytes.
Three duplicate baseline medians exceeded the original by over 10%, one
by 90%. Against that duplicate all 432 case medians still favored the
new rule, with a median ratio of 0.830.

## Qualification

Julia 1.13.0 loaded a fresh one-partition native image of
`2ad468fab2e888b271c10a78c9a79c645bc05309` with all four BLAS types.
The SHA-256 was `877181b6c90517d3b893bf9e3f8f2d2741b80a892be4ebbee30f55631697bc97`.
The [native fixtures](../2026-12-16_m1_native/README.md) supply the
primal oracles and order grids. The derivative oracle forms the stored
triangle plus its transpose or adjoint explicitly. All 4,700 cases
passed. The largest relative error used 0.109 or less of the allowance
of eight times order times machine epsilon. Warm primal paths allocated
zero bytes, and first-use allocation agreed with the shape rule.

Each process ran three full calibrations on either side of the grid.
The [qualification code](../2026-12-02_m1_symv_second_image/run.py)
requires AC and normal power, drift at most 5% across median rates and
at least one complete calibration pair within 5%. Each case uses ten
passes or twelve for workspace. The same inputs repeat until the first
qualified process. Nine completed runs failed calibration and remain in
the archive. A preliminary triangular control failed the zero-allocation
warm-up before collecting data. Specializing its function argument fixed
the control.

| Grid | Cases | Accepted drift | Passing pairs out of 9 | Rejected drift |
|---|---:|---:|---:|---|
| SYMV one caller | 416 | 3.08% | 2 | 8.63%, 8.11%, 5.81% |
| SYMV two callers | 416 | 4.91% | 1 | — |
| Triangular | 1,168 | 1.55% | 4 | 13.11% |
| Workspace | 2,268 | 3.54% | 3 | 10.69%, 17.24% |
| Derivatives | 432 | 1.14% | 6 | 5.73%, 5.42%, 6.81% |

The rejected sessions support the direction of the larger effects.
For example, the one-caller changed SYMV medians were 0.608–0.613 and
the derivative medians were 0.828–0.829. These are sensitivity checks
on identical inputs. Only one process per grid qualified on one M1, and
every arm ran from one package image. The paired arms share that image's
code placement; another build can move the smaller margins, such as the
TRSV copy rule's.

## Reproduction

Run from the repository root with Python 3.11 or later and assertions
enabled. The analyzer checks the source revision, script hashes, common
image, exact inputs, timer floor, errors and allocations. The summary
prints the case count, number of lower medians, consistent count and
minimum, median and maximum case ratios.

```sh
set -e
r=$PWD/bench/results/2026-12-17_m1_ac
out=$(mktemp -d)
sh dev/records.sh fetch bench/results/2026-12-17_m1_ac
python3 "$r/prepare.py" "$out/probes"
python3 "$r/analyze.py" "$r/raw" "$out/probes" > "$out/results.csv"
python3 "$r/summary.py" < "$out/results.csv"
```

To collect fresh data keep the absolute report path and change to a
clean checkout of the measured revision. Use Julia 1.13.0 on an M1
with AC connected and Low Power Mode off. Instantiate the root, bench
and archived AD environments first. The collector runs one process at a
time and retries failed calibrations up to four times.

```sh
out=$(mktemp -d)
python3 "$r/prepare.py" "$out/probes"
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export JULIA_DEPOT_PATH="$out/depot:$HOME/.julia:"
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
mkdir -p "$out/depot"
julia --startup-file=no --project=bench -t1 -e 'Base.compilecache(Base.identify_package("InnerBLAS")); using InnerBLAS'
export JULIA_LOAD_PATH="@:$PWD/bench/results/2026-11-28_m1_ad_budgets/environment:@stdlib"
python3 "$r/collect.py" "$out/probes" "$(command -v julia)" "$out/raw"
python3 "$r/analyze.py" "$out/raw" "$out/probes" > "$out/results.csv"
python3 "$r/summary.py" < "$out/results.csv"
```
