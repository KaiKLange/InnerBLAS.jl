# Unblocked kernels of `trtri!`, the order of LAPACK's trti2.
#
# Evaluation: for an upper triangular A, the columns j = 1, ..., n in turn.
# The diagonal element becomes x = divide(1, A[j, j]), or x = 1 for a unit
# diagonal, which is not written. Each element i < j, in increasing i,
# becomes scale(-x, s), where s is accumulated from zero with fma_dot over
# the terms X[i, p] A[p, j] for p = i, ..., j - 1, the diagonal term first,
# with X the inverse of the leading block computed so far: the product of
# the reference trmv! of order j - 1 with the column above the diagonal,
# whose order writes each element after the elements that read it. A lower
# triangular A takes the columns j = n, ..., 1, the elements i > j in
# decreasing i, and the terms p = i, ..., j + 1. With a unit diagonal the
# scaling is a negation, which is exact.
#
# `Vectorized` takes the vectorized trmv! for the product and scal! for the
# scaling, which give the bits of these loops; for a BLAS type with
# unit-stride columns, by groups of columns (`trtri_groups!`).

function trtri_kernel!(::Reference, lower::Bool, unit::Bool, A::AbstractMatrix, n::Int,
                       ::Union{Workspace,Nothing})
    T = eltype(A)
    R = real(T)
    @inbounds for s in 1:n
        j = lower ? n - s + 1 : s
        a = trtri_diagonal!(A, j, unit)
        for q in 1:(s - 1)
            i = lower ? n - q + 1 : q
            acc = zero(T)
            for p in (lower ? (i:-1:(j + 1)) : (i:(j - 1)))
                x = p == i && unit ? one(R) : A[i, p]
                acc = fma_dot(acc, x, A[p, j])
            end
            A[i, j] = scale(a, acc)
        end
    end
    return nothing
end

function trtri_kernel!(alg::Vectorized, lower::Bool, unit::Bool, A::AbstractMatrix, n::Int,
                       ::Union{Workspace,Nothing})
    eltype(A) <: BlasFloat && layout(A) isa UnitStride &&
        return trtri_groups!(alg, lower, unit, A, n)
    @inbounds for s in 1:n
        j = lower ? n - s + 1 : s
        a = trtri_diagonal!(A, j, unit)
        s == 1 && continue
        rest = lower ? ((j + 1):n) : (1:(j - 1))
        X = view(A, rest, rest)
        x = view(A, rest, j)
        trmv_kernel!(alg, layout(X, x), lower, unit, NoTrans(), X, x, s - 1)
        scal_kernel!(alg, layout(x), a, x, s - 1)
    end
    return nothing
end

# The reciprocal of the diagonal element j, stored, and the scalar of the
# column, its negation; -1 for a unit diagonal.
@inline function trtri_diagonal!(A::AbstractMatrix, j::Int, unit::Bool)
    T = eltype(A)
    unit && return -one(real(T))
    x = divide(one(T), @inbounds A[j, j])
    @inbounds A[j, j] = x
    return -x
end
