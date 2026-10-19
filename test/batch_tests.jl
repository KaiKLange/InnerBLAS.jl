# Tests of the serial batches: each problem gives the bits of the single call
# for every flag, scalar, algorithm and layout, with empty batches and
# problems; the quick paths; the errors before any write; allocation.

@testitem "batch: the bits of the single calls" setup = [TestUtils] begin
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
        call(f, args, alg) = alg === nothing ? f(args...) : f(args..., alg)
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
                alg === nothing ? IB.gemv!(ta, α, G, Xg[:, i], β, y, ws) :
                IB.gemv!(ta, α, G, Xg[:, i], β, y, ws, alg)
            end
            got = alg === nothing ? IB.gemv_batch!(ta, α, G, Xg, β, copy(Yg), ws) :
                  IB.gemv_batch!(ta, α, G, Xg, β, copy(Yg), ws, alg)
            @test bits_equal(got, expected)
            for (_, Gv) in matrix_variants(G)
                @test bits_equal(collect(call(IB.gemv_batch!, (ta, α, Gv, Xg, β, copy(Yg)), alg)),
                                 call(IB.gemv_batch!, (ta, α, G, Xg, β, copy(Yg)), alg))
            end
        end
    end
end

@testitem "batch: errors before any write and allocation" setup = [TestUtils] begin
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
