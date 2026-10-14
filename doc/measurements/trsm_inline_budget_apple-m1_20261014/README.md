# TRSM row-solve inlining and package-image cost

The row solves retain their inline annotations. Making their generated bodies
non-inline reduces first-call allocation in this probe but increases package
image size and slows several real and ComplexF64 cases. This is a measured
tradeoff, not a claim that compilation cost is small or that the image contains
only useful specializations.

## Method

Run `probe.jl LABEL` from the repository root with `--project=bench`, Julia
1.13.0, one Julia thread, `JULIA_IMAGE_THREADS=1`, and
`--compiled-modules=existing --check-bounds=auto`. The script records its source
fingerprint, load snapshots and all timings. It covers four BLAS types, left
lower nonunit solves, N/T, orders 8/32/96 and RHS counts 1/6/12. Each packed and
unpacked case must equal Reference bitwise and allocate zero bytes after
warming. Six alternating 15 ms timing trials include resetting the output.

`inline.toml` uses inline row solves. `noinline.patch` changes both generated
row-solve bodies; the NR=1 lane fallback remains inline. `selective.patch`
changes only the ComplexF32 generated body. Each process checks 144 cases.
These probes do not cover all flags, right solves or caller compositions.
First calls include compilation and setup effects and are not isolated compiler
timings. Processes run sequentially on a shared, unpinned Apple M1; clock and
load variation limit small differences.

Image records use `capture_image.jl LABEL IMAGE_PATH` after a matching normal
package-image build and reuse check. They include the TRSM packed and right
remainder changes and narrow-left packing policy. The reported source hash
identifies the row-solve implementation. Requested partition count is one;
`configuration_verified = false` means the loaded partition count was not
independently decoded. Native file bytes and object-tool section bytes measure
different things: sections can include zero-fill and omit file metadata. The
data section is not an inferred-IR census. `bench/budget.jl` records section
sizes where supported and explicit unknown reasons otherwise, without hostnames.

## Broad non-inline result

| Quantity | Inline | Both generated bodies non-inline |
| --- | ---: | ---: |
| Native image bytes | 117,043,840 | 165,465,488 |
| Executable `__TEXT/__text` bytes | 5,062,032 | 5,062,168 |
| `__DATA/__data` bytes | 110,414,956 | 158,454,828 |
| Sum of first-call allocated bytes | 3,655,306,912 | 2,620,303,808 |

For RHS counts greater than one, median candidate/inline warm-time ratios are
1.024/1.085 for Float32 packed/unpacked, 1.264/1.120 for Float64,
0.925/0.935 for ComplexF32, and 1.081/1.095 for ComplexF64. The native image grows
about 41%, primarily in the data section. Lower first-call allocation does not
imply a smaller persisted image or faster steady-state execution.

## ComplexF32-only boundary

The selective image is 128,159,008 bytes, 9.5% above inline. Its summed
first-call allocation is 3,179,198,000 bytes, about 13% lower. For ComplexF32
with multiple RHS columns, median packed/unpacked time ratios are 0.954/0.920;
the largest ratios are 1.310/1.049. Controls for other types are usually near
one but include a faster Float64 unpacked case. The image grows despite the
limited annotation change, and the timing tradeoff is not uniformly positive.
This candidate also remains outside production. Selective image reuse passes.

## Validation and limits

The budget test bodies pass 80 assertions, including nine section-parser and
unknown-value checks. macOS section extraction runs on the M1; Linux parsing
has fixture coverage only. Image reuse passes for the inline and broad
non-inline variants. The tests run unchanged item bodies in isolated modules;
they do not certify ReTestItems orchestration. Cross-target timings and an
attribution of retained compiler data remain future work.

The combined production TRSM choices pass all nine TRSM item bodies (303,483
assertions) with bounds checks forced on, including allocation analysis. The
protected-memory child passes 69,728 assertions. These are local checks on the
combined tree, separate from each candidate's timing-process validation.

The final production image, including weighted-row setup support, is 117,076,864 native file bytes (`image-final.toml`); its fresh-process reuse check passes.
The [validation summary](validation.txt) records assertion counts and checked-source hashes.
