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

@testitem "Fast factor solves: diagonal blocks of a thin complex B on x86-64" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261226)
    D = IB.TRSM_FAST_DIAGONAL
    # The selection: the left algorithm of the profile with the blocks of a
    # thin left solve, for a complex type on x86-64, and the algorithm
    # itself otherwise.
    lo, hi = extrema(D.orders)
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (lo - 1, lo, 1024, hi, hi + 1),
        r in (1, D.columns - 1, D.columns)

        s = IB.gemm_profile(T, :avx512).trsm
        d = IB.fast_factor_solve(s, T, n, r, :x86_64)
        @test typeof(d) === typeof(s)
        @test d.right === s.right
        ruled = T <: Complex && n in D.orders && r < D.columns
        @test (d !== s) == ruled
        @test d.left.packed.kc == (ruled ? D.thin : s.left.packed.kc)
        @test IB.fast_factor_solve(s, T, n, r, :aarch64) === s
        @test IB.fast_factor_solve(IB.default_trsm(T), T, n, r, :x86_64) === IB.default_trsm(T)
        @test IB.fast_factor_solve(IB.Reference(), T, n, r, :x86_64) === IB.Reference()
        for query in (IB.potrs_workspace_size, IB.getrs_workspace_size)
            @test query(T, n, r, d) <= query(T, n, r, s)
        end
    end
    function written(call, B, bytes, arch)
        ws = fill(0xa5, bytes)
        X = call(copy(B), ws, Val(arch))
        return X, count(!=(0xa5), ws)
    end
    # A solve through the entry for one architecture: the bits of the solve
    # by the algorithm of the profile, which are those of the reference, the
    # written part of the workspace, a short workspace and the call without one.
    function check_solve(call, plain, query, ::Type{T}, n, r, packs) where {T}
        profile = IB.gemm_profile(T, :avx512)
        alg = IB.Fast(profile)
        B = randn(rng, T, n, r)
        bytes = query(T, n, r, alg)
        @test bytes == query(T, n, r, profile.trsm)
        expected = plain(copy(B), IB.Reference())
        @test bits_equal(plain(copy(B), zeros(UInt8, bytes), profile.trsm), expected)
        X, x = written((B, ws, arch) -> call(B, ws, alg, arch), B, bytes, :x86_64)
        Y, y = written((B, ws, arch) -> call(B, ws, alg, arch), B, bytes, :aarch64)
        @test bits_equal(X, expected)
        @test bits_equal(Y, expected)
        if T <: Complex && n in D.orders && r < D.columns && packs
            @test 0 < x < y <= bytes
        else
            @test x == y
        end
        for short in (bytes > 0 ? unique((bytes - 1, 0)) : ())
            C = copy(B)
            @test_throws ArgumentError call(C, zeros(UInt8, short), alg, Val(:x86_64))
            @test bits_equal(C, B)
        end
        @test bits_equal(plain(copy(B), zeros(UInt8, bytes), alg), expected)
        @test bits_equal(plain(copy(B), alg), expected)
        return nothing
    end
    T = ComplexF64
    for (n, r) in ((lo, 16), (lo - 1, 16), (480, D.columns - 1), (480, D.columns))
        F = randn(rng, T, n, n) ./ T(n) + T(2) * I
        for uplo in ('U', 'L')
            check_solve((B, ws, alg, arch) -> IB.potrs_checked!(IB.uplo_flag(uplo), F, B, ws, alg, arch),
                        (B, rest...) -> IB.potrs!(uplo, F, B, rest...), IB.potrs_workspace_size,
                        T, n, r, true)
        end
    end
    # `getrs!` packs both solves of a thin `B` for `'N'` and neither for
    # `'T'` and `'C'`.
    for (n, r) in ((lo, 16), (lo - 1, 16), (480, D.columns - 1), (480, D.columns))
        F = randn(rng, T, n, n) ./ T(n) + T(2) * I
        p = collect(n:-1:1)
        for trans in ('N', 'T', 'C')
            check_solve((B, ws, alg, arch) -> IB.getrs_checked!(trans, F, p, B, ws, alg, arch),
                        (B, rest...) -> IB.getrs!(trans, F, p, B, rest...),
                        IB.getrs_workspace_size, T, n, r, trans == 'N')
        end
    end
    let alg = IB.Fast(IB.gemm_profile(T, :avx512))
        F = randn(rng, T, 480, 480) ./ T(480) + T(2) * I
        B = randn(rng, T, 480, 16)
        ws = zeros(UInt8, IB.potrs_workspace_size(T, 480, 16, alg))
        solve!(F, B, ws, alg) = IB.potrs!('L', F, B, ws, alg)
        solve!(F, B, ws, alg)
        @test (@allocated solve!(F, B, ws, alg)) == 0
        p = collect(480:-1:1)
        lu!(F, p, B, ws, alg) = IB.getrs!('N', F, p, B, ws, alg)
        lu!(F, p, B, ws, alg)
        @test (@allocated lu!(F, p, B, ws, alg)) == 0
    end
end
