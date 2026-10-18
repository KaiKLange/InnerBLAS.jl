# The reference product of `potri!`, the order of LAPACK's lauu2.
#
# Evaluation, for the inverse X of an upper triangular factor in the upper
# triangle of A: the columns j = 1, ..., n in turn, and in column j the
# elements i = 1, ..., j, the diagonal last, each the sum of X[i, p]
# conj(X[j, p]) over p = j, ..., n accumulated from zero with fma_dot in
# increasing p, the diagonal term first, and for the diagonal the real part
# of the sum. Element (i, j) reads the rows i and j from column j on, which
# no earlier element writes, and the diagonal X[j, j], which the elements
# above it read before it is written. For a lower triangular factor the
# order is the adjoint: the rows i = 1, ..., n in turn, and in row i the
# elements j = 1, ..., i, the diagonal last, each the sum of conj(X[p, i])
# X[p, j] over p = i, ..., n.

function lauum_kernel!(::Reference, lower::Bool, A::AbstractMatrix, n::Int,
                       ::Union{Workspace,Nothing})
    T = eltype(A)
    @inbounds for q in 1:n, r in 1:q
        i, j = lower ? (q, r) : (r, q)
        acc = zero(T)
        for p in (lower ? i : j):n
            acc = lower ? fma_dot(acc, conj(A[p, i]), A[p, j]) :
                  fma_dot(acc, A[i, p], conj(A[j, p]))
        end
        A[i, j] = i == j ? T(real(acc)) : acc
    end
    return nothing
end
