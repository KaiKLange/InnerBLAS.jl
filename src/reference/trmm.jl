# Reference kernels of `trmm!`.
#
# Evaluation, in the compute type `S` of the reference `trmv!`, the
# accumulator type of the element types of `A` and `B` (widened by a widening
# algorithm): each element of the product is an inner product accumulated
# from zero with `fma_dot`, the element of `op(A)` first and the element of
# `B`, converted to the real type of `S`, second; a unit diagonal term is a
# real one, not read from `A`. Side 'L' takes, for each column `j` of `B`,
# the order of the reference `trmv!` on that column: the rows `i` from the
# first for an upper `op(A)` and from the last for a lower one, and for each
# row the terms `op(A)[i, p] B[p, j]` from the diagonal outward. Side 'R'
# takes, for each row `i` of `B`, the order of the reference `trmv!` on that
# row with the transposed flag: the columns `j` from the last for an upper
# `op(A)` and from the first for a lower one, and for each column the terms
# `op(A)[p, j] B[i, p]` from the diagonal outward, the element of `op(A)`
# conjugated after the conversion for `'C'`. The sum is then scaled by `α`
# with `scale`, in `S`, and stored once into `B`, or stored as it is for
# `α == 1`. The elements of `B` that a later element reads are not written
# before it.
#
# For `α == 1` and for operands of the compute type, each element receives
# the operations of the reference `trmv!` and then of `scal!`; with
# operands narrower than the compute type, the one store rounds the scaled
# sum, where `trmv!` and then `scal!` would round twice.

@noinline function trmm_left!(alg::ReferenceAlgorithm, upper::Bool, fa::OpFlag, unit::Bool,
                              α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                              n::Int)
    S = widened(alg, accumulator_type(eltype(A), eltype(B), eltype(B)))
    R = real(S)
    lower = op_lower(upper, fa)
    # Visit outputs in the direction opposite to their input dependencies,
    # so every multiply still reads the original B values.
    @inbounds for j in 1:n, s in 1:m
        i = lower ? m - s + 1 : s
        acc = zero(S)
        for p in (lower ? (i:-1:1) : (i:m))
            a = p == i && unit ? one(R) : op_widened(fa, R, A, i, p)
            acc = fma_dot(acc, a, widen_to(R, B[p, j]))
        end
        B[i, j] = store_value(eltype(B), exact_one(α) ? acc : scale(α, acc))
    end
    return nothing
end

@noinline function trmm_right!(alg::ReferenceAlgorithm, upper::Bool, fa::OpFlag, unit::Bool,
                               α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int)
    S = widened(alg, accumulator_type(eltype(A), eltype(B), eltype(B)))
    R = real(S)
    opupper = !op_lower(upper, fa)
    @inbounds for i in 1:m, s in 1:n
        j = opupper ? n - s + 1 : s
        acc = zero(S)
        for p in (opupper ? (j:-1:1) : (j:n))
            a = p == j && unit ? one(R) : op_widened(fa, R, A, p, j)
            acc = fma_dot(acc, a, widen_to(R, B[i, p]))
        end
        B[i, j] = store_value(eltype(B), exact_one(α) ? acc : scale(α, acc))
    end
    return nothing
end
