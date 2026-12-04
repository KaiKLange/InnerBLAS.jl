# Suite of level 2 kernels (bench/README.md, section 2.4): gemv! on square
# matrices of every size from 0 to 64 and powers of two up to 4096, and on tall
# matrices with m = 2^10, 2^14 and 2^18 rows and n in {1, 2, 4, 8, 16, 32}
# columns, used as stored and transposed; every transpose flag, and β in
# {0, 1, other}; the rank-one update ger! on the square and tall
# matrices, including conjugated GERC for complex types; and the symmetric
# and Hermitian products symv! and hemv! and rank-one and rank-two updates
# syr!, her!, syr2! and her2! on the square matrices, both triangles. The
# matrices are contiguous. TRSV and TRMV also cover every triangle, transpose
# and diagonal flag, with unit-stride and strided vectors and padded matrices.
# At the orders 7, 31, 64, 127 and 512, GEMV (β in {0, other}), GER, SYMV,
# SYR and SYR2 repeat with stride-two vectors at offset one and with generic
# vectors, and TRSV and TRMV with generic vectors; GEMV also takes the stored
# shapes 64 × 7, 127 × 7, 64 × 15, 64 × 31, 127 × 33 and 96 × 200, whose
# transposed forms end in an odd column remainder.
#
# A suite file defines `cases(; quick, eltypes)`, the cases to measure. With
# `quick`, only the smallest sizes run, for smoke runs.

Base.include(@__MODULE__, joinpath(@__DIR__, "..", "level2_cases.jl"))
function cases(; quick::Bool=false, eltypes=[Float64])
    square = quick ? [0, 1, 7, 64] : [collect(0:64); [2^k for k in 7:12]]
    tall = quick ? [(1024, 4)] :
           [(2^k, n) for k in (10, 14, 18) for n in (1, 2, 4, 8, 16, 32)]
    layout_orders = quick ? [7] : [7, 31, 64, 127, 512]
    odd = quick ? [(64, 7)] : [(64, 7), (127, 7), (64, 15), (64, 31), (127, 33), (96, 200)]
    return level2_cases(eltypes, square, tall; layout_orders, odd)
end
