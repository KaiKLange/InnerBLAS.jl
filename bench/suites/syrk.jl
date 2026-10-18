# Suite of products of one triangle: syrk! for every element type and herk!
# for the complex ones, with every transpose flag, on square products
# (n = k) of every size from 1 to 64 and multiples of 32 from 96 to 2048,
# with the lower and the upper triangle, and with the lower triangle on
# rectangular shapes with a long dimension L in {256, 1024, 4096} and a short
# dimension s in {1, 2, 4, 8, 16, 32, 64}: a small triangle of a long inner
# dimension (n = s, k = L, α = 1, β = 0.5), and updates of small rank, as in a
# blocked Cholesky factorization (n = L, k = s, α = -1, β = 1). The main square
# grid takes α = 1 and β = 0.5. Squares of order 7, 96 and 384 also
# cover β = 0, and SYRK covers nonreal α/β for complex types; HERK keeps
# real scalars. Quick runs omit 384. The matrices are contiguous. The InnerBLAS
# backend passes the workspace of its default algorithm, so that its large
# updates pack. gemmt! takes every pair of flags on squares of order 7, 64,
# 96, 256 and 1024 with both triangles, α = 1 and β = 0.5, and syr2k! and
# her2k! every flag on the same squares with the lower triangle; quick runs
# take 7 and 96.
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
            scalars = T <: Complex && !herm ?
                ((1.0, 0.0), (0.7 + 0.2im, 0.0), (0.7 + 0.2im, -0.3 + 0.1im)) :
                ((1.0, 0.0),)
            for n in (quick ? (7, 96) : (7, 96, 384)), uplo in ('L', 'U'),
                (alpha, beta) in scalars
                push!(list, Case(SyrkKernel(herm, uplo, trans, n), T, n, n; alpha, beta))
            end
            for L in longs, s in shorts
                push!(list, Case(SyrkKernel(herm, 'L', trans, L), T, s, s; alpha=1.0,
                                 beta=0.5))
                push!(list, Case(SyrkKernel(herm, 'L', trans, s), T, L, L; alpha=-1.0,
                                 beta=1.0))
            end
        end
        letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for n in (quick ? (7, 96) : (7, 64, 96, 256, 1024)), uplo in ('L', 'U'),
            ta in letters, tb in letters

            push!(list, Case(GemmtKernel(uplo, ta, tb, n), T, n, n; alpha=1.0, beta=0.5))
        end
        kernels2 = T <: Complex ? ((false, 'N'), (false, 'T'), (true, 'N'), (true, 'C')) :
                   ((false, 'N'), (false, 'T'))
        for n in (quick ? (7, 96) : (7, 64, 96, 256, 1024)), (herm, trans) in kernels2
            push!(list, Case(Syr2kKernel(herm, 'L', trans, n), T, n, n; alpha=1.0, beta=0.5))
        end
    end
    return list
end
