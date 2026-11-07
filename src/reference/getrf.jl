# Reference kernel of `getrf!`, and the scalar form of its blocked algorithm.
#
# Evaluation of the reference: the columns in increasing order, each by
# `getrf_panel!` with all the columns as one block (`nb = min(m, n)`). For
# column j, each element of U above the diagonal starts at `A[p, j]` and
# subtracts `L[p, q] U[q, j]` over q < p one at a time with
# `fma_dot(t, -L[p, q], U[q, j])`, the operations of the reference `trsm!`
# with side 'L', 'L', 'N' and a unit diagonal; each element on and below the
# diagonal starts at `A[i, j]` and subtracts `L[i, q] U[q, j]` over q < j the
# same way; the pivot row is `j - 1 + iamax` of the column from row j, the
# first largest key or the first NaN; rows j and the pivot row are
# interchanged over all n columns; and the elements below the pivot are
# divided by it with `divide`. A zero pivot sets the status to its column,
# the first one, and leaves its column unscaled.
#
# The blocked form `getrf_reference!(A, ipiv, m, n, nb)` reproduces the
# blocks of the `Blocked` algorithm with scalar loops: the panel of each
# block over the rows from the block's first row, the rows of the block in
# the columns to its right by the operations of the reference `trsm!`, and
# the trailing matrix by those of the reference `gemm!`, one group of the
# block's `nb` products accumulated from zero and subtracted as one term
# with `fma_axpy(-1, s, A[i, j])`. `Blocked(nb, update, solve)` gives its
# bits for every accepted `update` and `solve`, and `nb >= min(m, n)` gives
# the bits of the reference.
#
# Rounding depth: that of the reference `trsm!` of order min(m, n), the
# start, the terms and the division, plus one per group store of the
# blocked form beyond the first group. The underflow weight counts the
# start and the terms as the reference `trsm!` does, plus one per group
# store.

function getrf_kernel!(::Reference, A::AbstractMatrix, ipiv::AbstractVector, m::Int, n::Int,
                       ::Union{Workspace,Nothing})
    return getrf_reference!(A, ipiv, m, n, min(m, n))
end

function getrf_reference!(A::AbstractMatrix, ipiv::AbstractVector, m::Int, n::Int, nb::Int)
    T = eltype(A)
    R = real(T)
    k = min(m, n)
    info = 0
    j0 = 1
    @inbounds while j0 <= k
        j1 = min(j0 + nb - 1, k)
        info = getrf_panel!(A, ipiv, m, n, j0, j1, info)
        # The rows of the block in the columns to its right: the
        # substitution of the reference `trsm!` with the unit lower block.
        for j in (j1 + 1):n, p in j0:j1
            t = A[p, j]
            for q in j0:(p - 1)
                t = fma_dot(t, -A[p, q], A[q, j])
            end
            A[p, j] = t
        end
        # The trailing matrix: the store of the reference `gemm!` with
        # `α = -1` and `β = 1`, one group of the block's products.
        for j in (j1 + 1):n, i in (j1 + 1):m
            s = zero(T)
            for q in j0:j1
                s = fma_dot(s, A[i, q], A[q, j])
            end
            A[i, j] = fma_axpy(-one(R), s, A[i, j])
        end
        j0 = j1 + 1
    end
    return info
end

# The panel: the columns j0:j1 over the rows from j0 to m, in the stated
# order, with the interchanges over all n columns. Returns the status, the
# first column with a zero pivot, carried in `info`. Scalar loops: the block
# is `nb` wide, and its cost is a small part of the factorization.
@noinline function getrf_panel!(A::AbstractMatrix, ipiv::AbstractVector, m::Int, n::Int,
                                j0::Int, j1::Int, info::Int)
    @inbounds for j in j0:j1
        for p in j0:(j - 1)
            t = A[p, j]
            for q in j0:(p - 1)
                t = fma_dot(t, -A[p, q], A[q, j])
            end
            A[p, j] = t
        end
        for i in j:m
            t = A[i, j]
            for q in j0:(j - 1)
                t = fma_dot(t, -A[i, q], A[q, j])
            end
            A[i, j] = t
        end
        p = j - 1 + iamax(view(A, j:m, j))
        ipiv[j] = p
        p == j || swap_rows!(A, j, p, n)
        pivot = A[j, j]
        if iszero(branch_value(pivot))
            # Continue factoring after a zero pivot, but retain its first index
            # and leave this column unscaled for the documented partial output.
            info == 0 && (info = j)
        else
            for i in (j + 1):m
                A[i, j] = divide(A[i, j], pivot)
            end
        end
    end
    return info
end

# Interchange rows i and p over the n columns.
@inline swap_rows!(A::AbstractMatrix, i::Int, p::Int, n::Int) = swap_rows!(A, i, p, 1, n)
@inline function swap_rows!(A::AbstractMatrix, i::Int, p::Int, c0::Int, c1::Int)
    @inbounds for c in c0:c1
        a = A[i, c]
        A[i, c] = A[p, c]
        A[p, c] = a
    end
    return nothing
end

default_algorithm(::typeof(getrf!), ::AbstractMatrix, ::AbstractVector) = Reference()

function rounding_depth(::typeof(getrf!), alg::Union{Reference,Blocked}, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    k = min(Int(m), Int(n))
    k == 0 && return 0
    return rounding_depth(trsm!, Reference(), T, k) + group_stores(alg, k)
end
function underflow_weight(::typeof(getrf!), alg::Union{Reference,Blocked}, ::Type{T},
                          m::Integer, n::Integer) where {T<:Number}
    check_dims(m, n)
    k = min(Int(m), Int(n))
    k == 0 && return 0
    w = underflow_weight(trsm!, Reference(), T, one(real(T)), k)
    g = group_stores(alg, k)
    g == 0 && return w
    return w isa Float64 ? add_up(w, Float64(g)) : w + g
end
