# Tests of `syrk!` and `herk!`: the bits of `gemm!` with `B = A` on the
# triangle for every algorithm, with and without a workspace, the other
# triangle untouched and the real diagonal of `herk!`; accuracy in higher precision and against
# LinearAlgebra.BLAS for every triangle and flag, sizes up to three tiles and
# more, and `β == 0` with a NaN-filled output; layouts; quick paths and errors;
# allocation and the depth functions.

@testsetup module RankKCases
using InnerBLAS
const IB = InnerBLAS
export rank_k!, second_char, rank_k_scalars, rank_k_algorithms
# The kernel, and the flag of the second factor as an operand of gemm!.
rank_k!(herm::Bool, args...) = herm ? IB.herk!(args...) : IB.syrk!(args...)
second_char(herm::Bool, trans::Char) = trans == 'N' ? (herm ? 'C' : 'T') : 'N'
# Pairs (α, β) with β in {0, 1, other}; complex scalars for a complex syrk!.
function rank_k_scalars(::Type{T}, herm::Bool) where {T}
    R = real(T)
    pairs = Any[(R(0.7), zero(R)), (R(-1.3), one(R)), (R(0.4), R(-2.1))]
    T <: Complex && !herm && push!(pairs, (T(0.3 - 1.1im), zero(T)), (R(0.8), T(-0.5 + 0.9im)))
    return pairs
end
# Small blocks and thresholds, so that small sizes take every driver and the
# packed tiles across the diagonal meet partial micro-panels.
rank_k_algorithms(::Type{T}) where {T} =
    (IB.Reference(), IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(12, 9, 10),
     IB.BySize(IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(12, 9, 10),
               IB.PackThreshold(6, 3, 3, 100), IB.PackThreshold(4, 2, 2, 0),
               IB.PackThreshold(6, 4, 1, 0)),
     IB.default_algorithm(IB.syrk!, zeros(T, 0, 0), zeros(T, 0, 0)),
     IB.gemm_profile(T, :neon).bysize)
end

@testitem "syrk!, herk!: the bits of gemm! on the triangle" tags = [:products] setup = [TestUtils, RankKCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    function check_algorithm(::Type{T}, alg::Alg) where {T,Alg}
        rng = StableRNG(140)
        tile = alg isa IB.BySize ? alg.unpacked : alg
        W, R, NR = tile isa IB.Reference ? (1, 1, 1) : typeof(tile).parameters[1:3]
        packed = alg isa IB.BySize ? alg.packed : alg isa IB.Packed ? alg : nothing
        kc = packed === nothing ? 256 : packed.kc
        # Sweep through three full row and column tiles, and through two
        # complete reduction blocks plus a remainder.
        shapes = unique(vcat([(n, 5) for n in 0:(3 * max(W * R, NR, 8) + 1)],
                             [(9, k) for k in 0:4],
                             [(37, 300), (70, 513), (37, kc + 1), (70, 2kc + 1)]))
        for herm in (false, true)
            letters = T <: Real ? ('N', 'T', 'C') : herm ? ('N', 'C') : ('N', 'T')
            for (n, k) in shapes, uplo in ('U', 'L'), trans in letters
                α, β = rand(rng, rank_k_scalars(T, herm))
                A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                C0 = test_randn(rng, T, n, n)
                iszero(β) && (C0 .= T(NaN))
                # The workspace holds garbage where the packed micro-panels end.
                ws = fill(0xff, IB.syrk_workspace_size(T, n, k, alg))
                C = rank_k!(herm, uplo, trans, α, A, β, copy(C0), ws, alg)
                G = IB.gemm!(trans, second_char(herm, trans), α, A, A, β, copy(C0),
                             zeros(UInt8, IB.gemm_workspace_size(T, n, n, k, alg)), alg)
                # Without a workspace, the same bits.
                alg isa IB.Packed ||
                    @test bits_equal(rank_k!(herm, uplo, trans, α, A, β, copy(C0), alg), C)
                inside(i, j) = uplo == 'U' ? i <= j : i >= j
                diagonal(i, j) = herm && T <: Complex && i == j
                @test all(bits_equal(C[i, j], G[i, j]) for j in 1:n, i in 1:n
                          if inside(i, j) && !diagonal(i, j))
                # The real diagonal of herk!: the real part of gemm!'s, imaginary +0.
                @test all(bits_equal(C[i, i], complex(real(G[i, i]), zero(real(T))))
                          for i in 1:n if diagonal(i, i))
                # The other triangle is neither read nor written.
                @test all(bits_equal(C[i, j], C0[i, j]) for j in 1:n, i in 1:n if !inside(i, j))
            end
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        algorithms = Any[rank_k_algorithms(T)...]
        # Packed directly selects the default packing driver at every size,
        # including Float64 NoTrans below the BySize threshold.
        default = IB.default_algorithm(IB.syrk!, zeros(T, 0, 0), zeros(T, 0, 0))
        push!(algorithms, default.packed)
        for alg in unique(algorithms)
            Base.invokelatest(check_algorithm, T, alg)
        end
    end
end

@testitem "syrk!, herk!: accuracy" tags = [:products] setup = [TestUtils, RankKCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(141)
    worst = WorstRatios()
    # Both public kernels use the symmetric update on real arrays. The bits
    # item checks both entry points against the same product.
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        herm in (T <: Complex ? (false, true) : (false,)), alg in rank_k_algorithms(T)

        letters = herm ? ('N', 'C') : ('N', 'T')
        for (n, k) in vcat([(0, 3), (1, 1), (7, 5), (16, 9), (25, 40)],
                           collect(zip(random_sizes(rng, 2, 1, 60),
                                       random_sizes(rng, 2, 1, 300)))),
            uplo in ('U', 'L'), trans in letters

            α, β = rand(rng, rank_k_scalars(T, herm))
            A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            herm && foreach(i -> (C0[i, i] = real(C0[i, i])), 1:n)
            Cin = iszero(β) ? fill(T(NaN), n, n) : copy(C0)
            ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
            C = rank_k!(herm, uplo, trans, α, A, β, Cin, ws, alg)
            Ar = to_reference(A)
            opA = trans == 'N' ? Ar : (herm ? adjoint(Ar) : transpose(Ar))
            P = herm ? opA * adjoint(opA) : opA * transpose(opA)
            exact = to_reference(α) .* P .+ (iszero(β) ? 0 : to_reference(β) .* to_reference(C0))
            absA = abs.(opA)
            S = abs(to_reference(α)) .* (absA * transpose(absA))
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(C0)))
            D = IB.rounding_depth(herm ? IB.herk! : IB.syrk!, alg, T, n, k)
            μ = IB.underflow_weight(herm ? IB.herk! : IB.syrk!, alg, T, α, n, k)
            if T <: Real
                @test IB.rounding_depth(IB.herk!, alg, T, n, k) == D
                @test IB.underflow_weight(IB.herk!, alg, T, α, n, k) == μ
            end
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            rows(j) = uplo == 'U' ? (1:j) : (j:n)
            for j in 1:n, i in rows(j)
                @test record!(worst, (T, herm, trans, alg),
                              error_ratio(C[i, j], exact[i, j], bound[i, j])) <= 1
            end
            if n > 0 && k > 0
                L = iszero(β) ? zeros(T, n, n) : copy(C0)
                herm ? BLAS.herk!(uplo, trans, real(T)(α), A, real(T)(β), L) :
                BLAS.syrk!(uplo, trans, T(α), A, T(β), L)
                lb = library_bound(S, D, k, T)
                for j in 1:n, i in rows(j)
                    @test record!(worst, (T, herm, trans, alg, :BLAS),
                                  error_ratio(C[i, j], to_reference(L[i, j]), lb[i, j])) <= 1
                end
            end
        end
    end
    report(worst, "syrk!, herk!")
end

@testitem "syrk!, herk!: layouts, quick paths and errors" tags = [:products] setup = [TestUtils, RankKCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(142)
    # Every layout of A and C gives the bits of the unit-stride call.
    for T in (Float64, ComplexF32), herm in (false, true), trans in ('N', herm ? 'C' : 'T'),
        uplo in ('U', 'L')

        n, k = 11, 6
        α, β = rand(rng, rank_k_scalars(T, herm))
        A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
        C0 = test_randn(rng, T, n, n)
        C = rank_k!(herm, uplo, trans, α, A, β, copy(C0))
        As = matrix_variants(A)
        packed = IB.Packed{4,2,5,2}(12, 9, 10)
        ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, packed))
        Cp = rank_k!(herm, uplo, trans, α, A, β, copy(C0), ws, packed)
        for (i, (_, Cv)) in enumerate(matrix_variants(C0))
            Av = As[mod1(i + 1, length(As))][2]
            Cw = copy(Cv)
            rank_k!(herm, uplo, trans, α, Av, β, Cv)
            @test bits_equal(collect(Cv), C)
            rank_k!(herm, uplo, trans, α, Av, β, Cw, ws, packed)
            @test bits_equal(collect(Cw), Cp)
        end
    end
    # α == 0 or k == 0: the triangle times β, and a real diagonal for herk!;
    # A is not read.
    A = nan_filled(ComplexF64, 3, 4)
    C0 = ComplexF64[1+1im 2 3; 4 5+2im 6; 7 8 9-1im]
    C = IB.herk!('U', 'N', 0.0, A, 2.0, copy(C0))
    @test C == ComplexF64[2 4 6; 4 10 12; 7 8 18]
    C = IB.syrk!('L', 'N', 1.0, zeros(ComplexF64, 3, 0), 0.0, nan_filled(ComplexF64, 3, 3))
    @test all(iszero(C[i, j]) for j in 1:3 for i in j:3) && all(isnan, (C[1, 2], C[1, 3], C[2, 3]))
    C = IB.herk!('L', 'N', 0.0, A, 1.0, copy(C0))
    @test real.(C) == real.(C0) && all(iszero(imag(C[i, i])) for i in 1:3) &&
          C[1, 2] == C0[1, 2]
    @test size(IB.syrk!('U', 'T', 1.0, zeros(0, 0), 0.0, zeros(0, 0))) == (0, 0)
    # Errors.
    A, C = test_randn(rng, Float64, 3, 4), zeros(3, 3)
    @test_throws DimensionMismatch IB.syrk!('U', 'N', 1.0, A, 0.0, zeros(3, 4))
    @test_throws DimensionMismatch IB.syrk!('U', 'T', 1.0, A, 0.0, C)
    @test_throws ArgumentError IB.syrk!('X', 'N', 1.0, A, 0.0, C)
    @test_throws ArgumentError IB.syrk!('U', 'X', 1.0, A, 0.0, C)
    # The message names the flag that the kernel accepts.
    Ac, Cc = test_randn(rng, ComplexF64, 3, 4), zeros(ComplexF64, 3, 3)
    @test_throws ArgumentError("syrk!: the transpose flag 'C' is not defined for a complex " *
                               "type; use 'N' or 'T'") IB.syrk!('U', 'C', 1.0, Ac, 0.0, Cc)
    @test_throws ArgumentError("herk!: the transpose flag 'T' is not defined for a complex " *
                               "type; use 'N' or 'C'") IB.herk!('U', 'T', 1.0, Ac, 0.0, Cc)
    @test_throws ArgumentError IB.herk!('U', 'N', 1.0im, test_randn(rng, ComplexF64, 3, 4), 0.0,
                                        zeros(ComplexF64, 3, 3))
    @test_throws ArgumentError IB.herk!('U', 'N', 1.0, test_randn(rng, ComplexF64, 3, 4), 1.0im,
                                        zeros(ComplexF64, 3, 3))
    @test_throws ArgumentError IB.syrk!('U', 'N', 1.0, test_randn(rng, ComplexF64, 3, 4), 0.0, C)
    @test_throws ArgumentError IB.syrk!('U', 'N', 1.0, A, 0.0, C, IB.Vectorized{8,2}())
    # Packed requires a workspace; a short one raises an error before C is
    # written.
    packed = IB.Packed{8,1,6,1}(16, 10, 12)
    @test_throws ArgumentError IB.syrk!('U', 'N', 1.0, A, 0.0, C, packed)
    bytes = IB.syrk_workspace_size(Float64, 3, 4, packed)
    @test bytes == IB.gemm_workspace_size(Float64, 3, 3, 4, packed) > 0
    Cw = fill(2.0, 3, 3)
    @test_throws ArgumentError IB.herk!('L', 'T', 1.0, test_randn(rng, Float64, 4, 3), 0.0, Cw,
                                        zeros(UInt8, bytes - 1), packed)
    @test Cw == fill(2.0, 3, 3)
    @test IB.syrk_workspace_size(Float64, 100, 100) ==
          IB.gemm_workspace_size(Float64, 100, 100, 100, IB.Fast())
    # BySize packs by its thresholds of syrk!, whatever those of gemm!: here
    # never with op(A) = A and from n = 4 with op(A) transposed. Without them,
    # they are those of the forms of gemm!.
    t, w = IB.PackThreshold, IB.TrsmThreshold(IB.TRSM_PACK_THRESHOLD)
    one_ = t(1, 1, 1, 0)
    alg = IB.BySize(IB.Unpacked{8,1,6,1}(), packed, one_, one_, one_, w, w,
                    t(typemax(Int), 0, 0, 0), t(4, 0, 0, 0))
    N, Tr = IB.NoTrans(), IB.Trans()
    @test !IB.rank_k_packs(alg, N, 100, 100) && IB.rank_k_packs(alg, Tr, 4, 1)
    @test !IB.rank_k_packs(alg, Tr, 3, 100)
    @test IB.syrk_workspace_size(Float64, 3, 100, alg) == 0
    @test IB.syrk_workspace_size(Float64, 4, 100, alg) ==
          IB.gemm_workspace_size(Float64, 4, 4, 100, packed) > 0
    g = IB.BySize(IB.Unpacked{8,1,6,1}(), packed, t(6, 3, 3, 100), t(4, 2, 2, 0), one_)
    @test (g.rank_k, g.rank_k_transposed, g.rank_k_small) == (g.a_columns, g.a_rows, g.a_rows)
    @test alg.rank_k_small === alg.rank_k_transposed
    # The drivers of syrk!, herk! and gemmt! take `rank_k_small` for op(A)
    # transposed and op(B) = B below `rank_k_small_rows`, `rank_k_transposed`
    # from it and with both flags transposed; the workspace query covers all
    # three thresholds.
    small = IB.BySize(IB.Unpacked{8,1,6,1}(), packed, one_, one_, one_, w, w,
                      t(typemax(Int), 0, 0, 0), t(4, 0, 0, 0), t(30, 0, 0, 0))
    cut = IB.rank_k_small_rows(Float64)
    @test IB.rank_k_packs(small, Tr, 4, 1) &&
          !IB.rank_k_driver_packs(small, Float64, Tr, N, 4, 1)
    @test IB.rank_k_driver_packs(small, Float64, Tr, N, 30, 1)
    @test IB.rank_k_driver_packs(small, Float64, Tr, N, cut, 1)
    @test IB.rank_k_driver_packs(small, Float64, Tr, Tr, 4, 1)
    @test IB.rank_k_driver_packs(small, Float64, IB.ConjTrans(), IB.ConjTrans(), 4, 1)
    @test !IB.rank_k_driver_packs(small, Float64, N, Tr, cut, 1)
    @test IB.rank_k_driver_packs(small, BigFloat, Tr, N, 4, 1)
    @test IB.syrk_workspace_size(Float64, 4, 100, small) > 0
    loose = IB.BySize(IB.Unpacked{8,1,6,1}(), packed; a_columns=one_, a_rows=one_,
                      both=one_, rank_k=t(typemax(Int), 0, 0, 0),
                      rank_k_transposed=t(typemax(Int), 0, 0, 0), rank_k_small=t(2, 0, 0, 0))
    @test IB.syrk_workspace_size(Float64, 2, 100, loose) > 0
    @test IB.syrk_workspace_size(Float64, 1, 100, loose) == 0
    # Only the small transposed driver can pack with these thresholds.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        limit = IB.rank_k_small_rows(T)
        for query in (IB.syrk_workspace_size, IB.gemmt_workspace_size)
            @test query(T, limit - 1, 5, loose) > 0
            @test query(T, limit, 5, loose) == 0
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.syrk!, zeros(T, 0, 0), zeros(T, 0, 0))
        e = IB.type_entry(IB.GEMM_THRESHOLDS.default, T)
        @test (d.rank_k, d.rank_k_transposed, d.rank_k_small) ==
              (e.rank_k, e.rank_k_transposed, e.rank_k_small)
        # Around the default cut of the small triangles, with a workspace:
        # the bits of gemm! on the triangle by either driver.
        for n in (e.rank_k_small.rows - 1, e.rank_k_small.rows), k in (16, 300)
            trans = T <: Complex ? 'C' : 'T'
            A = test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            G = IB.gemm!(trans, 'N', 0.5, A, A, 0.0, copy(C0), d)
            ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, d))
            C = T <: Complex ? IB.herk!('L', 'C', 0.5, A, 0.0, copy(C0), ws, d) :
                IB.syrk!('L', 'T', 0.5, A, 0.0, copy(C0), ws, d)
            @test all(bits_equal(C[i, j], i == j && T <: Complex ? complex(real(G[i, j])) :
                                          G[i, j]) for j in 1:n for i in j:n)
            # gemmt! with both flags transposed, by rank_k_transposed.
            B = test_randn(rng, T, n, k)
            G = IB.gemm!(trans, trans, 0.5, A, B, 0.0, copy(C0), d)
            ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, d))
            C = IB.gemmt!('U', trans, trans, 0.5, A, B, 0.0, copy(C0), ws, d)
            @test all(bits_equal(C[i, j], G[i, j]) for j in 1:n for i in 1:j)
        end
    end
    @test_throws ArgumentError IB.syrk_workspace_size(Float64, -1, 3)
    # For a real type, 'C' is 'T', and herk! is syrk!.
    A = test_randn(rng, Float64, 5, 3)
    Ct = IB.syrk!('L', 'T', 0.5, A, 0.0, zeros(3, 3))
    @test bits_equal(IB.syrk!('L', 'C', 0.5, A, 0.0, zeros(3, 3)), Ct)
    @test bits_equal(IB.herk!('L', 'T', 0.5, A, 0.0, zeros(3, 3)), Ct)
    # Integer data takes the reference kernel.
    @test IB.syrk!('U', 'N', 1, [1 2; 3 4], 0, zeros(Int, 2, 2)) == [5 11; 0 25]
end

@testitem "syrk!, herk!: allocation and depth" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M = Matrix{T}
        R = real(T)
        # Real scalars of a complex type are a signature of their own.
        T <: Complex &&
            @test isempty(allocations(IB.syrk!, Char, Char, R, M, R, M,
                                      typeof(IB.default_algorithm(IB.syrk!, T))))
        @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, M,
                                  typeof(IB.default_algorithm(IB.syrk!, T))))
        @test isempty(allocations(IB.herk!, Char, Char, R, M, R, M,
                                  typeof(IB.default_algorithm(IB.herk!, T))))
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        @test isempty(allocations(IB.syrk!, Char, Char, R, M, R, Ms,
                                  typeof(IB.default_algorithm(IB.syrk!, T))))
        Ws = Vector{UInt8}
        @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, M, Ws))
        @test isempty(allocations(IB.herk!, Char, Char, R, M, R, M, Ws))
        @test isempty(allocations(IB.syrk!, Char, Char, R, M, R, M, Ws,
                                  IB.Packed{8,1,6,1}))
    end
    # The depth of gemm! with inner dimension k and the same algorithm.
    alg = IB.default_algorithm(IB.syrk!, zeros(0, 0), zeros(0, 0))
    @test IB.rounding_depth(IB.syrk!, alg, Float64, 5, 300) ==
          IB.rounding_depth(IB.gemm!, alg.packed, Float64, 5, 5, 300)
    @test IB.rounding_depth(IB.herk!, IB.Reference(), ComplexF64, 5, 7) == 16
    @test IB.underflow_weight(IB.syrk!, IB.Reference(), Float64, 0.5, 5, 7) ==
          IB.underflow_weight(IB.gemm!, IB.Reference(), Float64, 0.5, 5, 5, 7)
end

@testitem "syrk!, herk!: every tuning candidate tile and row block" tags = [:sweep, :products] setup = [
    TestUtils, RankKCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()

    function blocked_rank_k_reference(herm, uplo, trans, alpha, A, beta, C, kc)
        k = size(A, trans == 'N' ? 2 : 1)
        k == 0 && return rank_k!(herm, uplo, trans, alpha, A, beta, C, IB.Reference())
        for first in 1:kc:k
            last = min(first + kc - 1, k)
            block = trans == 'N' ? A[:, first:last] : A[first:last, :]
            rank_k!(herm, uplo, trans, alpha, block, first == 1 ? beta : one(real(beta)),
                    C, IB.Reference())
        end
        return C
    end

    function check_algorithm(::Type{T}, alg::Alg) where {T,Alg}
        rng = StableRNG(158)
        W, R, NR, KU = typeof(alg).parameters[1:4]
        packed = alg isa IB.Packed
        KB = packed ? W : typeof(alg).parameters[5]
        edge = max(W * R, NR)
        shapes = vcat([(n, 2KB + 1) for n in 0:(3edge + 1)],
                      [(edge + 1, k) for k in 0:(3max(KU, KB) + 1)])
        # Cross reduction blocks and the packed row-panel boundary separately.
        packed && append!(shapes, [(edge + 1, alg.kc + 1),
                                   (edge + 1, 2alg.kc + 1), (alg.mc + 1, 5)])
        shapes = unique(shapes)
        bytes = maximum(IB.syrk_workspace_size(T, n, k, alg) for (n, k) in shapes)
        ws = fill(0xff, bytes)
        for herm in (false, true)
            letters = T <: Real ? ('N', 'T', 'C') : herm ? ('N', 'C') : ('N', 'T')
            S = herm ? real(T) : T
            alpha = S <: Complex ? S(0.5 + 0.25im) : S(0.75)
            for (n, k) in shapes, uplo in ('L', 'U'), trans in letters,
                beta in (zero(S), S <: Complex ? S(-0.5 + 0.25im) : S(-0.5))
                A = test_randn(rng, T, (trans == 'N' ? (n, k) : (k, n))...)
                C0 = iszero(beta) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
                expected = packed ? blocked_rank_k_reference(herm, uplo, trans, alpha,
                                                               A, beta, copy(C0), alg.kc) :
                           rank_k!(herm, uplo, trans, alpha, A, beta, copy(C0), IB.Reference())
                actual = packed ? rank_k!(herm, uplo, trans, alpha, A, beta, copy(C0), ws, alg) :
                         rank_k!(herm, uplo, trans, alpha, A, beta, copy(C0), alg)
                # Whole-matrix equality also checks the untouched triangle and
                # the positive-zero imaginary diagonal required by HERK.
                @test bits_equal(actual, expected)
            end
        end
    end

    for T in (Float32, Float64, ComplexF32, ComplexF64)
        tiles = unique([tile for file in values(IB.GEMM_TILES)
                        for tile in (T <: Complex ? file.complex : file.real)])
        algorithms = Any[]
        for tile in tiles
            unpacked, packed = Base.invokelatest(IB.profile_algorithms, T, tile)
            push!(algorithms, unpacked, packed)
            for file in keys(IB.GEMM_ROW_BLOCK_BYTES)
                row_bytes = IB.row_block_bytes(T, file)
                push!(algorithms, first(Base.invokelatest(IB.profile_algorithms, T, tile, row_bytes)))
            end
        end
        for alg in unique(algorithms)
            @info "Rank-k candidate sweep" type=T algorithm=alg
            Base.invokelatest(check_algorithm, T, alg)
        end
    end
end

@testitem "syrk!, herk!: reduction blocks and crossing tiles" tags = [:products] setup = [TestUtils, RankKCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(941)
    packed = IB.Packed{4,2,5,2}(11, 9, 13)
    threshold = IB.PackThreshold(0, 0, 0, 0)
    bysize = IB.BySize(IB.Unpacked{4,2,5,2}(), packed, threshold, threshold, threshold)
    for T in (Float32, Float64, ComplexF32, ComplexF64), herm in (false, true),
        uplo in ('L', 'U'), trans in ('N', herm && T <: Complex ? 'C' : 'T'),
        n in (0, 1, 7, 17, 33), k in (0, 1, 8, 9, 10, 18, 19), stepped in (false, true)
        dims = trans == 'N' ? (n, k) : (k, n)
        storage = test_randn(rng, T, (stepped ? (2dims[1], 2dims[2]) : dims)...)
        A = stepped ? view(storage, 1:2:2dims[1], 1:2:2dims[2]) : storage
        C0 = test_randn(rng, T, n, n)
        alpha = T <: Complex && !herm ? T(0.7, -0.2) : real(T)(0.7)
        beta = isodd(k) ? zero(real(T)) : T <: Complex && !herm ? T(-0.3, 0.2) : real(T)(-0.3)
        iszero(beta) && fill!(C0, T(NaN))
        expected = copy(C0)
        if k == 0
            rank_k!(herm, uplo, trans, alpha, A, beta, expected, IB.Reference())
        else
            # Independent block oracle: do not use the driver's schedule helper.
            for start in 1:9:k
                stop = min(start + 8, k)
                block = trans == 'N' ? view(A, :, start:stop) : view(A, start:stop, :)
                rank_k!(herm, uplo, trans, alpha, block, start == 1 ? beta : one(real(T)),
                        expected, IB.Reference())
            end
        end
        for (alg, workspace) in ((packed, true), (bysize, true), (bysize, false))
            owner = fill(T(NaN), stepped ? (2n, 2n) : (n, n))
            C = stepped ? view(owner, 1:2:2n, 1:2:2n) : owner
            copyto!(C, C0)
            if workspace
                ws = fill(0xa5, IB.syrk_workspace_size(T, n, k, alg))
                rank_k!(herm, uplo, trans, alpha, A, beta, C, ws, alg)
            else
                rank_k!(herm, uplo, trans, alpha, A, beta, C, alg)
            end
            @test bits_equal(C, expected)
        end
    end
    blocks = IB.ProductBlocks(typemax(Int), 9, 0.25, 1.0)
    @test iterate(blocks, typemax(Int) - 2) == ((typemax(Int) - 1, 2, 1.0), typemax(Int))
    @test iterate(blocks, typemax(Int)) === nothing
end

@testitem "syrk!, herk!: strided operands pack with a workspace of the packed blocks" tags = [:products] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2611)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (n, k) in ((1, 1), (7, 5), (17, 33)),
        trans in ('N', T <: Complex ? 'C' : 'T'), uplo in ('U', 'L')
        f = T <: Complex ? IB.herk! : IB.syrk!
        P = test_randn(rng, T, 2 * max(n, k), 2 * max(n, k))
        A = trans == 'N' ? view(P, 1:2:(2n), 1:2:(2k)) : view(P, 1:2:(2k), 1:2:(2n))
        C = test_randn(rng, T, n, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, k, IB.default_gemm(T).packed))
        α, β = real(T)(0.5), real(T)(-1.5)
        expected = f(uplo, trans, α, A, β, copy(C))
        @test bits_equal(f(uplo, trans, α, A, β, copy(C), ws), expected)
        @test bits_equal(f(uplo, trans, α, copy(A), β, copy(C), ws), expected)
    end
end

@testitem "syrk!, herk!, gemmt!: transposed op(A) by the tiles of one vector" tags = [:products] setup = [
    TestUtils, RankKCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    # op(A) transposed reads A as a row panel: below `rank_k_small_rows` and
    # for few rows with enough steps the triangle takes the tiles of one
    # vector (`rank_k_small!`), otherwise the tiles of one column or the
    # general traversal; every route gives the bits of `gemm!`.
    rng = StableRNG(5051)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        cut = IB.rank_k_small_rows(T)
        orders = vcat(collect(1:12), [cut - 1, cut, cut + 1])
        algs = (IB.default_gemm(T), IB.gemm_profile(T, :avx512).bysize)
        for alg in algs, n in orders, k in (16, 40, 130), herm in (false, true),
            uplo in ('U', 'L')

            # The steps of the cut orders, enough for both small_tiles rules.
            n > 12 && k != 40 && continue
            trans = herm && T <: Complex ? 'C' : 'T'
            A = test_randn(rng, T, k, n)
            α, β = rand(rng, rank_k_scalars(T, herm))
            C0 = test_randn(rng, T, n, n)
            iszero(β) && fill!(C0, T(NaN))
            G = IB.gemm!(trans, 'N', α, A, A, β, copy(C0), alg)
            inside(i, j) = uplo == 'U' ? i <= j : i >= j
            diagonal(i, j) = herm && T <: Complex && i == j
            ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
            for C in (rank_k!(herm, uplo, trans, α, A, β, copy(C0), alg),
                      rank_k!(herm, uplo, trans, α, A, β, copy(C0), ws, alg))
                @test all(bits_equal(C[i, j], G[i, j]) for j in 1:n, i in 1:n
                          if inside(i, j) && !diagonal(i, j))
                @test all(bits_equal(C[i, i], complex(real(G[i, i]), zero(real(T))))
                          for i in 1:n if diagonal(i, i))
                @test all(bits_equal(C[i, j], C0[i, j]) for j in 1:n, i in 1:n
                          if !inside(i, j))
            end
            # gemmt! with a second operand by columns reads A by rows the same way.
            herm && continue
            B = test_randn(rng, T, k, n)
            E = IB.gemm!(trans, 'N', α, A, B, β, copy(C0), alg)
            C = IB.gemmt!(uplo, trans, 'N', α, A, B, β, copy(C0), alg)
            @test all(bits_equal(C[i, j], inside(i, j) ? E[i, j] : C0[i, j])
                      for j in 1:n, i in 1:n)
        end
    end
end

@testitem "syrk!, herk!: columns a multiple of 1024 bytes apart pack with a workspace" tags = [:products] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5052)
    for T in (Float32, Float64, ComplexF32, ComplexF64), herm in (false, true),
        uplo in ('U', 'L'), (n, k) in ((15, 40), (16, 32), (24, 31), (24, 64), (48, 33))

        f = herm ? IB.herk! : IB.syrk!
        lda = IB.RANK_K_CONFLICT_BYTES ÷ sizeof(T)
        rows = IB.rank_k_conflict_rows(T)
        @test IB.packs_conflicting(IB.default_gemm(T), zeros(UInt8, 1 << 20), IB.NoTrans(),
                                   view(zeros(T, lda, k), 1:n, :), n, k) ==
              (n >= rows && k >= 32)
        P = test_randn(rng, T, lda, k)
        A = view(P, 2:(n + 1), :)
        C0 = test_randn(rng, T, n, n)
        α, β = real(T)(0.6), real(T)(-0.5)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, k, IB.default_gemm(T).packed))
        expected = f(uplo, 'N', α, A, β, copy(C0))
        @test bits_equal(f(uplo, 'N', α, A, β, copy(C0), ws), expected)
        @test bits_equal(f(uplo, 'N', α, copy(A), β, copy(C0), ws), expected)
        G = IB.gemm!('N', herm ? 'C' : 'T', α, A, A, β, copy(C0))
        inside(i, j) = uplo == 'U' ? i <= j : i >= j
        @test all(bits_equal(expected[i, j], G[i, j]) for j in 1:n, i in 1:n
                  if inside(i, j) && !(herm && T <: Complex && i == j))
    end
end
