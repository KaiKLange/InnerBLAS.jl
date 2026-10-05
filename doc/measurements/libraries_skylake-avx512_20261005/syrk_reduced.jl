# The suite bench/suites/syrk.jl on a reduced grid: squares of every third size
# from 1 to 64 and multiples of 96 to 1056, long dimensions 256 and 4096,
# short ones 1, 2, 4, 16 and 64. Copy it to bench/suites/syrkscreen.jl to run it
# (REPORT.md).

function cases(; quick::Bool=false, eltypes=[Float64])
    square = [collect(1:3:64); collect(96:96:1056)]
    longs = [256, 4096]
    shorts = [1, 2, 4, 16, 64]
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
