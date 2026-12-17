# Enzyme differentiates these kernels through explicit forward and reverse
# rules, rather than through SIMD implementation details. Forward rules build
# tangents with primal kernels; reverse rules use direct pullbacks or the
# product rule for compositions.
#
# The rules support Const, Duplicated and DuplicatedNoNeed arrays and Const scalars, plus Duplicated
# scalars in forward mode and Active scalars in reverse mode. Multiple
# directions share one primal execution. With run-time activity, an argument
# whose shadow is its primal is constant. Workspaces and saved input copies
# belong to this extension; the underlying kernels remain nonallocating.

module InnerBLASEnzymeCoreExt

using InnerBLAS
using LinearAlgebra: Diagonal
using EnzymeCore
using EnzymeCore: Annotation, Const, Active, Duplicated
using EnzymeCore: BatchDuplicated, BatchDuplicatedNoNeed, DuplicatedNoNeed
using EnzymeCore.EnzymeRules: EnzymeRules, FwdConfig, RevConfig, AugmentedReturn,
                              needs_primal, needs_shadow, overwritten, runtime_activity, width

const IB = InnerBLAS

# An array or scalar with a shadow. `DuplicatedNoNeed` states that the caller
# does not read the primal after the call; its shadow is used as that of
# `Duplicated`.
const Dup = Union{Duplicated,DuplicatedNoNeed}
# The configurations of the rules: one direction and static activity. A call
# with run-time activity reaches them through `runtime_forward`,
# `runtime_augmented` and `runtime_reverse` (enzyme/batch_directions.jl).
const Fwd1 = FwdConfig{<:Any,<:Any,1,false}
const Rev1 = RevConfig{<:Any,<:Any,1,<:Any,false}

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
include("enzyme/triple_products/derivatives.jl")
include("enzyme/triple_products/chains.jl")
include("enzyme/triple_products/rules.jl")
include("enzyme/wrappers.jl")
include("enzyme/batch_directions.jl")

end
