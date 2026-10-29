# Enzyme rules for the vector, matrix-vector and matrix kernels, the batches,
# the triple products, the Cholesky, LU and QR factorizations, their solves
# and the triangular inverses (guide, "Derivatives"): the
# forward rules compute the tangents with the kernels, and the reverse rules
# the cotangents with the pullback kernels or, for the triple products, the
# product rule, so Enzyme never differentiates the vectorized code. The
# rules take the flag forms, and the wrapper forms of gemm!, gemv!, trsv!,
# trmv!, trsm! and trmm!, with the scalars Const, Active (reverse) or
# Duplicated (forward) and the arrays Const or Duplicated, for a width of
# one; a width above one calls the kernel once and runs them per direction
# for the tangents or the cotangents (enzyme/batch_directions.jl). They allocate their workspaces and the
# copies of the inputs that the call overwrites or that a later write may
# overwrite before the reverse pass; that memory belongs to the rules, above
# the kernels.

module InnerBLASEnzymeCoreExt

using InnerBLAS
using LinearAlgebra: Diagonal
using EnzymeCore
using EnzymeCore: Annotation, Const, Active, Duplicated
using EnzymeCore: BatchDuplicated, BatchDuplicatedNoNeed, DuplicatedNoNeed
using EnzymeCore.EnzymeRules: EnzymeRules, FwdConfig, RevConfig, FwdConfigWidth,
                              RevConfigWidth, AugmentedReturn, needs_primal, needs_shadow,
                              overwritten, width

const IB = InnerBLAS

include("enzyme/common.jl")
include("enzyme/gemm.jl")
include("enzyme/trsm.jl")
include("enzyme/trmm.jl")
include("enzyme/symm.jl")
include("enzyme/rank_k.jl")
include("enzyme/cholesky.jl")
include("enzyme/lu.jl")
include("enzyme/qr.jl")
include("enzyme/level1.jl")
include("enzyme/level2.jl")
include("enzyme/batches.jl")
include("enzyme/triangle_products.jl")
include("enzyme/symv.jl")
include("enzyme/vector_updates.jl")
include("enzyme/triple_products.jl")
include("enzyme/wrappers.jl")
include("enzyme/batch_directions.jl")

end
