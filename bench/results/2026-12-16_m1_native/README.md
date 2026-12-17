# Native M1 checks for Fast and rank-update derivatives

All 3,752 cases passed on an Apple M1 with Julia 1.13.0. The machine
reported battery power and Low Power Mode at both ends of every run.
There are no calibration samples. Use these data to check numerical
results, allocations and the direction of paired differences. They cannot
establish a release speedup.

## Results

The last column counts cases where the median within-pass time ratio
was below one. Each row covers a subset of the input grid.

| Comparison | Selection | Lower median time |
|---|---|---:|
| Fused Float32 SYMV vs row blocks | Orders 29–32 | 49/64 |
| Fused Float32 SYMV vs row blocks | Orders 33–80 | 768/768 |
| Warm scratch vs direct SYMM or HEMM | Dense, double width | 60/60 |
| New scratch vs direct | Dense, double width | 29/60 |
| Warm scratch vs direct | Step two, at least half width | 324/324 |
| New scratch vs direct | Step two, at least half width | 301/324 |
| Explicit copy vs supplied workspace for TRSV | Orders 87–94 | 384/384 |
| Same comparison for Float32 TRMV | Sampled orders 256–510 | 88/88 |
| Same comparison for Float64 TRMV | Sampled orders 143–192 | 80/80 |
| One structured product vs two triangular products | Dense Float64 and ComplexF64 | 102/102 |
| Same derivative comparison | Remaining types and layouts | 176/306 |

The [earlier AC study](../2026-12-16_m1_workspace_symv/README.md)
found gains for fused columns in all 336 sampled cases above order 32.
The full native grid covers both triangles, dense and padded matrices,
two values of β and one and two callers. Each caller has private inputs.
The recorded time is the slower caller's time. Fast matched the original
selection bit for bit. The overlapping final block matched row blocks.

The workspace rows select orders at least 16 below the general work
threshold of 262,144 elementary products. Width means the other dimension
on either side. Stepped views take every second row and column of all
three matrices. The earlier AC study found a median warm time of 0.658
times direct at double width for dense matrices and 0.128 at half width
for stepped matrices. Reuse matters, especially for short-lived tasks.

The [earlier copy comparison](../2026-12-01_m1_seven/README.md) supplies
the candidate orders. Here both triangles use steps ±2 and ±3, transpose
and, for complex data, conjugate transpose. The supplied-workspace arm
can already copy inside a vectorized kernel. The explicit arm copies
before kernel selection. The data do not justify a new complex TRMV rule.

For rank updates the helper multiplies the stored triangle plus its
transpose or adjoint by a vector. A structured product counts the
diagonal once, so the helper adds its contribution once more. The
prototype allocated fewer bytes in all 408 cases. Timings exclude the
rest of the reverse rule, including tape creation. Verify complete
derivatives on AC before generalizing the dense double-precision path.

## Checks and limits

Each arm had to agree with an independent structured matrix product,
BLAS call or explicit triangle sum within a relative norm tolerance of
eight times the order times machine epsilon. Maximum fractions of the
allowance were 0.00492 for SYMV, zero for the workspace study, 0.00380
or less for triangular calls and 0.0413 or less for derivatives. Warm
primal calls allocated zero bytes. Growth and derivative outputs allocate.
The scripts compare candidates at the original revision. Repeat on AC
with the updated public entries, normal power and boundary calibrations.

The focused test split passed 6,872 assertions in six default items and
1,541 in five sweep items. The serial runs took 32m42s and 29m40s on
battery. Compilation accounted for over 97% of the time in both default
Enzyme items. These times do not predict hosted shard duration.

## Reproduction

From the repository root, inspect the archived records with Python 3.11+
and assertions enabled.

```sh
study=bench/results/2026-12-16_m1_native
sh dev/records.sh fetch "$study"
python3 "$study/verify.py"
```

For fresh inputs with the recorded seeds, keep the scripts outside a
clean checkout of `c26a27ac966d5e13563015e1420cf19215d922f1` and run
from that checkout on an M1. Set `study` to the absolute directory
containing these scripts. The image was built at `3c67b81e`. Only tests
and design notes changed between those revisions. The verifier pins
the archived image and script hashes. A fresh build can have a different
digest. Use a new output directory for each build.

```sh
set -e
out=$(mktemp -d)
export JULIA_DEPOT_PATH="$out/depot:$HOME/.julia:" JULIA_CPU_TARGET=native
export JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
julia --startup-file=no --project=bench -t1 -e 'using Pkg; Pkg.instantiate(;allow_autoprecomp=false); Base.compilecache(Base.identify_package("InnerBLAS")); using InnerBLAS'
for job in symv-1-72133 symv-2-72407 study-1-72319 triangle-1-73373; do
    suffix=${job#*-}
    julia --startup-file=no --compiled-modules=existing --project=bench \
        -t"${suffix%%-*}" "$study/${job%%-*}.jl" "${job##*-}" "$out/$job.toml"
done
ad=bench/results/2026-11-28_m1_ad_budgets/environment
julia --startup-file=no --project="$ad" -e 'using Pkg; Pkg.instantiate(;allow_autoprecomp=false)'
export JULIA_LOAD_PATH="@:$PWD/$ad:@stdlib"
julia --startup-file=no --compiled-modules=existing --project=. -t1 \
    "$study/pull.jl" 73729 "$out/pull-1-73729.toml"
```

The derivative run used EnzymeCore 0.8.23. Each TOML file includes the
input grid, repetitions, errors, per-pass times in nanoseconds, Julia
settings and hashes. The workspace arms are direct, reuse, growth and
direct again. SYMV uses Fast, rows, overlapping rows, fused and fused
again. Triangular calls use direct, supplied, explicit copy and supplied
again. Derivatives use two products, one product and two products again.

## Regression tests

At `c26a27ac`, use the same environment as the derivative run and two
Julia threads for the two test tiers. At `b916d82c`, the third command
checks the updated Fast paths and rank-update rules. It passed 67,227
assertions across nine items at optimization level one. This focused
run checks behavior and allocations independently of the timing grid.

```sh
julia --startup-file=no --compiled-modules=existing --project=. -t2 test/runtests.jl \
    '^(potrf|potri|getrf)!: allocation, concurrent|^test metadata: domains|^Enzyme rules: (gemm! and trsm! agree|strided views agree)'
julia --startup-file=no --compiled-modules=existing --project=. -t2 test/runtests.jl --sweep \
    '^(potrf|potri|getrf)!: allocation on Float32|^Enzyme rules: (gemm! and trsm! agree|strided integration sweep)'
julia --startup-file=no --compiled-modules=existing --project=. -t2 -O1 test/runtests.jl \
    '^Enzyme rules: rank updates count|^Fast: symv! and hemv!|^Fast (transposed triangular calls|triangular calls with a workspace)|^task workspace: (structured products|a widening)|^test metadata: domains'
```
