# Tests of `gemm!` with `Widened{F}` over `Packed` and `BySize`: the bits of
# the widened reference applied to the blocks of `kc` steps, each block stored
# into `C`, for every pair of flags, scalars, tile edges and storage types, and
# for a `C` with strided rows; the bound of the compute type with the
# roundings of the stores; the workspace, the errors and allocation.

@testsetup module WidenedGemm
using InnerBLAS
export blocks_reference
const IB = InnerBLAS
# The widened reference on the blocks of kc steps: the first block with β,
# the later ones with 1, each rounded into C on its store.
function blocks_reference(fa, fb, α, A, B, β, C, kc, ::Type{F}) where {F}
    k = fa == 'N' ? size(A, 2) : size(A, 1)
    R = IB.Widened{F}(IB.Reference())
    k == 0 && return IB.gemm!(fa, fb, α, A, B, β, copy(C), R)
    C = copy(C)
    pc = 1
    while pc <= k
        kb = min(kc, k - pc + 1)
        Ab = fa == 'N' ? view(A, :, pc:(pc + kb - 1)) : view(A, pc:(pc + kb - 1), :)
        Bb = fb == 'N' ? view(B, pc:(pc + kb - 1), :) : view(B, :, pc:(pc + kb - 1))
        IB.gemm!(fa, fb, α, Ab, Bb, pc == 1 ? β : one(real(eltype(C))), C, R)
        pc += kb
    end
    return C
end
end

@testitem "gemm!: widened packed products have the bits of the widened blocks" tags = [:products] setup = [
    TestUtils, WidenedGemm,
] begin
    using BFloat16s
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4001)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32), (Float32, Float64),
                   (ComplexF32, Float64), (Float16, Float64))
        S = promote_type(F, T)
        d = IB.default_algorithm(IB.gemm!, S)
        small = typeof(d.packed)(16, 24, 12)
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for (m, n, k) in ((1, 1, 1), (5, 3, 7), (17, 13, 40), (33, 20, 300)), fa in flags,
            fb in flags

            A = fa == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = fb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = test_randn(rng, T, m, n)
            for (α, β) in ((T(0.5), T(-0.25)), (one(T), zero(T))), inner in (d, small)
                alg = IB.Widened{F}(inner)
                kc = inner isa IB.BySize ? inner.packed.kc : inner.kc
                start = iszero(β) ? fill(T(NaN), m, n) : C0
                expected = blocks_reference(fa, fb, α, A, B, β, start, kc, F)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                @test bits_equal(IB.gemm!(fa, fb, α, A, B, β, copy(start), ws, alg), expected)
                # A C with strided rows.
                Cs = copyto!(view(zeros(T, 2m, n), 1:2:(2m), :), start)
                @test bits_equal(collect(IB.gemm!(fa, fb, α, A, B, β, Cs, ws, alg)), expected)
                # BySize without a workspace: the unpacked tiles on the same
                # blocks.
                inner isa IB.BySize &&
                    @test bits_equal(IB.gemm!(fa, fb, α, A, B, β, copy(start), alg), expected)
            end
        end
    end
end

@testitem "gemm!, syrk!: widened BySize packs strided operands with a workspace" tags = [:products] setup = [
    TestUtils, WidenedGemm,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4004)
    # Below the thresholds, an operand without unit-stride columns takes the
    # packed driver when the workspace holds its blocks in the compute type,
    # as for BySize without widening, and the widened reference loops
    # otherwise, with the same bits. The packed driver writes the workspace.
    for (T, F) in ((Float16, Float32), (ComplexF16, Float32), (Float32, Float64))
        S = promote_type(F, T)
        d = IB.default_algorithm(IB.gemm!, S)
        alg = IB.Widened{F}(d)
        for (m, n, k) in ((5, 3, 7), (17, 13, 40)), strided in (:A, :B)
            A = test_randn(rng, T, m, k)
            B = test_randn(rng, T, k, n)
            As = strided === :A ? view(repeat(A; inner=(2, 1)), 1:2:(2m), :) : A
            Bs = strided === :B ? view(repeat(B; inner=(2, 1)), 1:2:(2k), :) : B
            C0 = test_randn(rng, T, m, n)
            @test !IB.packs(d, IB.NoTrans(), IB.NoTrans(), m, n, k)
            α, β = T(0.5), T(-0.25)
            expected = blocks_reference('N', 'N', α, A, B, β, C0, d.packed.kc, F)
            ws = fill(0xff, IB.gemm_workspace_size(S, m, n, k, d.packed))
            @test bits_equal(IB.gemm!('N', 'N', α, As, Bs, β, copy(C0), ws, alg), expected)
            @test any(!=(0xff), ws)
            @test bits_equal(IB.gemm!('N', 'N', α, As, Bs, β, copy(C0), alg), expected)
            # A workspace too short for the blocks takes the reference loops.
            short = fill(0xff, IB.gemm_workspace_size(T, m, n, k, alg))
            if length(short) < length(ws)
                @test bits_equal(IB.gemm!('N', 'N', α, As, Bs, β, copy(C0), short, alg),
                                 expected)
                @test all(==(0xff), short)
            end
        end
        # The rank-k products take the same rule.
        n, k = 9, 20
        A = test_randn(rng, T, n, k)
        As = view(repeat(A; inner=(2, 1)), 1:2:(2n), :)
        C0 = test_randn(rng, T, n, n)
        α, β = T(0.5), T(-0.25)
        expected = IB.syrk!('U', 'N', α, A, β, copy(C0), alg)
        ws = fill(0xff, IB.gemm_workspace_size(S, n, n, k, d.packed))
        @test bits_equal(IB.syrk!('U', 'N', α, As, β, copy(C0), ws, alg), expected)
        @test any(!=(0xff), ws)
    end
end

@testitem "gemm!: widened unpacked products have the bits of the widened reference, and allocation" tags = [:products, :allocation] setup = [
    TestUtils,
] begin
    using BFloat16s
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4003)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32), (Float32, Float64),
                   (ComplexF32, Float64))
        S = promote_type(F, T)
        alg = IB.Widened{F}(IB.default_algorithm(IB.gemm!, S).unpacked)
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for (m, n, k) in ((1, 1, 1), (5, 3, 7), (17, 13, 40), (33, 20, 300)), fa in flags,
            fb in flags, (α, β) in ((T(0.5), T(-0.25)), (one(T), zero(T)))

            A = fa == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = fb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            start = iszero(β) ? fill(T(NaN), m, n) : test_randn(rng, T, m, n)
            # One block: the widened reference itself.
            expected = IB.gemm!(fa, fb, α, A, B, β, copy(start), IB.Widened{F}(IB.Reference()))
            @test bits_equal(IB.gemm!(fa, fb, α, A, B, β, copy(start), alg), expected)
            Cs = copyto!(view(zeros(T, 2m, n), 1:2:(2m), :), start)
            @test bits_equal(collect(IB.gemm!(fa, fb, α, A, B, β, Cs, alg)), expected)
        end
    end
    # A strided operand takes the widened reference.
    A = Float16.(randn(rng, 12, 9))
    Av = view(repeat(A; inner=(2, 1)), 1:2:24, :)
    B, C = Float16.(randn(rng, 9, 5)), Float16.(randn(rng, 12, 5))
    W = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, Float32).unpacked)
    @test bits_equal(IB.gemm!('N', 'N', 1, Av, B, 0.5, copy(C), W),
                     IB.gemm!('N', 'N', 1, A, B, 0.5, copy(C),
                              IB.Widened{Float32}(IB.Reference())))
    # Operands of two storage types take the tiles, each through its own
    # converted panel, with the bits of the widened reference; so do the
    # products on a triangle.
    R = IB.Widened{Float32}(IB.Reference())
    D = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, Float32))
    for (fa, fb) in (('N', 'N'), ('T', 'N'), ('N', 'T'))
        A = fa == 'N' ? Float16.(randn(rng, 17, 40)) : Float16.(randn(rng, 40, 17))
        B = fb == 'N' ? randn(rng, Float32, 40, 13) : randn(rng, Float32, 13, 40)
        C = randn(rng, Float32, 17, 13)
        @test bits_equal(IB.gemm!(fa, fb, 0.5, A, B, -0.25, copy(C), W),
                         IB.gemm!(fa, fb, 0.5, A, B, -0.25, copy(C), R))
        A = fa == 'N' ? Float16.(randn(rng, 17, 40)) : Float16.(randn(rng, 40, 17))
        B = fa == 'N' ? randn(rng, Float32, 17, 40) : randn(rng, Float32, 40, 17)
        t = fa == 'N' ? 'T' : 'N'
        C = randn(rng, Float32, 17, 17)
        @test bits_equal(IB.gemmt!('L', fa, t, 0.5, A, B, -0.25, copy(C), D),
                         IB.gemmt!('L', fa, t, 0.5, A, B, -0.25, copy(C), R))
    end
    for T in (Float16, BFloat16, ComplexF16)
        M = Matrix{T}
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, typeof(W)))
    end
    M16, M32 = Matrix{Float16}, Matrix{Float32}
    @test isempty(allocations(IB.gemm!, Char, Char, Float32, M16, M32, Float32, M32, typeof(W)))
end

@testitem "gemm!: widened packed products within the bound of the stores" tags = [:products] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4002)
    worst = WorstRatios()
    for T in (Float16, ComplexF16), (m, n, k) in ((9, 7, 30), (40, 33, 700))
        S = promote_type(Float32, T)
        alg = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, S).packed)
        α, β = T(0.75), T(-1.25)
        A, B, C0 = test_randn(rng, T, m, k), test_randn(rng, T, k, n), test_randn(rng, T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
        C = IB.gemm!('N', 'N', α, A, B, β, copy(C0), ws, alg)
        exact = IB.gemm!('N', 'N', to_reference(α), to_reference(A), to_reference(B),
                         to_reference(β), to_reference(C0))
        Sb = abs(to_reference(α)) .* (abs.(to_reference(A)) * abs.(to_reference(B))) .+
             abs(to_reference(β)) .* abs.(to_reference(C0))
        D = IB.rounding_depth(IB.gemm!, alg, S, m, n, k)
        @test D == IB.rounding_depth(IB.gemm!, alg.inner, S, m, n, k)
        μ = IB.underflow_weight(IB.gemm!, alg, S, α, m, n, k)
        r = IB.storage_roundings(IB.gemm!, alg, m, n, k)
        @test r == max(1, cld(k, alg.inner.kc))
        bound = storage_bound(Sb, D, complex_factor(T, α, β), μ, S, T; roundings=r)
        @test record!(worst, (:gemm, T), error_ratio(C, exact, bound)) <= 1
    end
    report(worst, "widened packed gemm!")
end

@testitem "gemm!: widened packed products check before any write and do not allocate" tags = [:products, :allocation] setup = [
    TestUtils,
] begin
    using BFloat16s
    const IB = InnerBLAS
    d = IB.default_algorithm(IB.gemm!, Float32)
    WP, WB = IB.Widened{Float32}(d.packed), IB.Widened{Float32}(d)
    A, B, C = Float16.(ones(4, 5)), Float16.(ones(5, 3)), Float16.(ones(4, 3))
    ws = zeros(UInt8, IB.gemm_workspace_size(Float16, 4, 3, 5, WP))
    @test IB.gemm_workspace_size(Float16, 4, 3, 5, WP) ==
          IB.gemm_workspace_size(Float32, 4, 3, 5, d.packed)
    Cc = copy(C)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1, A, B, 0, Cc, WP)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1, A, B, 0, Cc, ws[1:(end - 1)], WP)
    # Two storage types; an operand of the compute type is accepted.
    @test_throws ArgumentError IB.gemm!('N', 'N', 1, A, BFloat16.(B), 0, Cc, ws, WP)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1, Int8.(A), Int8.(B), 0, Int8.(Cc), WB)
    @test Cc == C
    # The quick paths scale C in the compute type and round once.
    @test bits_equal(IB.gemm!('N', 'N', 0, A, B, Float16(0.1), copy(C), ws, WP),
                     IB.gemm!('N', 'N', 0, A, B, Float16(0.1), copy(C),
                              IB.Widened{Float32}(IB.Reference())))
    for T in (Float16, BFloat16, ComplexF16)
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.gemm!, Char, Char, real(T), M, M, real(T), M, V, typeof(WP)))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, V, typeof(WB)))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, typeof(WB)))
    end
end
