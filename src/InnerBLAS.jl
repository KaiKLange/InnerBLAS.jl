"""
    InnerBLAS

Dense linear algebra on the calling thread. Use qualified names such as
`InnerBLAS.gemv!('N', α, A, x, β, y)`. The package exports no names, so
you can use it alongside `LinearAlgebra`.

For `gemv!` and `gemm!`, specify the matrix operation with a BLAS flag
(`'N'`, `'T'` or `'C'`) or pass a matrix wrapped in `transpose` or
`adjoint`. The triangular kernels `trsv!`, `trmv!`, `trsm!` and `trmm!`
also accept triangular wrappers from `LinearAlgebra`.

Ordinary primal calls use [`Fast`](@ref) when you omit the final
[`Algorithm`](@ref) argument. For reproducible arithmetic, pass the result
of [`default_algorithm`](@ref) explicitly. Direct pullbacks document their
own defaults.

Arithmetic normally uses the promoted element type of the arrays.
[`Widened`](@ref) can increase the compute precision. For compute type
`T`, real scalars convert to `real(T)` and complex scalars to `T` before
the kernel uses them. A complex scalar in a real role must have zero
imaginary part. A conversion that throws does so before any output is
written. A floating-point conversion can also round a finite scalar to
zero or infinity. Copying and filling convert to the destination type.

Array element types must be concrete. Arithmetic requires numeric elements
and excludes Boolean compute types for arithmetic outputs. An abstract
element type such as `Number` or a union such as `Union{Float32,Float64}`
raises an `ArgumentError`.

With a resolved algorithm and sufficient workspace, numerical kernels
allocate nothing for element types with non-allocating arithmetic. Eligible
Level 3 calls can borrow [`task_workspace`](@ref) when you omit the
workspace. Creating or growing that vector can allocate. Resolving a
[`Tuned`](@ref) profile can also allocate. On x86-64, a `gemm!` call with
unprofiled Fast and without a workspace can time two register tiles once
per BLAS element type per process ([`PLAIN_WIDE_TILE`](@ref)). Types such as `BigFloat`
can allocate for arithmetic and intermediate arrays. Their precision and
rounding settings affect the result.
"""
module InnerBLAS

using LinearAlgebra: LinearAlgebra, Adjoint, Transpose
using PrecompileTools: @compile_workload, @setup_workload
using SIMD: SIMD, Vec, shufflevector, vifelse, vload, vstore, vstorent

public Algorithm, Reference, Fast, Vectorized, Nrm2Sequential, Streaming, Unpacked, Packed, BySize, Blocked,
       Unblocked, Sided, Widened, Split, Checked, Saturating, CheckedInt, SaturatingInt
public PackThreshold, TrsmThreshold, StrideThreshold, GEMM_NO_STRIDES, PackedBlocks
public DEFAULT_STREAMING_BYTES, DEFAULT_VECTOR_BYTES, default_width, narrow_width
public default_algorithm
public rounding_depth, underflow_weight, storage_roundings, check_environment
public task_workspace, TASK_WORKSPACE_WORK
public dot, dotc, dotu, axpy!, nrm2, gemv!, gemv_workspace_size, ger!, geru!, gerc!
public SumOfSquares, sumsq, axpy_dot!
public syr!, her!, syr2!, her2!, syr_workspace_size, symv!, hemv!, symv_workspace_size
public ger_batch!, gerc_batch!, trsv_batch!, gemv_batch!, gemv_batch_workspace_size, nrm2_batch!
public gemm!, gemm_workspace_size, symm!, hemm!, symm_workspace_size
public sycong!, hecong!, congruence!, sycong_workspace_size, pocong!, pocong_workspace_size
public sy2cong!, he2cong!, sy2cong_workspace_size
public gemm3!, gemm3_order, gemm3_workspace_size
public sygst!, hegst!, hegst_workspace_size
public gemm_pullback_a!, gemm_pullback_b!, gemm_pullback_workspace_size
public trsm_pullback!, trsm_pullback_workspace_size
public symm_pullback_a!, hemm_pullback_a!, symm_pullback_b!, hemm_pullback_b!,
       symm_pullback_workspace_size, syrk_pullback!, herk_pullback!, syrk_pullback_workspace_size
public trmm_pullback!, trmm_pullback_workspace_size, potrf_pullback!, potrf_pullback_workspace_size
public potrs_pullback!, potrs_pullback_workspace_size, getrf_pullback!, getrf_pullback_workspace_size
public getrs_pullback!, getrs_pullback_workspace_size
public trtri_pullback!, trtri_pullback_workspace_size, potri_pullback!, potri_pullback_workspace_size
public geqrf_pullback!, geqrf_pullback_workspace_size
public hemv_workspace_size, trmv_workspace_size, her_workspace_size, syr2_workspace_size,
       her2_workspace_size, hemm_workspace_size, herk_workspace_size, syr2k_workspace_size,
       her2k_workspace_size, sygst_workspace_size, hecong_workspace_size,
       congruence_workspace_size, he2cong_workspace_size, herkw_workspace_size,
       hemm_pullback_workspace_size, herk_pullback_workspace_size
public gemmw!, syrkw!, herkw!, gemmw_workspace_size, syrkw_workspace_size
public PackedB, pack_b, packed_b_size
public syrk!, herk!, syrk_workspace_size, gemmt!, gemmt_workspace_size, syr2k!, her2k!
public trsm!, trsm_workspace_size, trsv!, trmv!, trsv_workspace_size, trmm!, trmm_workspace_size
public PackedTriangle, pack_triangle, packed_triangle_size
public potrf!, potrf_workspace_size, getrf!, getrf_workspace_size, DEFAULT_FACTORIZATION_NB
public trtri!, trtri_workspace_size, potri!, potri_workspace_size
public potrs!, potrs_workspace_size, getrs!, getrs_workspace_size
public geqrf!, geqrf_workspace_size, vectorized_geqrf, blocked_geqrf, DEFAULT_QR_NB,
       DEFAULT_QR_CROSSOVER
public gemm_tiles, trsm_left_tile, gemm_row_block_bytes, gemm_thresholds, trsm_thresholds
public GemmProfile, GEMM_TILES, GEMM_ROW_BLOCK_BYTES, GEMM_THRESHOLDS, TRSM_LEFT_TILES, TRSM_THRESHOLDS,
       PROFILE_KC, PACKED_A_BYTES, PACKED_BLOCKS, packed_blocks, TRIANGLE_ORDERS,
       triangle_orders, gemm_profile,
       measure_gemm_profile, measure_structured_profile, Tuned, tuned_profile
public GEMM_ROW_BLOCK_SPAN, GEMM_COLUMN_BLOCK_SPAN
public copy!, swap!, fill!, scal!, axpby!, asum, iamax, rot!, rotg

include("algorithms.jl")
include("algorithm_roles.jl")
include("arithmetic.jl")
include("integers.jl")
include("flags.jl")
include("layout.jl")
include("simd.jl")
include("checks.jl")
include("slices.jl")
include("workspace.jl")
include("depth.jl")
include("environment.jl")

include("level1/dot.jl")
include("level1/axpy.jl")
include("level1/nrm2.jl")
include("level1/copy.jl")
include("level1/scal.jl")
include("level1/axpby.jl")
include("level1/asum.jl")
include("level1/rot.jl")
include("level1/axpy_dot.jl")
include("level2/gemv.jl")
include("level2/ger.jl")
include("level2/syr.jl")
include("level2/symv.jl")
include("level3/gemm.jl")
include("level3/syrk.jl")
include("level3/gemmt.jl")
include("level3/syr2k.jl")
include("level3/trsm.jl")
include("level3/trmm/entry.jl")
include("level3/trmm/left.jl")
include("level3/trmm/columns.jl")
include("level3/trmm/right.jl")
include("level3/trmm/widened_depth.jl")
include("level3/triangular_wrappers.jl")
include("level3/potrf.jl")
include("level3/getrf.jl")
include("level3/geqrf.jl")
include("level2/trsv.jl")

include("reference/dot.jl")
include("reference/axpy.jl")
include("reference/nrm2.jl")
include("reference/copy.jl")
include("reference/scal.jl")
include("reference/axpby.jl")
include("reference/asum.jl")
include("reference/rot.jl")
include("reference/gemv.jl")
include("reference/ger.jl")
include("reference/syr.jl")
include("reference/symv.jl")
include("reference/gemm_tile.jl")
include("reference/gemm.jl")
include("reference/syrk.jl")
include("reference/trsm.jl")
include("reference/trmm.jl")
include("reference/potrf.jl")
include("reference/getrf.jl")
include("reference/trtri.jl")
include("reference/potri.jl")
include("reference/geqrf.jl")
include("reference/trsv.jl")

include("level1/axpy_vectorized.jl")
include("level1/dot_vectorized.jl")
include("level1/axpy_dot_vectorized.jl")
include("level1/copy_vectorized.jl")
include("level1/axpby_vectorized.jl")
include("level1/asum_vectorized.jl")
include("level1/iamax_vectorized.jl")
include("level1/rot_vectorized.jl")
include("level1/nrm2_vectorized.jl")
include("level2/gemv_vectorized.jl")
include("level2/gemv/address.jl")
include("level2/gemv/blocks.jl")
include("level2/gemv/columns.jl")
include("level2/gemv/dot.jl")
include("level2/gemv/pairs.jl")
include("level2/ger_vectorized.jl")
include("level2/syr_vectorized.jl")
include("level2/symv_vectorized.jl")
include("level2/symv_fused.jl")
include("level3/scalars.jl")
include("level3/blocks.jl")
include("level3/packing.jl")
include("level3/gemm/tile.jl")
include("level3/gemm/unpacked.jl")
include("level3/gemm/packed.jl")
include("level3/gemm/tall_update.jl")
include("level3/gemm/packed_b.jl")
include("level3/gemm/bysize.jl")
include("level3/gemm/widened.jl")
include("level3/gemm/dots.jl")
include("tuning.jl")
include("level3/syrk/unpacked.jl")
include("level3/syrk/packed.jl")
include("level3/syrk/dots.jl")
include("level3/trsm/tile.jl")
include("level3/trsm/unpacked.jl")
include("level3/trsm/packed.jl")
include("level3/trsm/packed_triangle.jl")
include("level3/trmm/packed.jl")
include("level3/trmm/diagonal.jl")
include("level3/trmm/phases.jl")
include("level3/trmm/dispatch.jl")
include("level2/trsv_vectorized.jl")
include("level2/trsv_blocked.jl")
include("widened.jl")
include("tuned.jl")
include("level3/potrf_blocked.jl")
include("level3/getrf_blocked.jl")
include("level3/trtri.jl")
include("level3/potri.jl")
include("level3/potrs.jl")
include("level3/getrs.jl")
include("level3/geqrf_unblocked.jl")
include("level3/geqrf_blocked.jl")
include("level3/symm.jl")
include("level3/congruence/entry.jl")
include("level3/congruence/driver.jl")
include("level3/congruence/workspace.jl")
include("level3/congruence/inverse.jl")
include("level3/congruence/paired.jl")
include("level3/congruence/tiles.jl")
include("level3/congruence/small.jl")
include("tuned_congruence.jl")
include("level3/weighted.jl")
include("level3/gemm3.jl")
include("level3/sygst.jl")
include("level3/pullback.jl")

include("level3/workspace_bounds.jl")
include("defaults.jl")
include("fast.jl")
include("show.jl")
include("plain.jl")
include("fast_peel.jl")
include("fast_level1.jl")
include("fast_widened.jl")
include("fast_level2.jl")
include("fast_level3.jl")
include("structured_tuning.jl")
include("fast_congruence.jl")
include("fast_pullback.jl")
include("fast_packed.jl")
include("fast_wrappers.jl")
include("level2/batch.jl")
include("workspace_names.jl")
include("precompile.jl")

end
