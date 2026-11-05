# Suite of the triangular solve trsm! on square right-hand sides of the
# orders 1, 7, 16, 32, 64, 96, 128, 256, 512 and 1024, with eight flag
# combinations: both sides, both triangles, op(A) as stored and transposed
# (conjugated for complex types), and unit diagonals; order 64 takes every
# flag combination. Rectangular right-hand sides of 512 × 16 and 16 × 512
# take the lower left and the upper right solve as stored. α = 0.7. The
# matrices are contiguous, with off-diagonal entries of order 1/n and a
# diagonal of 2; the InnerBLAS backend passes the workspace of its default
# algorithm. Quick runs take the orders 7, 32 and 128 and the rectangular
# shapes 64 × 8 and 8 × 64.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only a few small and medium sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    orders = quick ? [7, 32, 128] : [1, 7, 16, 32, 64, 96, 128, 256, 512, 1024]
    shapes = quick ? [(64, 8), (8, 64)] : [(512, 16), (16, 512)]
    list = Case[]
    for T in eltypes
        t = T <: Complex ? 'C' : 'T'
        selected = (('L', 'L', 'N', 'N'), ('L', 'U', 'N', 'N'), ('L', 'L', 'T', 'N'),
                    ('L', 'U', t, 'U'), ('R', 'L', 'N', 'N'), ('R', 'U', 'N', 'U'),
                    ('R', 'L', 'T', 'N'), ('R', 'U', t, 'N'))
        letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        every = [(side, uplo, trans, diag) for side in ('L', 'R'), uplo in ('L', 'U'),
                 trans in letters, diag in ('N', 'U')]
        for n in orders, flags in (n == 64 ? every : selected)
            push!(list, Case(TrsmKernel(flags...), T, n, n; alpha=0.7))
        end
        for flags in (('L', 'L', 'N', 'N'), ('R', 'U', 'N', 'N')), (m, n) in shapes
            push!(list, Case(TrsmKernel(flags...), T, m, n; alpha=0.7))
        end
    end
    return list
end
