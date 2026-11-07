# Tests of the product pullbacks with the widened tiled algorithms: the
# cotangents within the storage roundings of those of the widened reference
# for every flag and side; `Widened{F}(Fast())` with the bits of the tiled
# algorithm for arrays of one storage type and of the widened reference for
# other arrays; the rejection by the factorization pullbacks; and the Enzyme
# reverse rules of widened tiled primal calls.

@testsetup module WidenedPullbacks
using InnerBLAS
export pullback_cases, close_to
const IB = InnerBLAS

# Within the roundings of the stores of the blocks of `k` steps, relative to
# the largest element.
function close_to(got, expected, ::Type{T}, k::Integer) where {T}
    scale = maximum(x -> abs(Complex{Float64}(x)), expected; init=0.0) + 1
    err = maximum(abs.(Complex{Float64}.(got) .- Complex{Float64}.(expected)); init=0.0)
    return err <= 16 * (cld(k, 256) + 1) * eps(Float64(real(T)(1))) * scale
end

# (name, kernel call on an algorithm, workspace query on a type and an
# algorithm, output, inner dimension) for the storage type T.
function pullback_cases(rng, randn_t, ::Type{T}) where {T}
    cases = Any[]
    m, n, k = 23, 17, 300
    complex = T <: Complex
    flags = complex ? ('N', 'T', 'C') : ('N', 'T')
    for ta in flags, tb in flags
        A = randn_t(rng, T, ta == 'N' ? (m, k) : (k, m))
        B = randn_t(rng, T, tb == 'N' ? (k, n) : (n, k))
        C̄ = randn_t(rng, T, (m, n))
        Ā0, B̄0 = randn_t(rng, T, size(A)), randn_t(rng, T, size(B))
        push!(cases, ("gemm_pullback_a! $ta$tb",
                      (ws, alg) -> IB.gemm_pullback_a!(ta, tb, T(0.5), B, C̄, T(0.25), copy(Ā0),
                                                       ws, alg),
                      (S, alg) -> IB.gemm_pullback_workspace_size(S, m, n, k, alg), k))
        push!(cases, ("gemm_pullback_b! $ta$tb",
                      (ws, alg) -> IB.gemm_pullback_b!(ta, tb, T(0.5), A, C̄, T(0.25), copy(B̄0),
                                                       ws, alg),
                      (S, alg) -> IB.gemm_pullback_workspace_size(S, m, n, k, alg), k))
    end
    for side in ('L', 'R'), uplo in ('U', 'L')
        kk = side == 'L' ? m : n
        A, B, C̄ = randn_t(rng, T, (kk, kk)), randn_t(rng, T, (m, n)), randn_t(rng, T, (m, n))
        Ā0, B̄0 = randn_t(rng, T, (kk, kk)), randn_t(rng, T, (m, n))
        fs = complex ? ((IB.symm_pullback_a!, IB.symm_pullback_b!),
                        (IB.hemm_pullback_a!, IB.hemm_pullback_b!)) :
             ((IB.symm_pullback_a!, IB.symm_pullback_b!),)
        for (fa, fb) in fs
            push!(cases, ("$fa $side$uplo",
                          (ws, alg) -> fa(side, uplo, T(0.5), B, C̄, T(0.25), copy(Ā0), ws, alg),
                          (S, alg) -> IB.symm_pullback_workspace_size(S, side, m, n, alg),
                          side == 'L' ? n : m))
            push!(cases, ("$fb $side$uplo",
                          (ws, alg) -> fb(side, uplo, T(0.5), A, C̄, T(0.25), copy(B̄0), ws, alg),
                          (S, alg) -> IB.symm_pullback_workspace_size(S, side, m, n, alg), kk))
        end
        for diag in ('N', 'U'), ta in flags
            # Small off-diagonal elements keep the unit-diagonal solves bounded.
            At = randn_t(rng, T, (kk, kk)) ./ T(kk)
            for i in 1:kk
                At[i, i] += T(2)
            end
            X, X̄0 = randn_t(rng, T, (m, n)), randn_t(rng, T, (m, n))
            other = side == 'L' ? n : m
            push!(cases, ("trsm_pullback! $side$uplo$ta$diag",
                          (ws, alg) -> IB.trsm_pullback!(side, uplo, ta, diag, T(0.5), At, X,
                                                         copy(X̄0), T(0.25), copy(Ā0), ws, alg),
                          (S, alg) -> IB.trsm_pullback_workspace_size(S, side, m, n, alg),
                          other))
            push!(cases, ("trmm_pullback! $side$uplo$ta$diag",
                          (ws, alg) -> IB.trmm_pullback!(side, uplo, ta, diag, T(0.5), At, X,
                                                         copy(X̄0), T(0.25), copy(Ā0), ws, alg),
                          (S, alg) -> IB.trmm_pullback_workspace_size(S, side, m, n, alg),
                          max(kk, other)))
        end
    end
    for uplo in ('U', 'L'), trans in ('N', complex ? 'C' : 'T')
        A = randn_t(rng, T, trans == 'N' ? (m, k) : (k, m))
        C̄, Ā0 = randn_t(rng, T, (m, m)), randn_t(rng, T, size(A))
        f = complex ? IB.herk_pullback! : IB.syrk_pullback!
        push!(cases, ("$f $uplo$trans",
                      (ws, alg) -> f(uplo, trans, 0.5, A, C̄, T(0.25), copy(Ā0), ws, alg),
                      (S, alg) -> IB.syrk_pullback_workspace_size(S, m, k, alg), m))
    end
    return cases
end
end

@testitem "pullbacks: widened tiled algorithms" tags = [:other] setup = [TestUtils, WidenedPullbacks] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4901)
    rt(rng, T, dims) = test_randn(rng, T, dims...)
    for (T, F) in ((Float32, Float64), (ComplexF32, Float64), (Float16, Float32))
        S = promote_type(F, T)
        tiled = IB.Widened{F}(IB.default_algorithm(IB.gemm!, S))
        ref = IB.Widened{F}(IB.Reference())
        fast = IB.Widened{F}(IB.Fast())
        for (name, call, query, k) in pullback_cases(rng, rt, T)
            wt = zeros(UInt8, query(S, tiled))
            got = call(wt, tiled)
            expected = call(zeros(UInt8, query(S, ref)), ref)
            @test close_to(got, expected, T, k)
            # Fast selects the tiled algorithm, and its query bounds it.
            @test bits_equal(call(zeros(UInt8, query(T, fast)), fast), got)
            @test query(T, fast) >= query(S, ref)
        end
    end
end

@testitem "pullbacks: widened Fast takes the reference for mixed arrays" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4902)
    fast, ref = IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference())
    B, C̄ = test_randn(rng, Float32, 30, 9), test_randn(rng, Float32, 12, 9)
    Ā0 = test_randn(rng, Float64, 12, 30)
    ws = zeros(UInt8, IB.gemm_pullback_workspace_size(Float32, 12, 9, 30, fast))
    @test bits_equal(IB.gemm_pullback_a!('N', 'N', 0.5, B, C̄, 0.25, copy(Ā0), ws, fast),
                     IB.gemm_pullback_a!('N', 'N', 0.5, B, C̄, 0.25, copy(Ā0), ws, ref))
    A, X, X̄ = test_randn(rng, Float32, 12, 12) + 24I, test_randn(rng, Float32, 12, 9),
              test_randn(rng, Float32, 12, 9)
    ws = zeros(UInt8, IB.trsm_pullback_workspace_size(Float32, 'L', 12, 9, fast))
    Ā = zeros(Float64, 12, 12)
    @test bits_equal(IB.trsm_pullback!('L', 'U', 'N', 'N', 0.5, A, X, copy(X̄), 0, copy(Ā), ws,
                                       fast),
                     IB.trsm_pullback!('L', 'U', 'N', 'N', 0.5, A, X, copy(X̄), 0, copy(Ā), ws,
                                       ref))
    # The widened tiled algorithms themselves take one storage type.
    tiled = IB.Widened{Float64}(IB.default_algorithm(IB.gemm!, Float64))
    @test_throws ArgumentError IB.gemm_pullback_a!('N', 'N', 0.5, B, C̄, 0.25, copy(Ā0), ws,
                                                   tiled)
end

@testitem "pullbacks: the factorizations reject the widened tiled algorithms" tags = [:other] begin
    const IB = InnerBLAS
    tiled = IB.Widened{Float64}(IB.default_algorithm(IB.gemm!, Float64))
    F = Float32[2 0; 1 2]
    @test_throws ArgumentError IB.potrf_pullback_workspace_size(Float64, 2, tiled)
    @test_throws ArgumentError IB.potrf_pullback!('L', F, ones(Float32, 2, 2),
                                                  zeros(UInt8, 1 << 16), tiled)
    @test_throws ArgumentError IB.trtri_pullback_workspace_size(Float64, 2, tiled)
end

@testitem "Enzyme rules: widened tiled products in reverse" tags = [:enzyme, :ad] begin
    using Enzyme, StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(4903)
    gemm_tiled = IB.Widened{Float64}(IB.default_algorithm(IB.gemm!, Float64))
    trsm_tiled = IB.Widened{Float64}(IB.default_algorithm(IB.trsm!, Float64))
    ref, fast = IB.Widened{Float64}(IB.Reference()), IB.Widened{Float64}(IB.Fast())
    A, Bt, C = randn(rng, Float32, 7, 40), randn(rng, Float32, 6, 40), randn(rng, Float32, 7, 6)
    S, B = randn(rng, Float32, 7, 7), randn(rng, Float32, 7, 6)
    C7 = randn(rng, Float32, 7, 7)
    U = Float32.(randn(rng, 7, 7) + 14I)
    # The cotangents of the scalars and of the arrays for one algorithm of the
    # products and one of the solve.
    function cotangents(alg, solve)
        dA, dBt = zero(A), zero(Bt)
        g = autodiff(Reverse, IB.gemm!, Const, Const('N'), Const('T'), Active(0.7),
                     Duplicated(copy(A), dA), Duplicated(copy(Bt), dBt), Active(0.3),
                     Duplicated(copy(C), ones(Float32, 7, 6)), Const(alg))[1]
        dS, dB = zero(S), zero(B)
        h = autodiff(Reverse, IB.symm!, Const, Const('L'), Const('U'), Active(0.7),
                     Duplicated(copy(S), dS), Duplicated(copy(B), dB), Active(0.3),
                     Duplicated(copy(C), ones(Float32, 7, 6)), Const(alg))[1]
        dA2 = zero(A)
        r = autodiff(Reverse, IB.syrk!, Const, Const('U'), Const('N'), Active(0.7),
                     Duplicated(copy(A), dA2), Active(0.3),
                     Duplicated(copy(C7), ones(Float32, 7, 7)), Const(alg))[1]
        dU, dX = zero(U), ones(Float32, 7, 6)
        t = autodiff(Reverse, IB.trsm!, Const, Const('L'), Const('U'), Const('N'), Const('N'),
                     Active(0.7), Duplicated(copy(U), dU), Duplicated(copy(B), dX),
                     Const(solve))[1]
        return (g[3], g[6], dA, dBt, h[3], h[6], dS, dB, r[3], r[5], dA2, t[5], dU, dX)
    end
    expected = cotangents(ref, ref)
    for (alg, solve) in ((gemm_tiled, trsm_tiled), (fast, fast))
        for (x, y) in zip(cotangents(alg, solve), expected)
            @test isapprox(Float64.(x), Float64.(y); rtol=1e-5)
        end
    end
end

@testitem "Enzyme rules: widened tiled GEMM with mixed storage" tags = [:enzyme, :ad] begin
    using Enzyme, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4911)
    ref = IB.Widened{Float64}(IB.Reference())
    # The primal of an explicit widened tiled algorithm takes either operand
    # or the output in the compute type; the cotangents are those of the
    # widened reference.
    for (T, S) in ((Float32, Float64), (ComplexF32, ComplexF64))
        d = IB.default_algorithm(IB.gemm!, S)
        tiled = (d, d.unpacked, d.packed)
        α, β = T <: Complex ? (complex(0.7, 0.2), complex(0.3, -0.1)) : (0.7, 0.3)
        flags = T <: Complex ? (('N', 'N'), ('C', 'T'), ('T', 'C')) : (('N', 'T'), ('T', 'N'))
        for (ta, tb) in flags, (TA, TB, TC) in ((T, S, T), (S, T, T), (T, T, S))
            m, n, k = 5, 4, 6
            A = randn(rng, TA, ta == 'N' ? (m, k) : (k, m))
            B = randn(rng, TB, tb == 'N' ? (k, n) : (n, k))
            C, C̄ = randn(rng, TC, m, n), randn(rng, TC, m, n)
            # The packed algorithm takes a workspace.
            function cotangents(alg, ws...)
                dA, dB, dC = zero(A), zero(B), copy(C̄)
                g = autodiff(Reverse, IB.gemm!, Const, Const(ta), Const(tb), Active(α),
                             Duplicated(copy(A), dA), Duplicated(copy(B), dB), Active(β),
                             Duplicated(copy(C), dC), map(Const, ws)..., Const(alg))[1]
                return (g[3], g[6], dA, dB, dC)
            end
            expected = cotangents(ref)
            for alg in IB.Widened{Float64}.(tiled)
                ws = alg.inner isa IB.Packed ?
                     (zeros(UInt8, IB.gemm_workspace_size(S, m, n, k, alg)),) : ()
                for (x, y) in zip(cotangents(alg, ws...), expected)
                    @test isapprox(x, y; rtol=1e-5)
                end
            end
        end
    end
end
