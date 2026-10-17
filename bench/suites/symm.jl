# Suite of the symmetric and Hermitian matrix products: symm! for every
# element type and hemm! for the complex ones, on square B and C of every
# order from 1 to 64 and multiples of 32 from 96 to 1024, then 2048, with
# both sides and both triangles, α = 1 and β = 0.5; orders 7 and 96 also
# cover β = 0, and symm! of a complex type nonreal α and β. Quick runs take
# the orders 1, 7, 64, 96 and 256. The matrices are contiguous. The
# InnerBLAS backend passes the workspace of its default algorithm, so that
# its products pack.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only a few small and medium sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    orders = quick ? [1, 7, 64, 96, 256] : [collect(1:64); collect(96:32:1024); 2048]
    list = Case[]
    for T in eltypes
        for herm in (T <: Complex ? (false, true) : (false,)), side in ('L', 'R'),
            uplo in ('L', 'U')
            for n in orders
                push!(list, Case(SymmKernel(herm, side, uplo), T, n, n; alpha=1.0, beta=0.5))
            end
            scalars = T <: Complex && !herm ?
                ((1.0, 0.0), (0.7 + 0.2im, 0.0), (0.7 + 0.2im, -0.3 + 0.1im)) : ((1.0, 0.0),)
            for n in (7, 96), (alpha, beta) in scalars
                push!(list, Case(SymmKernel(herm, side, uplo), T, n, n; alpha, beta))
            end
        end
    end
    return list
end
