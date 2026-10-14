# Scalar tile-store experiment on Apple M1

The optional `candidate.patch` converts complex accumulator vectors to tuples
before scalar stores and indexes those tuples without bounds checks. It changes
neither arithmetic nor the selection of output lanes. The kernels do not use
this candidate: the full-product measurements do not establish a consistent
benefit for both complex types.

Run the self-contained store comparison from the repository root:

```sh
julia --project=bench --check-bounds=auto doc/measurements/gemm_scalar_store_apple-m1_20261013/probe.jl
```

Both functions have explicit, matching signatures. The baseline retains vector
indexing; the candidate uses tuple indexing. The 48 cases cover four types,
32- and 64-byte component vectors, three partial lengths, and zero/nonzero
beta. Each case checks bitwise equality before Chairmarks timing. These are
isolated store costs, not whole-kernel speedups.

The full-product probe uses complex TT products, a non-real alpha, zero or
nonzero beta, and `Unpacked{32/sizeof(real(T)),2,3,2}`. It checks 24 results
bitwise against `Reference()` before timing. To reproduce the comparison:

```sh
julia --project=bench --check-bounds=auto doc/measurements/gemm_scalar_store_apple-m1_20261013/end_to_end.jl baseline.toml
git apply doc/measurements/gemm_scalar_store_apple-m1_20261013/candidate.patch
julia --project=bench --check-bounds=auto doc/measurements/gemm_scalar_store_apple-m1_20261013/end_to_end.jl candidate.toml
git apply -R doc/measurements/gemm_scalar_store_apple-m1_20261013/candidate.patch
julia --project=bench --check-bounds=auto doc/measurements/gemm_scalar_store_apple-m1_20261013/end_to_end.jl baseline_repeat.toml
```

Candidate time divided by the mean of the two baseline medians for each case:

| Type | Minimum ratio | Median ratio | Maximum ratio |
|---|---:|---:|---:|
| ComplexF32 | 0.942 | 0.958 | 1.033 |
| ComplexF64 | 0.976 | 1.005 | 1.053 |

The ComplexF32 store microbenchmarks motivate further investigation, but some
complete products regress and ComplexF64 has no median gain. Real-store
microbenchmarks are mixed, so the patch covers only complex stores. The
per-column closure tradeoff from GEMM-6 is not changed by this experiment.

These are short, sequential runs on a shared M1 with Julia 1.13.0, without
core affinity or thermal control. Load averages and source hashes accompany
each record. The [repeated M1 confirmation](CONFIRMATION.md) adds baseline/candidate
alternation, NN controls, conjugation and lane-interval validation. It passes
4,864 full-product and 1,192 direct-store validation cases, but disturbed
controls and TT medians near 1.01 provide no adoption evidence. Stable controls,
x86 measurements and the column-closure tradeoff remain open.
