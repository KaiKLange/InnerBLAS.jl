# Reference kernel of `potrf!`, and the scalar form of its blocked algorithm.
#
# Evaluation of the reference: the triangle column by column, each column
# by `potrf_panel!` with the whole triangle as one block (`nb = n`). For
# column j of the lower triangle, the pivot `d = fma(-1, real(s),
# real(A[j, j]))` with `s` accumulated from zero with `fma_dot` over
# `L[j, p] conj(L[j, p])`, p < j, the test `d > 0` on the value of a dual
# `d`, and `L[j, j] = sqrt(d)`; then each element i > j starts at `A[i, j]`,
# subtracts `L[i, p] conj(L[j, p])` in increasing p with `fma_dot(t,
# -L[i, p], conj(L[j, p]))`
# and divides by `conj(L[j, j])` with `divide`, the operations of the
# reference `trsm!` with side 'R', 'L', 'C'. The upper triangle exchanges
# rows and columns: `s` sums `conj(U[p, j]) U[p, j]`, and `U[j, k]` subtracts
# `conj(U[p, j]) U[p, k]`, the operations of `trsm!` with side 'L', 'U',
# 'C'. The pivot store is that of the reference `herk!` for the diagonal,
# which reads and writes the real part, with `α = -1` and `β = 1`.
#
# The blocked form `potrf_reference!(uplo, A, n, nb)` reproduces the blocks
# of the `Blocked` algorithm with scalar loops: the diagonal block by the
# panel, the rows below it (or the columns to its right) by the operations
# of the reference `trsm!`, and the trailing triangle by those of the
# reference `herk!`, one group of the block's `nb` products accumulated
# from zero and subtracted as one term with `fma_axpy(-1, s, A[i, j])`.
# `Blocked(nb, update, solve)` gives its bits for every accepted `update`
# and `solve`, and `nb >= n` gives the bits of the reference.
#
# Rounding depth: that of the reference `trsm!` of order n, the start, the
# terms and the division, plus 2 for the square root of the pivot, whose
# rounding enters the residual of the diagonal twice, and one more per
# group store of the blocked form beyond the first group. The underflow
# weight counts the start and the terms as the reference `trsm!` does,
# plus one per group store.

function potrf_kernel!(::Reference, uplo::UpLo, A::AbstractMatrix, n::Int,
                       ::Union{Workspace,Nothing})
    return potrf_reference!(uplo, A, n, n)
end

function potrf_reference!(uplo::UpLo, A::AbstractMatrix, n::Int, nb::Int)
    T = eltype(A)
    R = real(T)
    lower = uplo isa Lower
    j0 = 1
    @inbounds while j0 <= n
        j1 = min(j0 + nb - 1, n)
        info = potrf_panel!(uplo, A, j0, j1)
        info == 0 || return info
        j1 == n && break
        # The rows below the diagonal block (lower) or the columns to its
        # right (upper): the substitution of the reference `trsm!`.
        for j in j0:j1, i in (j1 + 1):n
            if lower
                t = A[i, j]
                for p in j0:(j - 1)
                    t = fma_dot(t, -A[i, p], conj(A[j, p]))
                end
                A[i, j] = divide(t, conj(A[j, j]))
            else
                t = A[j, i]
                for p in j0:(j - 1)
                    t = fma_dot(t, -conj(A[p, j]), A[p, i])
                end
                A[j, i] = divide(t, conj(A[j, j]))
            end
        end
        # The trailing triangle: the store of the reference `herk!` with
        # `α = -1` and `β = 1`, one group of the block's products.
        for j in (j1 + 1):n, i in (lower ? (j:n) : ((j1 + 1):j))
            s = zero(T)
            for p in j0:j1
                s = lower ? fma_dot(s, A[i, p], conj(A[j, p])) :
                    fma_dot(s, conj(A[p, i]), A[p, j])
            end
            if i == j
                A[i, i] = T(fma(-one(R), real(s), real(A[i, i])))
            else
                A[i, j] = fma_axpy(-one(R), s, A[i, j])
            end
        end
        j0 = j1 + 1
    end
    return 0
end

# The panel: the columns j0:j1 of the diagonal block A[j0:j1, j0:j1] in the
# stated order, each column's pivot, its square root, and the elements of
# the column (lower) or row (upper) within the block. Returns 0, or the
# first column whose pivot is not positive, with the columns before it
# factored. Scalar loops: the block is `nb` wide, and its cost is a small
# part of the factorization.
@noinline function potrf_panel!(uplo::UpLo, A::AbstractMatrix, j0::Int, j1::Int)
    T = eltype(A)
    R = real(T)
    lower = uplo isa Lower
    @inbounds for j in j0:j1
        s = zero(T)
        for p in j0:(j - 1)
            s = lower ? fma_dot(s, A[j, p], conj(A[j, p])) : fma_dot(s, conj(A[p, j]), A[p, j])
        end
        d = fma(-one(R), real(s), real(A[j, j]))
        # Test before the pivot store so failure preserves the unfactored
        # diagonal and reports the first nonpositive or NaN pivot.
        branch_value(d) > 0 || return j
        pivot = T(sqrt(d))
        A[j, j] = pivot
        c = conj(pivot)
        for i in (j + 1):j1
            if lower
                t = A[i, j]
                for p in j0:(j - 1)
                    t = fma_dot(t, -A[i, p], conj(A[j, p]))
                end
                A[i, j] = divide(t, c)
            else
                t = A[j, i]
                for p in j0:(j - 1)
                    t = fma_dot(t, -conj(A[p, j]), A[p, i])
                end
                A[j, i] = divide(t, c)
            end
        end
    end
    return 0
end

default_algorithm(::typeof(potrf!), ::AbstractMatrix) = Reference()

function rounding_depth(::typeof(potrf!), alg::Union{Reference,Blocked}, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    return rounding_depth(trsm!, Reference(), T, n) + 2 + group_stores(alg, n)
end
function underflow_weight(::typeof(potrf!), alg::Union{Reference,Blocked}, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    w = underflow_weight(trsm!, Reference(), T, one(real(T)), n)
    g = group_stores(alg, n)
    g == 0 && return w
    return w isa Float64 ? add_up(w, Float64(g)) : w + g
end

# The group stores of an element of the last column beyond its first group.
group_stores(::Reference, n::Integer) = 0
group_stores(alg::Blocked, n::Integer) = cld(Int(n), alg.nb) - 1
