# Tests of the convenience layer of tuned parameters: the profile measured
# once per process, and `Tuned()`, which gives the bits of the default call
# for every level 3 kernel that accepts it.

@testitem "Tuned: the profile is measured once per process" tags = [:contracts] begin
    # A fresh process guarantees that no earlier item initialized the profile.
    script = joinpath(@__DIR__, "support", "tuned_first_call.jl")
    cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) $script`
    @test success(pipeline(cmd; stdout=stdout, stderr=stderr))
end

@testitem "Tuned: the bits of the default call" tags = [:contracts] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(160)
    for T in (Float64, ComplexF32)
        tuned = IB.Tuned()
        m, n, k = 70, 45, 300
        A, B, C0 = test_randn(rng, T, m, k), test_randn(rng, T, k, n), test_randn(rng, T, m, n)
        α, β = real(T)(0.7), real(T)(-1.2)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, tuned))
        @test length(ws) == IB.gemm_workspace_size(T, m, n, k,
                                                   IB.tuned_profile(T).bysize)
        D = IB.gemm!('N', 'N', α, A, B, β, copy(C0), IB.default_algorithm(IB.gemm!, T))
        @test bits_equal(IB.gemm!('N', 'N', α, A, B, β, copy(C0), tuned), D)
        @test bits_equal(IB.gemm!('N', 'N', α, A, B, β, copy(C0), ws, tuned), D)
        @test bits_equal(IB.gemm!(α, A, B, β, copy(C0), tuned), D)
        Dt = IB.gemm!(α, transpose(B), transpose(A), β, copy(transpose(C0)),
                      IB.default_algorithm(IB.gemm!, T))
        @test bits_equal(IB.gemm!(α, transpose(B), transpose(A), β,
                                  copy(transpose(C0)), ws, tuned), Dt)
        # syrk! and herk!.
        S0 = test_randn(rng, T, m, m)
        wsk = zeros(UInt8, IB.syrk_workspace_size(T, m, k, tuned))
        @test bits_equal(IB.syrk!('L', 'N', α, A, β, copy(S0), wsk, tuned),
                         IB.syrk!('L', 'N', α, A, β, copy(S0), IB.default_algorithm(IB.syrk!, T)))
        @test bits_equal(IB.syrk!('U', 'N', α, A, β, copy(S0), tuned),
                         IB.syrk!('U', 'N', α, A, β, copy(S0), IB.default_algorithm(IB.syrk!, T)))
        @test bits_equal(IB.herk!('U', 'N', α, A, β, copy(S0), wsk, tuned),
                         IB.herk!('U', 'N', α, A, β, copy(S0), IB.default_algorithm(IB.herk!, T)))
        @test bits_equal(IB.herk!('L', 'N', α, A, β, copy(S0), tuned),
                         IB.herk!('L', 'N', α, A, β, copy(S0), IB.default_algorithm(IB.herk!, T)))
        # trsm!, with a workspace that takes the packed driver: B reaches
        # the threshold `large` of TRSM_THRESHOLDS for every type.
        L = Matrix(LowerTriangular(test_randn(rng, T, 600, 600) ./ 600))
        foreach(i -> (L[i, i] = 1 + rand(rng)), 1:600)
        X0 = test_randn(rng, T, 600, 200)
        wst = zeros(UInt8, IB.trsm_workspace_size(T, 'L', 600, 200, tuned))
        @test length(wst) > 0
        X = IB.trsm!('L', 'L', 'N', 'N', α, L, copy(X0), IB.default_algorithm(IB.trsm!, T))
        @test bits_equal(IB.trsm!('L', 'L', 'N', 'N', α, L, copy(X0), wst, tuned), X)
        @test bits_equal(IB.trsm!('L', 'L', 'N', 'N', α, L, copy(X0), tuned), X)
        @test length(wst) == IB.trsm_workspace_size(T, 'L', 600, 200,
                                                    IB.tuned_profile(T).trsm)
        # The right side, and small problems, which take the unpacked tiles.
        Y0 = test_randn(rng, T, 40, 600)
        wsr = zeros(UInt8, IB.trsm_workspace_size(T, 'R', 40, 600, tuned))
        Y = IB.trsm!('R', 'L', 'C', 'N', α, L, copy(Y0), IB.default_algorithm(IB.trsm!, T))
        @test bits_equal(IB.trsm!('R', 'L', 'C', 'N', α, L, copy(Y0), wsr, tuned), Y)
        for s in (1, 7, 17, 33)
            Ls, Bs = L[1:s, 1:s], test_randn(rng, T, s, 9)
            @test bits_equal(IB.trsm!('L', 'L', 'T', 'U', α, Ls, copy(Bs), tuned),
                             IB.trsm!('L', 'L', 'T', 'U', α, Ls, copy(Bs),
                                      IB.default_algorithm(IB.trsm!, T)))
        end
        # As the algorithm of a side of a Sided algorithm.
        sided = IB.Sided(tuned, IB.Reference())
        @test bits_equal(IB.trsm!('L', 'L', 'N', 'N', α, L, copy(X0), wst, sided), X)
        @test bits_equal(IB.trsm!('R', 'L', 'C', 'N', α, L, copy(Y0),
                                  IB.Sided(IB.Reference(), tuned)), Y)
    end
    # Mixed element types take the reference kernel, as by default.
    A, B = test_randn(rng, Float32, 5, 4), test_randn(rng, Float64, 4, 3)
    @test bits_equal(IB.gemm!('N', 'N', 1.0, A, B, 0.0, zeros(5, 3), IB.Tuned()),
                     IB.gemm!('N', 'N', 1.0, A, B, 0.0, zeros(5, 3)))
    # Other kernels reject it.
    x = test_randn(rng, Float64, 8)
    @test_throws ArgumentError IB.dot(x, x, IB.Tuned())
    @test_throws ArgumentError IB.gemv!('N', 1.0, test_randn(rng, Float64, 8, 8), x, 0.0, zeros(8),
                                        IB.Tuned())
end

@testitem "Tuned: all BLAS types and level 3 flags" tags = [:contracts] setup = [TestUtils, TrsmCases, PackedCases] begin
    pin_tuned_profiles!()
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    function check_type(::Type{T}) where {T}
        rng = StableRNG(161)
        tuned = IB.Tuned()
        alpha, beta = real(T)(0.75), real(T)(-0.5)
        m, n, k = 17, 13, IB.PROFILE_KC + 1
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, tuned))
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            A = test_randn(rng, T, op_dims(ta, m, k)...)
            B = test_randn(rng, T, op_dims(tb, k, n)...)
            C = test_randn(rng, T, m, n)
            expected = IB.gemm!(ta, tb, alpha, A, B, beta, copy(C), IB.default_algorithm(IB.gemm!, T))
            @test bits_equal(IB.gemm!(ta, tb, alpha, A, B, beta, copy(C), tuned), expected)
            @test bits_equal(IB.gemm!(ta, tb, alpha, A, B, beta, copy(C), ws, tuned), expected)
        end
        wsk = zeros(UInt8, IB.syrk_workspace_size(T, n, k, tuned))
        for f in (IB.syrk!, IB.herk!)
            letters = T <: Real ? ('N', 'T', 'C') : f === IB.herk! ? ('N', 'C') : ('N', 'T')
            for uplo in ('L', 'U'), trans in letters
                A = test_randn(rng, T, (trans == 'N' ? (n, k) : (k, n))...)
                C = test_randn(rng, T, n, n)
                expected = f(uplo, trans, alpha, A, beta, copy(C), IB.default_algorithm(f, T))
                @test bits_equal(f(uplo, trans, alpha, A, beta, copy(C), tuned), expected)
                @test bits_equal(f(uplo, trans, alpha, A, beta, copy(C), wsk, tuned), expected)
            end
        end
        # Above kc, a workspace selects the packed solve for either side.
        for side in ('L', 'R')
            rows, cols = side == 'L' ? (k, n) : (m, k)
            wst = zeros(UInt8, IB.trsm_workspace_size(T, side, rows, cols, tuned))
            for uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
                A, B = trsm_operands(rng, T, side, uplo, diag, rows, cols)
                expected = IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B),
                                    IB.default_algorithm(IB.trsm!, T))
                @test bits_equal(IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), tuned),
                                 expected)
                @test bits_equal(IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), wst, tuned),
                                 expected)
            end
        end
        # trmm!, with orders that the workspace packs on either side.
        for (side, rows, cols) in (('L', 65, n), ('R', 130, 257))
            wsm = zeros(UInt8, IB.trmm_workspace_size(T, side, rows, cols, tuned))
            @test length(wsm) ==
                  IB.trmm_workspace_size(T, side, rows, cols, IB.tuned_profile(T).bysize)
            order = side == 'L' ? rows : cols
            for uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
                A = test_randn(rng, T, order, order)
                B = test_randn(rng, T, rows, cols)
                expected = IB.trmm!(side, uplo, trans, diag, alpha, A, copy(B),
                                    IB.default_algorithm(IB.trmm!, T))
                @test bits_equal(IB.trmm!(side, uplo, trans, diag, alpha, A, copy(B), tuned),
                                 expected)
                @test bits_equal(IB.trmm!(side, uplo, trans, diag, alpha, A, copy(B), wsm, tuned),
                                 expected)
            end
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        Base.invokelatest(check_type, T)
    end
end

@testitem "Tuned: cached algorithms avoid repeated large boxes" tags = [:contracts, :allocation] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra
    const IB = InnerBLAS
    function check_allocations(::Type{T}) where {T}
        A = Matrix{T}(I, 8, 8)
        C = zeros(T, 8, 8)
        alpha, beta = Ref(real(T)(0.75)), Ref(real(T)(0.25))
        gemm() = IB.gemm!(alpha[], A, A, beta[], C, IB.Tuned())
        trsm() = IB.trsm!('L', 'L', 'N', 'N', alpha[], A, C, IB.Tuned())
        workspace() = IB.gemm_workspace_size(T, 8, 8, 8, IB.Tuned())
        for f in (gemm, trsm, workspace)
            f(); f()
            # Dynamic scalar dispatch may allocate small boxes. Reboxing the
            # cached BySize or Sided algorithm is substantially larger.
            @test minimum(@allocated(f()) for _ in 1:5) <= 128
        end
    end
    foreach(check_allocations, (Float32, Float64, ComplexF32, ComplexF64))
end

# One congruence item per element type bounds compilation within each item.
# Pass TestUtils helpers as arguments because a setup module cannot load
# another setup module.
@testsetup module TunedCongruenceBits
using Test, LinearAlgebra, StableRNGs
using InnerBLAS: InnerBLAS
const IB = InnerBLAS
export check_tuned_congruence
function check_tuned_congruence(::Type{T}, test_randn, bits_equal) where {T}
    rng = StableRNG(162)
    tuned = IB.Tuned()
    bysize = IB.tuned_profile(T).bysize
    dflt = IB.default_algorithm(IB.sycong!, T)
    α, β = real(T)(0.75), real(T)(-0.5)
    # The empty cases, sizes about the tile, the inner dimension above kc
    # and more than one panel of C.
    for (m, n) in ((0, 4), (4, 0), (1, 1), (3, 7), (9, 26), (IB.PROFILE_KC + 1, 13),
                   (17, IB.CONGRUENCE_PANEL + 9))
        # For a real type the two kernels are one update.
        for f in (T <: Real ? (IB.sycong!,) : (IB.sycong!, IB.hecong!))
            herm = f === IB.hecong!
            for trans in ('N', herm ? 'C' : 'T')
                left = trans != 'N'
                bytes = IB.sycong_workspace_size(T, trans, m, n, tuned)
                @test bytes == IB.sycong_workspace_size(T, trans, m, n, bysize)
                ws = zeros(UInt8, bytes)
                A = test_randn(rng, T, m, m)
                U = test_randn(rng, T, (left ? (m, n) : (n, m))...)
                C0 = test_randn(rng, T, n, n)
                for uc in ('U', 'L'), ua in ('U', 'L')
                    d = IB.sycong_workspace_size(T, trans, m, n, dflt)
                    expected = f(uc, trans, ua, α, A, U, β, copy(C0), zeros(UInt8, d), dflt)
                    @test bits_equal(f(uc, trans, ua, α, A, U, β, copy(C0), ws, tuned),
                                     expected)
                end
                # β == 0 does not read C.
                Cn = fill(T(NaN), n, n)
                d = IB.sycong_workspace_size(T, trans, m, n, dflt)
                expected = f('L', trans, 'U', α, A, U, 0, copy(Cn), zeros(UInt8, d), dflt)
                @test bits_equal(f('L', trans, 'U', α, A, U, 0, copy(Cn), ws, tuned),
                                 expected)
                # Split(Tuned()) gives the bits of Split of the default; one
                # real and one complex type limit the compilation.
                T in (Float64, ComplexF64) || continue
                split = IB.Split(tuned)
                s = IB.sycong_workspace_size(T, trans, m, n, split)
                @test s == IB.sycong_workspace_size(T, trans, m, n, IB.Split(bysize))
                sd = IB.sycong_workspace_size(T, trans, m, n,
                                              IB.Split(IB.default_gemm(T)))
                expected = f('U', trans, 'L', α, A, U, β, copy(C0), zeros(UInt8, sd),
                             IB.Split(IB.default_gemm(T)))
                @test bits_equal(f('U', trans, 'L', α, A, U, β, copy(C0), zeros(UInt8, s),
                                   split), expected)
            end
        end
    end
    # Strided views and the wrapper form.
    m, n = 21, 34
    A = view(test_randn(rng, T, 2m, m), 1:2:2m, :)
    U = view(test_randn(rng, T, m + 3, 2n), 2:(m + 1), 1:2:2n)
    C0 = test_randn(rng, T, n, n)
    f, t, W = T <: Real ? (IB.sycong!, 'T', Symmetric) : (IB.hecong!, 'C', Hermitian)
    ws = zeros(UInt8, IB.sycong_workspace_size(T, t, m, n, tuned))
    d = zeros(UInt8, IB.sycong_workspace_size(T, t, m, n, dflt))
    @test bits_equal(f('U', t, 'L', α, A, U, β, copy(C0), ws, tuned),
                     f('U', t, 'L', α, A, U, β, copy(C0), d, dflt))
    @test bits_equal(parent(IB.congruence!(α, W(Matrix(A), :L), U, β, W(copy(C0), :U),
                                           ws, tuned)),
                     f('U', t, 'L', α, Matrix(A), U, β, copy(C0), d, dflt))
    # The workspace query covers the call; one byte less raises.
    bytes = IB.sycong_workspace_size(T, 'N', 5, 7, tuned)
    @test_throws ArgumentError IB.sycong!('U', 'N', 'U', α, test_randn(rng, T, 5, 5),
                                          test_randn(rng, T, 7, 5), β,
                                          test_randn(rng, T, 7, 7),
                                          zeros(UInt8, bytes - 1), tuned)
    # The bound covers the default and the reference fallback.
    for f in (IB.sycong!, IB.hecong!), (p, q) in ((7, 257), (300, 5))
        for alg in (IB.default_gemm(T), IB.Reference())
            @test IB.rounding_depth(f, tuned, T, p, q) >= IB.rounding_depth(f, alg, T, p, q)
            @test IB.rounding_depth(f, IB.Split(tuned), T, p, q) >=
                  IB.rounding_depth(f, IB.Split(alg), T, p, q)
        end
    end
end
end

@testitem "Tuned: sycong! and hecong! give the bits of the default call, Float32" tags = [:contracts] setup = [
    TestUtils, TunedCongruenceBits,
] begin
    pin_tuned_profiles!()
    assert_fp_environment()
    check_tuned_congruence(Float32, test_randn, bits_equal)
end

@testitem "Tuned: sycong! and hecong! give the bits of the default call, Float64" tags = [:contracts] setup = [
    TestUtils, TunedCongruenceBits,
] begin
    pin_tuned_profiles!()
    assert_fp_environment()
    check_tuned_congruence(Float64, test_randn, bits_equal)
end

@testitem "Tuned: sycong! and hecong! give the bits of the default call, ComplexF32" tags = [:contracts] setup = [
    TestUtils, TunedCongruenceBits,
] begin
    pin_tuned_profiles!()
    assert_fp_environment()
    check_tuned_congruence(ComplexF32, test_randn, bits_equal)
end

@testitem "Tuned: sycong! and hecong! give the bits of the default call, ComplexF64" tags = [:contracts] setup = [
    TestUtils, TunedCongruenceBits,
] begin
    pin_tuned_profiles!()
    assert_fp_environment()
    check_tuned_congruence(ComplexF64, test_randn, bits_equal)
end

@testitem "Tuned: sycong! and hecong! with mixed element types and invalid arguments" tags = [:contracts] setup = [
    TestUtils,
] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    # Mixed element types take the reference kernel, as by default; invalid
    # arguments raise before any resolution.
    rng = StableRNG(163)
    A, U = test_randn(rng, Float32, 4, 4), test_randn(rng, Float64, 4, 3)
    # The call without an algorithm sizes its own workspace, which a profile
    # with a smaller tile does not cover.
    ws = zeros(UInt8, max(IB.sycong_workspace_size(Float64, 'T', 4, 3, IB.Tuned()),
                          IB.sycong_workspace_size(Float64, 'T', 4, 3)))
    @test bits_equal(IB.sycong!('U', 'T', 'U', 1.0, A, U, 0.5, ones(3, 3), ws, IB.Tuned()),
                     IB.sycong!('U', 'T', 'U', 1.0, A, U, 0.5, ones(3, 3), ws))
    @test_throws DimensionMismatch IB.sycong!('U', 'T', 'U', 1.0, A, U, 0.5, ones(4, 4), ws,
                                              IB.Tuned())
    @test_throws ArgumentError IB.hecong!('U', 'C', 'U', 1.0im, A, U, 0.5, ones(3, 3), ws,
                                          IB.Tuned())
end

@testitem "Tuned: sycong! and hecong! allocate nothing after resolution" tags = [:contracts, :allocation] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra
    const IB = InnerBLAS
    function check_allocations(::Type{T}) where {T}
        A, U, C = Matrix{T}(I, 8, 8), Matrix{T}(I, 8, 6), zeros(T, 6, 6)
        ws = zeros(UInt8, IB.sycong_workspace_size(T, 'T', 8, 6, IB.Tuned()))
        alpha, beta = Ref(real(T)(0.75)), Ref(real(T)(0.25))
        tuned() = IB.sycong!('U', 'T', 'U', alpha[], A, U, beta[], C, ws, IB.Tuned())
        workspace() = IB.sycong_workspace_size(T, 'T', 8, 6, IB.Tuned())
        for f in (tuned, workspace)
            f(); f()
            # Dynamic scalar dispatch may allocate small boxes.
            @test minimum(@allocated(f()) for _ in 1:5) <= 128
        end
        M, W = Matrix{T}, Vector{UInt8}
        B = typeof(IB.tuned_profile(T).bysize)
        f = T <: Real ? IB.sycong! : IB.hecong!
        @test isempty(allocations(f, Char, Char, Char, real(T), M, M, real(T), M, W, B))
    end
    foreach(check_allocations, (Float64, ComplexF32))
end
