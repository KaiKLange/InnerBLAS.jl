# Suite of rank-k updates of one triangle: syrk! for every element type and
# herk! for the complex ones, with every transpose flag, on square products
# (n = k) of every size from 1 to 64 and multiples of 32 from 96 to 2048,
# with the lower and the upper triangle, and with the lower triangle on
# rectangular shapes with a long dimension L in {256, 1024, 4096} and a short
# dimension s in {1, 2, 4, 8, 16, 32, 64}: a small triangle of a long inner
# dimension (n = s, k = L, α = 1, β = 0.5), and updates of small rank, as in a
# blocked Cholesky factorization (n = L, k = s, α = -1, β = 1). The square
# products take α = 1 and β = 0.5. The matrices are contiguous. The InnerBLAS
# backend passes the workspace of its default algorithm, so that its large
# updates pack.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only a few small and medium sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    square = quick ? [1, 7, 64, 96] : [collect(1:64); collect(96:32:2048)]
    longs = quick ? [256] : [256, 1024, 4096]
    shorts = quick ? [4, 32] : [1, 2, 4, 8, 16, 32, 64]
    list = Case[]
    for T in eltypes
        kernels = T <: Complex ? ((false, 'N'), (false, 'T'), (true, 'N'), (true, 'C')) :
                  ((false, 'N'), (false, 'T'))
        for (herm, trans) in kernels
            for n in square, uplo in ('L', 'U')
                push!(list, Case(SyrkKernel(herm, uplo, trans, n), T, n, n; alpha=1.0,
                                 beta=0.5))
            end
            for L in longs, s in shorts
                push!(list, Case(SyrkKernel(herm, 'L', trans, L), T, s, s; alpha=1.0,
                                 beta=0.5))
                push!(list, Case(SyrkKernel(herm, 'L', trans, s), T, L, L; alpha=-1.0,
                                 beta=1.0))
            end
        end
    end
    return list
end
