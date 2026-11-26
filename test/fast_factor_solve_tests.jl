@testitem "Fast factor solves: contracts and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261109)
    # Fast against the reference, which takes no workspace: the solution
    # agrees up to the order of the sums.
    function compare_call(f, args...)
        a = deepcopy(args)
        operands = args[end] isa Vector{UInt8} ? args[1:(end - 1)] : args
        expected = f(deepcopy(operands)..., IB.Reference())
        @test rounding_close(f(a..., IB.Fast()), expected, operands)
    end
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64), n in ((0:49)..., 65),
        workspace in (false, true)
        F = randn(rng, T, n, n) ./ T(max(n, 1)) + T(2) * I
        B = randn(rng, T, n, 3)
        p = collect(n:-1:1)
        ws = zeros(UInt8, IB.potrs_workspace_size(T, n, 3, IB.Fast()))
        rest = workspace ? (ws,) : ()
        for uplo in ('U', 'L')
            A = copy(F)
            for j in 1:n, i in 1:n
                (uplo == 'U' ? i > j : i < j) && (A[i, j] = T(NaN))
            end
            compare_call(IB.potrs!, uplo, A, B, rest...)
        end
        for trans in ('N', 'T', 'C')
            compare_call(IB.getrs!, trans, F, p, B, rest...)
        end
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64)
        F, B = Matrix{T}(2I, 5, 5), ones(T, 5, 3)
        @test IB.potrs!('l', strided(F), strided(B), IB.Fast()) == B / 4
        @test IB.getrs!('c', strided(F), collect(1:5), strided(B), IB.Fast()) == B / 2
        for f in (IB.potrs!, IB.getrs!)
            @test IB.rounding_depth(f, IB.Fast(), T, 5) ==
                  IB.rounding_depth(f, IB.Reference(), T, 5)
            @test IB.underflow_weight(f, IB.Fast(), T, 5) ==
                  IB.underflow_weight(f, IB.Reference(), T, 5)
        end
        M, W = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.potrs!, Char, M, M, W, typeof(IB.Fast())))
        @test isempty(allocations(IB.getrs!, Char, M, Vector{Int}, M, W, typeof(IB.Fast())))
    end
    A, B = Matrix{Float64}(2I, 7, 7), ones(7, 3)
    @test_throws ArgumentError IB.getrs!('N', A, [1, 2, 3, 4, 5, 6, 8], B, IB.Fast())
    @test B == ones(7, 3)
    @test_throws DimensionMismatch IB.getrs!('N', A, [1], B, IB.Fast())
    @test_throws ArgumentError IB.getrs!('N', A, Int32.(1:7), B, IB.Fast())
    @test_throws ArgumentError IB.potrs!('U', A, Float32.(B), IB.Fast())
    @test_throws ArgumentError IB.potrs!('U', Int.(A), Int.(B), IB.Fast())
    for (f, query, args) in ((IB.potrs!, IB.potrs_workspace_size, ('U', A, B)),
                             (IB.getrs!, IB.getrs_workspace_size, ('N', A, collect(1:7), B)))
        bytes = query(Float64, 7, 3, IB.Fast())
        if bytes > 0
            @test_throws ArgumentError f(args..., zeros(UInt8, bytes - 1), IB.Fast())
            @test B == ones(7, 3)
        end
    end
end
