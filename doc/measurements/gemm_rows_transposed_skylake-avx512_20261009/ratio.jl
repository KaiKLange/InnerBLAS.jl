# The unpacked default `gemm!` with `op(A)` transposed and `op(B) = B`
# against `A*B` on the same shapes, real scalars, `β = 0`.
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file>

using InnerBLAS, Chairmarks
const IB = InnerBLAS
tm(f) = minimum(_ -> (@b f() seconds = 0.05).time, 1:3)
for T in (Float64, Float32, ComplexF64, ComplexF32), (m, n, k) in ((96, 96, 96), (256, 256, 64),
                                                                 (64, 64, 256))
    alg = IB.default_gemm(T).unpacked
    t = T <: Complex ? 'C' : 'T'
    A, At, B, C = randn(T, m, k), randn(T, k, m), randn(T, k, n), zeros(T, m, n)
    nn = tm(() -> IB.gemm!('N', 'N', one(real(T)), A, B, zero(real(T)), C, alg))
    tn = tm(() -> IB.gemm!(t, 'N', one(real(T)), At, B, zero(real(T)), C, alg))
    println(T, '\t', m, '\t', n, '\t', k, '\t', round(Int, nn * 1e9), '\t', round(Int, tn * 1e9))
end
