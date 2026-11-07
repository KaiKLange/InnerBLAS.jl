# Enzyme differentiates these kernels through explicit forward and reverse
# rules, rather than through SIMD implementation details. Forward rules build
# tangents with primal kernels; reverse rules use direct pullbacks or the
# product rule for compositions.
#
# The rules support Const/Duplicated arrays and Const scalars, plus Duplicated
# scalars in forward mode and Active scalars in reverse mode. Multiple
# directions share one primal execution. Workspaces and saved input copies
# belong to this extension; the underlying kernels remain nonallocating.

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
