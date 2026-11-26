# Tests of `gemmt!`: the bits of `gemm!` on the triangle for every pair of
# flags and every algorithm, with and without a workspace, the other triangle
# untouched; accuracy in higher precision and against LinearAlgebra.BLAS
# `gemm!`; `β == 0` with a NaN-filled output; layouts, quick paths, mixed
# element types and errors; allocation and the depth functions.

@testitem "gemmt!: the bits of gemm! on the triangle" tags = [:products] setup = [TestUtils, RankKCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    function check_algorithm(::Type{T}, alg::Alg) where {T,Alg}
        rng = StableRNG(150)
        tile = alg isa IB.BySize ? alg.unpacked : alg
        W, R, NR = tile isa IB.Reference ? (1, 1, 1) : typeof(tile).parameters[1:3]
        packed = alg isa IB.BySize ? alg.packed : alg isa IB.Packed ? alg : nothing
        kc = packed === nothing ? 256 : packed.kc
        # Every size through three row and column tiles, and two whole
        # reduction blocks plus a remainder.
        shapes = unique(vcat([(n, 5) for n in 0:(3 * max(W * R, NR, 8) + 1)],
                             [(9, k) for k in 0:2], [(37, kc + 1), (21, 2kc + 1)]))
        letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for (n, k) in shapes, uplo in ('U', 'L'), ta in letters, tb in letters
            α, β = rand(rng, rank_k_scalars(T, false))
            A = ta == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = test_randn(rng, T, n, n)
            iszero(β) && (C0 .= T(NaN))
            # The workspace holds garbage where the packed micro-panels end.
            ws = fill(0xff, IB.gemmt_workspace_size(T, n, k, alg))
            C = IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0), ws, alg)
            G = IB.gemm!(ta, tb, α, A, B, β, copy(C0),
                         zeros(UInt8, IB.gemm_workspace_size(T, n, n, k, alg)), alg)
            alg isa IB.Packed ||
                @test bits_equal(IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0), alg), C)
            inside(i, j) = uplo == 'U' ? i <= j : i >= j
            @test all(bits_equal(C[i, j], inside(i, j) ? G[i, j] : C0[i, j])
                      for j in 1:n, i in 1:n)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        algorithms = Any[rank_k_algorithms(T)...]
        push!(algorithms, IB.default_algorithm(IB.gemmt!, zeros(T, 0, 0), zeros(T, 0, 0),
                                               zeros(T, 0, 0)).packed)
        for alg in unique(algorithms)
            Base.invokelatest(check_algorithm, T, alg)
        end
    end
end

@testitem "gemmt!: accuracy" tags = [:products] setup = [TestUtils, RankKCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(151)
    worst = WorstRatios()
    op(t, M) = t == 'N' ? M : t == 'T' ? transpose(M) : adjoint(M)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        alg = IB.default_algorithm(IB.gemmt!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
        letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for (n, k) in vcat([(0, 3), (1, 1), (7, 5), (16, 9), (25, 40)],
                           collect(zip(random_sizes(rng, 2, 1, 60),
                                       random_sizes(rng, 2, 1, 300)))),
            uplo in ('U', 'L'), ta in letters, tb in letters

            α, β = rand(rng, rank_k_scalars(T, false))
            A = ta == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = test_randn(rng, T, n, n)
            Cin = iszero(β) ? fill(T(NaN), n, n) : copy(C0)
            ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, alg))
            C = IB.gemmt!(uplo, ta, tb, α, A, B, β, Cin, ws, alg)
            opA, opB = op(ta, to_reference(A)), op(tb, to_reference(B))
            exact = to_reference(α) .* (opA * opB) .+
                    (iszero(β) ? 0 : to_reference(β) .* to_reference(C0))
            S = abs(to_reference(α)) .* (abs.(opA) * abs.(opB))
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(C0)))
            D = IB.rounding_depth(IB.gemmt!, alg, T, n, k)
            μ = IB.underflow_weight(IB.gemmt!, alg, T, α, n, k)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            rows(j) = uplo == 'U' ? (1:j) : (j:n)
            for j in 1:n, i in rows(j)
                @test record!(worst, (T, ta, tb),
                              error_ratio(C[i, j], exact[i, j], bound[i, j])) <= 1
            end
            if n > 0 && k > 0
                L = iszero(β) ? zeros(T, n, n) : copy(C0)
                BLAS.gemm!(ta, tb, T(α), A, B, T(β), L)
                lb = library_bound(S, D, k, T)
                for j in 1:n, i in rows(j)
                    @test record!(worst, (T, ta, tb, :BLAS),
                                  error_ratio(C[i, j], to_reference(L[i, j]), lb[i, j])) <= 1
                end
            end
        end
    end
    report(worst, "gemmt!")
end

@testitem "gemmt!: layouts, quick paths, element types and errors" tags = [:products] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(152)
    # Every layout of A, B and C gives the bits of the unit-stride call.
    for T in (Float64, ComplexF32), (ta, tb) in (('N', 'N'), ('T', 'C'), ('C', 'T')),
        uplo in ('U', 'L')

        n, k = 11, 6
        α, β = T(0.75), T(-1.25)
        A = ta == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
        B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
        C0 = test_randn(rng, T, n, n)
        C = IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0))
        packed = IB.Packed{4,2,5,2}(12, 9, 10)
        ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, packed))
        Cp = IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0), ws, packed)
        As, Bs = matrix_variants(A), matrix_variants(B)
        for (i, (_, Cv)) in enumerate(matrix_variants(C0))
            Av = As[mod1(i + 1, length(As))][2]
            Bv = Bs[mod1(i + 2, length(Bs))][2]
            Cw = copy(Cv)
            IB.gemmt!(uplo, ta, tb, α, Av, Bv, β, Cv)
            @test bits_equal(collect(Cv), C)
            IB.gemmt!(uplo, ta, tb, α, Av, Bv, β, Cw, ws, packed)
            @test bits_equal(collect(Cw), Cp)
        end
    end
    # α == 0 or k == 0: the triangle times β, without reading A or B; β == 0
    # writes zeros over NaN.
    A, B = nan_filled(ComplexF64, 3, 4), nan_filled(ComplexF64, 4, 3)
    C0 = ComplexF64[1+1im 2 3; 4 5+2im 6; 7 8 9-1im]
    C = IB.gemmt!('U', 'N', 'N', 0.0, A, B, 2.0, copy(C0))
    @test C == ComplexF64[2+2im 4 6; 4 10+4im 12; 7 8 18-2im]
    C = IB.gemmt!('L', 'N', 'N', 1.0, zeros(3, 0), zeros(0, 3), 0.0, nan_filled(Float64, 3, 3))
    @test all(iszero(C[i, j]) for j in 1:3 for i in j:3) && all(isnan, (C[1, 2], C[1, 3], C[2, 3]))
    @test size(IB.gemmt!('U', 'T', 'N', 1.0, zeros(0, 0), zeros(0, 0), 0.0, zeros(0, 0))) == (0, 0)
    # Mixed element types take the reference kernel in the promoted type,
    # with the bits of gemm!; integers and a widened algorithm as well.
    A32, B64 = test_randn(rng, Float32, 5, 4), test_randn(rng, Float64, 4, 5)
    C0 = test_randn(rng, Float64, 5, 5)
    G = IB.gemm!('N', 'N', 0.5, A32, B64, 2.0, copy(C0))
    C = IB.gemmt!('L', 'N', 'N', 0.5, A32, B64, 2.0, copy(C0))
    @test all(bits_equal(C[i, j], i >= j ? G[i, j] : C0[i, j]) for j in 1:5, i in 1:5)
    @test IB.gemmt!('U', 'N', 'T', 1, [1 2; 3 4], [1 0; 1 1], 0, zeros(Int, 2, 2)) ==
          [1 3; 0 7]
    W = IB.Widened{Float32}(IB.Reference())
    H = Float16.(test_randn(rng, Float64, 6, 3))
    Ch = zeros(Float16, 6, 6)
    Gh = IB.gemm!('N', 'T', 1, H, H, 0, zeros(Float16, 6, 6), W)
    IB.gemmt!('U', 'N', 'T', 1, H, H, 0, Ch, W)
    @test all(bits_equal(Ch[i, j], i <= j ? Gh[i, j] : zero(Float16)) for j in 1:6, i in 1:6)
    @test IB.storage_roundings(IB.gemmt!, W, 6, 3) == 1
    # Tuned() gives the bits of the default call.
    A, B = test_randn(rng, Float64, 40, 30), test_randn(rng, Float64, 30, 40)
    C0 = test_randn(rng, Float64, 40, 40)
    @test bits_equal(IB.gemmt!('L', 'N', 'N', 0.5, A, B, 2.0, copy(C0), IB.Tuned()),
                     IB.gemmt!('L', 'N', 'N', 0.5, A, B, 2.0, copy(C0)))
    @test IB.gemmt_workspace_size(Float64, 40, 30, IB.Tuned()) ==
          IB.gemmt_workspace_size(Float64, 40, 30, IB.tuned_profile(Float64).bysize)
    # Errors, before any write.
    A, B, C = test_randn(rng, Float64, 3, 4), test_randn(rng, Float64, 4, 3), fill(2.0, 3, 3)
    @test_throws DimensionMismatch IB.gemmt!('U', 'N', 'N', 1.0, A, B, 0.0, zeros(3, 4))
    @test_throws DimensionMismatch IB.gemmt!('U', 'T', 'N', 1.0, A, B, 0.0, C)
    @test_throws DimensionMismatch IB.gemmt!('U', 'N', 'T', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemmt!('X', 'N', 'N', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemmt!('U', 'X', 'N', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemmt!('U', 'N', 'X', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemmt!('U', 'N', 'N', 1.0im, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemmt!('U', 'N', 'N', 1.0, A, B, 0.0, C, IB.Vectorized{8,2}())
    packed = IB.Packed{8,1,6,1}(16, 10, 12)
    @test_throws ArgumentError IB.gemmt!('U', 'N', 'N', 1.0, A, B, 0.0, C, packed)
    bytes = IB.gemmt_workspace_size(Float64, 3, 4, packed)
    @test bytes == IB.syrk_workspace_size(Float64, 3, 4, packed) > 0
    @test_throws ArgumentError IB.gemmt!('L', 'N', 'N', 1.0, A, B, 0.0, C,
                                         zeros(UInt8, bytes - 1), packed)
    @test C == fill(2.0, 3, 3)
    @test_throws ArgumentError IB.gemmt_workspace_size(Float64, -1, 3)
    @test IB.gemmt_workspace_size(Float64, 100, 100) == IB.syrk_workspace_size(Float64, 100, 100)
end

@testitem "gemmt!: allocation and depth" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M = Matrix{T}
        R = real(T)
        # Real scalars of a complex type are a signature of their own.
        T <: Complex &&
            @test isempty(allocations(IB.gemmt!, Char, Char, Char, R, M, M, R, M,
                                      typeof(IB.default_algorithm(IB.gemmt!, T))))
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, T, M, M, T, M,
                                  typeof(IB.default_algorithm(IB.gemmt!, T))))
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, R, M, M, R, Ms,
                                  typeof(IB.default_algorithm(IB.gemmt!, T))))
        Ws = Vector{UInt8}
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, T, M, M, T, M, Ws))
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, R, M, M, R, M, Ws,
                                  IB.Packed{8,1,6,1}))
    end
    # The depth and the weight of gemm! with inner dimension k.
    alg = IB.default_algorithm(IB.gemmt!, zeros(0, 0), zeros(0, 0), zeros(0, 0))
    @test IB.rounding_depth(IB.gemmt!, alg, Float64, 5, 300) ==
          IB.rounding_depth(IB.gemm!, alg.packed, Float64, 5, 5, 300)
    @test IB.underflow_weight(IB.gemmt!, IB.Reference(), Float64, 0.5, 5, 7) ==
          IB.underflow_weight(IB.gemm!, IB.Reference(), Float64, 0.5, 5, 5, 7)
end
