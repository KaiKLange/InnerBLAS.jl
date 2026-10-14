# GEMV remainder-column grouping on Apple M1

L2-9 concerns the single-column remainder after each full group. These probes
compare the production loop with one group containing all remaining columns.
Each output retains its original FMA and reduction order. `probe.jl` inlines
the selection and group; `isolated.jl` keeps the selection/group behind a
non-inlined, explicitly specialized wrapper. Overrides exist only in each
candidate process; production loops and defaults remain unchanged.

## Method

Each comparison uses four fresh processes in baseline/candidate/candidate/
baseline order. Every process checks 96 cases for bitwise results and zero
warm allocations before timing, for 768 process/case checks across both
comparisons. These checks use automatic bounds checks, not forced bounds.

Inputs use StableRNG seed 926 and the same draws for each variant. The grid
covers Float32, Float64, ComplexF32 and ComplexF64; U=4 and 5; 96 and 512
stored rows; and U-1, U and 2U-1 columns. W=64/sizeof(T), so complex vectors
have 32-byte component streams. These are explicit algorithm choices, not
an exhaustive sweep of the portable defaults. Real dot-form calls use T,
complex calls use C. Expected dots use `Vectorized{W,1}` for each column.
Forced column-form N calls use `Streaming{W,U}(0)` and compare with Reference.
Scalars are alpha=1 and beta=0. Tail rows, general scalars, generic layouts
and workspace calls are outside this timing grid.

Each case has six 25-ms Chairmarks trials, recording every trial median.
A case ratio divides the mean of the two candidate process medians by the
mean of the two baseline process medians. Tables summarize ratios over
remainder cases; U-column calls have no remainder and serve as controls.
Controls have unchanged mathematical work, but recompilation and code placement
can change performance. Shared-host measurements have no affinity or thermal
control and cannot distinguish those effects from host interference.

## Results

Ratios below one favor grouping. The control columns show the minimum and
maximum over cases with no remainder.

### Inlined selection

| Form | Type | Remainder min | Median | Max | Control min | Max |
|---|---|---:|---:|---:|---:|---:|
| dot | Float32 | 0.723 | 0.819 | 1.035 | 0.978 | 1.155 |
| dot | Float64 | 0.478 | 0.688 | 0.852 | 0.924 | 1.010 |
| dot | ComplexF32 | 0.557 | 0.690 | 0.900 | 0.937 | 1.003 |
| dot | ComplexF64 | 0.517 | 0.691 | 0.876 | 1.001 | 1.010 |
| columns | Float32 | 0.683 | 0.812 | 0.918 | 0.987 | 1.136 |
| columns | Float64 | 0.506 | 0.768 | 0.866 | 0.838 | 0.998 |
| columns | ComplexF32 | 0.550 | 0.693 | 0.790 | 0.938 | 1.013 |
| columns | ComplexF64 | 0.612 | 0.739 | 0.790 | 1.000 | 1.067 |

### Isolated selection

| Form | Type | Remainder min | Median | Max | Control min | Max |
|---|---|---:|---:|---:|---:|---:|
| dot | Float32 | 0.718 | 0.911 | 1.041 | 1.000 | 1.043 |
| dot | Float64 | 0.620 | 0.812 | 0.937 | 0.988 | 1.035 |
| dot | ComplexF32 | 0.567 | 0.739 | 0.859 | 0.981 | 1.003 |
| dot | ComplexF64 | 0.518 | 0.703 | 0.832 | 0.999 | 1.002 |
| columns | Float32 | 0.734 | 0.821 | 0.906 | 0.947 | 1.079 |
| columns | Float64 | 0.724 | 0.820 | 0.895 | 0.996 | 1.006 |
| columns | ComplexF32 | 0.675 | 0.772 | 0.853 | 0.997 | 0.999 |
| columns | ComplexF64 | 0.675 | 0.760 | 0.866 | 0.999 | 1.002 |

Grouping helps many sampled remainders. Isolation makes most no-remainder
controls closer to parity but gives up some gains. Float32 still has a dot
remainder regression and column controls ranging from about 0.95 to 1.08.
There is no evidence here for a uniform improvement. In particular, a shift
in a no-remainder control must not be described as a benefit of grouping.

L2-9 is closed with the single-column remainder retained as an accepted
performance tradeoff. The candidates do not establish a general replacement.
For a future optimization, validate the candidate
with forced bounds, full edge/layout/scalar coverage, allocation analysis and
package-image reuse; measure shorter products and default complex parameters,
compiler/image cost and relevant x86 targets. These are adoption criteria,
not completed validation or a claim that remainder grouping cannot help.

## Reproduction

Run from the repository root with Julia 1.13.0 and the benchmark project
instantiated. Preserve outputs before rerunning; the scripts replace records.

```sh
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
base=doc/measurements/gemv_column_remainders_apple-m1_20261013
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/probe.jl" baseline b1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/probe.jl" grouped a1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/probe.jl" grouped a2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/probe.jl" baseline b2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/isolated.jl" baseline b1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/isolated.jl" isolated a1
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/isolated.jl" isolated a2
julia --startup-file=no --compiled-modules=existing --project=bench --check-bounds=auto "$base/isolated.jl" baseline b2
```

Each record has source/script hashes, all trials, Julia version, CPU name,
thread count and load snapshots. CPU name identifies the host, not a proven
active package-image variant. No hostname is collected. The source rewrite
asserts the expected single-column loop exists; a different implementation
requires an explicit update to the experiment.
