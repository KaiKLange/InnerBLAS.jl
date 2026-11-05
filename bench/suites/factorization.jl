# Suite of the factorizations: the Cholesky factorization potrf! on
# Hermitian positive definite matrices B B^H / n + I, whose eigenvalues lie
# in [1, 5], with the lower and the upper triangle, and the pivoted LU
# factorization getrf! and the Householder QR factorization geqrf! on
# normal matrices, the triangular inverse trtri! of both triangles with a
# diagonal that is stored, on triangles with off-diagonal elements of order
# 1/n, the inverse potri! from both Cholesky factors of the positive
# definite matrices above, and the solves potrs! with both factors and
# getrs! with every flag, for one right-hand side and as many as the order,
# of every order from 1 to 64 and
# multiples of 32 from 96 to 1024, then 1536 and 2048, for every element
# type. Quick runs take the orders 1, 7, 64, 96 and 256. The matrices are
# contiguous; the InnerBLAS backend passes the workspace of its default
# algorithm. geqrf! runs twice: with the blocks of the default and the
# vectorized panel (`blocked_geqrf`), and with the default algorithm (rows
# with `form = "default"`), each with its workspace.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only a few small and medium sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    orders = quick ? [1, 7, 64, 96, 256] : [collect(1:64); collect(96:32:1024); 1536; 2048]
    list = Case[]
    for T in eltypes, n in orders
        for uplo in ('L', 'U')
            push!(list, Case(PotrfKernel(uplo), T, n, n))
        end
        push!(list, Case(GetrfKernel(), T, n, n))
        push!(list, Case(GeqrfKernel(), T, n, n))
        push!(list, Case(GeqrfKernel(false), T, n, n))
        for uplo in ('U', 'L')
            push!(list, Case(TrtriKernel(uplo, 'N'), T, n, n))
            push!(list, Case(PotriKernel(uplo), T, n, n))
        end
        for nrhs in unique((1, n))
            for uplo in ('L', 'U')
                push!(list, Case(PotrsKernel(uplo), T, n, nrhs))
            end
            for trans in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T'))
                push!(list, Case(GetrsKernel(trans), T, n, nrhs))
            end
        end
    end
    return list
end
