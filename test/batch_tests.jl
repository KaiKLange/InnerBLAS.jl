# Tests of the serial batches: each problem gives the bits of the single call
# for every flag, scalar, algorithm and layout, with empty batches and
# problems; the quick paths; the errors before any write; allocation.

@testitem "batch: the bits of the single calls" tags = [:contracts] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3501)
    # A batch array as a view with every second element of its first
    # dimension.
    strided(M) = view(repeat(M; inner=(2, ntuple(_ -> 1, ndims(M) - 1)...)), 1:2:(2size(M, 1)),
                      ntuple(_ -> Colon(), ndims(M) - 1)...)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16), (m, n) in ((0, 3), (3, 0),
                                                                            (1, 1), (5, 9),
                                                                            (17, 6)),
        b in (0, 1, 3)

        algs = IB.is_blas_type(T) ? (nothing, IB.Reference(), IB.Vectorized{4,2}()) :
               (nothing, IB.Reference())
        # `nothing` stands for the default algorithm of each kernel.
        call(f, args, alg) = f(args..., something(alg, IB.default_algorithm(f, T)))
        X, Y, A = test_randn(rng, T, m, b), test_randn(rng, T, n, b), test_randn(rng, T, m, n, b)
        for alg in algs, (f, single) in ((IB.ger_batch!, IB.ger!), (IB.gerc_batch!, IB.gerc!)),
            Xv in (X, strided(X)), Av in (A, strided(A))

            expected = copy(Av)
            for i in 1:b
                call(single, (T(0.5), X[:, i], Y[:, i], view(expected, :, :, i)), alg)
            end
            @test bits_equal(collect(call(f, (T(0.5), Xv, Y, copy(Av)), alg)), collect(expected))
        end
        # α = 0 returns A without reading X or Y.
        @test bits_equal(IB.ger_batch!(0, fill(T(NaN), m, b), fill(T(NaN), n, b), copy(A)), A)
        # The solves: a well-conditioned triangle per problem.
        At = test_randn(rng, T, n, n, b) ./ max(n, 1)
        for i in 1:b, j in 1:n
            At[j, j, i] += 2
        end
        Xs = test_randn(rng, T, n, b)
        for alg in algs, uplo in ('U', 'L'), ta in ('N', 'T', 'C'), diag in ('N', 'U'),
            Av in (At, strided(At)), Xv in (Xs, strided(Xs))

            expected = copy(Xs)
            for i in 1:b
                call(IB.trsv!, (uplo, ta, diag, At[:, :, i], view(expected, :, i)), alg)
            end
            @test bits_equal(collect(call(IB.trsv_batch!, (uplo, ta, diag, Av, copy(Xv)), alg)),
                             expected)
        end
        # The products with one matrix and several right-hand sides, with and
        # without a workspace, and β = 0 with a NaN-filled Y.
        G = test_randn(rng, T, m, n)
        for alg in algs, ta in ('N', 'T', 'C'), (α, β) in ((T(2), T(0.5)), (T(1), T(0)), (0, T(3)))
            p, q = ta == 'N' ? (n, m) : (m, n)
            Xg, Yg = test_randn(rng, T, p, b), test_randn(rng, T, q, b)
            iszero(β) && (Yg = fill(T(NaN), q, b))
            iszero(α) && (Xg = fill(T(NaN), p, b))
            expected = copy(Yg)
            for i in 1:b
                call(IB.gemv!, (ta, α, G, Xg[:, i], β, view(expected, :, i)), alg)
            end
            @test bits_equal(call(IB.gemv_batch!, (ta, α, G, Xg, β, copy(Yg)), alg), expected)
            ws = zeros(UInt8, IB.gemv_workspace_size(T, q, p, something(alg, IB.default_algorithm(IB.gemv!, T))))
            expected = copy(Yg)
            for i in 1:b
                y = view(expected, :, i)
                call(IB.gemv!, (ta, α, G, Xg[:, i], β, y, ws), alg)
            end
            got = call(IB.gemv_batch!, (ta, α, G, Xg, β, copy(Yg), ws), alg)
            @test bits_equal(got, expected)
            for (_, Gv) in matrix_variants(G)
                @test bits_equal(collect(call(IB.gemv_batch!, (ta, α, Gv, Xg, β, copy(Yg)), alg)),
                                 call(IB.gemv_batch!, (ta, α, G, Xg, β, copy(Yg)), alg))
            end
        end
    end
end

@testitem "batch: pairs of columns give the bits of the single calls" tags = [:contracts] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3502)
    # The Vectorized batch takes unit-stride columns in pairs: the blocks of
    # 'N' and the groups of 'T' and 'C' for both columns, then the rows and
    # columns after them for each. The sizes cover every remainder up to
    # three blocks or groups, with an odd and an even batch count.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        default = IB.default_algorithm(IB.gemv!, T)
        W, U = typeof(default).parameters
        for alg in (default, IB.Vectorized{W,3}()), ta in ('N', 'T', 'C'),
            (α, β) in ((T(0.5), T(-1.5)), (T(-2), zero(T)))

            Wa, Ua = typeof(alg).parameters
            shapes = ta == 'N' ? [(m, n) for m in 0:(3Ua * Wa + 1) for n in (1, 4)] :
                     [(m, n) for m in 0:(3Ua + 1) for n in (1, Wa - 1, 2Wa + 3)]
            for (m, n) in shapes, b in (2, 5)
                G = ta == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
                X = test_randn(rng, T, n, b)
                Y = iszero(β) ? nan_filled(T, m, b) : test_randn(rng, T, m, b)
                expected = copy(Y)
                for i in 1:b
                    IB.gemv!(ta, α, G, X[:, i], β, view(expected, :, i), alg)
                end
                @test bits_equal(IB.gemv_batch!(ta, α, G, X, β, copy(Y), alg), expected)
            end
        end
    end
    # 'N' from the size of the column form: single columns with β == 0 or a
    # workspace, pairs otherwise, with the bits of the single calls.
    for T in (Float64, ComplexF32)
        n = IB.GEMV_COLUMNS_MIN
        m = cld(IB.GEMV_COLUMNS_BYTES, n * sizeof(T)) + 3
        G, X = test_randn(rng, T, m, n), test_randn(rng, T, n, 3)
        ws = zeros(UInt8, IB.gemv_workspace_size(T, m, n))
        for β in (zero(T), T(0.5)), w in (nothing, ws)
            Y = iszero(β) ? nan_filled(T, m, 3) : test_randn(rng, T, m, 3)
            expected = copy(Y)
            for i in 1:3
                y = view(expected, :, i)
                w === nothing ? IB.gemv!('N', T(2), G, X[:, i], β, y) :
                IB.gemv!('N', T(2), G, X[:, i], β, y, w)
            end
            got = w === nothing ? IB.gemv_batch!('N', T(2), G, X, β, copy(Y)) :
                  IB.gemv_batch!('N', T(2), G, X, β, copy(Y), w)
            @test bits_equal(got, expected)
        end
    end
end

@testitem "batch: errors before any write and allocation" tags = [:contracts, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        X, Y, A = ones(T, 4, 3), ones(T, 5, 3), ones(T, 4, 5, 3)
        for (Xw, Yw, Aw) in ((ones(T, 4, 2), Y, A), (X, ones(T, 6, 3), A), (X, Y, ones(T, 4, 5, 2)))
            Ac = copy(Aw)
            @test_throws DimensionMismatch IB.ger_batch!(1, Xw, Yw, Ac)
            @test Ac == Aw
        end
        Ac = copy(A)
        @test_throws ArgumentError IB.ger_batch!(1, X, Y, Ac, IB.Widened{Float64}(IB.Vectorized{4,2}()))
        T <: Real && @test_throws ArgumentError IB.ger_batch!(1im, X, Y, Ac)
        T <: Complex && @test_throws ArgumentError IB.ger_batch!(1, X, Y, real.(Ac))
        @test Ac == A
        At, Xs = ones(T, 4, 4, 3), ones(T, 4, 3)
        Xc = copy(Xs)
        @test_throws DimensionMismatch IB.trsv_batch!('U', 'N', 'N', ones(T, 4, 5, 3), Xc)
        @test_throws DimensionMismatch IB.trsv_batch!('U', 'N', 'N', At, ones(T, 4, 2))
        @test_throws ArgumentError IB.trsv_batch!('X', 'N', 'N', At, Xc)
        @test_throws ArgumentError IB.trsv_batch!('U', 'N', 'N', ones(Int, 4, 4, 3), ones(Int, 4, 3))
        @test Xc == Xs
        G, Xg, Yg = ones(T, 4, 5), ones(T, 5, 3), ones(T, 4, 3)
        Yc = copy(Yg)
        @test_throws DimensionMismatch IB.gemv_batch!('N', 1, G, ones(T, 4, 3), 1, Yc)
        @test_throws DimensionMismatch IB.gemv_batch!('N', 1, G, Xg, 1, ones(T, 4, 2))
        @test_throws ArgumentError IB.gemv_batch!('X', 1, G, Xg, 1, Yc)
        @test_throws ArgumentError IB.gemv_batch!('N', 1, G, Xg, 1, Yc,
                                                  zeros(UInt8, IB.gemv_workspace_size(T, 4, 5) - 1))
        @test Yc == Yg
        # Allocation.
        M, A3, V = Matrix{T}, Array{T,3}, Vector{UInt8}
        @test isempty(allocations(IB.ger_batch!, real(T), M, M, A3))
        @test isempty(allocations(IB.gerc_batch!, T, M, M, A3))
        @test isempty(allocations(IB.trsv_batch!, Char, Char, Char, A3, M))
        @test isempty(allocations(IB.gemv_batch!, Char, T, M, M, T, M))
        @test isempty(allocations(IB.gemv_batch!, Char, T, M, M, T, M, V))
        @test isempty(allocations(IB.trsv_batch!, Char, Char, Char,
                                  typeof(view(ones(T, 8, 4, 3), 1:2:8, :, :)), M))
    end
    # A widened gemv over a vectorized loop runs per column, as gemv! does.
    h = Float16.(ones(4, 5))
    @test IB.gemv_batch!('N', 1, h, Float16.(ones(5, 2)), 0, zeros(Float16, 4, 2),
                         IB.Widened{Float32}(IB.Vectorized{8,2}())) ==
          fill(Float16(5), 4, 2)
end

@testitem "batch: column norms give the bits of nrm2" tags = [:contracts] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3502)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16), m in (0, 1, 2, 7, 8, 9, 17, 40),
        b in (0, 1, 3)

        R = real(T)
        # `nothing` stands for the default algorithm of each kernel.
        call(f, args, alg) = f(args..., something(alg, IB.default_algorithm(f, args...)))
        algs = IB.is_blas_type(T) ?
               (nothing, IB.Reference(), IB.Vectorized{4,2}(), IB.Nrm2Sequential{8,1}()) :
               (nothing, IB.Reference())
        # Columns of medium, small and large magnitude, which take the scaled
        # accumulators.
        X = test_randn(rng, T, m, b)
        for j in 1:b
            X[:, j] .*= (R(1), floatmin(R), floatmax(R) / 4)[mod1(j, 3)]
        end
        for alg in algs, (_, Xv) in matrix_variants(X)
            r = fill(R(NaN), b)
            got = call(IB.nrm2_batch!, (r, Xv), alg)
            @test got === r
            expected = R[call(IB.nrm2, (view(Xv, :, j),), alg)
                         for j in 1:b]
            @test bits_equal(r, expected)
        end
    end
    # Inf and NaN in a column, and a narrower output, which rounds each norm.
    X = [1.0 Inf NaN; 2.0 1.0 Inf]
    @test isequal(IB.nrm2_batch!(zeros(3), X), [sqrt(5.0), Inf, NaN])
    Y = test_randn(rng, Float64, 9, 4)
    @test IB.nrm2_batch!(zeros(Float32, 4), Y) ==
          Float32[IB.nrm2(view(Y, :, j), IB.Reference()) for j in 1:4]
    # The defaults: those of nrm2 for the real type of the matrix in r.
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16)
        @test IB.default_algorithm(IB.nrm2_batch!, zeros(real(T), 2), zeros(T, 3, 2)) ===
              IB.default_algorithm(IB.nrm2, T) ===
              IB.default_algorithm(IB.nrm2_batch!, T)
    end
    @test IB.default_algorithm(IB.nrm2_batch!, zeros(Float32, 2), zeros(Float64, 3, 2)) ===
          IB.Reference()
end

@testitem "batch: column norms check before any write and do not allocate" tags = [:contracts, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        X = ones(T, 5, 3)
        r = zeros(real(T), 3)
        @test_throws DimensionMismatch IB.nrm2_batch!(zeros(real(T), 2), X)
        @test_throws ArgumentError IB.nrm2_batch!(zeros(Int, 3), X)
        @test_throws ArgumentError IB.nrm2_batch!(r, X, IB.Widened{Float64}(IB.Vectorized{4,2}()))
        @test_throws ArgumentError IB.nrm2_batch!(r, X, IB.default_algorithm(IB.gemm!, T))
        @test_throws ArgumentError IB.nrm2_batch!(r, Rational{Int}.(real.(X)), IB.Vectorized{4,2}())
        @test all(iszero, r)
        @test isempty(allocations(IB.nrm2_batch!, Vector{real(T)}, Matrix{T}))
        @test isempty(allocations(IB.nrm2_batch!, Vector{real(T)},
                                  typeof(view(ones(T, 8, 3), 1:2:8, :))))
    end
end
