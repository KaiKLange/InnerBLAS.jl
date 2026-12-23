# Tests of the pullbacks of reverse-mode differentiation: each pullback
# against the kernel calls of its docstring bit for bit and against the
# cotangents in a higher precision, the agreement of the pullbacks with the
# tangents of dual numbers, reverse passes through a factorization and its
# solve, the cotangents of the scalars, the quick paths, the errors and
# allocation.

@testsetup module PullbackCases
using InnerBLAS, LinearAlgebra
export op_of, back_of, gemm_pullback_expected, trsm_pullback_expected, triangle_mask

const IB = InnerBLAS
op_of(t, M) = t == 'N' ? M : t == 'T' ? transpose(M) : adjoint(M)
# The cotangent of M from that of op(M).
back_of(t, G) = t == 'N' ? G : t == 'T' ? transpose(G) : adjoint(G)

# The gemm! calls of the docstring tables: the flags, whether α is
# conjugated, whether C̄ is the first factor and whether the call updates the
# transpose of the output; for a real type the transposed rows take their
# real forms.
const TABLE_A = Dict(('N', 'N') => ('N', 'C', true, true, false),
                     ('N', 'T') => ('C', 'T', true, false, true),
                     ('N', 'C') => ('N', 'N', true, true, false),
                     ('T', 'N') => ('N', 'C', true, true, true),
                     ('T', 'T') => ('C', 'T', true, false, false),
                     ('T', 'C') => ('T', 'T', true, false, false))
const TABLE_B = Dict(('N', 'N') => ('C', 'N', true, false, false),
                     ('N', 'T') => ('T', 'C', true, true, true),
                     ('N', 'C') => ('N', 'N', true, false, false),
                     ('T', 'N') => ('C', 'N', true, false, true),
                     ('T', 'T') => ('T', 'C', true, true, false),
                     ('T', 'C') => ('T', 'T', true, true, false))
const REAL_A = Dict(('N', 'T') => ('N', 'N', true, true, false),
                    ('T', 'N') => ('N', 'T', true, false, false))
const REAL_B = Dict(('N', 'T') => ('N', 'N', true, false, false),
                    ('T', 'N') => ('T', 'N', true, true, false))

function gemm_pullback_expected(cot_a::Bool, ta, tb, α, M, C̄, β, out0, alg)
    T = eltype(out0)
    own, other = cot_a ? (ta, tb) : (tb, ta)
    row = if own == 'C'
        cot_a ? (other, 'C', false, false, false) : ('C', other, false, true, false)
    else
        key = (own, other)
        T <: Real && haskey(cot_a ? REAL_A : REAL_B, key) ? (cot_a ? REAL_A : REAL_B)[key] :
        (cot_a ? TABLE_A : TABLE_B)[key]
    end
    f1, f2, conj_α, cbar_first, transposed = row
    s = conj_α ? conj(α) : α
    X1, X2 = cbar_first ? (C̄, M) : (M, C̄)
    ws = zeros(UInt8, 1 << 20)
    if transposed
        W = Matrix(transpose(out0))
        IB.gemm!(f1, f2, s, X1, X2, β, W, ws, alg)
        return Matrix(transpose(W))
    end
    return IB.gemm!(f1, f2, s, X1, X2, β, copy(out0), ws, alg)
end

triangle_mask(k, uplo, unit) =
    [(uplo == 'U' ? i <= j : i >= j) && !(unit && i == j) for i in 1:k, j in 1:k]

# The composition of the docstring of trsm_pullback!, step by step with the
# public kernels.
function trsm_pullback_expected(side, uplo, ta, diag, α, A, X, X̄0, β, Ā0, alg)
    T = eltype(X̄0)
    m, n = size(X̄0)
    k = side == 'L' ? m : n
    ws = zeros(UInt8, 1 << 20)
    Xb, Ā = copy(X̄0), copy(Ā0)
    unit = diag == 'U'
    tconj = T <: Complex && ta == 'T'
    if iszero(α)
        fill!(Xb, zero(T))
        mask = triangle_mask(k, uplo, unit)
        Ā[mask] .= iszero(β) ? zero(T) : IB.scale.(β, Ā0[mask])
        return Xb, Ā
    end
    tconj && (Xb .= conj.(Xb))
    IB.trsm!(side, uplo, ta == 'N' ? 'C' : 'N', diag, one(real(T)), A, Xb, ws, alg)
    q = tconj ? 'T' : 'C'
    fp, fq, P, Q = side == 'L' ? (ta == 'N' ? ('N', 'C', Xb, X) : ('N', q, X, Xb)) :
                   (ta == 'N' ? ('C', 'N', X, Xb) : (q, 'N', Xb, X))
    r, c = !unit ? (1:k, 1:k) : uplo == 'L' ? (2:k, 1:(k - 1)) : (1:(k - 1), 2:k)
    Pv = fp == 'N' ? P[r, :] : P[:, r]
    Qv = fq == 'N' ? Q[:, c] : Q[c, :]
    Āv = Ā[r, c]
    sub = triangle_mask(length(r), uplo, false)
    tconj && (Āv[sub] .= conj.(Āv[sub]))
    IB.gemmt!(uplo, fp, fq, -one(real(T)), Pv, Qv, tconj ? conj(β) : β, Āv, ws, alg)
    tconj && (Āv[sub] .= conj.(Āv[sub]))
    Ā[r, c] .= Āv
    tconj && (Xb .= conj.(Xb))
    isone(α) || (Xb .= IB.scale.(conj(α), Xb))
    return Xb, Ā
end
end

@testitem "gemm_pullback_a!, gemm_pullback_b!: the gemm! calls and the cotangents" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5101)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, n, k) in ((0, 3, 2), (1, 1, 1), (5, 7, 3), (17, 9, 33))

        d0 = IB.default_algorithm(IB.gemm!, T)
        α = T <: Complex ? T(0.5 - 0.25im) : T(0.5)
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'),
            alg in (IB.Reference(), d0, d0.unpacked, IB.Vectorized{4,2}(), IB.Fast()),
            β in (zero(T), T(-0.25))

            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C̄ = test_randn(rng, T, m, n)
            Ā0 = iszero(β) ? fill(T(NaN), size(A)) : test_randn(rng, T, size(A)...)
            B̄0 = iszero(β) ? fill(T(NaN), size(B)) : test_randn(rng, T, size(B)...)
            ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, n, k, alg))
            Ā = IB.gemm_pullback_a!(ta, tb, α, B, C̄, β, copy(Ā0), ws, alg)
            B̄ = IB.gemm_pullback_b!(ta, tb, α, A, C̄, β, copy(B̄0), ws, alg)
            @test bits_equal(Ā, gemm_pullback_expected(true, ta, tb, α, B, C̄, β, Ā0, alg))
            @test bits_equal(B̄, gemm_pullback_expected(false, ta, tb, α, A, C̄, β, B̄0, alg))
            # The cotangents, against a higher precision, within the bound of
            # gemm! with the inner dimension of each.
            Ab, Bb, C̄b = to_reference(A), to_reference(B), to_reference(C̄)
            for (got, out0, exact, S, inner) in
                ((Ā, Ā0, back_of(ta, conj(α) * C̄b * op_of(tb, Bb)'),
                  back_of(ta, abs(α) * abs.(C̄b) * abs.(op_of(tb, Bb))'), n),
                 (B̄, B̄0, back_of(tb, conj(α) * op_of(ta, Ab)' * C̄b),
                  back_of(tb, abs(α) * abs.(op_of(ta, Ab))' * abs.(C̄b)), m))
                iszero(β) || (exact = exact .+ β .* to_reference(out0);
                              S = S .+ abs(β) .* abs.(to_reference(out0)))
                @test all(isfinite, got)
                isempty(got) && continue
                D = IB.rounding_depth(IB.gemm!, alg, T, size(got)..., inner)
                bound = product_bound(S, D, complex_factor(T, α, β), 2inner + 4, T)
                @test error_ratio(got, exact, bound .+ (bound .== 0)) <= 1
            end
        end
    end
end

@testitem "gemm_pullback_a!, gemm_pullback_b!: α == 0 and empty products" tags = [:compositions] setup = [
    TestUtils,
] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64), ta in ('N', 'T'), tb in ('N', 'C')
        # α == 0 reads neither the operand nor C̄.
        A0 = [T(i - j) for i in 1:4, j in 1:3]
        B = fill(T(NaN), 3, 5)
        C̄ = fill(T(NaN), 4, 5)
        Ā0 = ta == 'N' ? A0 : permutedims(A0)
        B̄0 = tb == 'N' ? fill(T(2), 3, 5) : fill(T(2), 5, 3)
        Bt = tb == 'N' ? B : permutedims(B)
        ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, 4, 5, 3))
        @test bits_equal(IB.gemm_pullback_a!(ta, tb, 0, Bt, C̄, 0.5, copy(Ā0), ws), 0.5 .* Ā0)
        At = ta == 'N' ? fill(T(NaN), 4, 3) : fill(T(NaN), 3, 4)
        @test bits_equal(IB.gemm_pullback_b!(ta, tb, 0, At, C̄, 0.5, copy(B̄0), ws), 0.5 .* B̄0)
        # An empty C̄, n == 0, adds nothing.
        B0 = tb == 'N' ? zeros(T, 3, 0) : zeros(T, 0, 3)
        @test bits_equal(IB.gemm_pullback_a!(ta, tb, 1, B0, zeros(T, 4, 0), 0.5, copy(Ā0), ws),
                         0.5 .* Ā0)
    end
end

@testitem "trsm_pullback!: the stated composition and the cotangents" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5102)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (6, 3), (19, 5), (40, 40)),
        side in ('L', 'R')

        k = side == 'L' ? m : n
        d0 = IB.default_algorithm(IB.gemm!, T)
        for uplo in ('U', 'L'), ta in ('N', 'T', 'C'), diag in ('N', 'U'),
            alg in (IB.Reference(), d0, IB.Fast()), α in (one(T), T <: Complex ? T(0.5 + 0.25im) : T(-1.5)),
            β in (zero(T), T(0.5))

            unit = diag == 'U'
            mask = triangle_mask(k, uplo, unit)
            # A well-conditioned triangle, NaN in the elements not read.
            A = test_randn(rng, T, k, k) ./ sqrt(real(T)(k)) + T(3)I
            A[.!triangle_mask(k, uplo, false)] .= T(NaN)
            unit && (A[diagind(A)] .= T(NaN))
            X = IB.trsm!(side, uplo, ta, diag, α, A, test_randn(rng, T, m, n))
            X̄0 = test_randn(rng, T, m, n)
            Ā0 = test_randn(rng, T, k, k)
            iszero(β) && (Ā0[mask] .= T(NaN))
            ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, side, m, n, alg))
            Ā = copy(Ā0)
            X̄ = IB.trsm_pullback!(side, uplo, ta, diag, α, A, X, copy(X̄0), β, Ā, ws, alg)
            eX, eĀ = trsm_pullback_expected(side, uplo, ta, diag, α, A, X, X̄0, β, Ā0, alg)
            @test bits_equal(X̄, eX)
            @test bits_equal(Ā, eĀ)
            # The elements outside the triangle, and a unit diagonal, keep
            # their values.
            @test bits_equal(Ā[.!mask], Ā0[.!mask])
            # The cotangents, against a higher precision.
            R = reference_type(T)
            Ab = R.(ifelse.(triangle_mask(k, uplo, false), A, zero(T)))
            unit && (Ab[diagind(Ab)] .= one(R))
            M = op_of(ta, uplo == 'U' ? UpperTriangular(Ab) : LowerTriangular(Ab))
            Xb, X̄b = to_reference(X), to_reference(X̄0)
            Y = side == 'L' ? M' \ X̄b : X̄b / M'
            G = back_of(ta, side == 'L' ? -Y * Xb' : -Xb' * Y)
            exactB = conj(α) .* Y
            exactA = G[mask] .+ (iszero(β) ? zero(R) : β .* to_reference(Ā0)[mask])
            tol = 100 * (m + n) * eps(real(T))
            @test norm(R.(X̄) - exactB) <= tol * norm(exactB)
            @test norm(R.(Ā[mask]) - exactA) <= tol * max(norm(exactA), norm(G[mask]))
        end
    end
end

@testitem "trsm_pullback!: α == 0 reads neither A nor X" tags = [:compositions] setup = [TestUtils, PullbackCases] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64), side in ('L', 'R'), uplo in ('U', 'L'), diag in ('N', 'U')
        A = fill(T(NaN), 4, 4)
        X = fill(T(NaN), 4, 4)
        X̄ = fill(T(NaN), 4, 4)
        Ā0 = [T(i + 2j) for i in 1:4, j in 1:4]
        Ā = copy(Ā0)
        ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, side, 4, 4))
        @test IB.trsm_pullback!(side, uplo, 'T', diag, 0, A, X, X̄, 0.5, Ā, ws) === X̄
        @test bits_equal(X̄, zeros(T, 4, 4))
        mask = triangle_mask(4, uplo, diag == 'U')
        @test bits_equal(Ā[mask], 0.5 .* Ā0[mask])
        @test bits_equal(Ā[.!mask], Ā0[.!mask])
    end
end

@testitem "gemm_pullback_a!, trsm_pullback!: reverse mode agrees with the tangents of duals" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using ForwardDiff: Dual, value, partials
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5103)
    struct PullbackTag end
    dual(v, d) = Dual{PullbackTag}(v, d)
    # Re⟨C̄, J ẋ⟩ = Re⟨J* C̄, ẋ⟩, the tangent J ẋ from dual numbers through
    # the reference kernels.
    for (m, n, k) in ((1, 1, 1), (5, 4, 3), (12, 9, 17)), ta in ('N', 'T'), tb in ('N', 'T')
        A = ta == 'N' ? randn(rng, m, k) : randn(rng, k, m)
        B = tb == 'N' ? randn(rng, k, n) : randn(rng, n, k)
        dA, dB = randn(rng, size(A)...), randn(rng, size(B)...)
        C = IB.gemm!(ta, tb, 0.75, dual.(A, dA), dual.(B, dB), 0.0, fill(dual(0.0, 0.0), m, n),
                     IB.Reference())
        dC = map(c -> partials(c, 1), C)
        C̄ = randn(rng, m, n)
        ws = zeros(UInt8, IB.gemm_pullback_workspace_size(Float64, m, n, k))
        Ā = IB.gemm_pullback_a!(ta, tb, 0.75, B, C̄, 0.0, similar(A), ws)
        B̄ = IB.gemm_pullback_b!(ta, tb, 0.75, A, C̄, 0.0, similar(B), ws)
        lhs, rhs = dot(C̄, dC), dot(Ā, dA) + dot(B̄, dB)
        @test abs(lhs - rhs) <= 64 * (m + n + k) * eps() * (norm(C̄) * norm(dC) + abs(lhs))
    end
    for (m, n) in ((1, 1), (7, 4), (20, 11)), side in ('L', 'R'), uplo in ('U', 'L'),
        ta in ('N', 'T'), diag in ('N', 'U')

        k = side == 'L' ? m : n
        mask = triangle_mask(k, uplo, diag == 'U')
        A = randn(rng, k, k) ./ sqrt(k) + 3I
        dA = ifelse.(mask, randn(rng, k, k), 0.0)
        B, dB = randn(rng, m, n), randn(rng, m, n)
        X = IB.trsm!(side, uplo, ta, diag, 1.25, dual.(A, dA), dual.(B, dB), IB.Reference())
        Xv, dX = map(value, X), map(x -> partials(x, 1), X)
        X̄ = randn(rng, m, n)
        Ā = zeros(k, k)
        ws = zeros(UInt8, IB.trsm_pullback_workspace_size(Float64, side, m, n))
        B̄ = IB.trsm_pullback!(side, uplo, ta, diag, 1.25, A, Xv, copy(X̄), 0.0, Ā, ws)
        lhs, rhs = dot(X̄, dX), dot(Ā[mask], dA[mask]) + dot(B̄, dB)
        @test abs(lhs - rhs) <= 256 * (m + n) * eps() * (norm(X̄) * norm(dX) + abs(lhs))
    end
end

@testitem "gemm_pullback_a!, gemm_pullback_b!, trsm_pullback!: errors and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils,
] begin
    const IB = InnerBLAS
    A, B, C̄ = ones(4, 3), ones(3, 5), ones(4, 5)
    ws = zeros(UInt8, 1 << 16)
    Ā = zeros(4, 3)
    # Sizes, flags, algorithms and a short workspace, before any write.
    @test_throws DimensionMismatch IB.gemm_pullback_a!('N', 'N', 1, B, C̄, 0, zeros(3, 4), ws)
    @test_throws DimensionMismatch IB.gemm_pullback_b!('N', 'N', 1, A, ones(5, 5), 0,
                                                       zeros(3, 5), ws)
    @test_throws ArgumentError IB.gemm_pullback_a!('X', 'N', 1, B, C̄, 0, Ā, ws)
    @test_throws ArgumentError IB.gemm_pullback_a!('N', 'N', 1, B, C̄, 0, Ā, ws,
                                                   IB.Streaming{8,2}(0))
    @test_throws ArgumentError IB.gemm_pullback_workspace_size(Float64, -1, 2, 3)
    T = ComplexF64
    bytes = IB.gemm_pullback_workspace_size(T, 4, 5, 3)
    @test bytes >= 5 * 3 * sizeof(T) + 63
    out = ones(T, 4, 3)
    @test_throws ArgumentError IB.gemm_pullback_a!('N', 'T', 1, ones(T, 5, 3), ones(T, 4, 5),
                                                   1, out, zeros(UInt8, bytes - 1))
    @test out == ones(T, 4, 3)
    U = [4.0 1 2; 0 5 1; 0 0 6]
    X, X̄, Āt = ones(3, 2), ones(3, 2), zeros(3, 3)
    @test_throws DimensionMismatch IB.trsm_pullback!('R', 'U', 'N', 'N', 1, U, X, X̄, 0, Āt, ws)
    @test_throws DimensionMismatch IB.trsm_pullback!('L', 'U', 'N', 'N', 1, U, X, ones(2, 3), 0,
                                                     Āt, ws)
    @test_throws ArgumentError IB.trsm_pullback!('L', 'U', 'N', 'N', 1, Int[1 0 0; 0 1 0; 0 0 1],
                                                 [1 1; 1 1; 1 1], [1 1; 1 1; 1 1], 0,
                                                 zeros(Int, 3, 3), ws)
    @test_throws ArgumentError IB.trsm_pullback!('X', 'U', 'N', 'N', 1, U, X, X̄, 0, Āt, ws)
    @test X̄ == ones(3, 2) && Āt == zeros(3, 3)
    @test_throws ArgumentError IB.trsm_pullback_workspace_size(Float64, 'L', 3, -1)
    # The default calls allocate nothing.
    for T in (Float64, ComplexF32), f in (IB.gemm_pullback_a!, IB.gemm_pullback_b!)
        M = Matrix{T}
        @test isempty(allocations(f, Char, Char, T, M, M, T, M, Vector{UInt8}))
    end
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.trsm_pullback!, Char, Char, Char, Char, T, M, M, M, T, M,
                                  Vector{UInt8}))
    end
end

@testitem "symm_pullback_a!, symm_pullback_b!, hemm_pullback_a!, hemm_pullback_b!: compositions and cotangents" tags = [:compositions] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5104)
    dense(A, uplo, herm) = herm ? Matrix(Hermitian(A, uplo == 'U' ? :U : :L)) :
                           Matrix(Symmetric(A, uplo == 'U' ? :U : :L))
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (6, 4), (19, 33)),
        herm in (false, true), side in ('L', 'R'), uplo in ('U', 'L')

        k = side == 'L' ? m : n
        hc = herm && T <: Complex
        fa = herm ? IB.hemm_pullback_a! : IB.symm_pullback_a!
        fb = herm ? IB.hemm_pullback_b! : IB.symm_pullback_b!
        mask = [(uplo == 'U' ? i <= j : i >= j) for i in 1:k, j in 1:k]
        for alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast()),
            β in (zero(T), T(0.5))

            α = T <: Complex ? T(0.75 - 0.5im) : T(0.75)
            A, B, C̄ = test_randn(rng, T, k, k), test_randn(rng, T, m, n), test_randn(rng, T, m, n)
            Ā0 = test_randn(rng, T, k, k)
            B̄0 = iszero(β) ? fill(T(NaN), m, n) : test_randn(rng, T, m, n)
            iszero(β) && (Ā0[mask] .= T(NaN))
            ws = zeros(UInt8, IB.symm_pullback_workspace_size(T, side, m, n, alg))
            Ā = fa(side, uplo, α, B, C̄, β, copy(Ā0), ws, alg)
            B̄ = fb(side, uplo, α, A, C̄, β, copy(B̄0), ws, alg)
            # The stated compositions.
            inner = zeros(UInt8, 1 << 20)
            G = side == 'L' ? IB.gemm!('N', 'C', conj(α), C̄, B, zero(T), zeros(T, k, k), inner, alg) :
                IB.gemm!('C', 'N', conj(α), B, C̄, zero(T), zeros(T, k, k), inner, alg)
            eĀ = copy(Ā0)
            for j in 1:k, i in 1:k
                mask[i, j] || continue
                if i == j && hc
                    t = iszero(β) ? zero(T) : IB.scale(β, Ā0[i, i])
                    eĀ[i, i] = iszero(β) ? T(real(G[i, i])) : complex(real(t) + real(G[i, i]), imag(t))
                else
                    g = i == j ? G[i, i] : G[i, j] + (hc ? conj(G[j, i]) : G[j, i])
                    eĀ[i, j] = iszero(β) ? g : IB.scale(β, Ā0[i, j]) + g
                end
            end
            @test bits_equal(Ā, eĀ)
            s = side == 'L' ? 'L' : 'R'
            if herm || T <: Real
                eB̄ = (herm ? IB.hemm! : IB.symm!)(s, uplo, conj(α), A, C̄, β, copy(B̄0), inner, alg)
            else
                eB̄ = conj.(B̄0)
                IB.symm!(s, uplo, α, A, conj.(C̄), conj(β), eB̄, inner, alg)
                eB̄ = conj.(eB̄)
            end
            @test bits_equal(B̄, eB̄)
            # The cotangents: <C̄, dC> = <Ā, dA> + <B̄, dB> for directions on
            # the stored triangle, in a higher precision.
            R = reference_type(T)
            dA = test_randn(rng, T, k, k) .* mask
            hc && for i in 1:k
                dA[i, i] = real(dA[i, i])
            end
            dB = test_randn(rng, T, m, n)
            M, dM = dense(R.(A), uplo, herm), dense(R.(dA), uplo, herm)
            Bb, dBb = R.(B), R.(dB)
            dC = side == 'L' ? α * (dM * Bb + M * dBb) : α * (dBb * M + Bb * dM)
            lhs = real(dot(R.(C̄), dC))
            gA = iszero(β) ? R.(Ā) : R.(Ā) - β * R.(Ā0)
            gB = iszero(β) ? R.(B̄) : R.(B̄) - β * R.(B̄0)
            rhs = real(dot(gA .* mask, R.(dA))) + real(dot(gB, dBb))
            scale_ = norm(R.(C̄)) * norm(dC) + norm(gA .* mask) * norm(dA) + norm(gB) * norm(dB)
            @test abs(lhs - rhs) <= 8 * (m + n + k) * eps(real(T)) * scale_
            @test bits_equal(Ā[.!mask], Ā0[.!mask])
        end
    end
end

@testitem "rank-k pullbacks: finite products with large diagonal seeds" tags = [:compositions] begin
    const IB = InnerBLAS
    ref = IB.Reference()
    for R in (Float16, Float32, Float64), T in (R, Complex{R})
        d = floatmax(R)
        ws = zeros(UInt8, IB.syrk_pullback_workspace_size(T, 1, 1, ref))
        for f in (IB.syrk_pullback!, IB.herk_pullback!), (α, v) in ((0.5, 0.25), (0.125, 2.0))
            G = fill(T(NaN), 1, 1)
            @test f('L', 'N', α, fill(T(v), 1, 1), fill(T(d), 1, 1), 0, G, ws, ref) === G
            @test only(G) == T(d * R(2α * v))
        end
        for uplo in ('L', 'U')
            seed = fill(T(d), 1, 1)
            w = zeros(UInt8, IB.potri_pullback_workspace_size(T, 1, ref))
            @test IB.potri_pullback!(uplo, fill(T(2), 1, 1), seed, w, ref) === seed
            @test only(seed) == T(-d / 4)
        end
    end
    # A large seed must not rescale unrelated tiny entries before the product.
    d = floatmax(Float64)
    ws = zeros(UInt8, IB.syrk_pullback_workspace_size(Float64, 2, 1, ref))
    for f in (IB.syrk_pullback!, IB.herk_pullback!)
        G = zeros(2, 1)
        f('L', 'N', 2.0^-600, reshape([0.0, 2.0^600], 2, 1),
          [d 0.0; 0.0 2.0^-600], 0, G, ws, ref)
        @test vec(G) == [0.0, 2.0^-599]
        @test only(f('U', 'N', Inf, ones(1, 1), fill(d, 1, 1), 0, zeros(1, 1), ws, ref)) == Inf
    end
    for uplo in ('L', 'U')
        F = [2.0 0 0; 0 2.0^-300 0; 0 0 2.0^-300]
        seed = zeros(3, 3)
        i, j = uplo == 'L' ? (3, 2) : (2, 3)
        seed[1, 1], seed[i, j] = d, nextfloat(0.0)
        w = zeros(UInt8, IB.potri_pullback_workspace_size(Float64, 3, ref))
        IB.potri_pullback!(uplo, F, seed, w, ref)
        @test seed[1, 1] == -d / 4
        @test seed[i, j] == -2.0^-174
    end
    # An undoubled diagonal, a nonzero prior gradient and both orientations.
    for herm in (true, false), uplo in ('U', 'L'), trans in ('N', herm ? 'C' : 'T')
        f = herm ? IB.herk_pullback! : IB.syrk_pullback!
        α = herm ? 0.5 : 0.25 + 0.125im
        C = ComplexF64[1e308+1e307im 0.25+0.5im; -0.125im 0.5+0.25im]
        A = ComplexF64[0.25+0.125im 0.5; 0.125im -0.25]
        G = ones(ComplexF64, 2, 2)
        C[uplo == 'U' ? CartesianIndex(2, 1) : CartesianIndex(1, 2)] = NaN
        S = [((uplo == 'U' ? i <= j : i >= j) ? big(C[i, j]) : zero(Complex{BigFloat}))
             for i in 1:2, j in 1:2]
        H = S + (herm ? adjoint(S) : transpose(S))
        V = herm ? big.(A) : conj.(big.(A))
        expected = conj(big(α)) * (trans == 'N' ? H * V : V * H) .+ 0.5
        ws = zeros(UInt8, IB.syrk_pullback_workspace_size(ComplexF64, 2, 2, ref))
        @test f(uplo, trans, α, A, C, 0.5, G, ws, ref) === G
        @test all(isapprox.(G, expected; rtol=8eps(Float64)))
    end
end

@testitem "syrk_pullback!, herk_pullback!: compositions and cotangents" tags = [:compositions] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5105)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (n, k) in ((1, 1), (5, 7), (21, 12)),
        herm in (false, true), uplo in ('U', 'L')

        h = herm || T <: Real
        f = herm ? IB.herk_pullback! : IB.syrk_pullback!
        flags = T <: Complex ? ('N', herm ? 'C' : 'T') : ('N', 'T', 'C')
        mask = [(uplo == 'U' ? i <= j : i >= j) for i in 1:n, j in 1:n]
        for trans in flags, alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast()),
            β in (zero(T), T(-0.5))

            α = h ? real(T)(0.75) : T(0.75 + 0.25im)
            A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            C̄ = test_randn(rng, T, n, n)
            C̄[.!mask] .= T(NaN)
            Ā0 = iszero(β) ? fill(T(NaN), size(A)) : test_randn(rng, T, size(A)...)
            ws = zeros(UInt8, IB.syrk_pullback_workspace_size(T, n, k, alg))
            Ā = f(uplo, trans, α, A, C̄, β, copy(Ā0), ws, alg)
            # The stated composition.
            S = zeros(T, n, n)
            for j in 1:n, i in 1:n
                mask[i, j] || continue
                c = h ? C̄[i, j] : conj(C̄[i, j])
                S[i, j] = i == j ? c + c : c
            end
            s = trans == 'N' ? 'L' : 'R'
            inner = zeros(UInt8, 1 << 20)
            if h
                e = (T <: Complex ? IB.hemm! : IB.symm!)(s, uplo, α, S, A, β, copy(Ā0), inner, alg)
            else
                e = conj.(Ā0)
                IB.symm!(s, uplo, α, S, A, conj(β), e, inner, alg)
                e = conj.(e)
            end
            @test bits_equal(Ā, e)
            # The cotangent: <C̄, dC> on the written triangle = <Ā, dA>.
            R = reference_type(T)
            dA = test_randn(rng, T, size(A)...)
            M = trans == 'N' ? R.(A) : trans == 'T' ? transpose(R.(A)) : adjoint(R.(A))
            dM = trans == 'N' ? R.(dA) : trans == 'T' ? transpose(R.(dA)) : adjoint(R.(dA))
            dC = herm ? α * (dM * M' + M * dM') : α * (dM * transpose(M) + M * transpose(dM))
            # herk! writes the real part of the diagonal only.
            herm && T <: Complex && for i in 1:n
                dC[i, i] = real(dC[i, i])
            end
            Cm = ifelse.(mask, R.(C̄), zero(R))
            lhs = real(dot(Cm, dC))
            g = iszero(β) ? R.(Ā) : R.(Ā) - β * R.(Ā0)
            rhs = real(dot(g, R.(dA)))
            # Recovering the increment from the rounded beta update also carries
            # rounding proportional to the initial cotangent, even when g is small.
            accumulation = iszero(β) ? zero(real(R)) :
                2 * eps(real(T)) * abs(β) * norm(R.(Ā0)) * norm(R.(dA))
            @test abs(lhs - rhs) <= 8 * (n + k) * eps(real(T)) *
                                    (norm(Cm) * norm(dC) + norm(g) * norm(dA)) + accumulation
        end
    end
end

@testitem "symm_pullback_a!, syrk_pullback!: quick paths, errors and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils,
] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    # α == 0 reads neither the operands nor C̄.
    for T in (Float64, ComplexF64), f in (IB.symm_pullback_a!, IB.hemm_pullback_a!)
        Ā0 = [T(i + j) for i in 1:3, j in 1:3]
        Ā = f('L', 'U', 0, fill(T(NaN), 3, 2), fill(T(NaN), 3, 2), 0.5, copy(Ā0), ws)
        @test bits_equal(Ā, [i <= j ? 0.5 * Ā0[i, j] : Ā0[i, j] for i in 1:3, j in 1:3])
    end
    for T in (Float64, ComplexF64), f in (IB.symm_pullback_b!, IB.hemm_pullback_b!)
        @test bits_equal(f('R', 'L', 0, fill(T(NaN), 2, 2), fill(T(NaN), 3, 2), 0.5,
                           fill(T(2), 3, 2), ws), fill(T(1), 3, 2))
    end
    for T in (Float64, ComplexF64), f in (IB.syrk_pullback!, IB.herk_pullback!)
        @test bits_equal(f('U', 'N', 0, fill(T(NaN), 3, 2), fill(T(NaN), 3, 3), 0.5,
                           fill(T(2), 3, 2), ws), fill(T(1), 3, 2))
    end
    # Errors before any write.
    Ā = zeros(3, 3)
    @test_throws DimensionMismatch IB.symm_pullback_a!('R', 'U', 1, ones(3, 2), ones(3, 2), 0,
                                                       Ā, ws)
    @test_throws DimensionMismatch IB.symm_pullback_b!('L', 'U', 1, ones(3, 3), ones(3, 2), 0,
                                                       zeros(2, 3), ws)
    @test_throws ArgumentError IB.symm_pullback_a!('X', 'U', 1, ones(3, 2), ones(3, 2), 0, Ā, ws)
    @test_throws ArgumentError IB.symm_pullback_a!('L', 'U', 1, ones(3, 2), ones(3, 2), 0, Ā,
                                                   UInt8[])
    @test_throws DimensionMismatch IB.syrk_pullback!('U', 'N', 1, ones(3, 2), ones(2, 2), 0,
                                                     zeros(3, 2), ws)
    @test_throws ArgumentError IB.herk_pullback!('U', 'T', 1, ones(ComplexF64, 3, 2),
                                                 ones(ComplexF64, 3, 3), 0,
                                                 zeros(ComplexF64, 3, 2), ws)
    @test_throws ArgumentError IB.herk_pullback!('U', 'N', 1im, ones(ComplexF64, 3, 2),
                                                 ones(ComplexF64, 3, 3), 0,
                                                 zeros(ComplexF64, 3, 2), ws)
    @test Ā == zeros(3, 3)
    @test_throws ArgumentError IB.symm_pullback_workspace_size(Float64, 'L', -1, 2)
    @test_throws ArgumentError IB.syrk_pullback_workspace_size(Float64, 2, -1)
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        for f in (IB.symm_pullback_a!, IB.hemm_pullback_a!, IB.symm_pullback_b!,
                  IB.hemm_pullback_b!)
            @test isempty(allocations(f, Char, Char, T, M, M, T, M, Vector{UInt8}))
        end
        for f in (IB.syrk_pullback!, IB.herk_pullback!)
            @test isempty(allocations(f, Char, Char, real(T), M, M, T, M, Vector{UInt8}))
        end
    end
end

@testitem "trmm_pullback!: the stated composition and the cotangents" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5106)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (6, 3), (19, 26)),
        side in ('L', 'R')

        k = side == 'L' ? m : n
        for uplo in ('U', 'L'), ta in ('N', 'T', 'C'), diag in ('N', 'U'),
            alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast()), β in (zero(T), T(0.5))

            unit = diag == 'U'
            mask = triangle_mask(k, uplo, unit)
            α = T <: Complex ? T(0.5 + 0.25im) : T(-1.5)
            A = test_randn(rng, T, k, k)
            A[.!triangle_mask(k, uplo, false)] .= T(NaN)
            unit && (A[diagind(A)] .= T(NaN))
            B, X̄0 = test_randn(rng, T, m, n), test_randn(rng, T, m, n)
            Ā0 = test_randn(rng, T, k, k)
            iszero(β) && (Ā0[mask] .= T(NaN))
            ws = zeros(UInt8, IB.trmm_pullback_workspace_size(T, side, m, n, alg))
            Ā = copy(Ā0)
            X̄ = IB.trmm_pullback!(side, uplo, ta, diag, α, A, B, copy(X̄0), β, Ā, ws, alg)
            # The stated composition.
            tconj = T <: Complex && ta == 'T'
            fp, fq, s, P, Q = side == 'L' ?
                              (ta == 'N' ? ('N', 'C', conj(α), X̄0, B) : ('N', 'C', α, B, X̄0)) :
                              (ta == 'N' ? ('C', 'N', conj(α), B, X̄0) : ('C', 'N', α, X̄0, B))
            r, c = !unit ? (1:k, 1:k) : uplo == 'L' ? (2:k, 1:(k - 1)) : (1:(k - 1), 2:k)
            Pv = fp == 'N' ? P[r, :] : P[:, r]
            Qv = fq == 'N' ? Q[:, c] : Q[c, :]
            eĀ = copy(Ā0)
            Āv = eĀ[r, c]
            sub = triangle_mask(length(r), uplo, false)
            tconj && (Āv[sub] .= conj.(Āv[sub]))
            inner = zeros(UInt8, 1 << 20)
            IB.gemmt!(uplo, fp, fq, s, Pv, Qv, tconj ? conj(β) : β, Āv, inner, alg)
            tconj && (Āv[sub] .= conj.(Āv[sub]))
            eĀ[r, c] .= Āv
            @test bits_equal(Ā, eĀ)
            p = alg isa IB.Reference ? alg : IB.default_algorithm(IB.trmm!, T)
            eX = copy(X̄0)
            if tconj
                eX .= conj.(eX)
                IB.trmm!(side, uplo, 'N', diag, 1, A, eX, p)
                eX .= conj.(eX)
            else
                IB.trmm!(side, uplo, ta == 'N' ? 'C' : 'N', diag, 1, A, eX, p)
            end
            eX .= IB.scale.(conj(α), eX)
            @test bits_equal(X̄, eX)
            @test bits_equal(Ā[.!mask], Ā0[.!mask])
            # The cotangents: <X̄, dX> = <Ā, dA> + <B̄, dB> in a higher precision.
            R = reference_type(T)
            Ab = R.(ifelse.(triangle_mask(k, uplo, false), A, zero(T)))
            unit && (Ab[diagind(Ab)] .= one(R))
            dA = R.(test_randn(rng, T, k, k) .* mask)
            dB = R.(test_randn(rng, T, m, n))
            M, dM = op_of(ta, Ab), op_of(ta, dA)
            dX = side == 'L' ? α * (dM * R.(B) + M * dB) : α * (dB * M + R.(B) * dM)
            gA = (iszero(β) ? R.(Ā) : R.(Ā) - β * R.(Ā0)) .* mask
            lhs = real(dot(R.(X̄0), dX))
            rhs = real(dot(gA, dA)) + real(dot(R.(X̄), dB))
            scale_ = norm(R.(X̄0)) * norm(dX) + norm(gA) * norm(dA) + norm(R.(X̄)) * norm(dB)
            @test abs(lhs - rhs) <= 8 * (m + n) * eps(real(T)) * scale_
        end
    end
end

@testitem "trmm_pullback!: quick paths, errors and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils, PullbackCases,
] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    for T in (Float64, ComplexF64), side in ('L', 'R'), uplo in ('U', 'L'), diag in ('N', 'U')
        Ā0 = [T(i + 2j) for i in 1:4, j in 1:4]
        Ā = copy(Ā0)
        X̄ = fill(T(NaN), 4, 4)
        @test IB.trmm_pullback!(side, uplo, 'T', diag, 0, fill(T(NaN), 4, 4),
                                fill(T(NaN), 4, 4), X̄, 0.5, Ā, ws) === X̄
        @test bits_equal(X̄, zeros(T, 4, 4))
        mask = triangle_mask(4, uplo, diag == 'U')
        @test bits_equal(Ā[mask], 0.5 .* Ā0[mask]) && bits_equal(Ā[.!mask], Ā0[.!mask])
    end
    U = [4.0 1 2; 0 5 1; 0 0 6]
    X̄, Āt = ones(3, 2), zeros(3, 3)
    @test_throws DimensionMismatch IB.trmm_pullback!('R', 'U', 'N', 'N', 1, U, ones(3, 2), X̄, 0,
                                                     Āt, ws)
    @test_throws ArgumentError IB.trmm_pullback!('L', 'U', 'X', 'N', 1, U, ones(3, 2), X̄, 0,
                                                 Āt, ws)
    @test_throws ArgumentError IB.trmm_pullback!('L', 'U', 'N', 'N', 1, U, ones(3, 2), X̄, 0,
                                                 Āt, ws, IB.Vectorized{4,1}())
    @test X̄ == ones(3, 2) && Āt == zeros(3, 3)
    @test_throws ArgumentError IB.trmm_pullback_workspace_size(Float64, 'R', 3, -1)
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.trmm_pullback!, Char, Char, Char, Char, T, M, M, M, T, M,
                                  Vector{UInt8}))
    end
end

@testitem "potrf_pullback!: the stated composition and the cotangent" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5107)
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 2, 7, 30), uplo in ('L', 'U'),
        alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast())

        X = test_randn(rng, T, n, n)
        A = X * X' + T(n) * I
        F = copy(A)
        @test IB.potrf!(uplo, F)[2] == 0
        lower = uplo == 'L'
        mask = triangle_mask(n, uplo, false)
        F[.!mask] .= T(NaN)    # the other triangle is not read
        F̄0 = test_randn(rng, T, n, n)
        ws = zeros(UInt8, IB.potrf_pullback_workspace_size(T, n, alg))
        F̄ = IB.potrf_pullback!(uplo, F, copy(F̄0), ws, alg)
        @test bits_equal(F̄[.!mask], F̄0[.!mask])
        # The stated composition.
        W = [mask[i, j] ? (i == j ? T(real(F̄0[i, i])) : F̄0[i, j]) : zero(T)
             for i in 1:n, j in 1:n]
        # Fast runs the Fast products; the others the default ones, whose
        # bits the workspace does not change.
        p = alg isa Union{IB.Reference,IB.Fast} ? alg : IB.default_algorithm(IB.trmm!, T)
        inner = zeros(UInt8, 1 << 20)
        IB.trmm!(lower ? 'L' : 'R', uplo, 'C', 'N', 1, F, W, inner, p)
        H = [i == j ? T(real(W[i, i])) : mask[i, j] ? W[i, j] : conj(W[j, i])
             for i in 1:n, j in 1:n]
        IB.trsm!('L', uplo, lower ? 'C' : 'N', 'N', 1, F, H, inner, alg)
        IB.trsm!('R', uplo, lower ? 'N' : 'C', 'N', 1, F, H, inner, alg)
        e = copy(F̄0)
        for j in 1:n, i in 1:n
            mask[i, j] && (e[i, j] = i == j ? T(real(T)(0.5) * real(H[i, i])) : H[i, j])
        end
        @test bits_equal(F̄, e)
        # The cotangent: <F̄, dF> = <Ā, dA> for a Hermitian direction on the
        # stored triangle, with dF from the derivative of the factor, in a
        # higher precision.
        R = reference_type(T)
        dAt = R.(test_randn(rng, T, n, n) .* mask)
        for i in 1:n
            dAt[i, i] = real(dAt[i, i])
        end
        dA = Matrix(Hermitian(dAt, lower ? :L : :U))
        Fb = R.(ifelse.(mask, F, zero(T)))
        if lower
            L = LowerTriangular(Fb)
            Y = L \ dA / L'
            dF = L * (tril(Y, -1) + Diagonal(diag(Y) / 2))
        else
            U = UpperTriangular(Fb)
            Y = U' \ dA / U
            dF = (triu(Y, 1) + Diagonal(diag(Y) / 2)) * U
        end
        lhs = real(dot(R.(F̄0) .* mask, dF))
        rhs = real(dot(R.(F̄) .* mask, dAt))
        @test abs(lhs - rhs) <= 64 * n * eps(real(T)) *
                                (norm(R.(F̄0) .* mask) * norm(dF) + norm(R.(F̄) .* mask) * norm(dAt))
    end
end

@testitem "potrf_pullback!: agreement with dual numbers, errors and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils, PullbackCases,
] begin
    using ForwardDiff: Dual, partials
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5108)
    struct PotrfTag end
    for n in (1, 5, 12), uplo in ('L', 'U')
        X = randn(rng, n, n)
        A = X * X' + n * I
        mask = triangle_mask(n, uplo, false)
        dAt = randn(rng, n, n) .* mask
        dA = Matrix(Symmetric(dAt, uplo == 'L' ? :L : :U))
        # The tangent of the factor from dual numbers through the reference.
        Fd = Dual{PotrfTag}.(A, dA)
        @test IB.potrf!(uplo, Fd, IB.Reference())[2] == 0
        F = map(x -> x.value, Fd)
        dF = map(x -> partials(x, 1), Fd) .* mask
        F̄ = randn(rng, n, n)
        ws = zeros(UInt8, IB.potrf_pullback_workspace_size(Float64, n))
        Ā = IB.potrf_pullback!(uplo, F, copy(F̄), ws)
        lhs, rhs = dot(F̄ .* mask, dF), dot(Ā .* mask, dAt)
        @test abs(lhs - rhs) <= 256 * n * eps() * (norm(F̄) * norm(dF) + abs(lhs))
    end
    ws = zeros(UInt8, 1 << 16)
    F̄ = ones(3, 3)
    @test_throws DimensionMismatch IB.potrf_pullback!('L', ones(3, 3), ones(3, 2), ws)
    @test_throws ArgumentError IB.potrf_pullback!('X', ones(3, 3), F̄, ws)
    @test_throws ArgumentError IB.potrf_pullback!('L', [1 0; 0 1], [1 0; 0 1], ws)
    @test_throws ArgumentError IB.potrf_pullback!('L', ones(3, 3), F̄, UInt8[])
    @test F̄ == ones(3, 3)
    @test_throws ArgumentError IB.potrf_pullback_workspace_size(Float64, -1)
    @test IB.potrf_pullback!('U', zeros(0, 0), zeros(0, 0),
                             zeros(UInt8, IB.potrf_pullback_workspace_size(Float64, 0))) ==
          zeros(0, 0)
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.potrf_pullback!, Char, M, M, Vector{UInt8}))
    end
end

@testitem "potrs_pullback!: the stated composition and the cotangents" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5109)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (n, r) in ((1, 1), (6, 2), (23, 9), (70, 3)),
        uplo in ('L', 'U'), alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast()),
        β in (zero(T), T(0.5))

        Y = test_randn(rng, T, n, n)
        F = Y * Y' + T(n) * I
        @test IB.potrf!(uplo, F)[2] == 0
        lower = uplo == 'L'
        mask = triangle_mask(n, uplo, false)
        F[.!mask] .= T(NaN)
        X = IB.potrs!(uplo, F, test_randn(rng, T, n, r))
        X̄0 = test_randn(rng, T, n, r)
        F̄0 = test_randn(rng, T, n, n)
        iszero(β) && (F̄0[mask] .= T(NaN))
        ws = zeros(UInt8, IB.potrs_pullback_workspace_size(T, n, r, alg))
        F̄ = copy(F̄0)
        X̄ = IB.potrs_pullback!(uplo, F, X, copy(X̄0), β, F̄, ws, alg)
        @test bits_equal(F̄[.!mask], F̄0[.!mask])
        # The stated composition.
        inner = zeros(UInt8, 1 << 20)
        eX = IB.potrs!(uplo, F, copy(X̄0), inner, alg)
        @test bits_equal(X̄, eX)
        # Fast runs the Fast products; the others the default ones, whose
        # bits the workspace does not change.
        p = alg isa Union{IB.Reference,IB.Fast} ? alg : IB.default_algorithm(IB.trmm!, T)
        eF = copy(F̄0)
        if lower
            V = IB.trmm!('L', 'L', 'C', 'N', 1, F, copy(X), inner, p)
            IB.gemmt!('L', 'N', 'C', -1, eX, V, β, eF, inner, alg)
            V = IB.trmm!('L', 'L', 'C', 'N', 1, F, copy(eX), inner, p)
            IB.gemmt!('L', 'N', 'C', -1, X, V, 1, eF, inner, alg)
        else
            V = IB.trmm!('L', 'U', 'N', 'N', 1, F, copy(eX), inner, p)
            IB.gemmt!('U', 'N', 'C', -1, V, X, β, eF, inner, alg)
            V = IB.trmm!('L', 'U', 'N', 'N', 1, F, copy(X), inner, p)
            IB.gemmt!('U', 'N', 'C', -1, V, eX, 1, eF, inner, alg)
        end
        @test bits_equal(F̄, eF)
        # The cotangents: <X̄, dX> = <F̄, dF> + <B̄, dB> in a higher precision.
        R = reference_type(T)
        Fm = R.(ifelse.(mask, F, zero(T)))
        dF = R.(test_randn(rng, T, n, n) .* mask)
        dB = R.(test_randn(rng, T, n, r))
        A, dA = lower ? (Fm * Fm', dF * Fm' + Fm * dF') : (Fm' * Fm, dF' * Fm + Fm' * dF)
        Xr = A \ (A * R.(X))     # X in the reference type
        dX = A \ (dB - dA * Xr)
        gF = (iszero(β) ? R.(F̄) : R.(F̄) - β * R.(F̄0)) .* mask
        lhs = real(dot(R.(X̄0), dX))
        rhs = real(dot(gF, dF)) + real(dot(R.(X̄), dB))
        scale_ = norm(R.(X̄0)) * norm(dX) + norm(gF) * norm(dF) + norm(R.(X̄)) * norm(dB)
        @test abs(lhs - rhs) <= 64 * (n + r) * eps(real(T)) * scale_
    end
end

@testitem "potrs_pullback!: errors and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    F = [2.0 0 0; 1 2 0; 0 1 2]
    X̄, F̄ = ones(3, 2), zeros(3, 3)
    @test_throws DimensionMismatch IB.potrs_pullback!('L', F, ones(3, 2), ones(2, 2), 0, F̄, ws)
    @test_throws DimensionMismatch IB.potrs_pullback!('L', F, ones(2, 2), ones(2, 2), 0, F̄, ws)
    @test_throws ArgumentError IB.potrs_pullback!('X', F, ones(3, 2), X̄, 0, F̄, ws)
    @test_throws ArgumentError IB.potrs_pullback!('L', F, ones(3, 2), X̄, 0, F̄, UInt8[])
    @test X̄ == ones(3, 2) && F̄ == zeros(3, 3)
    @test_throws ArgumentError IB.potrs_pullback_workspace_size(Float64, 3, -1)
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.potrs_pullback!, Char, M, M, M, T, M, Vector{UInt8}))
    end
end

@testitem "getrf_pullback!: the stated composition and the cotangent" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5110)
    sizes = ((1, 1), (2, 2), (7, 7), (30, 30), (5, 3), (3, 5), (1, 4), (4, 1), (31, 12), (12, 31))
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in sizes,
        alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast())

        k = min(m, n)
        A = test_randn(rng, T, m, n)
        A[1:k, 1:k] += T(k) * I
        F, ipiv = copy(A), zeros(Int, k)
        @test IB.getrf!(F, ipiv)[3] == 0
        F̄0 = test_randn(rng, T, m, n)
        ws = zeros(UInt8, IB.getrf_pullback_workspace_size(T, m, n, alg))
        F̄ = IB.getrf_pullback!(F, ipiv, copy(F̄0), ws, alg)
        # The stated composition.
        # Fast runs the Fast products; the others the default ones, whose
        # bits the workspace does not change.
        p = alg isa Union{IB.Reference,IB.Fast} ? alg : IB.default_algorithm(IB.trmm!, T)
        inner = zeros(UInt8, 1 << 20)
        F1 = F[1:k, 1:k]
        L2, U2 = F[(k + 1):m, 1:k], F[1:k, (k + 1):n]
        B = m >= n ? F̄0[(k + 1):m, :] : F̄0[:, (k + 1):n]
        W = [i <= j ? F̄0[i, j] : zero(T) for i in 1:k, j in 1:k]
        IB.trmm!('R', 'U', 'C', 'N', 1, F1, W, inner, p)
        m < n && IB.gemm!('N', 'C', 1, B, U2, 1, W, inner, alg)
        V = [i > j ? F̄0[i, j] : zero(T) for i in 1:k, j in 1:k]
        IB.trmm!('L', 'L', 'C', 'U', 1, F1, V, inner, p)
        m > n && IB.gemm!('C', 'N', 1, L2, B, 1, V, inner, alg)
        W = [i > j ? V[i, j] : W[i, j] for i in 1:k, j in 1:k]
        if m >= n
            m > n && IB.trsm!('R', 'U', 'C', 'N', 1, F1, B, inner, alg)
            IB.trsm!('R', 'U', 'C', 'N', 1, F1, W, inner, alg)
            m > n && IB.gemm!('C', 'N', -1, L2, B, 1, W, inner, alg)
            IB.trsm!('L', 'L', 'C', 'U', 1, F1, W, inner, alg)
            W = [W; B]
        else
            IB.trsm!('L', 'L', 'C', 'U', 1, F1, B, inner, alg)
            IB.trsm!('L', 'L', 'C', 'U', 1, F1, W, inner, alg)
            IB.gemm!('N', 'C', -1, B, U2, 1, W, inner, alg)
            IB.trsm!('R', 'U', 'C', 'N', 1, F1, W, inner, alg)
            W = [W B]
        end
        for j in k:-1:1
            W[[j, ipiv[j]], :] = W[[ipiv[j], j], :]
        end
        @test bits_equal(F̄, W)
        # The cotangent: <L̄, dL> + <Ū, dU> = <Ā, dA> in a higher precision,
        # with the tangents of the trapezoidal factors from those of the
        # leading block.
        R = reference_type(T)
        Fr = R.(F)
        L1, U1 = UnitLowerTriangular(Fr[1:k, 1:k]), UpperTriangular(Fr[1:k, 1:k])
        dA = R.(test_randn(rng, T, m, n))
        PdA = copy(dA)
        for j in 1:k
            PdA[[j, ipiv[j]], :] = PdA[[ipiv[j], j], :]
        end
        Z = L1 \ PdA[1:k, 1:k] / U1
        dL1, dU1 = L1 * tril(Z, -1), triu(Z) * U1
        dL = [dL1; (PdA[(k + 1):m, 1:k] - Fr[(k + 1):m, 1:k] * dU1) / U1]
        dU = [dU1 L1 \ (PdA[1:k, (k + 1):n] - dL1 * Fr[1:k, (k + 1):n])]
        F̄r = R.(F̄0)
        lhs = real(dot(tril(F̄r, -1)[:, 1:k], dL)) + real(dot(triu(F̄r)[1:k, :], dU))
        rhs = real(dot(R.(F̄), dA))
        @test abs(lhs - rhs) <= 64 * (m + n) * eps(real(T)) *
                                (norm(F̄r) * (norm(dL) + norm(dU)) + norm(R.(F̄)) * norm(dA))
    end
end

@testitem "getrf_pullback!: agreement with dual numbers, errors and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils,
] begin
    using ForwardDiff: Dual, partials
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5111)
    struct GetrfTag end
    for (m, n) in ((1, 1), (4, 4), (11, 11), (7, 3), (3, 7))
        A = randn(rng, m, n)
        dA = randn(rng, m, n)
        k = min(m, n)
        Fd, ipiv = Dual{GetrfTag}.(A, dA), zeros(Int, k)
        @test IB.getrf!(Fd, ipiv, IB.Reference())[3] == 0
        F = map(x -> x.value, Fd)
        dF = map(x -> partials(x, 1), Fd)
        F̄ = randn(rng, m, n)
        ws = zeros(UInt8, IB.getrf_pullback_workspace_size(Float64, m, n))
        Ā = IB.getrf_pullback!(F, ipiv, copy(F̄), ws)
        # The tangent of the stored factors: the strictly lower part of dL
        # and the upper part of dU, in the layout of F.
        lhs, rhs = dot(F̄, dF), dot(Ā, dA)
        @test abs(lhs - rhs) <= 256 * (m + n) * eps() * (norm(F̄) * norm(dF) + abs(lhs))
    end
    ws = zeros(UInt8, 1 << 16)
    F̄ = ones(3, 3)
    @test_throws DimensionMismatch IB.getrf_pullback!(ones(3, 2), [1, 2], ones(2, 3), ws)
    @test_throws DimensionMismatch IB.getrf_pullback!(ones(3, 2), [1, 2, 3], ones(3, 2), ws)
    @test_throws DimensionMismatch IB.getrf_pullback!(ones(3, 3), [1, 2], F̄, ws)
    @test_throws ArgumentError IB.getrf_pullback!(ones(3, 3), [1, 2, 4], F̄, ws)
    @test_throws ArgumentError IB.getrf_pullback!(ones(2, 3), [1, 3], ones(2, 3), ws)
    @test_throws ArgumentError IB.getrf_pullback!(ones(3, 3), Int32[1, 2, 3], F̄, ws)
    @test_throws ArgumentError IB.getrf_pullback!(ones(3, 3), [1, 2, 3], F̄, UInt8[])
    @test F̄ == ones(3, 3)
    for (m, n) in ((0, 0), (0, 3), (3, 0))
        E = fill(NaN, m, n)
        @test IB.getrf_pullback!(zeros(m, n), Int[], E, ws) === E
    end
    @test_throws ArgumentError IB.getrf_pullback_workspace_size(Float64, -1, 2)
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.getrf_pullback!, M, Vector{Int}, M, Vector{UInt8}))
    end
end

@testitem "getrs_pullback!: the stated composition and the cotangents" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5112)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (n, r) in ((1, 1), (5, 2), (21, 8), (70, 3)),
        tr in ('N', 'T', 'C'), alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast()),
        β in (zero(T), T(0.5))

        M = test_randn(rng, T, n, n) + T(n) * I
        F, ipiv = copy(M), zeros(Int, n)
        @test IB.getrf!(F, ipiv)[3] == 0
        X = IB.getrs!(tr, F, ipiv, test_randn(rng, T, n, r))
        X̄0 = test_randn(rng, T, n, r)
        F̄0 = iszero(β) ? fill(T(NaN), n, n) : test_randn(rng, T, n, n)
        ws = zeros(UInt8, IB.getrs_pullback_workspace_size(T, n, r, alg))
        F̄ = copy(F̄0)
        X̄ = IB.getrs_pullback!(tr, F, ipiv, X, copy(X̄0), β, F̄, ws, alg)
        # The stated composition.
        inner = zeros(UInt8, 1 << 20)
        # Fast runs the Fast products; the others the default ones, whose
        # bits the workspace does not change.
        p = alg isa Union{IB.Reference,IB.Fast} ? alg : IB.default_algorithm(IB.trmm!, T)
        tconj = T <: Complex && tr == 'T'
        t = tr == 'N' ? 'N' : 'C'
        Xe, X̄e = tconj ? (conj.(X), conj.(X̄0)) : (copy(X), copy(X̄0))
        IB.getrs!(t == 'N' ? 'C' : 'N', F, ipiv, X̄e, inner, alg)
        first_, second = t == 'N' ? (X̄e, Xe) : (Xe, X̄e)
        V = copy(first_)
        for j in 1:n
            V[[j, ipiv[j]], :] = V[[ipiv[j], j], :]
        end
        Y = IB.trmm!('L', 'U', 'N', 'N', 1, F, copy(second), inner, p)
        eF = copy(F̄0)
        Fv = eF[2:n, 1:(n - 1)]
        IB.gemmt!('L', 'N', 'C', -1, V[2:n, :], Y[1:(n - 1), :], β, Fv, inner, alg)
        eF[2:n, 1:(n - 1)] .= Fv
        IB.trmm!('L', 'L', 'C', 'U', 1, F, V, inner, p)
        IB.gemmt!('U', 'N', 'C', -1, V, second, β, eF, inner, alg)
        tconj && (X̄e .= conj.(X̄e))
        @test bits_equal(X̄, X̄e)
        @test bits_equal(F̄, eF)
        # The cotangents: <X̄, dX> = <F̄, dF> + <B̄, dB> in a higher precision,
        # for directions of the factors in their packed layout.
        R = reference_type(T)
        Fr = R.(F)
        L, U = UnitLowerTriangular(Fr), UpperTriangular(Fr)
        dF = R.(test_randn(rng, T, n, n))
        dB = R.(test_randn(rng, T, n, r))
        unpermute(Z) = (Z = copy(Z);
                        for j in n:-1:1
                            Z[[j, ipiv[j]], :] = Z[[ipiv[j], j], :]
                        end;
                        Z)
        Mr = unpermute(L * U)
        dM = unpermute(tril(dF, -1) * U + L * triu(dF))
        opM, opdM = tr == 'N' ? (Mr, dM) : tr == 'T' ? (transpose(Mr), transpose(dM)) :
                                           (adjoint(Mr), adjoint(dM))
        Xr = opM \ (opM * R.(X))
        dX = opM \ (dB - opdM * Xr)
        gF = iszero(β) ? R.(F̄) : R.(F̄) - β * R.(F̄0)
        lhs = real(dot(R.(X̄0), dX))
        rhs = real(dot(gF, dF)) + real(dot(R.(X̄), dB))
        scale_ = norm(R.(X̄0)) * norm(dX) + norm(gF) * norm(dF) + norm(R.(X̄)) * norm(dB)
        @test abs(lhs - rhs) <= 64 * (n + r) * eps(real(T)) * scale_
    end
end

@testitem "getrs_pullback!: errors and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    F, ipiv = [2.0 1 0; 0.5 2 1; 0 0.5 2], [1, 2, 3]
    X̄, F̄ = ones(3, 2), zeros(3, 3)
    @test_throws DimensionMismatch IB.getrs_pullback!('N', F, ipiv, ones(3, 2), ones(2, 2), 0,
                                                      F̄, ws)
    @test_throws DimensionMismatch IB.getrs_pullback!('N', F, [1, 2], ones(3, 2), X̄, 0, F̄, ws)
    @test_throws ArgumentError IB.getrs_pullback!('X', F, ipiv, ones(3, 2), X̄, 0, F̄, ws)
    @test_throws ArgumentError IB.getrs_pullback!('N', F, [1, 2, 5], ones(3, 2), X̄, 0, F̄, ws)
    @test_throws ArgumentError IB.getrs_pullback!('N', F, ipiv, ones(3, 2), ones(Float32, 3, 2),
                                                  0, F̄, ws)
    @test_throws ArgumentError IB.getrs_pullback!('N', F, ipiv, ones(3, 2), X̄, 0, F̄, UInt8[])
    @test X̄ == ones(3, 2) && F̄ == zeros(3, 3)
    @test_throws ArgumentError IB.getrs_pullback_workspace_size(Float64, 3, -1)
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.getrs_pullback!, Char, M, Vector{Int}, M, M, T, M,
                                  Vector{UInt8}))
    end
end

@testitem "potrf_pullback!, getrf_pullback!: reverse passes through the solves agree with duals" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using ForwardDiff: Dual, partials, value
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5113)
    struct ChainTag end
    dual(v, d) = Dual{ChainTag}(v, d)
    # X = A⁻¹ B through potrf! and potrs!: the reverse pass runs
    # potrs_pullback! into the cotangent of the factor and potrf_pullback!
    # from it to the cotangent of A.
    for n in (1, 6, 15), r in (1, 4), uplo in ('L', 'U')
        Y = randn(rng, n, n)
        A = Y * Y' + n * I
        mask = triangle_mask(n, uplo, false)
        dAt = randn(rng, n, n) .* mask
        dA = Matrix(Symmetric(dAt, uplo == 'L' ? :L : :U))
        B, dB = randn(rng, n, r), randn(rng, n, r)
        Fd = dual.(A, dA)
        IB.potrf!(uplo, Fd, IB.Reference())
        Xd = IB.potrs!(uplo, Fd, dual.(B, dB), IB.Reference())
        F, X, dX = value.(Fd), value.(Xd), map(x -> partials(x, 1), Xd)
        X̄ = randn(rng, n, r)
        F̄ = zeros(n, n)
        B̄ = IB.potrs_pullback!(uplo, F, X, copy(X̄), 0.0, F̄,
                               zeros(UInt8, IB.potrs_pullback_workspace_size(Float64, n, r)))
        Ā = IB.potrf_pullback!(uplo, F, F̄, zeros(UInt8, IB.potrf_pullback_workspace_size(Float64, n)))
        lhs, rhs = dot(X̄, dX), dot(Ā .* mask, dAt) + dot(B̄, dB)
        @test abs(lhs - rhs) <= 1024 * n * eps() * (norm(X̄) * norm(dX) + abs(lhs))
    end
    # X = op(M)⁻¹ B through getrf! and getrs!.
    for n in (1, 6, 15), r in (1, 4), tr in ('N', 'T')
        M = randn(rng, n, n) + n * I
        dM = randn(rng, n, n)
        B, dB = randn(rng, n, r), randn(rng, n, r)
        Fd, ipiv = dual.(M, dM), zeros(Int, n)
        IB.getrf!(Fd, ipiv, IB.Reference())
        Xd = IB.getrs!(tr, Fd, ipiv, dual.(B, dB), IB.Reference())
        F, X, dX = value.(Fd), value.(Xd), map(x -> partials(x, 1), Xd)
        X̄ = randn(rng, n, r)
        F̄ = zeros(n, n)
        B̄ = IB.getrs_pullback!(tr, F, ipiv, X, copy(X̄), 0.0, F̄,
                               zeros(UInt8, IB.getrs_pullback_workspace_size(Float64, n, r)))
        M̄ = IB.getrf_pullback!(F, ipiv, F̄,
                               zeros(UInt8, IB.getrf_pullback_workspace_size(Float64, n, n)))
        lhs, rhs = dot(X̄, dX), dot(M̄, dM) + dot(B̄, dB)
        @test abs(lhs - rhs) <= 1024 * n * eps() * (norm(X̄) * norm(dX) + abs(lhs))
    end
end

@testitem "trtri_pullback!, potri_pullback!: compositions and cotangents" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5114)
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 2, 9, 27), uplo in ('L', 'U'),
        alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, T), IB.Fast())

        lower = uplo == 'L'
        full = triangle_mask(n, uplo, false)
        # Fast runs the Fast products; the others the default ones, whose
        # bits the workspace does not change.
        p = alg isa Union{IB.Reference,IB.Fast} ? alg : IB.default_algorithm(IB.trmm!, T)
        R = reference_type(T)
        for diag in ('N', 'U')
            unit = diag == 'U'
            mask = triangle_mask(n, uplo, unit)
            A = test_randn(rng, T, n, n) ./ sqrt(real(T)(n)) + T(3)I
            X = copy(A)
            @test IB.trtri!(uplo, diag, X)[2] == 0
            X[.!full] .= T(NaN)
            unit && (X[diagind(X)] .= T(NaN))
            X̄0 = test_randn(rng, T, n, n)
            ws = zeros(UInt8, IB.trtri_pullback_workspace_size(T, n, alg))
            X̄ = IB.trtri_pullback!(uplo, diag, X, copy(X̄0), ws, alg)
            @test bits_equal(X̄[.!mask], X̄0[.!mask])
            W = ifelse.(mask, X̄0, zero(T))
            inner = zeros(UInt8, 1 << 20)
            IB.trmm!('L', uplo, 'C', diag, 1, X, W, inner, p)
            IB.trmm!('R', uplo, 'C', diag, 1, X, W, inner, p)
            @test bits_equal(X̄[mask], -W[mask])
            # <X̄, dX> = <Ā, dA> with dX = -X dA X, in a higher precision.
            Xr = R.(ifelse.(full, X, zero(T)))
            unit && (Xr[diagind(Xr)] .= one(R))
            dA = R.(test_randn(rng, T, n, n) .* mask)
            dX = -Xr * dA * Xr
            lhs = real(dot(R.(X̄0) .* mask, dX))
            rhs = real(dot(R.(X̄) .* mask, dA))
            @test abs(lhs - rhs) <= 16 * n * eps(real(T)) *
                                    (norm(R.(X̄0) .* mask) * norm(dX) + norm(R.(X̄) .* mask) * norm(dA))
        end
        Y = test_randn(rng, T, n, n)
        F = Y * Y' + T(n) * I
        @test IB.potrf!(uplo, F)[2] == 0
        F[.!full] .= T(NaN)
        C̄0 = test_randn(rng, T, n, n)
        ws = zeros(UInt8, IB.potri_pullback_workspace_size(T, n, alg))
        C̄ = IB.potri_pullback!(uplo, F, copy(C̄0), ws, alg)
        @test bits_equal(C̄[.!full], C̄0[.!full])
        H = [i == j ? T(2 * real(C̄0[i, i])) : full[i, j] ? C̄0[i, j] : conj(C̄0[j, i])
             for i in 1:n, j in 1:n]
        inner = zeros(UInt8, 1 << 20)
        if lower
            IB.trsm!('L', 'L', 'N', 'N', 1, F, H, inner, alg)
            IB.trsm!('L', 'L', 'C', 'N', 1, F, H, inner, alg)
            IB.trsm!('R', 'L', 'C', 'N', 1, F, H, inner, alg)
        else
            IB.trsm!('L', 'U', 'C', 'N', 1, F, H, inner, alg)
            IB.trsm!('R', 'U', 'N', 'N', 1, F, H, inner, alg)
            IB.trsm!('R', 'U', 'C', 'N', 1, F, H, inner, alg)
        end
        @test bits_equal(C̄[full], -H[full])
        # <C̄, dC> = <F̄, dF> with dC = -C dA C, in a higher precision.
        Fm = R.(ifelse.(full, F, zero(T)))
        dF = R.(test_randn(rng, T, n, n) .* full)
        A, dA = lower ? (Fm * Fm', dF * Fm' + Fm * dF') : (Fm' * Fm, dF' * Fm + Fm' * dF)
        Cm = inv(A)
        dC = -Cm * dA * Cm
        C̄t = R.(ifelse.(full, C̄0, zero(T)))
        for i in 1:n
            C̄t[i, i] = real(C̄t[i, i])
        end
        lhs = real(dot(C̄t, dC))
        rhs = real(dot(R.(C̄) .* full, dF))
        @test abs(lhs - rhs) <= 64 * n * eps(real(T)) *
                                (norm(C̄t) * norm(dC) + norm(R.(C̄) .* full) * norm(dF))
    end
end

@testitem "trtri_pullback!, potri_pullback!: errors and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    X̄ = ones(3, 3)
    for f in (IB.potri_pullback!,), g in (IB.trtri_pullback!,)
        @test_throws DimensionMismatch f('L', ones(3, 3), ones(3, 2), ws)
        @test_throws ArgumentError f('X', ones(3, 3), X̄, ws)
        @test_throws ArgumentError f('L', ones(3, 3), X̄, UInt8[])
        @test_throws DimensionMismatch g('L', 'N', ones(3, 3), ones(2, 3), ws)
        @test_throws ArgumentError g('L', 'X', ones(3, 3), X̄, ws)
        @test_throws ArgumentError g('L', 'N', [1 0; 0 1], [1 0; 0 1], ws)
    end
    @test X̄ == ones(3, 3)
    @test_throws ArgumentError IB.trtri_pullback_workspace_size(Float64, -1)
    @test_throws ArgumentError IB.potri_pullback_workspace_size(Float64, -1)
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.trtri_pullback!, Char, Char, M, M, Vector{UInt8}))
        @test isempty(allocations(IB.potri_pullback!, Char, M, M, Vector{UInt8}))
    end
end

@testitem "trsm_pullback!, trmm_pullback!: α == 0 on rectangular right sides and the compute type of the scaling" tags = [:compositions] setup = [
    TestUtils, PullbackCases,
] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    # α == 0 scales the triangle of the order of the side, for a B of other
    # rows and none, and reads neither A nor X.
    for f in (IB.trsm_pullback!, IB.trmm_pullback!), (m, n) in ((2, 3), (0, 3), (5, 3)),
        uplo in ('U', 'L'), diag in ('N', 'U'), alg in (IB.Reference(), IB.default_algorithm(IB.gemm!, Float64))

        Ā0 = [Float64(i + 2j) for i in 1:3, j in 1:3]
        Ā = copy(Ā0)
        X̄ = fill(NaN, m, n)
        f('R', uplo, 'N', diag, 0, fill(NaN, 3, 3), fill(NaN, m, n), X̄, 0.5, Ā, ws, alg)
        mask = triangle_mask(3, uplo, diag == 'U')
        @test bits_equal(X̄, zeros(m, n))
        @test bits_equal(Ā[mask], 0.5 .* Ā0[mask]) && bits_equal(Ā[.!mask], Ā0[.!mask])
    end
    # The cotangent of B is scaled in the compute type and rounded once: a
    # widened Float16 call and a Float32 cotangent among Float64 arrays.
    for f in (IB.trsm_pullback!, IB.trmm_pullback!)
        X̄ = f('L', 'U', 'N', 'N', Float32(2)^-25, Float16[1;;], Float16[1;;], Float16[4096;;], 0,
              Float16[0;;], ws, IB.Widened{Float32}(IB.Reference()))
        @test X̄ == Float16[2.0^-13;;]
        X̄ = f('L', 'U', 'N', 'N', 2.0^-150, [1.0;;], [1.0;;], Float32[2.0f0^100;;], 0, [0.0;;], ws,
              IB.Reference())
        @test X̄ == Float32[2.0f0^-50;;]
    end
end

@testitem "compositions: a compute type that is not a bits type takes arrays of its own" tags = [:compositions] setup = [
    TestUtils,
] begin
    const IB = InnerBLAS
    # BigFloat compositions keep their intermediates in arrays that the call
    # allocates; on small integers both types are exact, so the results
    # equal those of Float64. The factorizations and their pullbacks take
    # the types of `factorization_supported` only.
    M(T) = T[2 1 0; 1 3 1; 0 1 2]
    N(T) = T[1 0 2; -1 1 0; 0 2 1]
    L(T) = T[2 0 0; 1 2 0; 0 1 2]
    calls = ("sycong!" => (T, ws) -> IB.sycong!('U', 'N', 'U', 1, M(T), N(T), 0, ones(T, 3, 3), ws),
             "hecong!" => (T, ws) -> IB.hecong!('L', 'C', 'U', 2, M(T), N(T), 1, ones(T, 3, 3), ws),
             "sycong! Split" => (T, ws) -> IB.sycong!('U', 'T', 'L', 1, M(T), N(T), 0,
                                                       ones(T, 3, 3), ws,
                                                       IB.Split(IB.Reference())),
             "sy2cong!" => (T, ws) -> IB.sy2cong!('U', 'N', 'U', 1, M(T), N(T), N(T)', 0,
                                                  ones(T, 3, 3), ws),
             "pocong!" => (T, ws) -> IB.pocong!('U', 'L', 1, L(T), N(T), 0, ones(T, 3, 3), ws),
             "gemm3!" => (T, ws) -> IB.gemm3!('L', 'N', 'N', 1, M(T), N(T), M(T), 0,
                                              ones(T, 3, 3), ws),
             "gemmw!" => (T, ws) -> IB.gemmw!('N', 'N', 1, M(T), T[1, -2, 3], N(T), 0,
                                              ones(T, 3, 3), ws),
             "syrkw!" => (T, ws) -> IB.syrkw!('U', 'N', 1, N(T), T[1, 2, 1], 0, ones(T, 3, 3), ws),
             "sygst!" => (T, ws) -> IB.sygst!(2, 'L', M(T), L(T), ws),
             "symm_pullback_a!" => (T, ws) -> IB.symm_pullback_a!('L', 'U', 1, M(T), N(T), 0,
                                                                  zeros(T, 3, 3), ws),
             "syrk_pullback!" => (T, ws) -> IB.syrk_pullback!('U', 'N', 1, M(T), N(T), 0,
                                                              zeros(T, 3, 3), ws),
             "gemm_pullback_a!" => (T, ws) -> IB.gemm_pullback_a!('N', 'T', 1, complex.(M(T)),
                                                                  complex.(N(T)), 0,
                                                                  zeros(Complex{T}, 3, 3), ws,
                                                                  IB.Reference()))
    for (name, call) in calls
        @testset "$name" begin
            got = call(BigFloat, zeros(UInt8, 1 << 16))
            expected = call(Float64, zeros(UInt8, 1 << 16))
            @test real(eltype(got)) === BigFloat
            @test got == expected
        end
    end
end

@testitem "pullbacks: the cotangents of the scalars as the guide states them" tags = [:other] setup = [
    TestUtils,
] begin
    using ForwardDiff: Dual, partials, value
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5115)
    struct ScalarTag end
    dual(v, d) = Dual{ScalarTag}(v, d)
    tangent(X) = map(x -> partials(x, 1), X)
    # gemm!: the tangent of C in dα and dβ against dotc(P, C̄) and dotc(C₀, C̄).
    for (m, n, k) in ((1, 1, 1), (4, 3, 5))
        A, B, C0 = randn(rng, m, k), randn(rng, k, n), randn(rng, m, n)
        α, β, dα, dβ = 0.75, -0.5, randn(rng), randn(rng)
        C = IB.gemm!('N', 'N', dual(α, dα), dual.(A, 0.0), dual.(B, 0.0), dual(β, dβ),
                     dual.(C0, 0.0), IB.Reference())
        C̄ = randn(rng, m, n)
        P = IB.gemm!('N', 'N', 1.0, A, B, 0.0, zeros(m, n))
        ᾱ, β̄ = IB.dotc(vec(P), vec(C̄)), IB.dotc(vec(C0), vec(C̄))
        @test dot(C̄, tangent(C)) ≈ ᾱ * dα + β̄ * dβ rtol = 1e-12
    end
    # A complex α of gemm!: d L = Re(conj(ᾱ) dα) with ᾱ = dotc(P, C̄).
    A, B = randn(rng, ComplexF64, 3, 2), randn(rng, ComplexF64, 2, 4)
    C̄ = randn(rng, ComplexF64, 3, 4)
    P = A * B
    ᾱ = IB.dotc(vec(P), vec(C̄))
    for dα in (1.0 + 0im, 0.0 + 1im)
        @test real(dot(C̄, dα * P)) ≈ real(conj(ᾱ) * dα) rtol = 1e-12
    end
    # trsm!: dotc(Z, X̄) with Z the solution with α = 1, on both sides.
    for side in ('L', 'R'), (m, n) in ((1, 1), (5, 3))
        k = side == 'L' ? m : n
        A = triu(randn(rng, k, k)) + 3I
        B = randn(rng, m, n)
        α, dα = 1.25, randn(rng)
        X = IB.trsm!(side, 'U', 'N', 'N', dual(α, dα), dual.(A, 0.0), dual.(B, 0.0),
                     IB.Reference())
        X̄ = randn(rng, m, n)
        Z = IB.trsm!(side, 'U', 'N', 'N', 1.0, A, copy(B), IB.Reference())
        @test dot(X̄, tangent(X)) ≈ IB.dotc(vec(Z), vec(X̄)) * dα rtol = 1e-12
    end
end

@testitem "geqrf_pullback!: the stated composition and agreement with dual numbers" tags = [:compositions] setup = [
    TestUtils,
] begin
    using ForwardDiff: Dual, partials
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5120)
    struct QRTag end
    # The column steps of geqrf! with generic arithmetic, which dual numbers
    # differentiate.
    function qr_loops!(A, tau)
        m, n = size(A)
        T = eltype(A)
        for j in 1:min(m, n)
            x = view(A, (j + 1):m, j)
            xnorm = m > j ? sqrt(sum(abs2, x)) : zero(real(T))
            beta, t, s = IB.householder(A[j, j], xnorm)
            tau[j] = t
            iszero(t) && continue
            x .*= s
            A[j, j] = beta
            for c in (j + 1):n
                w = conj(A[j, c]) + sum(conj(A[i, c]) * A[i, j] for i in (j + 1):m; init=zero(T))
                A[j, c] -= conj(t) * conj(w)
                A[(j + 1):m, c] .-= conj(t) * conj(w) .* A[(j + 1):m, j]
            end
        end
        return A, tau
    end
    dual(a::Real, d) = Dual{QRTag}(a, d)
    dual(a::Complex, d) = complex(dual(real(a), real(d)), dual(imag(a), imag(d)))
    tangent(z::Real) = partials(z, 1)
    tangent(z::Complex) = complex(partials(real(z), 1), partials(imag(z), 1))
    # The composition of the docstring, step by step with the public kernels:
    # the column steps last:-1:first with the columns to the right ending at
    # `right`, and the cotangent of tau[j] in τs[j - off].
    function columns!(S, G, F, tau, τs, off, last, first, right, alg)
        T = eltype(S)
        m = size(S, 1)
        product = alg isa IB.Unblocked ? alg.product : IB.Reference()
        update = alg isa IB.Unblocked ? alg.update : IB.Reference()
        for j in last:-1:first
            t = tau[j]
            if iszero(t)
                S[j:m, j] = F[j:m, j]
                continue
            end
            u = [one(T); F[(j + 1):m, j]]
            tbar = τs[j - off]
            if j < right
                Sv, Gv = view(S, j:m, (j + 1):right), view(G, j:m, (j + 1):right)
                z, y = zeros(T, right - j), zeros(T, right - j)
                IB.gemv!('C', 1, Sv, u, 0, z, product)
                IB.gemv!('C', 1, Gv, u, 0, y, product)
                IB.gerc!(-t, u, z, Sv, update)
                z .= conj(one(T) - t * real(IB.dotc(u, u, IB.Reference()))) .* z
                tbar -= IB.dotc(z, y, IB.Reference())
                if m > j
                    IB.gemv!('N', -t, G[(j + 1):m, (j + 1):right], z, 1,
                             view(G, (j + 1):m, j), product)
                    IB.gemv!('N', -conj(t), S[(j + 1):m, (j + 1):right], y, 1,
                             view(G, (j + 1):m, j), product)
                end
                IB.gerc!(-t, u, y, Gv, update)
            end
            β = real(F[j, j])
            γ = -β * t
            v̄ = G[(j + 1):m, j]
            c = m > j ? -IB.dotc(v̄, u[2:end], IB.Reference()) / γ : zero(T)
            βbar = real(G[j, j]) - real(c) + real(conj(tbar) * (one(T) - t)) / β
            G[j, j] = conj(c) - tbar / β + βbar * (one(T) - t)
            S[j, j] = β * (one(T) - t)
            G[(j + 1):m, j] = v̄ ./ conj(γ) .- (βbar * t) .* u[2:end]
            S[(j + 1):m, j] = -(β * t) .* u[2:end]
        end
    end
    function expected(F, tau, F̄, τ̄, alg)
        T = eltype(F)
        m, n = size(F)
        k = min(m, n)
        S = [i <= j ? F[i, j] : zero(T) for i in 1:m, j in 1:n]
        G = copy(F̄)
        alg isa IB.Blocked || (columns!(S, G, F, tau, τ̄, 0, k, 1, n, alg); return G)
        panel = alg.panel
        product = panel isa IB.Unblocked ? panel.product : IB.Reference()
        update = panel isa IB.Unblocked ? panel.update : IB.Reference()
        fc = T <: Complex ? 'C' : 'T'
        # The trailing matrix of the panel below the crossover, then the
        # blocks before it from the last.
        jc = 1
        while jc <= k && k - jc + 1 > alg.crossover
            jc += alg.nb
        end
        jc <= k && columns!(S, G, F, tau, τ̄, 0, k, jc, n, panel)
        j0 = jc - alg.nb
        while j0 >= 1
            j1 = min(j0 + alg.nb - 1, k)
            kb, rows = j1 - j0 + 1, m - j0 + 1
            tb = τ̄[j0:j1]
            if j1 < n
                V = [r == q ? one(T) : r > q ? F[j0 + r - 1, j0 + q - 1] : zero(T)
                     for r in 1:rows, q in 1:kb]
                τb = tau[j0:j1]
                # T as geqrf! forms it.
                Tm = zeros(T, kb, kb)
                for i in 1:kb
                    iszero(τb[i]) && continue
                    Tm[i, i] = τb[i]
                    for q in 1:(i - 1)
                        Tm[q, i] = IB.scale(-τb[i], conj(V[i, q]))
                    end
                    i > 1 || continue
                    rows > i && IB.gemv!(fc, -τb[i], V[(i + 1):rows, 1:(i - 1)],
                                         V[(i + 1):rows, i], 1, view(Tm, 1:(i - 1), i), product)
                    IB.trmv!('U', 'N', 'N', Tm[1:(i - 1), 1:(i - 1)], view(Tm, 1:(i - 1), i),
                             alg.solve)
                end
                SK, GK = view(S, j0:m, (j1 + 1):n), view(G, j0:m, (j1 + 1):n)
                X, Y = zeros(T, n - j1, kb), zeros(T, n - j1, kb)
                T̄ = zeros(T, kb, kb)
                V̄ = zeros(T, rows, kb)
                IB.gemm!(fc, 'N', 1, SK, V, 0, X, alg.update)
                IB.trmm!('R', 'U', fc, 'N', 1, Tm, X, alg.solve)
                IB.gemm!('N', fc, -1, V, X, 1, SK, alg.update)
                IB.gemm!(fc, 'N', 1, SK, V, 0, X, alg.update)
                IB.gemm!(fc, 'N', 1, GK, V, 0, Y, alg.update)
                IB.gemm!(fc, 'N', -1, X, Y, 0, T̄, alg.update)
                IB.trmm!('R', 'U', 'N', 'N', 1, Tm, X, alg.solve)
                IB.trmm!('R', 'U', fc, 'N', 1, Tm, Y, alg.solve)
                IB.gemm!('N', 'N', -1, GK, X, 0, V̄, alg.update)
                IB.gemm!('N', 'N', -1, SK, Y, 1, V̄, alg.update)
                IB.gemm!('N', fc, -1, V, Y, 1, GK, alg.update)
                for q in 1:kb, r in (q + 1):rows
                    G[j0 + r - 1, j0 + q - 1] += V̄[r, q]
                end
                for i in kb:-1:1
                    t = τb[i]
                    iszero(t) && continue
                    tb[i] += T̄[i, i]
                    i > 1 || continue
                    h = i - 1
                    c = conj.(V[i, 1:h])
                    rows > i && IB.gemv!(fc, 1, V[(i + 1):rows, 1:h], V[(i + 1):rows, i], 1,
                                         c, product)
                    q = copy(c)
                    IB.trmv!('U', 'N', 'N', Tm[1:h, 1:h], q, alg.solve)
                    tb[i] -= IB.dotc(q, T̄[1:h, i], IB.Reference())
                    q = -conj(t) .* T̄[1:h, i]
                    for col in 1:h, r in 1:col
                        T̄[r, col] += q[r] * conj(c[col])
                    end
                    IB.trmv!('U', fc, 'N', Tm[1:h, 1:h], q, alg.solve)
                    rows > i && IB.gemv!('N', 1, V[(i + 1):rows, 1:h], q, 1,
                                         view(G, (j0 + i):m, j0 + i - 1), product)
                    IB.gerc!(1, V[i:rows, i], q, view(G, (j0 + i - 1):m, j0:(j0 + h - 1)),
                             update)
                end
            end
            columns!(S, G, F, tau, tb, j0 - 1, j1, j0, j1, panel)
            j0 -= alg.nb
        end
        return G
    end
    # Blocked algorithms of narrow blocks, so that the sizes below have
    # several blocks, and one wider than every size.
    blocked(T, nb, crossover=0) =
        (b = IB.blocked_geqrf(T); IB.Blocked(nb, b.update, b.solve, b.panel; crossover))
    sizes = ((1, 1), (1, 4), (4, 1), (2, 2), (3, 3), (5, 3), (3, 5), (8, 8), (13, 9), (9, 13))
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in sizes,
        alg in (IB.Reference(), IB.default_algorithm(IB.geqrf!, zeros(T, 0, 0), T[]),
                IB.vectorized_geqrf(T), blocked(T, 2), blocked(T, 3), blocked(T, 16),
                blocked(T, 2, 3), IB.blocked_geqrf(T))

        k = min(m, n)
        A = test_randn(rng, T, m, n)
        F, tau = IB.geqrf!(copy(A), zeros(T, k))
        F̄0, τ̄ = test_randn(rng, T, m, n), test_randn(rng, T, k)
        ws = zeros(UInt8, IB.geqrf_pullback_workspace_size(T, m, n, alg))
        τ̄0 = copy(τ̄)
        Ā = IB.geqrf_pullback!(F, tau, copy(F̄0), τ̄, ws, alg)
        @test τ̄ == τ̄0
        @test bits_equal(Ā, expected(F, tau, F̄0, τ̄, alg))
        # A blocked pullback agrees with the unblocked one of its panel, and
        # one block without columns to its right gives the panel's bits.
        if alg isa IB.Blocked
            wp = zeros(UInt8, IB.geqrf_pullback_workspace_size(T, m, n, alg.panel))
            Āp = IB.geqrf_pullback!(F, tau, copy(F̄0), τ̄, wp, alg.panel)
            @test norm(Ā - Āp) <= 64 * (m + n) * eps(real(T)) * norm(Āp)
            (alg.nb >= n && m >= n || alg.crossover >= k) && @test bits_equal(Ā, Āp)
        end
        # The tangent of the factors from dual numbers in Float64 or
        # ComplexF64 at the same A: <F̄, dF> + <τ̄, dτ> = <Ā, dA>.
        alg isa IB.Reference || continue
        C = T <: Complex ? ComplexF64 : Float64
        dA = test_randn(rng, C, m, n)
        Fd, τd = qr_loops!(dual.(C.(A), dA), Vector{typeof(dual(zero(C), zero(C)))}(undef, k))
        dF, dτ = tangent.(Fd), tangent.(τd)
        lhs = real(dot(C.(F̄0), dF) + dot(C.(τ̄), dτ))
        rhs = real(dot(C.(Ā), dA))
        scale = norm(F̄0) * norm(dF) + norm(τ̄) * norm(dτ) + norm(Ā) * norm(dA)
        @test abs(lhs - rhs) <= 64 * (m + n) * eps(real(T)) * scale
    end
    # A matrix that is already upper triangular with a real diagonal: every
    # reflector is the identity, the branch that leaves the columns, so the
    # cotangent of A is that of the factors.
    for T in (Float64, ComplexF64)
        A = Matrix{T}(UpperTriangular(test_randn(rng, T, 5, 5)))
        A[diagind(A)] .= real.(diag(A))
        F, tau = IB.geqrf!(copy(A), zeros(T, 5))
        @test F == A && all(iszero, tau)
        F̄0 = test_randn(rng, T, 5, 5)
        ws = zeros(UInt8, IB.geqrf_pullback_workspace_size(T, 5, 5))
        @test IB.geqrf_pullback!(F, tau, copy(F̄0), test_randn(rng, T, 5), ws) == F̄0
    end
end

@testitem "geqrf_pullback!: empty factors, errors and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    for (m, n) in ((0, 0), (0, 3), (3, 0))
        F̄ = fill(NaN, m, n)
        @test IB.geqrf_pullback!(zeros(m, n), Float64[], F̄, Float64[], ws) === F̄
        @test all(isnan, F̄)
    end
    F, tau, F̄, τ̄ = [2.0 1; 0.5 3; 1 1], [1.5, 1.2], ones(3, 2), ones(2)
    @test_throws DimensionMismatch IB.geqrf_pullback!(F, tau, ones(2, 2), τ̄, ws)
    @test_throws DimensionMismatch IB.geqrf_pullback!(F, [1.0], F̄, τ̄, ws)
    @test_throws DimensionMismatch IB.geqrf_pullback!(F, tau, F̄, ones(3), ws)
    @test_throws ArgumentError IB.geqrf_pullback!(big.(F), big.(tau), big.(F̄), big.(τ̄), ws)
    @test_throws ArgumentError IB.geqrf_pullback!(F, tau, F̄, τ̄, UInt8[])
    @test_throws ArgumentError IB.geqrf_pullback!(F, tau, F̄, τ̄, ws,
                                                  IB.default_gemm(Float64))
    @test_throws ArgumentError IB.geqrf_pullback!(F, tau, ones(Int, 3, 2), τ̄, ws)
    @test F̄ == ones(3, 2)
    @test_throws ArgumentError IB.geqrf_pullback_workspace_size(Float64, -1, 2)
    @test_throws ArgumentError IB.geqrf_pullback_workspace_size(Float64, 2, 2,
                                                                IB.default_gemm(Float64))
    # A block wider than every factor: one block, as with the width min(m, n).
    for (m, n) in ((1, 1), (5, 3), (3, 5)), crossover in (0, 2)
        k = min(m, n)
        A = [1.0 + i + 2j + (i == j) * 4 for i in 1:m, j in 1:n]
        results = map((typemax(Int), k)) do nb
            alg = IB.Blocked(nb, IB.Reference(), IB.Reference(); crossover)
            F, tau = copy(A), zeros(k)
            IB.geqrf!(F, tau, zeros(UInt8, IB.geqrf_workspace_size(Float64, m, n, alg)), alg)
            F̄, τ̄ = ones(m, n), ones(k)
            pws = zeros(UInt8, IB.geqrf_pullback_workspace_size(Float64, m, n, alg))
            return (F, IB.geqrf_pullback!(F, tau, F̄, τ̄, pws, alg))
        end
        @test bits_equal(results[1][1], results[2][1])
        @test bits_equal(results[1][2], results[2][2])
    end
    for T in (Float64, ComplexF32)
        M, V = Matrix{T}, Vector{T}
        @test isempty(allocations(IB.geqrf_pullback!, M, V, M, V, Vector{UInt8}))
        for alg in (IB.vectorized_geqrf(T), IB.blocked_geqrf(T))
            @test isempty(allocations(IB.geqrf_pullback!, M, V, M, V, Vector{UInt8},
                                      typeof(alg)))
        end
    end
end

@testitem "pullbacks: the mirrored triangle of a BLAS type has the conjugates of the other one" tags = [:compositions] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5113)
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in 0:40, lower in (true, false)
        W0 = test_randn(rng, T, n + 2, n + 1)
        e = copy(W0)
        for j in 1:n, i in (j + 1):n
            lower ? (e[j, i] = conj(e[i, j])) : (e[i, j] = conj(e[j, i]))
        end
        # A contiguous matrix, a view with a leading dimension beyond the
        # order, and a view with a row step, which takes the scalar loop.
        W = copy(W0)
        IB.mirror_conj!(view(W, 1:n, 1:n), n, lower)
        @test bits_equal(W, e)
        M = W0[1:n, 1:n]
        IB.mirror_conj!(M, n, lower)
        @test bits_equal(M, e[1:n, 1:n])
        if n >= 1
            S = repeat(W0[1:n, 1:n]; inner=(2, 1))
            IB.mirror_conj!(view(S, 1:2:(2n), 1:n), n, lower)
            @test bits_equal(S[1:2:(2n), :], e[1:n, 1:n])
            @test bits_equal(S[2:2:(2n), :], W0[1:n, 1:n])
        end
    end
end

@testitem "Hermitian scalar roles agree across public calls and queries" tags = [:contracts] begin
    using LinearAlgebra: Hermitian
    const IB = InnerBLAS
    A = ComplexF32[1 2im; 3 4]
    invalid = ComplexF64(1, 2.0^-180)
    for alg in (IB.Reference(), IB.Fast(), IB.Widened{Float64}(IB.Reference()))
        ws = zeros(UInt8, max(IB.syrk_workspace_size(ComplexF32, 2, 2, alg),
                              IB.gemmt_workspace_size(ComplexF32, 2, 2, alg)))
        for extra in ((), (ws,), (alg,), (ws, alg))
            C = fill(ComplexF32(-11), 2, 2)
            for (a, b) in ((invalid, 0), (1, invalid))
                @test_throws ArgumentError IB.herk!('U', 'N', a, A, b, C, extra...)
                @test all(==(-11), C)
            end
            @test_throws ArgumentError IB.her2k!('L', 'N', 1, A, A, invalid, C, extra...)
            @test all(==(-11), C)
        end
        @test_throws ArgumentError IB.underflow_weight(IB.herk!, alg, ComplexF32, invalid, 2, 2)
        pws = zeros(UInt8, IB.syrk_pullback_workspace_size(ComplexF32, 2, 2, alg))
        G = similar(A)
        for a in (1, 1 + 0im)
            IB.herk_pullback!('U', 'N', a, A, ones(ComplexF32, 2, 2), 0, G, pws, alg)
            @test G == ComplexF32[2 1; 1 2] * A
        end
    end
    # A complex scalar can lose its imaginary part when narrowed to Float32.
    # Exercise both flags and the wrapper that chooses the Hermitian operation.
    C = fill(ComplexF32(-11), 2, 2)
    x = ones(ComplexF32, 2)
    ws = zeros(UInt8, IB.sycong_workspace_size(ComplexF32, 'C', 2, 2))
    @test_throws ArgumentError IB.her!('L', invalid, x, C)
    @test_throws ArgumentError IB.herkw!('U', 'N', invalid, A, ones(Float32, 2), 0, C, ws)
    @test_throws ArgumentError IB.hecong!('U', 'C', 'L', 1, A, A, invalid, C, ws)
    @test_throws ArgumentError IB.congruence!(1, Hermitian(A), A, invalid, Hermitian(C), ws)
    @test all(==(-11), C)
    alg = IB.Widened{Float64}(IB.Reference())
    for f in (IB.herk!, IB.syrk!, IB.her2k!, IB.syr2k!, IB.gemm!, IB.gemv!)
        dims = f === IB.gemm! ? (2, 2, 2) : (2, 2)
        mu = IB.underflow_weight(f, alg, ComplexF32, 1e39, dims...)
        @test isfinite(mu) && mu == IB.underflow_weight(f, IB.Reference(), ComplexF64, 1e39, dims...)
    end
end

@testitem "Widened workspace queries count compute-precision intermediates" tags = [:contracts] begin
    const IB = InnerBLAS
    for (storage, compute) in ((Float32, Float64), (ComplexF32, ComplexF64))
        alg = IB.Widened{Float64}(IB.Reference())
        for (query, dims) in ((IB.gemmw_workspace_size, (3, 5, 7)),
                              (IB.syrkw_workspace_size, (3, 7)),
                              (IB.gemm_pullback_workspace_size, (3, 5, 7)),
                              (IB.symm_pullback_workspace_size, ('R', 3, 5)),
                              (IB.trmm_pullback_workspace_size, ('L', 3, 5)),
                              (IB.syrk_pullback_workspace_size, (3, 7)),
                              (IB.potrf_pullback_workspace_size, (5,)),
                              (IB.getrf_pullback_workspace_size, (5, 3)),
                              (IB.trtri_pullback_workspace_size, (5,)),
                              (IB.potri_pullback_workspace_size, (5,)))
            @test query(storage, dims..., alg) == query(compute, dims..., alg)
        end
        A, B, C = ones(storage, 3, 7), ones(storage, 7, 5), zeros(storage, 3, 5)
        w = ones(Float32, 7)
        ws = zeros(UInt8, IB.gemmw_workspace_size(storage, 3, 5, 7, alg))
        IB.gemmw!('N', 'N', 1, A, w, B, 0, C, ws, alg)
        @test all(==(7), C)

        # At an identity factor, the Cholesky pullback halves the diagonal
        # and carries the strict lower triangle through unchanged.
        F = storage[1 0; 0 1]
        G = storage[2 9; 3 4]
        ws = zeros(UInt8, IB.potrf_pullback_workspace_size(storage, 2, alg))
        IB.potrf_pullback!('L', F, G, ws, alg)
        @test G == storage[1 9; 3 2]
    end
end
