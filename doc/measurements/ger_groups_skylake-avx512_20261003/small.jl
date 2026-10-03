# Time per call of the default `ger!` on small matrices: square sizes up to
# 32 and short or narrow shapes, for the four BLAS types with a real α.
# Writes tab-separated lines: type, m, n, nanoseconds (the minimum over 5
# Chairmarks runs of 0.1 s). See REPORT.md for the commands.

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS

const SHAPES = [(1, 1), (2, 2), (3, 3), (4, 4), (5, 5), (7, 7), (8, 8), (9, 9), (12, 12),
                (16, 16), (24, 24), (32, 32), (3, 17), (17, 3), (64, 2), (2, 64)]

function run(::Type{T}) where {T}
    rng = Xoshiro(1)
    for (m, n) in SHAPES
        x = randn(rng, T, m)
        y = randn(rng, T, n)
        A = randn(rng, T, m, n)
        a = real(T)(0.7e-6)
        IB.ger!(a, x, y, A)
        t = minimum((@b IB.ger!(a, x, y, A) seconds = 0.1).time for _ in 1:5)
        println(join((T, m, n, t * 1e9), '\t'))
    end
end

foreach(run, (Float64, Float32, ComplexF64, ComplexF32))
