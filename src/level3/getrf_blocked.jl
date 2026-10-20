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
        info = getrf_block_panel!(A, ipiv, m, n, j0, j1, info)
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

# The panel of the blocked form. For a matrix of a BLAS type with unit-stride
# columns, the elements on and below the diagonal of each column and the
# division by the pivot run by vectors of rows (`getrf_panel_vectors!`);
# otherwise the scalar panel of the reference.
@inline function getrf_block_panel!(A::AbstractMatrix{T}, ipiv::AbstractVector, m::Int,
                                    n::Int, j0::Int, j1::Int, info::Int) where {T}
    T <: BlasFloat && layout(A) isa UnitStride &&
        return getrf_panel_vectors!(Val(default_width(T)), A, ipiv, m, n, j0, j1, info)
    return getrf_panel!(A, ipiv, m, n, j0, j1, info)
end

# The scalar panel with the elements on and below the diagonal by vectors of
# W rows: each starts from its value and subtracts `L[i, q] U[q, j]` for
# increasing q by `fma` on components with the negated element of L, as
# `fma_dot`, and the elements below the pivot are divided by it as `divide`
# divides (`left_divide` for a complex type), the operations of the scalar
# panel, so the bits are the same.
@noinline function getrf_panel_vectors!(::Val{W}, A::AbstractMatrix{T}, ipiv::AbstractVector,
                                        m::Int, n::Int, j0::Int, j1::Int,
                                        info::Int) where {W,T}
    a = ColumnAddress(A)
    GC.@preserve A begin
        @inbounds for j in j0:j1
            for p in j0:(j - 1)
                t = a[p, j]
                for q in j0:(p - 1)
                    t = fma_dot(t, -a[p, q], a[q, j])
                end
                unsafe_store!(pointer(a, p, j), t)
            end
            i = j
            while i + W - 1 <= m
                getrf_panel_rows!(Val(W), a, i, j, j0)
                i += W
            end
            while i <= m
                t = a[i, j]
                for q in j0:(j - 1)
                    t = fma_dot(t, -a[i, q], a[q, j])
                end
                unsafe_store!(pointer(a, i, j), t)
                i += 1
            end
            p = j - 1 + iamax(view(A, j:m, j))
            ipiv[j] = p
            p == j || swap_rows!(A, j, p, n)
            pivot = a[j, j]
            if iszero(branch_value(pivot))
                info == 0 && (info = j)
            else
                i = j + 1
                while i + W - 1 <= m
                    getrf_divide_rows!(Val(W), a, i, j, pivot)
                    i += W
                end
                while i <= m
                    unsafe_store!(pointer(a, i, j), divide(a[i, j], pivot))
                    i += 1
                end
            end
        end
    end
    return info
end
@inline function getrf_panel_rows!(::Val{W}, a::ColumnAddress{T}, i::Int, j::Int,
                                   j0::Int) where {W,T<:Real}
    V = Vec{W,T}
    t = aget(UnitStride(), V, a, i, j)
    for q in j0:(j - 1)
        t = fma(-aget(UnitStride(), V, a, i, q), V(@inbounds(a[q, j])), t)
    end
    store_lanes(t, pointer(a, i, j))
    return nothing
end
@inline function getrf_panel_rows!(::Val{W}, a::ColumnAddress{Complex{F}}, i::Int, j::Int,
                                   j0::Int) where {W,F}
    V = Vec{W,F}
    tr, ti = asget(UnitStride(), V, a, i, j)
    for q in j0:(j - 1)
        ar, ai = asget(UnitStride(), V, a, i, q)
        b = @inbounds a[q, j]
        tr, ti = split_fma(Val(false), tr, ti, -ar, -ai, V(real(b)), V(imag(b)))
    end
    ysput!(UnitStride(), Contiguous{Complex{F}}(pointer(a, 1, j)), i, tr, ti)
    return nothing
end
@inline function getrf_divide_rows!(::Val{W}, a::ColumnAddress{T}, i::Int, j::Int,
                                    pivot::T) where {W,T<:Real}
    V = Vec{W,T}
    store_lanes(aget(UnitStride(), V, a, i, j) / V(pivot), pointer(a, i, j))
    return nothing
end
@inline function getrf_divide_rows!(::Val{W}, a::ColumnAddress{Complex{F}}, i::Int, j::Int,
                                    pivot::Complex{F}) where {W,F}
    V = Vec{W,F}
    tr, ti = left_divide(asget(UnitStride(), V, a, i, j)..., pivot)
    ysput!(UnitStride(), Contiguous{Complex{F}}(pointer(a, 1, j)), i, tr, ti)
    return nothing
end
