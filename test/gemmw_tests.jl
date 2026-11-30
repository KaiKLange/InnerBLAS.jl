# Tests of the diagonal-weighted products `gemmw!`, `syrkw!` and `herkw!`: the
# bits of the weighted copy followed by `gemm!` or `gemmt!`, accuracy against
# a higher precision, real and complex weights, the untouched other triangle
# and the real diagonal of `herkw!`, the quick paths, the errors and
# allocation.

@testitem "gemmw!: the bits of the weighted copy and gemm!" tags = [:products] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4701)
    inner = zeros(UInt8, 1 << 22)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n, k) in ((1, 1, 1), (5, 7, 3),
                                                                       (40, 9, 30), (9, 40, 300))
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        d0 = IB.default_algorithm(IB.gemm!, T)
        # Packed and a BySize that packs every product fill the packed
        # blocks with the weighted elements, with the bits of the copy.
        z = IB.PackThreshold(0, 0, 0, 0)
        packing = IB.BySize(d0.unpacked, d0.packed, z, z, z)
        for ta in flags, tb in flags, D in (T <: Complex ? (real(T), T) : (T,)),
            alg in (IB.Reference(), d0, d0.packed, packing)

            d = test_randn(rng, D, k)
            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = test_randn(rng, T, m, n)
            ws = zeros(UInt8, IB.gemmw_workspace_size(T, m, n, k, alg))
            got = IB.gemmw!(ta, tb, T(0.5), A, d, B, T(-0.25), copy(C0), ws, alg)
            opB = tb == 'N' ? B : tb == 'T' ? transpose(B) : adjoint(B)
            W = [IB.scale(d[p] isa Real ? real(T)(d[p]) : T(d[p]), T(opB[p, j]))
                 for p in 1:k, j in 1:n]
            expected = IB.gemm!(ta, 'N', T(0.5), A, W, T(-0.25), copy(C0), inner, alg)
            @test bits_equal(got, expected)
            alg === d0.packed &&
                @test length(ws) == IB.gemm_workspace_size(T, m, n, k, alg)
        end
    end
end

@testitem "syrkw!, herkw!: the bits of the weighted copy and gemmt!" tags = [:products] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4702)
    triangle(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                         for i in axes(C, 1), j in axes(C, 2)]
    inner = zeros(UInt8, 1 << 22)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (n, k) in ((1, 1), (7, 3), (33, 300)),
        f in (T <: Real ? (IB.syrkw!,) : (IB.syrkw!, IB.herkw!)), uplo in ('U', 'L')

        herm = f === IB.herkw!
        d0 = IB.default_algorithm(IB.gemm!, T)
        z = IB.PackThreshold(0, 0, 0, 0)
        packing = IB.BySize(d0.unpacked, d0.packed, z, z, z, IB.TrsmThreshold(z),
                            IB.TrsmThreshold(z), z, z)
        for trans in ('N', herm ? 'C' : 'T'), alg in (IB.Reference(), d0, d0.packed, packing)
            A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            d = test_randn(rng, real(T), k)
            α, β = herm ? (0.5, -0.25) : (T(0.5), T(-0.25))
            ws = zeros(UInt8, IB.syrkw_workspace_size(T, n, k, alg))
            got = f(uplo, trans, α, A, d, β, copy(C0), ws, alg)
            opA = trans == 'N' ? A : herm ? adjoint(A) : transpose(A)
            second = herm ? adjoint(opA) : transpose(opA)
            W = [IB.scale(real(T)(d[p]), T(second[p, j])) for p in 1:k, j in 1:n]
            ta = trans == 'N' ? 'N' : herm ? 'C' : 'T'
            expected = IB.gemmt!(uplo, ta, 'N', α, A, W, β, copy(C0), inner, alg)
            herm && for i in 1:n
                expected[i, i] = real(expected[i, i])
            end
            @test bits_equal(got, expected)
            @test bits_equal(got - triangle(got, uplo), C0 - triangle(C0, uplo))
            # The accuracy, against a higher precision.
            Ab, db = to_reference(A), to_reference(d)
            opAb = trans == 'N' ? Ab : herm ? Ab' : transpose(Ab)
            exact = α .* (opAb * Diagonal(db) * (herm ? opAb' : transpose(opAb))) .+
                    β .* to_reference(C0)
            herm && for i in 1:n
                exact[i, i] = real(exact[i, i])
            end
            S = abs(α) .* (abs.(opAb) * Diagonal(abs.(db)) * transpose(abs.(opAb))) .+
                abs(β) .* abs.(to_reference(C0))
            D = IB.rounding_depth(f, alg, T, n, k)
            bound = product_bound(S, D, complex_factor(T, α, β), 2k + 4, T)
            @test error_ratio(triangle(got, uplo), triangle(exact, uplo),
                              triangle(bound, uplo) .+ (bound .== 0)) <= 1
        end
    end
end

@testitem "herkw!: real transpose flags and stored triangle" tags = [:products] begin
    const IB = InnerBLAS
    # Exact products let both reproducible and Fast calls use the same oracle.
    for T in (Float16, Float32, Float64)
        A = T[1 2; 3 4; 5 6]
        d = T[2, -1, 1]
        for alg in (IB.Reference(), IB.Fast()), trans in ('N', 'T', 'C')
            operand = trans == 'N' ? permutedims(A) : A
            ws = zeros(UInt8, IB.syrkw_workspace_size(T, 2, 3, alg))
            C = T[NaN -17; NaN NaN]
            @test IB.herkw!('L', trans, 1, operand, d, 0, C, ws, alg) == T[18 -17; 22 28]
        end
    end
end

@testitem "gemmw!, syrkw!, herkw!: quick paths, errors and allocation" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        A, B, C, d = ones(T, 4, 3), ones(T, 3, 5), ones(T, 4, 5), ones(real(T), 3)
        ws = zeros(UInt8, IB.gemmw_workspace_size(T, 4, 5, 3))
        # α == 0 scales C without reading A, d or B; β == 0 does not read C.
        @test IB.gemmw!('N', 'N', 0, fill(T(NaN), 4, 3), fill(real(T)(NaN), 3),
                        fill(T(NaN), 3, 5), 2, copy(C), ws) == 2 .* C
        @test !any(isnan, IB.gemmw!('N', 'N', 1, A, d, B, 0, fill(T(NaN), 4, 5), ws))
        Cc = copy(C)
        @test_throws DimensionMismatch IB.gemmw!('N', 'N', 1, A, ones(real(T), 2), B, 1, Cc, ws)
        @test_throws ArgumentError IB.gemmw!('N', 'N', 1, A, d, B, 1, Cc, ws[1:(end - 1)])
        @test_throws ArgumentError IB.gemmw!('N', 'N', 1, A, d, B, 1, Cc, ws,
                                             IB.Vectorized{4,2}())
        T <: Real && @test_throws ArgumentError IB.gemmw!('N', 'N', 1, A, ones(ComplexF64, 3), B,
                                                          1, Cc, ws)
        @test Cc == C
        S = ones(T, 4, 4)
        wsr = zeros(UInt8, IB.syrkw_workspace_size(T, 4, 3))
        T <: Complex && @test_throws ArgumentError IB.herkw!('U', 'N', 1, A, ones(T, 3), 1, S,
                                                             wsr)
        T <: Complex && @test_throws ArgumentError IB.syrkw!('U', 'C', 1, A, d, 1, S, wsr)
        @test S == ones(T, 4, 4)
        M, V, D = Matrix{T}, Vector{UInt8}, Vector{real(T)}
        @test isempty(allocations(IB.gemmw!, Char, Char, T, M, D, M, T, M, V))
        @test isempty(allocations(IB.syrkw!, Char, Char, T, M, D, T, M, V))
        @test isempty(allocations(IB.herkw!, Char, Char, real(T), M, D, real(T), M, V))
    end
    @test_throws ArgumentError IB.gemmw_workspace_size(Float64, -1, 2, 2)
    @test_throws ArgumentError IB.syrkw_workspace_size(Float64, 2, -1)
end

@testitem "gemmw!, syrkw!: the weights take part in the promotion" tags = [:products] setup = [TestUtils] begin
    using ForwardDiff: Dual
    using LinearAlgebra
    const IB = InnerBLAS
    ws = zeros(UInt8, 1 << 16)
    # Float64 weights with Float16 matrices compute in Float64 and round once
    # into the Float16 output.
    expected = Float16(4096.0^2 * 1e-8)
    @test IB.gemmw!('N', 'N', 1, Float16[4096;;], [1e-8], Float16[4096;;], 0, Float16[0;;], ws,
                    IB.Reference()) == Float16[expected;;]
    @test IB.syrkw!('U', 'N', 1, Float16[4096;;], [1e-8], 0, Float16[0;;], ws,
                    IB.Reference()) == Float16[expected;;]
    @test IB.default_algorithm(IB.gemmw!, Float32[1;;], [1.0], Float32[1;;], Float32[0;;]) ===
          IB.Reference()
    # The weighted copy converts each element to the compute type before it
    # conjugates it, as gemm! and herk! do: the conjugate of an imaginary part
    # typemin(Int8) does not fit Int8 but fits Int64. The results are exact.
    A8 = Complex{Int8}[1-128im 3+2im; -128im 5-128im]
    B8 = Complex{Int8}[2-128im -1+0im; 7+1im -128im]
    d = Int64[2, -3]
    X, Y = Complex{Int128}.(A8), Complex{Int128}.(B8)
    D = Diagonal(Complex{Int128}.(d))
    op(t, M) = t == 'N' ? M : t == 'T' ? transpose(M) : adjoint(M)
    for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
        C = IB.gemmw!(ta, tb, 1, A8, d, B8, 0, zeros(Complex{Int64}, 2, 2), ws,
                      IB.Reference())
        @test C == op(ta, X) * D * op(tb, Y)
    end
    for t in ('N', 'C')
        C = IB.herkw!('U', t, 1, A8, d, 0, zeros(Complex{Int64}, 2, 2), ws, IB.Reference())
        @test triu(C) == triu(t == 'N' ? X * D * X' : X' * D * X)
    end
    for t in ('N', 'T')
        C = IB.syrkw!('U', t, 1, A8, d, 0, zeros(Complex{Int64}, 2, 2), ws, IB.Reference())
        @test triu(C) == triu(t == 'N' ? X * D * transpose(X) : transpose(X) * D * X)
    end
    a = reshape(Complex{Int8}[1 - 128im], 1, 1)
    @test IB.herkw!('U', 'N', 1, a, Int64[1], 0, zeros(Complex{Int64}, 1, 1), ws,
                    IB.Reference()) ==
          IB.herk!('U', 'N', 1, a, 0, zeros(Complex{Int64}, 1, 1), IB.Reference()) ==
          [16385 + 0im;;]
    # The tiled algorithms compute in the element type of the matrices: wider
    # weights are rejected, the same type and its real type taken.
    d0 = IB.default_algorithm(IB.gemm!, Float32)
    C = Float32[0;;]
    @test_throws ArgumentError IB.gemmw!('N', 'N', 1, Float32[1;;], [1.0], Float32[1;;], 0, C,
                                         ws, d0)
    @test_throws ArgumentError IB.syrkw!('U', 'N', 1, Float32[1;;], [1.0], 0, C, ws, d0)
    @test C == Float32[0;;]
    @test IB.gemmw!('N', 'N', 1, Float32[1;;], Float32[2], Float32[1;;], 0, C, ws, d0) ==
          Float32[2;;]
    @test IB.gemmw!('N', 'N', 1, ComplexF32[1;;], Float32[2], ComplexF32[1;;], 0,
                    ComplexF32[0;;], ws, IB.default_algorithm(IB.gemm!, ComplexF32)) ==
          ComplexF32[2;;]
    # A dual weight makes a dual compute type, which a Float64 output cannot
    # hold: a deliberate ArgumentError before any write.
    C = [0.0;;]
    @test_throws ArgumentError IB.gemmw!('N', 'N', 1, [1.0;;], [Dual(1.0, 1.0)], [1.0;;], 0, C,
                                         ws, IB.Reference())
    @test C == [0.0;;]
end
