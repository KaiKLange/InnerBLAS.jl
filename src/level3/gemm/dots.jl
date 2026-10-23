# The Vectorized algorithm of `gemm!`: each element of `C` as an element of
# the 'T' and 'C' forms of the vectorized `gemv!` (doc/design.md, section 7).
#
# Evaluation: element (i, j) is `finish(α, β, s, C[i, j])` for the inner
# product `s` of row i of op(A) with column j of op(B) over the whole inner
# dimension, without blocks of `kc` steps: `W` lanes from the first step by
# `fma`, the lanes summed by `hsum`, and the steps after the last full vector
# added one at a time from zero to that sum (`gemv_t_sums`). The rows of
# op(A) take the conjugation of op(A); for op(B) = Bᴴ the element is the
# conjugate of that sum with the conjugation of op(A) exchanged, which is
# exact. The columns of `C` take groups of `U` elements, then groups of
# halving width, as `gemv!` takes its columns; the groups change the speed
# only. Each element is one dot product of `W` independent chains, where the
# tiles run one chain per element: a product whose output is smaller than a
# tile and whose inner dimension is long gains, others do not.

@noinline function gemm_kernel!(alg::Vectorized{W,U}, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::Number, A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Union{Workspace,Nothing}=nothing) where {W,U}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    S = compute_type(alg, A, B, C)
    # The flag of the rows of op(A) as columns of the stored matrix of
    # gemv!, exchanged for op(B) = Bᴴ.
    flag = fa isa ConjTrans ? ConjTrans() : Trans()
    conjb = Val(fb isa ConjTrans)
    flag = conjb === Val(true) ? exchange_conj(flag) : flag
    GC.@preserve A B C begin
        if !(fa isa NoTrans) || !(layout(A) isa Union{UnitStride,NonUnitStride})
            gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α, op_rows(fa, A), B, β, C, m,
                       n, k)
        elseif stride(A, 2) == 1
            # A row of unit stride: the rows of a one-row A.
            a = GemvMatrix(UnitStride(),
                           ColumnAddress{eltype(A)}(first_address(A), 1, stride(A, 1)))
            gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α, a, B, β, C, m, n, k)
        else
            a = GemvMatrix(NonUnitStride(),
                           ColumnAddress{eltype(A)}(first_address(A), stride(A, 2),
                                                    stride(A, 1)))
            gemm_dots!(Val(W), Val(U), S, flag, conjb, fb, α, a, B, β, C, m, n, k)
        end
    end
    return nothing
end

@inline exchange_conj(::Trans) = ConjTrans()
@inline exchange_conj(::ConjTrans) = Trans()

# The stored matrix of gemv! whose column i is row i of op(A): A itself for
# op(A) transposed, by its layout, and the transpose of a generic A.
@inline function op_rows(fa::OpFlag, A::AbstractMatrix)
    lay = layout(A)
    return GemvMatrix(lay, matrix_address(lay, fa isa NoTrans ? transpose(A) : A))
end

# The columns of C: column j of op(B) by its layout.
@noinline function gemm_dots!(::Val{W}, ::Val{U}, ::Type{S}, flag::OpFlag, conjb::Val,
                              fb::OpFlag, α::Number, a, B::AbstractMatrix, β::Number,
                              C::AbstractMatrix, m::Int, n::Int, k::Int) where {W,U,S}
    for j in 1:n
        xv = fb isa NoTrans ? view(B, :, j) : view(B, j, :)
        y = view(C, :, j)
        if layout(xv) isa UnitStride
            gemm_dots_groups!(Val(W), Val(U), UnitStride(), S, flag, conjb, α, a,
                              address(UnitStride(), xv), β, y, k, m, 1)
        elseif layout(xv) isa NonUnitStride
            gemm_dots_groups!(Val(W), Val(U), NonUnitStride(), S, flag, conjb, α, a,
                              address(NonUnitStride(), xv), β, y, k, m, 1)
        else
            gemm_dots_groups!(Val(W), Val(U), GenericLayout(), S, flag, conjb, α, a, xv, β,
                              y, k, m, 1)
        end
    end
    return nothing
end

# Elements i, ... of column y of C in groups of C, then of C ÷ 2, and so on.
@inline function gemm_dots_groups!(::Val{W}, ::Val{G}, xlay::Layout, ::Type{S}, flag::OpFlag,
                                   conjb::Val, α::Number, a, x, β::Number, y, k::Int,
                                   m::Int, i::Int) where {W,G,S}
    while i + G - 1 <= m
        sums = gemv_t_sums(Val(W), Val(G), xlay, S, flag, a, x, k, i)
        @inbounds for c in 1:G
            s = conjb === Val(true) ? conj(sums[c]) : sums[c]
            y[i + c - 1] = finish(α, β, s, ElementLoad(y, i + c - 1))
        end
        i += G
    end
    G > 1 && gemm_dots_groups!(Val(W), Val(G ÷ 2), xlay, S, flag, conjb, α, a, x, β, y, k,
                               m, i)
    return nothing
end

rounding_depth(::typeof(gemm!), alg::Vectorized, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(gemv!, alg, T, m, k)
underflow_weight(::typeof(gemm!), alg::Vectorized, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(gemv!, alg, T, α, m, k)
