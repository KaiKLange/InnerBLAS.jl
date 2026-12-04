# The block schedule of the matrix products and rank-k updates, and the loops
# of the reference kernels on its blocks. The schedule is part of the
# arithmetic contract: the sum of each block of `kc` steps is stored into `C`
# with `fma(α, s, β*C)`, with `β` for the first block and a real 1 for the
# later ones, so `α` multiplies each block sum, and each block adds the
# rounding of its store. A driver stores each element once when one block
# covers the inner dimension, `kc >= k`, as `Unpacked` always does; `herk!`
# makes the diagonal real after all blocks. With an output
# narrower than the compute type, each store rounds to the storage type
# (doc/design.md, section 9).

# Shared reduction schedule for GEMM and rank-k drivers. Public entry checks
# ensure k >= 0 and kc > 0 for a nonempty reduction. State counts completed
# steps, so the final iteration cannot overflow at k == typemax(Int).
struct ProductBlocks{B,L}
    k::Int
    kc::Int
    beta_first::B
    beta_later::L
end
Base.IteratorSize(::Type{<:ProductBlocks}) = Base.SizeUnknown()
Base.IteratorEltype(::Type{<:ProductBlocks}) = Base.EltypeUnknown()
@inline function Base.iterate(blocks::ProductBlocks, completed::Int=0)
    completed >= blocks.k && return nothing
    count = min(blocks.kc, blocks.k - completed)
    beta = completed == 0 ? blocks.beta_first : blocks.beta_later
    return ((completed + 1, count, beta), completed + count)
end

# The loops of the reference kernel on blocks of kc steps, or on the whole
# inner dimension for kc >= k, with the scalars of the compute type: for
# `ScalarParts`, those of their kinds.
# The reference algorithm is `Reference()`, or the widened one of a widened
# product, which computes each block in its compute type and rounds its store.
@inline function reference_blocks!(kc::Int, lay::Layout, fa::OpFlag, fb::OpFlag, α::Number,
                                   A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                   C::AbstractMatrix, m::Int, n::Int, k::Int,
                                   ref::ReferenceAlgorithm=Reference())
    if kc >= k
        gemm_kernel!(ref, lay, fa, fb, α, A, B, β, C, m, n, k)
    else
        gemm_blocks_reference!(kc, lay, fa, fb, α, A, B, β, C, m, n, k, ref)
    end
    return nothing
end
@inline reference_blocks!(kc::Int, lay::Layout, fa::OpFlag, fb::OpFlag, α::ScalarParts,
                          A::AbstractMatrix, B::AbstractMatrix, β::ScalarParts,
                          C::AbstractMatrix, m::Int, n::Int, k::Int,
                          ref::ReferenceAlgorithm=Reference()) =
    with_kinds((a, b) -> reference_blocks!(kc, lay, fa, fb, a, A, B, b, C, m, n, k, ref), α,
               β)

# The loops of the reference kernel on blocks of kc steps: the first block
# with β, the later ones with a real 1, whose product with C is exact.
function gemm_blocks_reference!(kc::Int, lay::Layout, fa::OpFlag, fb::OpFlag, α::Number,
                                A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ref::ReferenceAlgorithm=Reference())
    for (pc, kb, βp) in ProductBlocks(k, kc, β, one(real(β)))
        gemm_kernel!(ref, lay, fa, fb, α, k_block(fa, A, pc, kb, true),
                     k_block(fb, B, pc, kb, false), βp, C, m, n, kb)
    end
    return nothing
end

# The steps pc, ..., pc + kb - 1 of the inner dimension of the stored matrix:
# columns of op(A) and rows of op(B).
@inline function k_block(flag::OpFlag, M::AbstractMatrix, pc::Int, kb::Int, isA::Bool)
    along_columns = (flag isa NoTrans) == isA
    return along_columns ? kernel_view(M, :, pc:(pc + kb - 1)) : kernel_view(M, pc:(pc + kb - 1), :)
end

# The loops of the reference kernel on blocks of kc steps: the first with β,
# the later ones with a real 1; with the widened reference of a widened
# product, each block in its compute type with a rounded store.
function rank_k_blocks_reference!(kc::Int, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag,
                                  fb::OpFlag, α::Number, A::AbstractMatrix,
                                  B::AbstractMatrix, β::Number, C::AbstractMatrix, n::Int,
                                  k::Int, ref::ReferenceAlgorithm=Reference())
    for (pc, kb, βp) in ProductBlocks(k, kc, β, one(real(β)))
        rank_k_kernel!(ref, lay, herm, uplo, fa, fb, α, k_block(fa, A, pc, kb, true),
                       k_block(fb, B, pc, kb, false), βp, C, n, kb)
    end
    return nothing
end

# Preserve real versus complex scalar arithmetic on the generic layout path.
@inline rank_k_blocks_reference!(kc::Int, lay::Layout, herm::Val, uplo::UpLo,
                                  fa::OpFlag, fb::OpFlag, α::ScalarParts, A::AbstractMatrix,
                                  B::AbstractMatrix, β::ScalarParts, C::AbstractMatrix,
                                  n::Int, k::Int, ref::ReferenceAlgorithm=Reference()) =
    with_kinds((a, b) -> rank_k_blocks_reference!(kc, lay, herm, uplo, fa, fb, a, A, B, b,
                                                 C, n, k, ref), α, β)
