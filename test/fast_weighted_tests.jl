@testitem "Fast weighted products: selection and contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261106)
    # Fast against the reference, which takes a workspace of its own: C agrees
    # up to the order of the sums, and the operands before C are unchanged.
    wsr = zeros(UInt8, 1 << 22)
    function compare_call(f, args...)
        a, b = deepcopy(args), deepcopy(args)
        out = f(a..., IB.Fast())
        expected = f(b[1:(end - 1)]..., wsr, IB.Reference())
        @test rounding_close(out, expected, args[1:(end - 1)])
        @test isequal(a[1:(end - 2)], args[1:(end - 2)])
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        n in ((0:49)..., 65)
        k = n == 0 ? 0 : n + 1
        d = randn(rng, real(T), k)
        C = fill(T(NaN), n, n)
        ws = zeros(UInt8, max(IB.gemmw_workspace_size(T, n, n, k, IB.Fast()),
                             IB.syrkw_workspace_size(T, n, k, IB.Fast())))
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            A = randn(rng, T, ta == 'N' ? (n, k) : (k, n))
            B = randn(rng, T, tb == 'N' ? (k, n) : (n, k))
            compare_call(IB.gemmw!, ta, tb, 0.7, A, d, B, 0, C, ws)
        end
        for f in (IB.syrkw!, IB.herkw!), uplo in ('U', 'L'),
            trans in ('N', f === IB.herkw! ? 'C' : 'T')
            A = randn(rng, T, trans == 'N' ? (n, k) : (k, n))
            compare_call(f, uplo, trans, 0.7, A, d, 0, C, ws)
            out = f(uplo, trans, 0.7, A, d, 0, copy(C), ws, IB.Fast())
            @test all((uplo == 'U' ? i <= j : i >= j) ? isfinite(out[i, j]) :
                      isnan(out[i, j]) for j in 1:n for i in 1:n)
            f === IB.herkw! && @test all(iszero, imag.(diag(out)))
        end
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64)
        A, B, C = randn(rng, T, 7, 9), randn(rng, T, 9, 7), randn(rng, T, 7, 7)
        d = view(randn(rng, real(T), 18), 1:2:18)
        ws = zeros(UInt8, IB.gemmw_workspace_size(T, 7, 7, 9, IB.Fast()))
        compare_call(IB.gemmw!, 'N', 'N', 0.7, strided(A), d, strided(B), 0.2, strided(C), ws)
        for f in (IB.syrkw!, IB.herkw!)
            compare_call(f, 'l', 'n', 0.7, strided(A), d, 0.2, strided(C), ws)
        end
    end
    for T in (Int, BigFloat)
        A, d, B, C = ones(T, 3, 4), ones(T, 4), ones(T, 4, 3), zeros(T, 3, 3)
        ws = zeros(UInt8, IB.gemmw_workspace_size(T, 3, 3, 4, IB.Fast()))
        compare_call(IB.gemmw!, 'N', 'N', 1, A, d, B, 0, C, ws)
        compare_call(IB.syrkw!, 'U', 'N', 1, A, d, 0, C, ws)
    end
    # Mixed weights select Reference, but must still satisfy the policy query.
    A, d, B, C = ones(Float32, 65, 257), ones(257), ones(Float32, 257, 65), zeros(65, 65)
    bytes = IB.gemmw_workspace_size(Float64, 65, 65, 257, IB.Fast())
    @test_throws ArgumentError IB.gemmw!('N', 'N', 1, A, d, B, 0, C,
                                        zeros(UInt8, bytes - 1), IB.Fast())
    @test iszero(C)
    compare_call(IB.gemmw!, 'N', 'N', 1, A, d, B, 0, C, zeros(UInt8, bytes))
    for f in (IB.syrkw!, IB.herkw!)
        bytes = IB.syrkw_workspace_size(Float64, 65, 257, IB.Fast())
        @test_throws ArgumentError f('L', 'N', 1, A, d, 0, C,
                                     zeros(UInt8, bytes - 1), IB.Fast())
        compare_call(f, 'L', 'N', 1, A, d, 0, C, zeros(UInt8, bytes))
    end
    @test_throws ArgumentError IB.herkw!('U', 'N', 1, A, complex.(d), 0, C,
                                        zeros(UInt8, 1 << 20), IB.Fast())
end

@testitem "Fast weighted products: bounds and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for (f, dims) in ((IB.gemmw!, (7, 9, 257)), (IB.syrkw!, (7, 257)), (IB.herkw!, (7, 257)))
            for alg in (IB.default_gemm(T), IB.Reference())
                @test IB.rounding_depth(f, IB.Fast(), T, dims...) >=
                      IB.rounding_depth(f, alg, T, dims...)
            end
        end
        M, V, W = Matrix{T}, Vector{real(T)}, Vector{UInt8}
        @test isempty(allocations(IB.gemmw!, Char, Char, Int, M, V, M, Int, M, W, typeof(IB.Fast())))
        for f in (IB.syrkw!, IB.herkw!)
            @test isempty(allocations(f, Char, Char, Int, M, V, Int, M, W, typeof(IB.Fast())))
        end
    end
end
