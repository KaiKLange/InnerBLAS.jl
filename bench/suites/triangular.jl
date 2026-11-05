# Suite of the triangular matrix product trmm! on square B of every order
# from 1 to 64 and multiples of 32 from 96 to 1024, then 2048, with both
# sides, both triangles, every transpose flag and both diagonals, α = 0.7,
# for every element type. Quick runs take the orders 1, 7, 64, 96 and 256
# with one flag combination per side beside the full set at order 64. The
# matrices are contiguous; the InnerBLAS backend passes the workspace of its
# default algorithm (`bench/run.jl --no-workspace` times the call without
# one).
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only a few small and medium sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    orders = quick ? [1, 7, 64, 96, 256] : [collect(1:64); collect(96:32:1024); 2048]
    list = Case[]
    for T in eltypes, n in orders
        flags = quick && n != 64 ? (('L', 'L', 'N', 'N'), ('R', 'U', 'C', 'U')) :
                ((side, uplo, trans, diag) for side in ('L', 'R'), uplo in ('L', 'U'),
                                               trans in ('N', 'T', 'C'), diag in ('N', 'U'))
        for (side, uplo, trans, diag) in flags
            push!(list, Case(TrmmKernel(side, uplo, trans, diag), T, n, n; alpha=0.7))
        end
    end
    return list
end
