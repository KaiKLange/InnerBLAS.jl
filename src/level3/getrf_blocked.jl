# The blocked kernel of `getrf!`: the composition of the panel, `trsm!` and
# `gemm!` over column blocks of `nb` columns, on disjoint views of `A`. The
# bits are those of `getrf_reference!` with the same `nb` for every accepted
# inner algorithm: every algorithm of `trsm!` gives the bits of its
# reference, and `gemm!` gives the bits of its reference for `k <= kc`,
# which `check_getrf_algorithm` ensures for the block width.

function getrf_kernel!(alg::Blocked, A::AbstractMatrix, ipiv::AbstractVector, m::Int, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    k = min(m, n)
    nb = alg.nb
    info = 0
    j0 = 1
    while j0 <= k
        j1 = min(j0 + nb - 1, k)
        info = getrf_panel!(A, ipiv, m, n, j0, j1, info)
        if j1 < n
            block, right = j0:j1, (j1 + 1):n
            U12 = view(A, block, right)
            compose_unit_trsm!(view(A, block, block), U12, ws, alg.solve)
            j1 < m && compose_gemm!(view(A, (j1 + 1):m, block), U12,
                                    view(A, (j1 + 1):m, right), ws, alg.update)
        end
        j0 = j1 + 1
    end
    return info
end

# The composed calls, with the workspace when the caller passed one.
@inline function compose_unit_trsm!(L::AbstractMatrix{T}, B::AbstractMatrix{T},
                                    ws::Union{Workspace,Nothing}, alg::Algorithm) where {T}
    ws === nothing && return trsm!('L', 'L', 'N', 'U', one(real(T)), L, B, alg)
    return trsm!('L', 'L', 'N', 'U', one(real(T)), L, B, ws, alg)
end
@inline function compose_gemm!(A::AbstractMatrix{T}, B::AbstractMatrix{T}, C::AbstractMatrix{T},
                               ws::Union{Workspace,Nothing}, alg::Algorithm) where {T}
    ws === nothing && return gemm!('N', 'N', -one(real(T)), A, B, one(real(T)), C, alg)
    return gemm!('N', 'N', -one(real(T)), A, B, one(real(T)), C, ws, alg)
end

# The default algorithm: the blocks of DEFAULT_FACTORIZATION_NB columns with
# the defaults of gemm! and trsm!, and the reference for other element
# types.
default_algorithm(::typeof(getrf!), A::AbstractMatrix{T},
                  ::AbstractVector{Int}) where {T<:BlasFloat} = default_getrf(T)
function default_getrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T))
end
