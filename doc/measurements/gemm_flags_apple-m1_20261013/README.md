# GEMM operation flags and first-call compilation on Apple M1

TUNE-18 concerns compilation of unused GEMM operation pairs through run-time
character flags. These measurements compare explicit character and matrix-wrapper
entries with the cached `Tuned()` entry. They verify the current dispatch boundary;
no kernel implementation change is proposed by this record.

## Method and reproduction

Apple M1, Julia 1.13.0, one Julia thread, one image-compilation thread and one
OpenBLAS thread. Six fresh processes run serially: Float64 and ComplexF64, each
with three entry modes. Desktop applications remain active. Each timing is one
sample; it describes compilation scope rather than a stable throughput ranking.

The measured source is `5b1c0ab206dcbf53f44910656c43c6e2d5605e8e` plus
`source.patch`, which captures the local source and Project.toml changes. It
includes the generated transposed store and cached algorithm boxes. Source edits
after this snapshot only clarify the relevant docstrings. The measured tile file
has SHA-256 `f3ef66def7ed895af00051c29ad98b66277e3c751e89c49e402a25e60edb02e4`.

Run from the repository root with the bench environment instantiated:

```sh
sh doc/measurements/gemm_flags_apple-m1_20261013/run.sh > results.tsv
```

Set `JULIA` to select an executable. `--compiled-modules=existing` reuses available
package caches without building new ones; the explicit `:avx512` profile has no
retained unpacked driver instances before each measured first call. The register
file name selects table parameters, not the instruction set: these runs use M1
AArch64 code. Package loading and profile construction are outside the timer.

`probe.jl` uses 65-by-65 matrices from MersenneTwister(1813), real alpha 0.75 and
beta 0.25. `Base.invokelatest` separates the profile-selecting caller from the
measured public entry. First-call times and bytes include compiler work and this
call boundary. Character arguments are run-time values; a specialized caller with
literal flags may constant-propagate them and compile less.

The cached-Tuned mode seeds the normal process cache with the same table profile
before timing. This excludes host tuning and its candidate compilation; it is
not an end-to-end first call of `Tuned()` in a new application.

The `pairs` records inspect retained `Core.CodeInstance` caches for
`gemm_unpacked_blocks!` with the selected unpacked algorithm type. They identify
inferred operation pairs, not native-code size or every specialization in the
package. Real calls use NN then TT; complex calls use NN, TT, then CC. Later
calls in each process can reuse compilation from earlier pairs.

After all first-call observations, the probe checks values against `Reference()`
for every measured pair at sizes 8 and 65, with tolerance 32n times machine
epsilon. Warm allocation checks and timings use specialized function barriers,
run-time scalar references and, for character entries, run-time flag references.
Timings take the minimum of ten batches of 1,000 calls. The saved probe explicitly
marks validation arrays local to suppress soft-scope warnings; their scope and
measurement behavior are the same as in the recorded run.

## Results

First NN call, with elapsed seconds and decimal GB of total allocated bytes:

| Type | Entry | Seconds | Allocated GB |
|---|---|---:|---:|
| Float64 | character | 16.898 | 2.488 |
| Float64 | wrapper | 2.937 | 0.463 |
| Float64 | cached_tuned | 3.426 | 0.613 |
| ComplexF64 | character | 26.548 | 2.025 |
| ComplexF64 | wrapper | 3.686 | 0.410 |
| ComplexF64 | cached_tuned | 4.493 | 0.774 |

The explicit character entry retains all four real or nine complex driver pairs
after NN. Subsequent TT and CC calls report zero compilation time. Wrapper and
cached-Tuned entries retain NN only, then add TT and CC when requested. Deferred
TT compilation costs about 7.2–7.3 seconds for Float64 and 5.3 seconds for
ComplexF64 in these runs; complex CC adds about 3.1–3.2 seconds. Wrappers defer
this cost; they do not eliminate it for applications that need those pairs.

All 30 value checks pass. All 20 warm explicit-algorithm cases allocate zero
bytes; all ten cached-Tuned cases allocate 32 bytes. At size 8, cached-Tuned
NN takes 150 ns versus 100–102 ns for explicit Float64, and 343 ns versus
283–287 ns for explicit ComplexF64. At size 65 all three entries are within
about 1% for NN. These are descriptive samples, not a claim of a repeatable
speedup. Use the concrete algorithm across a function barrier for small,
allocation-sensitive calls.

## Disposition

The current Tuned checked entry already parses flags before dynamic dispatch;
the measurements verify the actionable dispatch part of TUNE-18 for these two
types. README, profile/Tuned docstrings and the implementation plan explain the
remaining explicit-character compilation cost and wrapper alternative. Explicit
kernels retain their allocation-free dispatch. Reducing their first-call cost
further requires evidence that an alternative preserves that contract and warm
throughput. Float32/ComplexF32, packed/workspace entries, end-to-end host tuning
and other level-3 kernels are outside this measurement.
