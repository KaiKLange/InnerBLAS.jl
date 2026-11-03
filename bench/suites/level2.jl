# Suite of level 2 kernels (bench/README.md, section 2.4): gemv! on square
# matrices of every size from 1 to 64 and powers of two up to 4096, and on tall
# matrices with m = 2^10, 2^14 and 2^18 rows and n in {1, 2, 4, 8, 16, 32}
# columns, used as stored and transposed; every transpose flag, and β in
# {0, 1, other}; the rank-one update ger! on the square and tall
# matrices, including conjugated GERC for complex types; and the symmetric
# and Hermitian products symv! and hemv! and rank-one and rank-two updates
# syr!, her!, syr2! and her2! on the square matrices, both triangles. The
# matrices are contiguous. TRSV and TRMV also cover every triangle, transpose
# and diagonal flag, with unit-stride and strided vectors and padded matrices.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only the smallest sizes run, for smoke runs.

Base.include(@__MODULE__, joinpath(@__DIR__, "..", "level2_cases.jl"))
function cases(; quick::Bool=false, eltypes=[Float64])
    square = quick ? [0, 1, 7, 64] : [collect(0:64); [2^k for k in 7:12]]
    tall = quick ? [(1024, 4)] :
           [(2^k, n) for k in (10, 14, 18) for n in (1, 2, 4, 8, 16, 32)]
    return level2_cases(eltypes, square, tall)
end
