# Tests of the pullbacks of reverse-mode differentiation: `gemm_pullback_a!`
# and `gemm_pullback_b!` against the `gemm!` calls of their docstring bit for
# bit and against the cotangents in a higher precision, `trsm_pullback!`
# against its stated composition and the cotangents, the agreement of the
# pullbacks with the tangents of dual numbers, the quick paths, the errors
# and allocation.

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
        Ā[mask] .= β .* Ā0[mask]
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
    if tconj
        isone(α) || foreach(j -> IB.scal!(α, view(Xb, :, j)), 1:n)
        Xb .= conj.(Xb)
    else
        isone(α) || foreach(j -> IB.scal!(conj(α), view(Xb, :, j)), 1:n)
    end
    return Xb, Ā
end
end

@testitem "gemm_pullback_a!, gemm_pullback_b!: the gemm! calls and the cotangents" setup = [
    TestUtils, PullbackCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5101)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, n, k) in ((0, 3, 2), (1, 1, 1), (5, 7, 3), (17, 9, 33))

        d0 = IB.default_algorithm(IB.gemm!, T)
        α = T <: Complex ? T(0.5 - 0.25im) : T(0.5)
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'), alg in (IB.Reference(), d0, d0.unpacked),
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

@testitem "gemm_pullback_a!, gemm_pullback_b!: α == 0 and empty products" setup = [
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

@testitem "trsm_pullback!: the stated composition and the cotangents" setup = [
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
            alg in (IB.Reference(), d0), α in (one(T), T <: Complex ? T(0.5 + 0.25im) : T(-1.5)),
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

@testitem "trsm_pullback!: α == 0 reads neither A nor X" setup = [TestUtils, PullbackCases] begin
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

@testitem "gemm_pullback_a!, trsm_pullback!: reverse mode agrees with the tangents of duals" setup = [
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

@testitem "gemm_pullback_a!, gemm_pullback_b!, trsm_pullback!: errors and allocation" setup = [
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
                                                   IB.Vectorized{4,1}())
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
