# Caller-weighted GEMM row-block selection

`measure_gemm_profile(...; row_shapes)` ranks the eligible row blocks using
complete unpacked `transpose(A) * B` calls. Each tuple gives `(m, n, k, weight)`;
weights express relative call frequencies. Packed-tile selection, thresholds,
portable defaults and the returned packed-tile timing vector are unchanged.
ComplexF64 settings that the kernel ignores remain one canonical candidate.

The default full-tile score does not model a caller's edge workload. The
[ComplexF32 edge sweep](../complexf32_edges_apple-m1_20261013/README.md) establishes
that a smaller proxy tile alone is insufficient. Explicit shapes let the caller
state short depths and narrow outputs without assigning universal weights.

## Reproduction and interpretation

From the repository root, run:

```sh
JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 \
  julia --startup-file=no --compiled-modules=existing --project=bench \
  --check-bounds=auto doc/measurements/gemm_weighted_rows_apple-m1_20261014/probe.jl
```

Use Julia 1.13.0 for comparison with `weighted.toml`. The script overwrites that
file; preserve it before rerunning. It records load averages, source hashes,
profiles and all product trials without hostnames. The AVX2 register-file name
selects candidates; this experiment runs their AArch64 code on an Apple M1.

The supplied shapes are 3×2×5, 7×5×33 and 16×6×128 with weights 4:2:1. A fixed
32-byte, R=1, NR=6, KU=1 tile comparison separates row-block scoring from
packed-tile noise. Three additional shapes check arithmetic and allocation
outside the selection inputs. Every candidate must match Reference bitwise and
allocate zero bytes after warming. Timings use deterministic dense matrices,
alpha one, beta zero and warm repeated calls. They do not measure cold data,
conjugation, arbitrary strides or user-specific scalar patterns.

The full-tile and weighted setup calls share one process in that order; their
elapsed times and allocated bytes include compilation and reuse different
amounts of code. They are recorded setup costs, not a controlled comparison of
compilation overhead. Timing noise can change the selected candidate. Held-out
product timings are diagnostics, not evidence that these example weights are
optimal or suitable as defaults.

## M1 result

Both selectors choose `Unpacked{8,1,6,1,8}` for this example. With the fixed tile,
weighted scores are 0.757 and 0.713 microseconds for KB=2 and KB=8, respectively.
The supplied weights are normalized by their maximum, so these are weighted
sums rather than mean call times. The full-tile scores also prefer KB=8.
This example validates the optional path; it does not demonstrate a change of
winner or a gain over the default selector.

The 12 product checks pass bitwise and zero-allocation validation. KB=8/KB=2
median time ratios on the three supplied shapes are 1.183, 0.998 and 0.956;
on the three held-out shapes they are 1.103, 0.994 and 0.950. The weighted winner
can lose on individual shapes. In the recorded call order, full-tile setup takes
2.04 seconds and allocates 437 MB; weighted setup takes 8.54 seconds and allocates
1.77 GB. These include first-use compilation, and the latter call reuses code
from the former. The API remains opt-in because complete-product compilation is
substantial. System load averages are recorded, and no CPU affinity is enforced.

## Validation

The profile test file passes 401 forced-bounds assertions, including 36 for
the new test item: invalid inputs, weight
normalization, a synthetic ranking reversal, complete-product bits and zero
warm allocations, and measured-profile candidate membership. Tests run the
unchanged item body in an isolated module; this does not validate ReTestItems
orchestration. Checked public TRSM wrappers still specialize on the supplied
algorithm type; their shared solve driver omits unused KB. Eliminating every
public wrapper specialization is not part of the row-block contract.
