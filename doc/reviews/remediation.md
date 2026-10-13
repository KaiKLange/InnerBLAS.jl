# Review remediation

This ledger tracks the actionable findings in the per-area reports. Duplicate
findings share a fix. An information item or an unmeasured optimization is not
a confirmed defect; its disposition requires checking the current contract or
measuring the proposed change. “Open” means that validation or implementation
remains, not that the report is accepted without qualification.

The reports contain 236 merged findings. This ledger retains every identifier;
unimplemented items remain open. New kernel proposals in the improvements
document are future functionality, not completed fixes.

The correctness regressions run with bounds checks enabled. Changes to arithmetic
require numerical and bitwise checks; performance claims require comparable
measurements on the relevant target. No x86 timing is inferred from M1 runs.

Local validation runs the unchanged test bodies in isolated modules with bounds
checks enabled; focused results are recorded below. The local Julia 1.13.0
ReTestItems runner stalls during normal inference. Its floating-point environment
checks also pass through ReTestItems with `--compile=min`; this does not validate
the full suite. The [full Linux and generic-x86 CI baseline](https://github.com/KaiKLange/InnerBLAS.jl/actions/runs/38313930323)
passes at `3760458`. Subsequent coverage and diagnostic changes have focused local
validation; their full-suite CI result remains pending. The theory PDF builds
successfully. Harness smoke runs pass 88 two-caller InnerBLAS level-1 cases and
28 OpenBLAS level-2 cases; their records are marked disturbed and support no
performance claim.

| Finding | Description | Status |
|---|---|---|
| [CORE-1](2026-10-12_core.md) | Workspace views with offset axes pass check_workspace, and the kernels write caller memory outside the view | Fixed; 3,837 focused checks passed |
| [CORE-2](2026-10-12_core.md) | Bool and Complex{Bool} data pass check_result_type, then kernels write part of the output and throw InexactError | Fixed; focused checks passed |
| [CORE-3](2026-10-12_core.md) | default_algorithm returns Reference() for geru!/gerc! and for any misuse through its catch-all | Implemented; relevant local checks passed |
| [CORE-4](2026-10-12_core.md) | Scalar fma takes Julia's emulated path on targets without FMA, so scalar tails and vector lanes round Float64 subnormals differently | LLVM FMA implemented; M1 and generic-x86 arithmetic CI checks pass |
| [CORE-5](2026-10-12_core.md) | default_algorithm docstring says every non-Vectorized call defaults to Reference; level 3 kernels default to BySize and Sided | Implemented; relevant local checks passed |
| [CORE-6](2026-10-12_core.md) | underflow_weight/rounding_depth docstrings disagree with the methods; herk! accepts a complex α there | Implemented; relevant local checks passed |
| [CORE-7](2026-10-12_core.md) | check_workspace builds its error messages inline, adding a GC frame to every call that passes a workspace | Fixed; 3,837 focused checks passed |
| [CORE-8](2026-10-12_core.md) | Non-numeric element types fail with internal MethodErrors instead of an explicit ArgumentError | Implemented; relevant local checks passed |
| [CORE-9](2026-10-12_core.md) | Public docstrings rely on non-public names (GEMM_ROW_BLOCK_BYTES, TRSM_NO_PACKING, RegisterTile, DEFAULT_VECTOR_BYTES, default/narrow width) | Public tuning and width parameters exposed; constructor limits stated directly; local validation passed |
| [CORE-10](2026-10-12_core.md) | Statements of when gemv! takes the column form omit conditions (beta == 0 or a workspace; A, x, y all unit-stride) | Prose corrected; documentation checks passed |
| [CORE-11](2026-10-12_core.md) | Module docstring offers transpose/adjoint wrappers for every kernel; only gemv! and gemm! have wrapper forms | Implemented; relevant local checks passed |
| [CORE-12](2026-10-12_core.md) | narrow_width and default_width docstrings list too few kernels; narrow_width cites budget text removed from plan 3.4 | Prose corrected; documentation checks passed |
| [CORE-13](2026-10-12_core.md) | Vectorized and Reference docstrings describe level 1 behaviour as universal | Prose corrected; documentation checks passed |
| [CORE-14](2026-10-12_core.md) | Docs do not state that a workspace is written by the call and must be exclusive to it | Workspace ownership documented in the common README and plan contracts |
| [CORE-15](2026-10-12_core.md) | Streaming docstring states the x86 non-temporal store model as universal; plan 3.4 credits the aligned head with synchronization | Prose corrected; documentation checks passed |
| [CORE-16](2026-10-12_core.md) | Composite algorithms and profiles print as one long positional line, and error messages embed them | Named-field interactive display and short algorithm errors implemented; local validation passed |
| [CORE-17](2026-10-12_core.md) | Smith complex division overflows or gives NaN for divisors near floatmax or infinite | Prose corrected; documentation checks passed |
| [DOC-1](2026-10-12_docs.md) | No concurrency tests for syrk!, herk!, trsm!, trsv!, trmv!, which plan 3.1 requires | Fixed; focused checks passed |
| [DOC-2](2026-10-12_docs.md) | The 384-byte register budget is stated without its exceptions; since fbda9b7 the plan no longer states it | Prose corrected; documentation checks passed |
| [DOC-3](2026-10-12_docs.md) | No kernel gets the full workspace test protocol of plan 3.1 | Workspace offset, exact-size, one-short, stride, axes and guard checks passed |
| [DOC-4](2026-10-12_docs.md) | Tracked measurement files contain personal absolute paths, account and host names, and battery state | Implemented; relevant local checks passed |
| [DOC-5](2026-10-12_docs.md) | CLAUDE.md and plan rule 3 promise identical bits on every machine but omit the hardware-FMA assumption | LLVM FMA implemented; M1 and generic-x86 arithmetic CI checks pass |
| [DOC-6](2026-10-12_docs.md) | The plan and the theory describe a test method that the tests do not follow | Implemented; relevant local checks passed |
| [DOC-7](2026-10-12_docs.md) | The plan calls the existing rank-k (syrk) harness suite future work | Implemented; relevant local checks passed |
| [DOC-8](2026-10-12_docs.md) | No document states package status, known performance gaps, or limits accepted as closed | README and plan state implemented scope, accepted numerical limits and remaining performance work |
| [DOC-9](2026-10-12_docs.md) | No current file links the evidence for the ger! groups or the trsv!/trmv! defaults | Corrected; theory build passed |
| [DOC-10](2026-10-12_docs.md) | README says each kernel docstring lists its accepted algorithms; level 1 docstrings do not, and copy!/fill! do not mention streaming | Corrected; theory build passed |
| [DOC-11](2026-10-12_docs.md) | Stale section references, a wrong CI comment and incomplete docstrings in the benchmark harness | Harness suite coverage, section references, width units and accuracy docstrings corrected |
| [DOC-12](2026-10-12_docs.md) | Tracked records make a registered package tarball about 23 MB instead of 0.4 MB | Open |
| [DOC-13](2026-10-12_docs.md) | fbda9b7 removed the source layout, the test-utility map, the precompile preference and the Tuned example | Repository map, precompile preference and Tuned example documented |
| [DOC-14](2026-10-12_docs.md) | Reproducing the NEON threshold records requires python3, which no document lists | Implemented; relevant local checks passed |
| [GEMM-1](2026-10-12_gemm.md) | Legal register tiles with 32 or more elements in one tuple allocate in gemm!, syrk! and trsm! | Implemented; relevant local checks passed |
| [GEMM-2](2026-10-12_gemm.md) | Every gemm!/syrk!/herk!/trsm! call sets up a GC frame in its checked layer; the GC-frame test does not inspect that layer | Fixed; 20 direct checked-layer and 56 public-entry GC-frame checks passed |
| [GEMM-3](2026-10-12_gemm.md) | Error messages name the wrong function, type or algorithm; the gemm! Raises paragraph is incomplete | Fixed; public caller and constructor names preserved through shared checks; 3,494 diagnostic, workspace, quick-path and allocation checks passed |
| [GEMM-4](2026-10-12_gemm.md) | Full tiles of the last column group load A under run-time masks (emulated per lane on NEON) | Fixed; full row tiles use unmasked loads and true edges retain masks. [Matched M1 product measurements](../measurements/gemm_full_tile_masks_apple-m1_20261012/README.md) show lower times for partial column groups, with 0.28% image growth; 454,214 focused assertions and 69,152 protected-memory checks passed |
| [GEMM-5](2026-10-12_gemm.md) | First-call compile time of tuned real profiles is mostly Julia inference, led by the both-transposed store | Open |
| [GEMM-6](2026-10-12_gemm.md) | Element-wise tile stores re-spill the accumulator and bounds-check every lane | Open |
| [GEMM-7](2026-10-12_gemm.md) | The unpacked A*B tile runs 1.2-1.5x slower than A*transpose(B) for in-cache sizes; cause not isolated | Open |
| [GEMM-8](2026-10-12_gemm.md) | Comments in packed.jl and the theory disagree with the code about which zero padding the edge tiles read | Prose corrected; documentation checks passed |
| [GEMM-9](2026-10-12_gemm.md) | gemm_tile!, gemm_tile_edge!, RowPanel and RegisterTile docstrings describe row-panel I/O that the code no longer uses | Prose corrected; documentation checks passed |
| [GEMM-10](2026-10-12_gemm.md) | Outdated comments: algorithm list of check_gemm_algorithm, quick-path comment, gemm test header | Algorithm, quick-path and test-header descriptions corrected |
| [GEMM-11](2026-10-12_gemm.md) | gemm_tile_reference! mixes the axes of C with 1-based indices of A and B under @inbounds | Implemented; relevant local checks passed |
| [GEMM-12](2026-10-12_gemm.md) | BySize runs serial reference loops for non-unit-stride or generic A or B unless the product packs with a workspace | Current generic fallback; faster strided drivers require measurements and bitwise checks |
| [GEMM-13](2026-10-12_gemm.md) | Packed requires a workspace of 126+ bytes even for k = 0 or an empty C | Accepted contract: Packed validates its declared workspace, including quick paths |
| [GEMM-14](2026-10-12_gemm.md) | `packs` computes the work product in Int128 without an overflow check | Implemented; relevant local checks passed |
| [L1-1](2026-10-12_level1.md) | Nrm2Sequential raises a MethodError once a group with a zero is followed by another group | Fixed; 3,837 focused checks passed |
| [L1-2](2026-10-12_level1.md) | ComplexF16 rotg loses most precision for tiny or subnormal inputs | Fixed; focused checks passed |
| [L1-3](2026-10-12_level1.md) | Mixed integer/Float16 axpy! and axpby! round the fma twice | Fixed; focused checks passed |
| [L1-4](2026-10-12_level1.md) | rotg, geru! and gerc! have no reachable docstring | Fixed; focused checks passed |
| [L1-5](2026-10-12_level1.md) | nrm2 and rotg raise internal MethodErrors for non-AbstractFloat real types | Explicit floating-result type checks implemented; local validation passed |
| [L1-6](2026-10-12_level1.md) | Real rotg with an overflowing norm returns c = s = 0; not documented | Fixed; focused checks passed |
| [L1-7](2026-10-12_level1.md) | Scalar conversion errors (InexactError) are not documented | Conversion failures documented in the common README contract |
| [L1-8](2026-10-12_level1.md) | Errors from dot name dotc; errors from geru!/gerc! name ger! | Public alias names preserved in entry errors; local validation passed |
| [L1-9](2026-10-12_level1.md) | rounding_depth(nrm2, Vectorized, Float16) raises an internal ErrorException | Unsupported vectorized norm-bound types rejected explicitly; local validation passed |
| [L1-10](2026-10-12_level1.md) | rotg comments name drotg/zrotg constants, but the code uses LAPACK's la_constants safmax | Prose corrected; documentation checks passed |
| [L1-11](2026-10-12_level1.md) | Complex axpy!/scal! defaults are not covered by the stated 384-byte budget | Budget qualifications restored in plan and CLAUDE; per-kernel byte-count comments remain open |
| [L1-12](2026-10-12_level1.md) | iamax budget comment says at most 384 bytes; ComplexF64 holds 448 | Prose corrected; documentation checks passed |
| [L1-13](2026-10-12_level1.md) | Scaled-copy head-limit comment does not match copy!'s streaming threshold | Prose corrected; documentation checks passed |
| [L1-14](2026-10-12_level1.md) | NEON chain count in dot and the "head preserves synchronization" claim in the plan are wrong | Prose corrected; documentation checks passed |
| [L1-15](2026-10-12_level1.md) | Float16 counts in the nrm2 docstring and a test comment are wrong | Implemented; relevant local checks passed |
| [L1-16](2026-10-12_level1.md) | nrm2 uses the non-public Base.inttype (and Base.setindex) | Open |
| [L1-17](2026-10-12_level1.md) | iamax NaN rule differs from idamax and OpenBLAS | Accepted contract: IAMAX returns the first NaN key; BLAS conventions can differ |
| [L1-18](2026-10-12_level1.md) | Near floatmax, nrm2's saturation window depends on the algorithm and differs from LAPACK | Accepted numerical contract: the documented saturation bound depends on the explicit algorithm |
| [L1-19](2026-10-12_level1.md) | underflow_weight of axpy!/scal!/axpby! is nonzero for n = 0 | Conservative bound for an empty operation; tightening it is optional |
| [L2-1](2026-10-12_level2.md) | A strided x or y makes gemv! read a contiguous A one element at a time (about 5x slower) | Open |
| [L2-2](2026-10-12_level2.md) | Generic paths allocate when a matrix operand is a SubArray with a vector row index | Implemented; relevant local checks passed |
| [L2-3](2026-10-12_level2.md) | trsv!/trsm! with an output narrower than T round each solved unknown before later unknowns use it; the docstrings do not say so | Prose corrected; documentation checks passed |
| [L2-4](2026-10-12_level2.md) | 'N': three whole vectors after the U-blocks take two passes (m = 24 slower than m = 32), and the comments say one | Implemented; whole-vector remainders use one pass with unchanged arithmetic. 448,947 focused checks, package-image reuse and 69,152 protected-memory checks pass. [M1 measurements](../measurements/gemv_whole_remainders_apple-m1_20261012/README.md) show shape-dependent gains and small regressions; x86 performance and image-size cost remain unmeasured |
| [L2-5](2026-10-12_level2.md) | default_algorithm(geru!/gerc!, ...) returns Reference although both kernels run Vectorized by default | Implemented; relevant local checks passed |
| [L2-6](2026-10-12_level2.md) | trsv! 'T'/'C' transposed W x W block and the complex U = 2 defaults exceed the 384-byte register budget; ComplexF32 spills even with AVX-512 code | Open |
| [L2-7](2026-10-12_level2.md) | The gemv! 'T'/'C' bits contract names `dot`, which is dotc; for complex 'T' the element is `dotu` | Prose corrected; documentation checks passed |
| [L2-8](2026-10-12_level2.md) | ger! docstring and reference comment say the product is "rounded once per real component"; complex products round twice | Prose corrected; documentation checks passed |
| [L2-9](2026-10-12_level2.md) | 'T'/'C' remainder columns run as single latency-bound dots | Open |
| [L2-10](2026-10-12_level2.md) | gemv_workspace_size has no default algorithm, unlike gemm/syrk/trsm_workspace_size | Default GEMV workspace algorithm implemented; local validation passed |
| [L2-11](2026-10-12_level2.md) | Public geru!, gerc! (and rotg) have no docstring binding | Fixed; focused checks passed |
| [L2-12](2026-10-12_level2.md) | InnerBLAS.ger! on complex data is geru, unlike LinearAlgebra.BLAS.ger! (gerc); the docstring does not warn | Prose corrected; documentation checks passed |
| [L2-13](2026-10-12_level2.md) | The workspace kernels' docstrings list forbidden aliases but omit the workspace | Workspace exclusivity and alias constraints documented in the common contract and matrix docstrings |
| [L2-14](2026-10-12_level2.md) | The Streaming gemv_kernel! method repeats the Vectorized body by hand | Fixed; one source template generates separate methods with their own thresholds; all 48 inspected lowered bodies are unchanged and 133,588 bitwise, layout, workspace, allocation, concurrency and precompile checks pass |
| [L2-15](2026-10-12_level2.md) | Unused local in trsv_columns_group!, and trsv test orders coupled to a gemv threshold | Fixed; unused local removed and long-column sizes specified independently; 59,254 bitwise, allocation and depth checks passed |
| [L2-16](2026-10-12_level2.md) | The masked 'N' rest pass compiles to a branch and a lane load per lane on AArch64 (unmeasured on NEON) | Open |
| [L2-17](2026-10-12_level2.md) | The complex gemv default U = 2 exceeds the 384-byte budget, which CLAUDE.md states without exceptions | Documentation addressed: CLAUDE.md and plan section 3.4 identify complex GEMV as a measured budget exception; the source cites the x86 and M1 evidence beside the default |
| [L2-18](2026-10-12_level2.md) | "Both forms compute the same result with the same operations" does not hold for a wrapper passed to the character form | Prose corrected; documentation checks passed |
| [L2-19](2026-10-12_level2.md) | trmv! accumulates from +0.0, so exact -0.0 results become +0.0 (BLAS keeps -0.0) | Accepted contract; docstring and plan state the zero-sign difference; 48 checks pin the existing real arithmetic |
| [L2-20](2026-10-12_level2.md) | Unreachable branch in gemv_n_rest! (`tail == W`) | Fixed; removed the full-width branch and stated the non-power-of-two tail precondition; 21,754 bitwise size/order checks and 69,152 protected-memory checks pass |
| [REPO-1](2026-10-12_repo.md) | dev/asm.jl inspects the non-concrete `RowPanel{T}` and drops the KB parameter | Implemented; relevant local checks passed |
| [REPO-2](2026-10-12_repo.md) | Weekly harness smoke run skips the gemm and syrk suites; CI comment and plan disagree | Implemented; relevant local checks passed |
| [REPO-3](2026-10-12_repo.md) | Push CI job grew to 22-36 min of serial tests, peak RSS 58% of runner memory | Full suite partitioned across two independent runners; all 230 names belong to exactly one group; baseline at 335d060 was 52m44s with 79.7% peak RSS; grouped CI passed at 3760458; subsequent changes await CI |
| [REPO-4](2026-10-12_repo.md) | CI never tests the default `--check-bounds=auto` package image | Generic-x86 automatic-bounds and package-image reuse CI checks pass |
| [REPO-5](2026-10-12_repo.md) | Each main cache entry carries up to ten stale InnerBLAS package images | CI limits retained compiled variants to two and saves cache only on success |
| [REPO-6](2026-10-12_repo.md) | Action versions lag; Dependabot PRs open since 2026-09-26; Node.js 20 warning | Actions updated to the versions in the existing dependency PRs; checkout, setup and cache steps pass in CI |
| [REPO-7](2026-10-12_repo.md) | CompatHelper and TagBot use `secrets.DOCUMENTER_KEY`, which does not exist | Removed absent SSH-key references; workflows use the repository token and its trigger limitations |
| [REPO-8](2026-10-12_repo.md) | dev/asm.jl load/store patterns miss AVX-512 broadcasts, vmovddup, ldur/stur/ld1r | Implemented; relevant local checks passed |
| [REPO-9](2026-10-12_repo.md) | Weekly matrix duplicates itself and the push job: '1.13' and '1' are both 1.13.1 | Minimum pinned to 1.13.0; weekly matrix no longer duplicates current stable by version alias |
| [REPO-10](2026-10-12_repo.md) | Stdlib compat entries have no upper bound; SHA keeps a dead 0.7 range | Open |
| [REPO-11](2026-10-12_repo.md) | .gitignore has template docs/ entries; `__pycache__/` ignored only per directory | Prose corrected; documentation checks passed |
| [SIMD-1](2026-10-12_simd.md) | Unused code in `realigned.jl`: the field `pend`, fallback methods, and `Val(step)` | Open |
| [SIMD-2](2026-10-12_simd.md) | Docstrings of `Realigned` and `aligned_block` do not describe which loads are unaligned or how they are declared | Prose corrected; documentation checks passed |
| [SIMD-3](2026-10-12_simd.md) | Docstring drift: `VecLike`, `rget_partial`, `aligned_loop`, `Strided` | Prose corrected; documentation checks passed |
| [SIMD-4](2026-10-12_simd.md) | Docstrings and comments describe history instead of the current behavior | Prose corrected; documentation checks passed |
| [SIMD-5](2026-10-12_simd.md) | The stride ±2 real dot reads the elements between its operand's elements | Fixed; exact-element scalar loads replace overlapping vector reads. 2,772 bitwise, 48 LLVM/read-layout, 30 allocation/concurrency and 69,152 protected-memory checks pass; the paired M1 record documents the Float32 cost |
| [SIMD-6](2026-10-12_simd.md) | Loop helpers do not check the head preconditions and skip elements when they are violated | Private helper preconditions; public entry validation remains the contract boundary |
| [SIMD-7](2026-10-12_simd.md) | Realignment uses vector-size granularity, so every real dot parameterization compiles W-1 realigned loops | Compilation-cost investigation; arithmetic and correctness are unchanged |
| [SIMD-8](2026-10-12_simd.md) | Four generated shuffle helpers have no inline hint | Optional inline tuning; adopt only with generated-code and timing evidence |
| [SYRK-1](2026-10-12_syrk.md) | `underflow_weight(herk!)` accepts a complex α that herk! rejects; rank-k depth and workspace errors use gemm!'s names | Implemented; relevant local checks passed |
| [SYRK-2](2026-10-12_syrk.md) | Packed rank-k driver splits each micro-tile that crosses the diagonal into R one-vector tiles, including tiles that store nothing | Open |
| [SYRK-3](2026-10-12_syrk.md) | Docstring statements on transpose flags and on bit equality with gemm! do not hold for mixed real/complex arrays and complex-typed scalars | Array-type flag rules and converted-scalar bitwise contract clarified |
| [SYRK-4](2026-10-12_syrk.md) | herk!'s error for a complex α or β names the real type as the element type | Error identifies the required scalar type rather than the array element type; local validation passed |
| [SYRK-5](2026-10-12_syrk.md) | syrk!/herk! drivers specialize on the scalar types, so each complex type compiles the drivers ten times instead of four | Open |
| [SYRK-6](2026-10-12_syrk.md) | Rank-k drivers copy gemm!'s block loops, on which the bit-equality contract depends; minor clarity issues | Open |
| [SYRK-7](2026-10-12_syrk.md) | Diagonal, small-triangle and crossing tiles load A under run-time masks, which NEON emulates lane by lane (unmeasured) | Open |
| [TEST1-1](2026-10-12_tests_1.md) | Nrm2Sequential tests never reach a second group, so the zeros mode and its MethodError go untested | Fixed; 3,837 focused checks passed |
| [TEST1-2](2026-10-12_tests_1.md) | syrk!, herk!, trsm!, trsv! and trmv! have no concurrency test | Fixed; focused checks passed |
| [TEST1-3](2026-10-12_tests_1.md) | Workspace tests skip the plan's every-offset, exact-length and guard-byte checks for most kernels | Fixed; 3,837 focused checks passed |
| [TEST1-4](2026-10-12_tests_1.md) | No test can detect a read outside an operand | Guard-page subprocess checks pass 69,152 vector, matrix and workspace checks on M1; broader algorithm/layout coverage remains open |
| [TEST1-5](2026-10-12_tests_1.md) | No exceptional-value (Inf/NaN) tests for gemm!, syrk!, herk! and ger!/geru!/gerc! | GEMM, SYRK/HERK and GER alias exceptional-value sweeps pass 163,530 checks, including packed edges, both triangles and beta-zero output handling |
| [TEST1-6](2026-10-12_tests_1.md) | Shipped profile tiles have no deterministic size and flag sweeps; the Tuned test runs a timing-dependent tile | Deterministic candidate sweeps cover all BLAS types, flags, tuning tiles and row-block settings. M1 checks pass for GEMM (214,830), rank-k (145,416) and table-selected TRSM profiles (50,304), with bounds checks enabled. Direct TRSM candidate sweeps pass 171,936 checks covering both sides and three packed diagonal blocks. Tuned wrapper coverage passes 344 checks across all four BLAS types and valid level-3 flags |
| [TEST1-7](2026-10-12_tests_1.md) | The GC-frame test misses the level 3 checked functions (which set up a frame on every call), syrk!/herk!/geru! and all workspace methods | Checked-layer and workspace GC-frame regressions added; all 76 frame checks passed |
| [TEST1-8](2026-10-12_tests_1.md) | gemv! layout test never runs the unit-stride fast path on views or offset vectors; column form and Streaming run only on dense arrays | Unit-stride padded views, offset vectors and reversed columns pass 111,712 checks across all BLAS types and transpose flags; workspace writes verify column-form selection |
| [TEST1-9](2026-10-12_tests_1.md) | gemv! and ger! layout tests use one shape (7 x 5), below one vector of most types | GER and GEMV layout sweeps cover all BLAS types, explicit parameters, full groups and remainders; GEMV includes reversed matrix rows/columns. 337,680 layout checks pass on M1 |
| [TEST1-10](2026-10-12_tests_1.md) | trsv!/trmv! layout tests miss 'T', unit diagonal, Float32, ComplexF64 and full complex vectors; no zero-diagonal test | Layouts cover all four BLAS types, flags, empty and full-vector sizes; exceptional values and zero diagonals match their reference contracts. 61,562 checks pass on M1 |
| [TEST1-11](2026-10-12_tests_1.md) | trsm! bit test never runs the default right tile on a full row block, nor 3·NR on the left | Default row and column dimensions sweep through three tiles; default/profile edge checks and 3,600 zero, subnormal and extreme-diagonal checks pass |
| [TEST1-12](2026-10-12_tests_1.md) | syrk!/herk! bits sweep stops below 3x the unroll width of a listed tile and never runs the default Float64 packed 'N' driver | Rank-k sweeps derive their size bounds from each listed tile, cross two reduction blocks and explicitly exercise the default Packed driver for every type and flag; 39,576 checks pass on M1 with bounds checks enabled |
| [TEST1-13](2026-10-12_tests_1.md) | The realigned dot path is tested only with each type's default W and U | Explicit widths and accumulator counts cover every lane offset, threshold and tail lengths, with aligned comparisons and protected storage boundaries; 108,170 checks pass on M1 |
| [TEST1-14](2026-10-12_tests_1.md) | Matrix layout variants omit negative and zero column strides, which take the UnitStride pointer paths | Fixed; 4,736 matrix-kernel checks cover negative row/column strides and repeated input columns across all four types, flags and product/solve algorithms |
| [TEST1-15](2026-10-12_tests_1.md) | The iamax search-loop item runs Float64 with U = 4, not the shipped default U = 3 | The search-loop sweep includes the actual default parameters and retains the explicit alternatives; 37,252 checks pass on M1 with bounds checks enabled |
| [TEST1-16](2026-10-12_tests_1.md) | Harness timing, calibration sweeps, drift and the run loop have no unit tests; the weekly smoke run skips gemm, syrk and calibrate.jl | Fixed; timing policies, run-case records, drift, ownership and small calibration sweeps checked; 82 new unit assertions, two-caller calibration and 88-case comparison smoke passed; weekly CI includes every suite and calibrate.jl |
| [TEST1-17](2026-10-12_tests_1.md) | AllocCheck coverage: two element types only, on a false justification; no geru!, profile algorithms or reversed views | Fixed; all four types, geru!, reversed vectors and GER, and every table-selected product/solve profile covered; 22,412 affected-item checks plus 100 profile/reversed-vector checks passed |
| [TEST1-18](2026-10-12_tests_1.md) | 'Output not written' tests cannot fail for a kernel that rescales by one | Read-only mapped outputs verify scal!, axpby!, GEMV and GEMM quick paths, including explicit algorithms, flags and strides; 1,656 checks pass on M1 and existing guard-page suites remain green |
| [TEST1-19](2026-10-12_tests_1.md) | Reference dot, dotu and axpy! never run on strided, offset, reversed or generic layouts | Reference and default dot/axpy tests cover every vector-layout pair and mixed element types; 908 checks pass on M1 with bounds checks enabled |
| [TEST1-20](2026-10-12_tests_1.md) | ger! and gemv! bit tests never run non-default Vectorized parameters at full size ranges | GER default and explicit scalar, odd-unroll and wide-vector parameters cover full size/layout sweeps; GEMV parameters cover every size through three groups. 93,108 checks pass on M1 |
| [TEST1-21](2026-10-12_tests_1.md) | Tile-level gemm tests cover only part of the tile parameter space | Open |
| [TEST1-22](2026-10-12_tests_1.md) | Precompile reuse test uses only unit scalars and omits syrk!, herk!, geru! and the realigned dot; geru! is not in the workload | Fixed; fresh-process reuse passes for all four types with non-unit and zero scalars, rank-k kernels, geru! and realigned dot |
| [TEST1-23](2026-10-12_tests_1.md) | The abstract-element-type test covers level 1 and gemv! only | Matrix entries reject abstract/union element types and incompatible output types before mutation, including empty and zero-alpha calls; 562 focused checks pass on M1 |
| [TEST1-24](2026-10-12_tests_1.md) | rotg tests never reach the upper scaling clamp (components of 2^1022 and above) | Fixed; focused checks passed |
| [TEST1-25](2026-10-12_tests_1.md) | Aqua runs without the undocumented-names check; gerc!, geru! and rotg have no docstring binding | Fixed; focused checks passed |
| [TEST1-26](2026-10-12_tests_1.md) | Reproducibility and concurrency items do not assert the floating-point environment, contrary to plan 3.1 | The runner and concurrency helper share an all-thread environment check; 11 focused checks pass with four Julia threads, including rejection before the callback runs |
| [TEST1-27](2026-10-12_tests_1.md) | Edge-tile test takes pointers into A and B outside GC.@preserve | Edge-tile test preserves both input arrays and the output owner while raw pointers are used; all 6,720 edge checks pass |
| [TEST1-28](2026-10-12_tests_1.md) | SIMD layer: no static check against reassociating reductions or for @nounroll metadata | Fixed; 36 LLVM checks reject reassociation flags in horizontal and accumulator sums and verify no-unroll metadata before LLVM optimization for both loop forms |
| [TEST1-29](2026-10-12_tests_1.md) | trsm!/trsv! library comparisons reuse the product library depth | Fixed; separate library solve depths are stated as a conditional model and BLAS residuals are checked directly; 5,232 solve/product accuracy assertions pass |
| [TEST1-30](2026-10-12_tests_1.md) | No time limit for CI jobs or test items | Implemented; relevant local checks passed |
| [TEST1-31](2026-10-12_tests_1.md) | Tests assume POSIX and a git executable | Fixed; portable paths and hook fixtures, Windows filename/symlink guards, and explicit missing-Git skips. Harness helpers load without Git while measurement startup still requires captured source identity. 73 normal checks and 24 missing-Git checks pass with one intended skip; Windows execution remains unverified |
| [TEST1-32](2026-10-12_tests_1.md) | Host-native codegen assertions depend on the runner CPU and Julia release, and passing logs do not record the CPU | Partial; suite startup records Julia, LLVM, target and CPU information, verified locally. A fixed-target code-generation matrix remains open with TEST2-1 |
| [TEST1-33](2026-10-12_tests_1.md) | TestUtils.fma_dot_written uses Base.fma, which double-rounds for Float16 | Scalar fusion uses the package arithmetic; 27,267 Float16 reference checks and affected arithmetic-order tests pass |
| [TEST1-34](2026-10-12_tests_1.md) | gamma_bound rounds to nearest, so the tolerance is not a strict upper bound | Gamma rounds upward with explicit depth and precision limits; exact-rational comparisons pass |
| [TEST2-1](2026-10-12_tests_2.md) | Code-generation assertions in the correctness suite depend on the runner's CPU and the LLVM version | Open |
| [TEST2-2](2026-10-12_tests_2.md) | Two tolerances are not derived bounds, and the random streams are not pinned | Partial; largest-parameter reductions use derived bounds, stable inputs and cancellation cases (80 checks); first profile calls run in a fresh process (10 child assertions). Real and complex ROTG branches have derived finite-range bounds, including separate scales, small ratios and uncertain branch choices; 106,988 rotation checks and the theory build pass. Finite accuracy grids require bounds without empirical fallbacks. ROTG library comparisons use conditional safe-scaling and modulus/phase bounds, validate each implementation against higher precision, and compare with the sum of bounds. All rotation inputs use stable real-component streams; 138,811 rotation checks and the theory build pass locally. Suite-wide stable inputs remain open | | Partial; largest-parameter reductions and finite ROTG branches use derived bounds. Library ROTG comparisons use conditional evaluation bounds and check each implementation against higher precision. First-profile checks run in a fresh process (10 child assertions). Core vector and rotation tests use stable real-component streams; 518,762 checks across 64 selected items, including the guard-page subprocess, pass locally with bounds checks. The theory builds. Stable inputs for matrix and auxiliary tests remain open |
| [THEORY-1](2026-10-12_theory.md) | gemm.tex and introduction.tex say block sizes are tuned per machine; the code fixes kc, mc and nc everywhere | Implemented; relevant local checks passed |
| [THEORY-2](2026-10-12_theory.md) | The workspace-offset, guard, exceptional-value and concurrency checks described in testing.tex are missing for several public kernels | Open |
| [THEORY-3](2026-10-12_theory.md) | "Results stay within the error bounds" without hardware FMA is false: emulated fma errs by up to η in the subnormal range | LLVM FMA implemented; M1 and generic-x86 arithmetic CI checks pass |
| [THEORY-4](2026-10-12_theory.md) | level1.tex says no arithmetic kernel peels for alignment; all elementwise kernels and ger! store an alignment head | Implemented; relevant local checks passed |
| [THEORY-5](2026-10-12_theory.md) | testing.tex describes a random-projection (Freivalds) check for large products that does not exist | Implemented; relevant local checks passed |
| [THEORY-6](2026-10-12_theory.md) | testing.tex lists only four cases where bits are compared; the suite's main contracts are bit equalities | Implemented; relevant local checks passed |
| [THEORY-7](2026-10-12_theory.md) | testing.tex attributes harness flags to the unit tests and says tests "establish" the FP environment | Corrected; theory build passed |
| [THEORY-8](2026-10-12_theory.md) | measurement.tex's calibration description disagrees with bench/calibration.jl | Corrected; theory build passed |
| [THEORY-9](2026-10-12_theory.md) | gemm.tex's kc-from-L1 heuristic fails on x86 for every shipped tile at kc = 256 | Implemented; relevant local checks passed |
| [THEORY-10](2026-10-12_theory.md) | level2.tex attributes the difference of vectorized transposed trmv! from Reference to the vector width only | Corrected; theory build passed |
| [THEORY-11](2026-10-12_theory.md) | The rounding-depth definition leaves out roundings of earlier products that form a factor of the term | Corrected; theory build passed |
| [THEORY-12](2026-10-12_theory.md) | The theory does not state or apply the portable 64-byte vector and 384-byte register budget behind the defaults | Corrected; theory build passed |
| [THEORY-13](2026-10-12_theory.md) | No theory coverage of the implemented level 3 kernels other than gemm | Corrected; theory build passed |
| [THEORY-14](2026-10-12_theory.md) | Solution to ex:gemv-traffic ignores the x re-reads of the register-blocked form | Corrected; theory build passed |
| [THEORY-15](2026-10-12_theory.md) | floating_point.tex: no Float16 row in tab:formats, fl undefined just above floatmax, misleading tick at 8 | Corrected; theory build passed |
| [THEORY-16](2026-10-12_theory.md) | Notation overloads: p, r, A, L, κ and u_p have several meanings | Corrected; theory build passed |
| [THEORY-17](2026-10-12_theory.md) | References: smith2019 has no arXiv identifier; Anderson (2017) cited in plain text | Corrected; theory build passed |
| [THEORY-18](2026-10-12_theory.md) | The operations table gives trsm! for the left side only | Corrected; theory build passed |
| [THEORY-19](2026-10-12_theory.md) | The reproducibility chapter mentions flushing subnormal results only, not treating subnormal inputs as zero | Corrected; theory build passed |
| [TRSM-1](2026-10-12_trsm.md) | Packed update runs a partial micro-panel as nr one-column tiles, each one latency-bound fma chain | Open |
| [TRSM-2](2026-10-12_trsm.md) | BySize packs every order above kc, whatever the shape of B; empty B needs a large workspace | Empty-output workspace requirement fixed and tested; narrow-B tuning still requires measurements |
| [TRSM-3](2026-10-12_trsm.md) | trsm_workspace_size docstring bound (kc + 16) kc is false for side 'R' when mc > kc | Prose corrected; documentation checks passed |
| [TRSM-4](2026-10-12_trsm.md) | Diagonal-copy layout is computed in two places with no check that the copy fits | Leading-dimension formula shared by sizing and driver; offset and guard tests cover workspace bounds |
| [TRSM-5](2026-10-12_trsm.md) | trsm_diagonal_ld returns power-of-two leading dimensions, contrary to its comment and the docs | Prose corrected; documentation checks passed |
| [TRSM-6](2026-10-12_trsm.md) | Right-side unpacked solve handles leftover columns one per pass | Open |
| [TRSM-7](2026-10-12_trsm.md) | Right-side solves read op(A) for 'T'/'C' along lda-strided lines; the selection rules ignore A's stride | Open |
| [TRSM-8](2026-10-12_trsm.md) | Complex trsm!/trsv! test bound counts Smith's division as depth 4, which no document justifies | Fixed; the theory derives the componentwise Smith bound and global complex residual bound with explicit range assumptions; accuracy checks and the theory build pass |
| [TRSM-9](2026-10-12_trsm.md) | Docs say transposed left tiles read A one element at a time; one-column tiles use the trsv! block-transpose path | Prose corrected; documentation checks passed |
| [TRSM-10](2026-10-12_trsm.md) | The vector form of Smith's division is written twice (left_divide duplicates divide_parts) | Open |
| [TRSM-11](2026-10-12_trsm.md) | trsm_workspace_size errors name gemm_workspace_size and a k the caller did not pass | Negative-dimension errors identify TRSM and caller dimensions; oversized delegated GEMM errors remain open |
| [TRSM-12](2026-10-12_trsm.md) | Package image is about 4% native code; inferred IR of inline helpers dominates, with trsm_solve_left! the largest single item | Open |
| [TRSM-13](2026-10-12_trsm.md) | RegisterTile accepts trsm! tiles whose generated left row solve takes minutes to compile | Open |
| [TRSM-14](2026-10-12_trsm.md) | Complex row solve chooses the diagonal against a complex constant, which the parts_or_zero rule forbids | Open |
| [TRSM-15](2026-10-12_trsm.md) | The composite-constant rule is documented only in one trsm comment; the plan lost it | Conditional component-load rule documented in the plan |
| [TUNE-1](2026-10-12_tuning.md) | Unions of BLAS types reach default-parameter code and raise MethodError instead of ArgumentError | Implemented; relevant local checks passed |
| [TUNE-2](2026-10-12_tuning.md) | Measured profiles (and `Tuned()`) never take the M1-measured `:neon` thresholds for real types | Implemented; relevant local checks passed |
| [TUNE-3](2026-10-12_tuning.md) | An interrupted or failed first measurement disables `tuned_profile(T)` and `Tuned()` for the rest of the process | Implemented; relevant local checks passed |
| [TUNE-4](2026-10-12_tuning.md) | The setup advice in the `Tuned`/`tuned_profile` docstrings avoids neither allocation nor compilation | Setup guidance includes function barriers and warming each call signature |
| [TUNE-5](2026-10-12_tuning.md) | Each `Tuned()` call boxes the 392-byte or 784-byte algorithm | Open |
| [TUNE-6](2026-10-12_tuning.md) | `gemv!` with a workspace is not precompiled (0.4-1.5 s first call) | Fixed; workspace character and wrapper forms included; fresh-process reuse passed |
| [TUNE-7](2026-10-12_tuning.md) | `Tuned()` measures the profile before it validates the arguments | Implemented; relevant local checks passed |
| [TUNE-8](2026-10-12_tuning.md) | `rounding_depth`/`underflow_weight` have no methods for `Tuned()` | Bounds cover both profile and mixed-type Reference paths without measuring; regression checks passed |
| [TUNE-9](2026-10-12_tuning.md) | Row-block KB values that the tile ignores split types, so the choice among them is noise and kernels are compiled twice | Open |
| [TUNE-10](2026-10-12_tuning.md) | The `:avx2`/`:neon` profiles solve the right side of `trsm!` with the 1x6 tile, not the default's 2x3 | Open |
| [TUNE-11](2026-10-12_tuning.md) | The precompile workload sizes the `syrk!`/`herk!` workspace with `gemm_workspace_size` | Fixed; rank-k workload uses syrk_workspace_size |
| [TUNE-12](2026-10-12_tuning.md) | Precompile coverage gaps: default workspace-size queries and `geru!`; the test omits `syrk!`/`herk!` | Fixed; default workspace queries and geru! included; rank-k reuse checked in a fresh process |
| [TUNE-13](2026-10-12_tuning.md) | `measure_gemm_profile` does not validate `register_files` | Implemented; relevant local checks passed |
| [TUNE-14](2026-10-12_tuning.md) | The threshold and tile docstrings dropped the records that set current values | Fixed; table docstrings and the measurement index identify broad sweeps and entry-specific evidence, and state the NEON tile-evidence gap; source parses, runtime text is unchanged, and all evidence paths resolve |
| [TUNE-15](2026-10-12_tuning.md) | Public docstrings name non-public constants | Public parameter tables and constructor limits documented directly; local validation passed |
| [TUNE-16](2026-10-12_tuning.md) | Outdated gemv path description in `precompile.jl`; Vectorized docstring points to `src/level1/` only | Fixed; workload comment states its current coverage and Vectorized points to each implementation file |
| [TUNE-17](2026-10-12_tuning.md) | `GEMM_ROW_BLOCK_BYTES` docstring: "per pair of lanes on NEON" contradicts the AArch64 record | Scalar-load cost described without an unsupported NEON instruction count |
| [TUNE-18](2026-10-12_tuning.md) | Character-flag entry points compile every flag pair on the first call with a non-default algorithm | Open |
| [TUNE-19](2026-10-12_tuning.md) | The `:neon` complex tile (32,2,4,1) needs the whole NEON register file for its accumulators | Open |
| [TUNE-20](2026-10-12_tuning.md) | The rank-k `cols` field of a `PackThreshold` can never bind | Shared threshold representation; rank-k uses the larger row and column lower bound |
| [TUNE-21](2026-10-12_tuning.md) | Default and profile `nc = 2048` is not a multiple of NR | Valid fixed block edge; tuning nc is a future measurement task |
| [BENCH-1](2026-10-12_bench.md) | Concurrent rows use the fastest call over all callers and rounds as their headline time, which can reverse backend ratios | Fixed; focused checks passed |
| [BENCH-2](2026-10-12_bench.md) | Each backend picks its evaluation policy and batch size from its own pilot, so paired rows are timed under different protocols and working sets | Implemented; relevant local checks passed |
| [BENCH-3](2026-10-12_bench.md) | ger! timing treats the input y as the output: batch and round copies share one A, and the restore skips the cache read-back | Fixed; focused checks passed |
| [BENCH-4](2026-10-12_bench.md) | level_values falls back to a working set inside the previous cache level, so multi-caller "L3" bandwidths are L2 values | Fixed; focused checks passed |
| [BENCH-5](2026-10-12_bench.md) | The concurrent rounds size their batch by time, so small reads-output cases are timed from L2 or beyond, and c1 and c8 records of the same case measure different regimes | Implemented; relevant local checks passed |
| [BENCH-6](2026-10-12_bench.md) | The rank-k check skips the untouched triangle and accepts a nonzero imaginary diagonal for herk! | Implemented; relevant local checks passed |
| [BENCH-7](2026-10-12_bench.md) | Records do not identify the code variant that ran (package-image targets, OpenBLAS core, MKL dispatch) | Image targets, Julia target setting and backend dispatch metadata implemented; active multi-target variant remains unresolved |
| [BENCH-8](2026-10-12_bench.md) | A failed concurrent measurement records a secondary barrier error, as multi-line text, instead of the root cause | Implemented; relevant local checks passed |
| [BENCH-9](2026-10-12_bench.md) | The quiet-machine procedure was removed from the plan, but harness docstrings still cite it; other section references are stale | Section references corrected and quiet-machine procedure restored |
| [BENCH-10](2026-10-12_bench.md) | Inconclusive and diagnostic checks pass NaN, Inf and gross errors from finite inputs | Implemented; relevant local checks passed |
| [BENCH-11](2026-10-12_bench.md) | calibration_drift treats a NaN drift as undisturbed and ignores the calibration of the measured caller count | Implemented; relevant local checks passed |
| [BENCH-12](2026-10-12_bench.md) | Record identity is read when the record is written, not when the code was loaded; a git failure at the end discards all rows | Implemented; relevant local checks passed |
| [BENCH-13](2026-10-12_bench.md) | An interrupt or an error in the final calibration loses every measured row; calibrate.jl runs main unguarded | Implemented; relevant local checks passed |
| [BENCH-14](2026-10-12_bench.md) | compare.jl children inherit the parent's Julia flags and startup file, and the harness neither rejects nor records options that distort timings | Implemented; relevant local checks passed |
| [BENCH-15](2026-10-12_bench.md) | Library gemv! with an m×0 op(A) and β ≠ 0 fails the check | Implemented; relevant local checks passed |
| [BENCH-16](2026-10-12_bench.md) | gerc! rows would record Reference() as their InnerBLAS algorithm | GERC default selection fixed with the other public alias defaults; harness validation passed |
| [BENCH-17](2026-10-12_bench.md) | prob_terms is per element for ger! and counts unchecked entries for gemm!/syrk! | Probability diagnostic counts only checked output entries; regression checks passed |
| [BENCH-18](2026-10-12_bench.md) | axpby! with β = 0 is counted at 3 flops per element | Implemented; relevant local checks passed |
| [BENCH-19](2026-10-12_bench.md) | No suite measures gerc!, β = 0 or complex α/β in products | Open |
| [BENCH-20](2026-10-12_bench.md) | budget.jl misses most first-call costs and undercounts specializations | Open |
| [BENCH-21](2026-10-12_bench.md) | The CLI does not validate option values; some bad values fail silently | Implemented; relevant local checks passed |
| [BENCH-22](2026-10-12_bench.md) | report.jl fails on a directory that holds a sweep_defaults record | Implemented; relevant local checks passed |
| [BENCH-23](2026-10-12_bench.md) | The report labels ger! rows by n only, so different shapes print the same label | Implemented; relevant local checks passed |
| [BENCH-24](2026-10-12_bench.md) | The ratio summary is labeled "by class" but groups by holding level | Implemented; relevant local checks passed |
| [BENCH-25](2026-10-12_bench.md) | cache_levels throws on an incomplete sysfs cache description instead of returning the documented empty result | Implemented; relevant local checks passed |
| [BENCH-26](2026-10-12_bench.md) | power_mode warns on "governor powersave" under intel_pstate/amd-pstate active mode and does not record EPP | Open |
| [BENCH-27](2026-10-12_bench.md) | Records lack competing load and key machine identity fields | Open |
| [BENCH-28](2026-10-12_bench.md) | Complex operands come from Random's complex randn, which StableRNGs does not guarantee across Julia versions | Implemented; relevant local checks passed |
| [BENCH-29](2026-10-12_bench.md) | Load calibration is limited by addition latency on Apple M1 and under-reports loads per FMA | Open; [paired M1 measurements](../measurements/load_calibration_apple-m1_20261012/README.md) favor integer accumulation at 16 bytes but show no consistent gain at 32 or 64 bytes; peak throughput remains unverified |
| [BENCH-30](2026-10-12_bench.md) | calibration_drift prose from fbda9b7 says L1 and L2 are excluded, but the code watches the last reported level, which is L2 on Apple | Implemented; relevant local checks passed |
| [BENCH-31](2026-10-12_bench.md) | Test helpers and bound formulas are duplicated across test setup modules and bench/check.jl | Open |
| [BENCH-32](2026-10-12_bench.md) | Harness prose uses KB and MB for binary sizes | Prose corrected; documentation checks passed |
| [BENCH-33](2026-10-12_bench.md) | The sampled product check misses whole rows of edge tiles; its comment overstates coverage | Sample coverage described accurately; projections and exhaustive edge checks remain proposed |
| [BENCH-34](2026-10-12_bench.md) | The composed workload calls dotc with x and y aliased | Read-only dot operands explicitly permitted to alias |
| [BENCH-35](2026-10-12_bench.md) | The multi-caller composed workload spawns @threads tasks inside every timed call | Open |
