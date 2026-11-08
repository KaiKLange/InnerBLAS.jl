# The widened algorithm `Widened{F}(Reference())`: the kernels compute in
# `promote_type(F, T)` and store each result with
# one rounding into the output. The oracle for a kernel whose output is not
# also an operand is the reference kernel on Float32 copies of the read-only
# operands with the original output, bit for bit; `scal!` and `rot!` take an
# oracle written out with the arithmetic and the storage rounding. The
# kernels round BFloat16 results with integer arithmetic (`store_value`); the
# oracles convert with BFloat16s.jl, which agrees with it on these normal
# values, and test/bfloat16_store_tests.jl checks subnormal results.

@testsetup module WidenedCases
using InnerBLAS, BFloat16s
export W32, TYPES, wide

const W32 = InnerBLAS.Widened{Float32}(InnerBLAS.Reference())
const TYPES = (Float16, ComplexF16)
wide(::Type{Float16}) = Float32
wide(::Type{BFloat16}) = Float32
wide(::Type{ComplexF16}) = ComplexF32
wide(x::AbstractArray{T}) where {T} = wide(T).(x)
wide(a::Number) = wide(typeof(a))(a)
end

@testitem "widened: the reference kernels on Float32 copies, bit for bit" tags = [:other] setup = [
    TestUtils, WidenedCases, TriangularCases, TrsmCases,
] begin
    using LinearAlgebra, Random, StableRNGs, BFloat16s
    const IB = InnerBLAS
    rng = StableRNG(1801)
    R = IB.Reference()
    for T in (TYPES..., BFloat16), n in (1, 3, 7, 20)
        m, k = n + 1, n + 2
        α, β = T(0.75), T(-1.25)
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        xw, yw = wide(x), wide(y)
        # Reductions return the compute type, the value of the reference on
        # Float32 copies.
        for f in (IB.dot, IB.dotc, IB.dotu)
            r = f(x, y, W32)
            @test r isa wide(T) && bits_equal(r, f(xw, yw, R))
        end
        @test bits_equal(IB.asum(x, W32), IB.asum(xw, R))
        @test bits_equal(IB.nrm2(x, W32), IB.nrm2(xw, R))
        @test IB.iamax(x, W32) == IB.iamax(xw, R)
        # Updates: the output stays Float16 and receives one rounding.
        @test bits_equal(IB.axpy!(α, x, copy(y), W32), IB.axpy!(wide(α), xw, copy(y), R))
        for βs in (zero(T), β)
            y0 = iszero(βs) ? nan_filled(T, n) : copy(y)
            @test bits_equal(IB.axpby!(α, x, βs, copy(y0), W32),
                             IB.axpby!(wide(α), xw, wide(βs), copy(y0), R))
        end
        # scal! and rot!: every operand is an output; the oracle is written
        # out in Float32 with the storage rounding.
        @test bits_equal(IB.scal!(α, copy(y), W32), T.(scale_written.(wide(α), yw)))
        c, s = real(T)(0.6), T(0.8)
        x1, y1 = IB.rot!(copy(x), copy(y), c, s, W32)
        @test bits_equal(x1, T.(fma_axpy_written.(wide(s), yw, scale_written.(wide(c), xw))))
        @test bits_equal(y1, T.(fma_axpy_written.(-conj(wide(s)), xw,
                                                 scale_written.(wide(c), yw))))
        # Level 2 and 3 with every flag.
        A = test_randn(rng, T, m, n)
        Aw = wide(A)
        for trans in ('N', 'T', 'C')
            At = trans == 'N' ? A : permutedims(A)
            v = test_randn(rng, T, m)
            for βs in (zero(T), β)
                v0 = iszero(βs) ? nan_filled(T, m) : copy(v)
                @test bits_equal(IB.gemv!(trans, α, At, x, βs, copy(v0), W32),
                                 IB.gemv!(trans, wide(α), wide(At), xw, wide(βs), copy(v0), R))
            end
        end
        v = test_randn(rng, T, m)
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            @test bits_equal(f(α, v, x, copy(A), W32), f(wide(α), wide(v), xw, copy(A), R))
        end
        B = test_randn(rng, T, k, n)
        C = test_randn(rng, T, m, n)
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'), βs in (zero(T), β)
            Ak = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            Bk = tb == 'N' ? B : permutedims(B)
            C0 = iszero(βs) ? nan_filled(T, m, n) : copy(C)
            @test bits_equal(IB.gemm!(ta, tb, α, Ak, Bk, βs, copy(C0), W32),
                             IB.gemm!(ta, tb, wide(α), wide(Ak), wide(Bk), wide(βs), copy(C0), R))
        end
        Cs = test_randn(rng, T, n, n)
        for uplo in ('U', 'L'), (f, trans) in ((IB.syrk!, 'N'), (IB.syrk!, 'T'), (IB.herk!, 'N'),
                                                (IB.herk!, 'C'))
            Ar = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            αf, βf = f === IB.herk! ? (real(α), real(β)) : (α, β)
            @test bits_equal(f(uplo, trans, αf, Ar, βf, copy(Cs), W32),
                             f(uplo, trans, wide(αf), wide(Ar), wide(βf), copy(Cs), R))
        end
        for uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N')
            At, xt = triangular_operands(rng, T, uplo, diag, n)
            @test bits_equal(IB.trsv!(uplo, trans, diag, At, copy(xt), W32),
                             IB.trsv!(uplo, trans, diag, wide(At), copy(xt), R))
            @test bits_equal(IB.trmv!(uplo, trans, diag, At, copy(xt), W32),
                             IB.trmv!(uplo, trans, diag, wide(At), copy(xt), R))
            for side in ('L', 'R')
                As, Bs = trsm_operands(rng, T, side, uplo, diag, n, m)
                @test bits_equal(IB.trsm!(side, uplo, trans, diag, α, As, copy(Bs), W32),
                                 IB.trsm!(side, uplo, trans, diag, wide(α), wide(As), copy(Bs), R))
            end
        end
    end
end

@testitem "widened: the bound of the compute type with the storage rounding" tags = [:other] setup = [
    TestUtils, WidenedCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1802)
    worst = WorstRatios()
    for T in TYPES, (m, n, k) in ((1, 1, 1), (5, 4, 3), (16, 9, 40), (7, 6, 200))
        F = wide(T)
        α, β = T(0.75), T(-1.25)
        A = test_randn(rng, T, m, k)
        B = test_randn(rng, T, k, n)
        C0 = test_randn(rng, T, m, n)
        C = IB.gemm!('N', 'N', α, A, B, β, copy(C0), W32)
        exact = IB.gemm!('N', 'N', to_reference(α), to_reference(A), to_reference(B),
                         to_reference(β), to_reference(C0))
        S = abs(to_reference(α)) .* (abs.(to_reference(A)) * abs.(to_reference(B))) .+
            abs(to_reference(β)) .* abs.(to_reference(C0))
        # The depth and the weight in the compute type, and the rounding of
        # the store in the element type of C.
        D = IB.rounding_depth(IB.gemm!, W32, F, m, n, k)
        @test D == IB.rounding_depth(IB.gemm!, IB.Reference(), F, m, n, k)
        μ = IB.underflow_weight(IB.gemm!, W32, F, α, m, n, k)
        r = IB.storage_roundings(IB.gemm!, W32, m, n, k)
        @test r == 1
        bound = storage_bound(S, D, complex_factor(T, α, β), μ, F, T; roundings=r)
        @test record!(worst, (:gemm, T), error_ratio(C, exact, bound)) <= 1
        # Without the storage rounding the bound of the compute type alone
        # is exceeded for some element: the rounding to Float16 is visible.
        narrow = product_bound(S, D, complex_factor(T, α, β), μ, F)
        m * n * k >= 60 && @test error_ratio(C, exact, narrow) > 1
        # A reduction has no storage rounding and the result of the compute type.
        x, y = test_randn(rng, T, k), test_randn(rng, T, k)
        d = IB.dot(x, y, W32)
        Dd = IB.rounding_depth(IB.dot, W32, F, k)
        @test IB.storage_roundings(IB.dot, W32, k) == 0
        bound = product_bound(abs_dot(x, y), Dd, complex_factor(T, 1, 0),
                              IB.underflow_weight(IB.dot, W32, F, k), F)
        @test record!(worst, (:dot, T),
                      error_ratio(d, IB.dot(to_reference(x), to_reference(y)), bound)) <= 1
    end
    # The absolute values of asum are taken in the compute type: the
    # smallest integer does not wrap under the widening.
    for T in (Int8, Int32), F in (Float32, Float64)
        x = T[typemin(T), 1, -1]
        @test IB.asum(x, IB.Widened{F}(IB.Reference())) === F(abs(Int128(typemin(T))) + 2)
        @test IB.asum(x) === typemin(T) + T(2)
        c = Complex{T}[Complex(typemin(T), typemin(T)), 1 + 0im]
        @test IB.asum(c, IB.Widened{F}(IB.Reference())) === F(2abs(Int128(typemin(T))) + 1)
    end
    # The half-subnormal boundary of a complex store: both components of a
    # correctly rounded result move by half a subnormal, √2 times that in
    # modulus, which the storage term of the bound allows.
    let A = reshape(ComplexF16[complex(2.0^-12, 2.0^-12)], 1, 1), B = reshape(Float16[2.0^-13], 1, 1)
        C = IB.gemm!('N', 'N', 1, A, B, 0, zeros(ComplexF16, 1, 1), W32)
        exact = reshape([complex(big(2.0)^-25, big(2.0)^-25)], 1, 1)
        S = abs.(to_reference(A)) * abs.(to_reference(B))
        D = IB.rounding_depth(IB.gemm!, W32, ComplexF32, 1, 1, 1)
        μ = IB.underflow_weight(IB.gemm!, W32, ComplexF32, 1, 1, 1, 1)
        bound = storage_bound(S, D, complex_factor(ComplexF16, 1, 0), μ, ComplexF32, ComplexF16;
                              roundings=1)
        @test iszero(C[1]) && error_ratio(C, exact, bound) <= 1
    end
    report(worst, "widened")
end

@testitem "widened: the compute type, the rejections and the defaults, and allocation" tags = [:other, :allocation] setup = [
    TestUtils, WidenedCases,
] begin
    using LinearAlgebra, BFloat16s
    const IB = InnerBLAS
    R = IB.Reference()
    # At least F: Float64 arrays stay in Float64, and the bits are those of
    # the reference.
    x, y = randn(4), randn(4)
    @test IB.compute_type(W32, x, y) === Float64
    @test IB.compute_type(W32, Float16.(x), ComplexF16.(y)) === ComplexF32
    @test IB.compute_type(IB.Widened{Float64}(R), Float16.(x)) === Float64
    @test IB.compute_type(IB.Vectorized{8,2}(), Float16.(x)) === Float16
    @test bits_equal(IB.axpy!(0.5, x, copy(y), W32), IB.axpy!(0.5, x, copy(y), R))
    A, B, C = randn(3, 3), randn(3, 3), randn(3, 3)
    @test bits_equal(IB.gemm!('N', 'N', 0.5, A, B, 0.5, copy(C), W32),
                     IB.gemm!('N', 'N', 0.5, A, B, 0.5, copy(C), R))
    # The inner algorithm must be the reference; an integer output cannot
    # hold the widened result; rotg takes the reference only; F is concrete.
    h = Float16.(x)
    @test_throws ArgumentError IB.axpy!(Float16(0.5), h, copy(h), IB.Widened{Float32}(IB.Vectorized{8,2}()))
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', Float16(1),
                                        Float16.(randn(2, 2) + 4I), Float16.(randn(2, 2)),
                                        IB.Widened{Float32}(IB.Vectorized{8,2}()))
    @test_throws ArgumentError IB.scal!(0.5, [1, 2, 3], W32)
    @test_throws ArgumentError IB.axpy!(1, [1, 2], [3, 4], W32)
    @test_throws ArgumentError IB.rotg(Float16(1), Float16(2), W32)
    @test_throws ArgumentError IB.Widened{AbstractFloat}(R)
    # A promotion without a concrete type, BFloat16 with Float16, has no
    # compute type: the entry points and the queries raise.
    WB = IB.Widened{BFloat16}(R)
    h2 = Float16[1, 2]
    H = Float16[1 2; 3 4]
    for f in (() -> IB.compute_type(WB, h2), () -> IB.dot(h2, h2, WB),
              () -> IB.dot(h2, h2, IB.Widened{BFloat16}(IB.Fast())), () -> IB.nrm2(h2, WB),
              () -> IB.gemm!('N', 'N', 1, H, H, 0, copy(H), WB),
              () -> IB.symm!('L', 'U', 1, H, H, 0, copy(H), WB),
              () -> IB.gemm_workspace_size(Float16, 2, 2, 2, WB),
              () -> IB.dot(BFloat16[1], BFloat16[1], IB.Widened{Float16}(R)))
        @test_throws ArgumentError f()
    end
    # Workspace sizes are those of the inner algorithm.
    @test IB.gemm_workspace_size(Float32, 5, 6, 7, W32) == 0
    @test IB.syrk_workspace_size(Float32, 5, 7, W32) == 0
    @test IB.trsm_workspace_size(Float32, 'L', 5, 6, W32) == 0
    @test IB.gemv_workspace_size(Float32, 5, 6, W32) == 0
    # No default algorithm widens.
    for f in (IB.dot, IB.axpy!, IB.gemv!, IB.gemm!)
        args = f === IB.dot ? (h, h) : f === IB.axpy! ? (h, h) :
               f === IB.gemv! ? (Float16.(randn(2, 2)), h[1:2], h[1:2]) :
               (Float16.(randn(2, 2)), Float16.(randn(2, 2)), Float16.(randn(2, 2)))
        @test !(IB.default_algorithm(f, args...) isa IB.Widened)
    end
    # gemm!, the rank-k products and symm! take the workspace of the inner
    # algorithm in the compute type, and a store into the output follows each
    # block of kc steps of a blocked driver; trsm! adds copies of A and B and
    # rounds each unknown once.
    P = IB.Packed{8,1,6,1}(16, 10, 12)
    S = IB.BySize(IB.Unpacked{8,1,6,1}(), P, IB.PackThreshold(1, 1, 1, 0),
                  IB.PackThreshold(1, 1, 1, 0), IB.PackThreshold(1, 1, 1, 0))
    V = IB.Vectorized{8,2}()
    for (m, n, k) in ((1, 1, 1), (5, 4, 3), (40, 30, 25)), inner in (P, S)
        WP = IB.Widened{Float32}(inner)
        for T in (Float16, Float32, Float64)
            @test IB.gemm_workspace_size(T, m, n, k, WP) ==
                  IB.gemm_workspace_size(promote_type(Float32, T), m, n, k, inner)
        end
        @test_throws ArgumentError IB.gemm_workspace_size(Int, m, n, k, WP)
        @test IB.syrk_workspace_size(Float16, n, k, WP) ==
              IB.syrk_workspace_size(Float32, n, k, inner)
        @test IB.gemmt_workspace_size(Float16, n, k, WP) ==
              IB.gemmt_workspace_size(Float32, n, k, inner)
        # A widened symm! makes no dense copy of a small order: its query is
        # the packed minimum of the inner algorithm.
        @test IB.symm_workspace_size(Float16, 'L', m, n, WP) ==
              IB.symm_minimum_workspace(:symm!, Float32, 'L', m, n, inner)
        @test IB.gemm_workspace_size(Float16, m, n, k, IB.Widened{Float32}(IB.Reference())) == 0
        for side in ('L', 'R')
            @test IB.trsm_workspace_size(Float16, side, m, n, WP) >= 0
            @test IB.storage_roundings(IB.trsm!, WP, side, m, n) == 1
        end
        @test IB.storage_roundings(IB.gemm!, WP, m, n, k) == max(1, cld(k, P.kc))
        @test IB.storage_roundings(IB.syrk!, WP, n, k) == max(1, cld(k, P.kc))
        @test IB.storage_roundings(IB.herk!, WP, n, k) == max(1, cld(k, P.kc))
    end
    @test IB.gemv_workspace_size(Float16, 70, 40, IB.Widened{Float32}(V)) ==
          IB.gemv_workspace_size(Float32, 70, 40, V) == 70 * 4 + 63
    @test IB.storage_roundings(IB.gemm!, IB.Widened{Float32}(IB.Unpacked{8,1,6,1}()), 5, 4, 300) == 1
    @test IB.storage_roundings(IB.gemm!, W32, 5, 4, 300) == 1
    @test IB.storage_roundings(IB.trsm!, W32, 'L', 300, 4) == 1
    # trmm! stores each result once, and symm! and hemm! count the stores of
    # their gemm! driver; their depth and weight delegate to the inner
    # algorithm.
    @test IB.storage_roundings(IB.trmm!, W32, 5) == 1
    for f in (IB.symm!, IB.hemm!)
        @test IB.storage_roundings(f, W32, 5, 4, 300) == 1
        @test IB.storage_roundings(f, IB.Widened{Float32}(P), 5, 4, 300) == cld(300, P.kc)
    end
    @test IB.rounding_depth(IB.trmm!, W32, Float32, 7) ==
          IB.rounding_depth(IB.trmm!, IB.Reference(), Float32, 7)
    @test IB.underflow_weight(IB.trmm!, W32, Float32, 1.5, 7) ==
          IB.underflow_weight(IB.trmm!, IB.Reference(), Float32, 1.5, 7)
    # The widened call allocates nothing.
    @test isempty(allocations(IB.axpy!, Float16, Vector{Float16}, Vector{Float16}, typeof(W32)))
    @test isempty(allocations(IB.gemm!, Char, Char, Float16, Matrix{Float16}, Matrix{Float16},
                              Float16, Matrix{Float16}, typeof(W32)))
end
