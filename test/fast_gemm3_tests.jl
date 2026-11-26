@testitem "Fast triple products: selection and contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261107)
    # The workspace of the reference, with which Fast agrees up to the order
    # of the sums.
    wsr = zeros(UInt8, 1 << 22)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        order in ('L', 'R'), n in ((0:17)..., 49, 65),
        tv in ('N', 'T', 'C'), tu in ('N', 'T', 'C')
        m, p, q = n + 1, n + 2, n + 3
        V = randn(rng, T, tv == 'N' ? (m, p) : (p, m))
        A = randn(rng, T, p, q)
        U = randn(rng, T, tu == 'N' ? (q, n) : (n, q))
        C = fill(T(NaN), m, n)
        ws = zeros(UInt8, IB.gemm3_workspace_size(T, order, m, p, q, n, IB.Fast()))
        expected = IB.gemm3!(order, tv, tu, 0.7, V, A, U, 0, copy(C), wsr, IB.Reference())
        @test rounding_close(IB.gemm3!(order, tv, tu, 0.7, V, A, U, 0, C, ws, IB.Fast()),
                             expected, q)
        @test all(isfinite, C)
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Int, BigFloat, Float64, ComplexF64), order in ('l', 'r')
        V, A, U, C = ones(T, 3, 4), ones(T, 4, 5), ones(T, 5, 2), ones(T, 3, 2)
        ws = zeros(UInt8, IB.gemm3_workspace_size(T, order, 3, 4, 5, 2, IB.Fast()))
        @test IB.gemm3!(order, 'N', 'N', 1, strided(V), strided(A), strided(U),
                        2, strided(C), ws, IB.Fast()) == fill(T(22), 3, 2)
    end
    for order in ('L', 'R')
        V, A, U, C = ones(Float32, 65, 4), ones(4, 257), ones(Float32, 257, 65), zeros(65, 65)
        bytes = IB.gemm3_workspace_size(Float64, order, 65, 4, 257, 65, IB.Fast())
        @test_throws ArgumentError IB.gemm3!(order, 'N', 'N', 1, V, A, U, 0, C,
                                            zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
        ws = zeros(UInt8, bytes)
        @test isequal(IB.gemm3!(order, 'N', 'N', 1, V, A, U, 0, copy(C), ws, IB.Fast()),
                      IB.gemm3!(order, 'N', 'N', 1, V, A, U, 0, C, wsr, IB.Reference()))
        fill!(V, NaN); fill!(A, NaN); fill!(U, NaN); fill!(C, NaN)
        @test iszero(IB.gemm3!(order, 'N', 'N', 0, V, A, U, 0, C, ws, IB.Fast()))
    end
end

@testitem "Fast triple products: bounds and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64), order in ('L', 'R')
        for alg in (IB.default_gemm(T), IB.Reference())
            @test IB.rounding_depth(IB.gemm3!, IB.Fast(), T, order, 7, 257, 9, 65) >=
                  IB.rounding_depth(IB.gemm3!, alg, T, order, 7, 257, 9, 65)
        end
    end
    for T in (Float64, ComplexF64)
        M = Matrix{T}
        @test isempty(allocations(IB.gemm3!, Char, Char, Char, Int, M, M, M, Int,
                                 M, Vector{UInt8}, typeof(IB.Fast())))
    end
end


@testitem "Fast triple products: stepped-view dimension checks do not allocate" tags = [:other, :allocation] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261101)

    function call!(order, V, A, U, C, ws)
        IB.gemm3!(order, 'N', 'C', 1, V, A, U, 0, C, ws, IB.Fast())
        return nothing
    end
    function allocated_call!(order, V, A, U, C, ws)
        call!(order, V, A, U, C, ws)
        return @allocated call!(order, V, A, U, C, ws)
    end

    # A step-one StepRange still has the non-linear-indexing SubArray type.
    # Ordinary column-major slices did not expose the dimension-check boxing.
    for step in (1, 2), order in ('L', 'R')
        vp = randn(rng, ComplexF64, 8step, 8, 1)
        ap = randn(rng, ComplexF64, 8step, 8, 1)
        up = randn(rng, ComplexF64, 8step, 8, 1)
        cp = fill(ComplexF64(NaN), 8, 8, 1)
        V = view(vp, 1:step:8step, :, 1)
        A = view(ap, 1:step:8step, :, 1)
        U = view(up, 1:step:8step, :, 1)
        C = view(cp, :, :, 1)
        ws = zeros(UInt8, IB.gemm3_workspace_size(ComplexF64, order, 8, 8, 8, 8, IB.Fast()))
        allocated_call!(order, V, A, U, C, ws)
        @test iszero(allocated_call!(order, V, A, U, C, ws))
        @test C ≈ Matrix(V) * Matrix(A) * Matrix(U)'
    end
end
