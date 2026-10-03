# Time per call of the default `ger!` on square, tall, wide, L2-sized and
# misaligned matrices, for the four BLAS types with a real α and for the
# complex types with a complex α. Writes tab-separated lines: type, type of
# α, shape, nanoseconds (the minimum over 3 Chairmarks runs of 0.2 s). See
# REPORT.md for the commands.

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS

const SHAPES = [(8, 8), (16, 16), (32, 32), (64, 64), (128, 128), (256, 256),
                (1024, 1024), (4096, 4096), (16384, 4), (16384, 8), (4096, 16),
                (262144, 8), (8, 16384), (4, 262144), (16387, 4), (262147, 8), (1001, 1001),
                (512, 128), (1024, 64), (2048, 32), (1024, 32), (2048, 64)]

best(f) = minimum((@b f() seconds = 0.2).time for _ in 1:3) * 1e9

function run(::Type{T}, α) where {T}
    rng = Xoshiro(1)
    a = α * 1e-6
    for (m, n) in SHAPES
        x = randn(rng, T, m)
        y = randn(rng, T, n)
        A = randn(rng, T, m, n)
        IB.ger!(a, x, y, A)
        println(join((T, typeof(α), "$(m)x$(n)", best(() -> IB.ger!(a, x, y, A))), '\t'))
    end
    # Columns of 1000 rows that start one element after a multiple of 64
    # bytes, with a column stride of 1024 elements.
    P = randn(rng, T, 1024, 64)
    A = view(P, 2:1001, :)
    x = randn(rng, T, 1000)
    y = randn(rng, T, 64)
    println(join((T, typeof(α), "view1000x64", best(() -> IB.ger!(a, x, y, A))), '\t'))
end

for (T, α) in ((Float64, 0.7), (Float32, 0.7f0), (ComplexF64, 0.7), (ComplexF64, 0.7 + 0.1im),
               (ComplexF32, 0.7f0), (ComplexF32, ComplexF32(0.7 + 0.1im)))
    run(T, α)
end
