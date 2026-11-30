# Tests of `syr2k!` and `her2k!`: the bits of the two calls of `gemmt!` on the
# triangle for every algorithm, with and without a workspace, the other
# triangle untouched and the real diagonal of `her2k!`; accuracy in higher
# precision and against LinearAlgebra.BLAS; `β == 0` with a NaN-filled
# output; layouts, quick paths and errors; allocation and the depth functions.

@testsetup module Rank2kCases
using InnerBLAS
const IB = InnerBLAS
export rank_2k!, composed_rank_2k!
rank_2k!(herm::Bool, args...) = herm ? IB.her2k!(args...) : IB.syr2k!(args...)
# The stated composition: two calls of gemmt! and the real diagonal of her2k!.
function composed_rank_2k!(herm, uplo, trans, α, A, B, β, C, ws, alg)
    T = eltype(C)
    h = herm && T <: Complex
    ta = trans == 'N' ? 'N' : trans
    tb = trans == 'N' ? (h ? 'C' : 'T') : 'N'
    k = trans == 'N' ? size(A, 2) : size(A, 1)
    IB.gemmt!(uplo, ta, tb, α, A, B, β, C, ws, alg)
    k == 0 || iszero(α) || IB.gemmt!(uplo, ta, tb, h ? conj(α) : α, B, A, 1, C, ws, alg)
    h && foreach(i -> (C[i, i] = complex(real(C[i, i]), zero(real(T)))), 1:size(C, 1))
    return C
end
end

@testitem "syr2k!, her2k!: the bits of two calls of gemmt!" tags = [:other] setup = [TestUtils, RankKCases,
                                                                     Rank2kCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    function check_algorithm(::Type{T}, alg::Alg) where {T,Alg}
        rng = StableRNG(160)
        tile = alg isa IB.BySize ? alg.unpacked : alg
        W, R, NR = tile isa IB.Reference ? (1, 1, 1) : typeof(tile).parameters[1:3]
        packed = alg isa IB.BySize ? alg.packed : alg isa IB.Packed ? alg : nothing
        kc = packed === nothing ? 256 : packed.kc
        shapes = unique(vcat([(n, 5) for n in 0:(3 * max(W * R, NR, 8) + 1)],
                             [(9, k) for k in 0:2], [(37, kc + 1)]))
        for herm in (false, true)
            letters = T <: Real ? ('N', 'T', 'C') : herm ? ('N', 'C') : ('N', 'T')
            for (n, k) in shapes, uplo in ('U', 'L'), trans in letters
                α, β = rand(rng, rank_k_scalars(T, herm))
                herm && T <: Complex && (α = T(α) * T(1, -0.5))
                A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                B = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                C0 = test_randn(rng, T, n, n)
                iszero(β) && (C0 .= T(NaN))
                ws = fill(0xff, IB.gemmt_workspace_size(T, n, k, alg))
                C = rank_2k!(herm, uplo, trans, α, A, B, β, copy(C0), ws, alg)
                G = composed_rank_2k!(herm, uplo, trans, α, A, B, β, copy(C0), ws, alg)
                @test bits_equal(C, G)
                alg isa IB.Packed ||
                    @test bits_equal(rank_2k!(herm, uplo, trans, α, A, B, β, copy(C0), alg), C)
                inside(i, j) = uplo == 'U' ? i <= j : i >= j
                @test all(bits_equal(C[i, j], C0[i, j]) for j in 1:n, i in 1:n if !inside(i, j))
            end
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in unique(rank_k_algorithms(T))
        Base.invokelatest(check_algorithm, T, alg)
    end
end

@testitem "syr2k!, her2k!: accuracy" tags = [:other] setup = [TestUtils, RankKCases, Rank2kCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(161)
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
            herm && (α = T(α) * T(1, -0.5))
            A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            B = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            herm && foreach(i -> (C0[i, i] = real(C0[i, i])), 1:n)
            Cin = iszero(β) ? fill(T(NaN), n, n) : copy(C0)
            ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, alg))
            C = rank_2k!(herm, uplo, trans, α, A, B, β, Cin, ws, alg)
            op(M) = trans == 'N' ? M : (herm ? adjoint(M) : transpose(M))
            tr(M) = herm ? adjoint(M) : transpose(M)
            Ar, Br = op(to_reference(A)), op(to_reference(B))
            αr = to_reference(α)
            exact = αr .* (Ar * tr(Br)) .+ (herm ? conj(αr) : αr) .* (Br * tr(Ar)) .+
                    (iszero(β) ? 0 : to_reference(β) .* to_reference(C0))
            S = abs(αr) .* (abs.(Ar) * transpose(abs.(Br)) .+ abs.(Br) * transpose(abs.(Ar)))
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(C0)))
            f = herm ? IB.her2k! : IB.syr2k!
            D = IB.rounding_depth(f, alg, T, n, k)
            μ = IB.underflow_weight(f, alg, T, α, n, k)
            if T <: Real
                @test IB.rounding_depth(IB.her2k!, alg, T, n, k) == D
                @test IB.underflow_weight(IB.her2k!, alg, T, α, n, k) == μ
            end
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            rows(j) = uplo == 'U' ? (1:j) : (j:n)
            for j in 1:n, i in rows(j)
                e = herm && i == j ? real(exact[i, j]) : exact[i, j]
                @test record!(worst, (T, herm, trans, alg),
                              error_ratio(C[i, j], e, bound[i, j])) <= 1
            end
            if n > 0 && k > 0
                L = iszero(β) ? zeros(T, n, n) : copy(C0)
                herm ? BLAS.her2k!(uplo, trans, T(α), A, B, real(T)(β), L) :
                BLAS.syr2k!(uplo, trans, T(α), A, B, T(β), L)
                lb = library_bound(S, D, 2k, T)
                for j in 1:n, i in rows(j)
                    @test record!(worst, (T, herm, trans, alg, :BLAS),
                                  error_ratio(C[i, j], to_reference(L[i, j]), lb[i, j])) <= 1
                end
            end
        end
    end
    report(worst, "syr2k!, her2k!")
end

@testitem "syr2k!, her2k!: layouts, quick paths and errors" tags = [:other] setup = [TestUtils, Rank2kCases] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(162)
    # Every layout of A, B and C gives the bits of the unit-stride call.
    for T in (Float64, ComplexF32), herm in (false, true), trans in ('N', herm ? 'C' : 'T'),
        uplo in ('U', 'L')

        n, k = 11, 6
        α, β = T(0.75), real(T)(-1.25)
        A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
        B = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
        C0 = test_randn(rng, T, n, n)
        C = rank_2k!(herm, uplo, trans, α, A, B, β, copy(C0))
        As, Bs = matrix_variants(A), matrix_variants(B)
        for (i, (_, Cv)) in enumerate(matrix_variants(C0))
            Av = As[mod1(i + 1, length(As))][2]
            Bv = Bs[mod1(i + 2, length(Bs))][2]
            rank_2k!(herm, uplo, trans, α, Av, Bv, β, Cv)
            @test bits_equal(collect(Cv), C)
        end
    end
    # α == 0 or k == 0: the triangle times β, and a real diagonal for
    # her2k!; A and B are not read.
    A = nan_filled(ComplexF64, 3, 4)
    C0 = ComplexF64[1+1im 2 3; 4 5+2im 6; 7 8 9-1im]
    @test IB.her2k!('U', 'N', 0.0, A, A, 2.0, copy(C0)) == ComplexF64[2 4 6; 4 10 12; 7 8 18]
    C = IB.syr2k!('L', 'N', 1.0, zeros(3, 0), zeros(3, 0), 0.0, nan_filled(Float64, 3, 3))
    @test all(iszero(C[i, j]) for j in 1:3 for i in j:3) && all(isnan, (C[1, 2], C[1, 3], C[2, 3]))
    # The diagonal of her2k! does not depend on the imaginary part of the
    # diagonal of C, even a NaN one.
    A, B = test_randn(rng, ComplexF64, 4, 3), test_randn(rng, ComplexF64, 4, 3)
    C1 = test_randn(rng, ComplexF64, 4, 4)
    C2 = copy(C1)
    foreach(i -> (C2[i, i] = complex(real(C2[i, i]), NaN)), 1:4)
    R1 = IB.her2k!('L', 'N', 0.5 - 0.25im, A, B, 2.0, C1)
    R2 = IB.her2k!('L', 'N', 0.5 - 0.25im, A, B, 2.0, C2)
    @test bits_equal(R1, R2) && all(i -> iszero(imag(R1[i, i])), 1:4)
    # For a real type, 'C' is 'T', and her2k! is syr2k!.
    A, B = test_randn(rng, Float64, 5, 3), test_randn(rng, Float64, 5, 3)
    Ct = IB.syr2k!('L', 'T', 0.5, A, B, 0.0, zeros(3, 3))
    @test bits_equal(IB.syr2k!('L', 'C', 0.5, A, B, 0.0, zeros(3, 3)), Ct)
    @test bits_equal(IB.her2k!('L', 'T', 0.5, A, B, 0.0, zeros(3, 3)), Ct)
    # Integers take the reference kernel; Tuned() gives the default bits.
    @test IB.syr2k!('U', 'N', 1, [1 2; 3 4], [1 0; 0 1], 0, zeros(Int, 2, 2)) == [2 5; 0 8]
    A, B = test_randn(rng, Float64, 40, 30), test_randn(rng, Float64, 40, 30)
    C0 = test_randn(rng, Float64, 40, 40)
    @test bits_equal(IB.syr2k!('U', 'N', 0.5, A, B, 2.0, copy(C0), IB.Tuned()),
                     IB.syr2k!('U', 'N', 0.5, A, B, 2.0, copy(C0)))
    W = IB.Widened{Float32}(IB.Reference())
    @test IB.storage_roundings(IB.syr2k!, W, 6, 3) == 2
    # Errors, before any write.
    A, B, C = test_randn(rng, Float64, 3, 4), test_randn(rng, Float64, 3, 4), fill(2.0, 3, 3)
    @test_throws DimensionMismatch IB.syr2k!('U', 'N', 1.0, A, B, 0.0, zeros(3, 4))
    @test_throws DimensionMismatch IB.syr2k!('U', 'N', 1.0, A, zeros(3, 3), 0.0, C)
    @test_throws DimensionMismatch IB.syr2k!('U', 'T', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.syr2k!('X', 'N', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.syr2k!('U', 'X', 1.0, A, B, 0.0, C)
    Ac = test_randn(rng, ComplexF64, 3, 4)
    Cc = zeros(ComplexF64, 3, 3)
    # The message names the flag that the kernel accepts.
    @test_throws ArgumentError("syr2k!: the transpose flag 'C' is not defined for a complex " *
                               "type; use 'N' or 'T'") IB.syr2k!('U', 'C', 1.0, Ac, Ac, 0.0, Cc)
    @test_throws ArgumentError("her2k!: the transpose flag 'T' is not defined for a complex " *
                               "type; use 'N' or 'C'") IB.her2k!('U', 'T', 1.0, Ac, Ac, 0.0, Cc)
    @test_throws ArgumentError IB.her2k!('U', 'N', 1.0, Ac, Ac, 1.0im, Cc)
    @test_throws ArgumentError IB.syr2k!('U', 'N', 1.0im, A, B, 0.0, C)
    @test_throws ArgumentError IB.syr2k!('U', 'N', 1.0, A, B, 0.0, C, IB.Vectorized{8,2}())
    packed = IB.Packed{8,1,6,1}(16, 10, 12)
    @test_throws ArgumentError IB.syr2k!('U', 'N', 1.0, A, B, 0.0, C, packed)
    bytes = IB.gemmt_workspace_size(Float64, 3, 4, packed)
    @test_throws ArgumentError IB.syr2k!('L', 'N', 1.0, A, B, 0.0, C, zeros(UInt8, bytes - 1),
                                         packed)
    @test C == fill(2.0, 3, 3)
end

@testitem "syr2k!, her2k!: allocation and depth" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M = Matrix{T}
        R = real(T)
        @test isempty(allocations(IB.syr2k!, Char, Char, T, M, M, T, M,
                                  typeof(IB.default_algorithm(IB.syr2k!, T))))
        @test isempty(allocations(IB.her2k!, Char, Char, T, M, M, R, M,
                                  typeof(IB.default_algorithm(IB.her2k!, T))))
        Ws = Vector{UInt8}
        @test isempty(allocations(IB.syr2k!, Char, Char, R, M, M, R, M, Ws))
        @test isempty(allocations(IB.her2k!, Char, Char, T, M, M, R, M, Ws,
                                  IB.Packed{8,1,6,1}))
    end
    # The depth of gemm! plus the store of the second call once per block,
    # and twice the weight of gemm!.
    alg = IB.default_algorithm(IB.syr2k!, zeros(0, 0), zeros(0, 0), zeros(0, 0))
    @test IB.rounding_depth(IB.syr2k!, alg, Float64, 5, 300) ==
          IB.rounding_depth(IB.gemm!, alg.packed, Float64, 5, 5, 300) + cld(300, alg.packed.kc)
    @test IB.rounding_depth(IB.her2k!, IB.Reference(), ComplexF64, 5, 7) ==
          IB.rounding_depth(IB.gemm!, IB.Reference(), ComplexF64, 5, 5, 7) + 2
    @test IB.rounding_depth(IB.syr2k!, IB.Reference(), Float64, 5, 0) ==
          IB.rounding_depth(IB.gemm!, IB.Reference(), Float64, 5, 5, 0)
    @test IB.underflow_weight(IB.syr2k!, IB.Reference(), Float64, 0.5, 5, 7) >=
          2 * IB.underflow_weight(IB.gemm!, IB.Reference(), Float64, 0.5, 5, 5, 7)
end
