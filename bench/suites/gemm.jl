# Suite of matrix products (implementation plan, section 2.4): gemm! on square
# matrices of every size from 1 to 64 and multiples of 32 from 96 to 2048, and
# on rectangular shapes with a long dimension L in {256, 1024, 4096} and short
# dimensions s in {1, 2, 4, 8, 16, 32, 64}: large k with small m and n
# (s × s × L), large m with small n and k (L × s × s), and updates of small k
# (L × L × s, β = 1); every pair of transpose flags, and for complex types
# every pair with conjugation. The main grid outside the updates takes
# α = 1 and β = 0.5. Squares of order 7, 96 and 384 also cover β = 0
# and nonreal α/β for complex types; quick runs omit 384.
# The matrices are contiguous. The InnerBLAS backend passes
# the workspace of its default algorithm, so that its large products pack.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only a few small and medium sizes run, for smoke runs.

function cases(; quick::Bool=false, eltypes=[Float64])
    square = quick ? [1, 7, 64, 96] : [collect(1:64); collect(96:32:2048)]
    longs = quick ? [256] : [256, 1024, 4096]
    shorts = quick ? [4, 32] : [1, 2, 4, 8, 16, 32, 64]
    list = Case[]
    for T in eltypes
        letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for ta in letters, tb in letters
            for n in square
                push!(list, Case(GemmKernel(ta, tb, n), T, n, n; alpha=1.0, beta=0.5))
            end
            scalars = T <: Complex ?
                ((1.0, 0.0), (0.7 + 0.2im, 0.0), (0.7 + 0.2im, -0.3 + 0.1im)) :
                ((1.0, 0.0),)
            for n in (quick ? (7, 96) : (7, 96, 384)), (alpha, beta) in scalars
                push!(list, Case(GemmKernel(ta, tb, n), T, n, n; alpha, beta))
            end
            for L in longs, s in shorts
                push!(list, Case(GemmKernel(ta, tb, L), T, s, s; alpha=1.0, beta=0.5))
                push!(list, Case(GemmKernel(ta, tb, s), T, L, s; alpha=1.0, beta=0.5))
                push!(list, Case(GemmKernel(ta, tb, s), T, L, L; alpha=1.0, beta=1.0))
            end
        end
    end
    return list
end
