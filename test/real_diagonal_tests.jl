@testitem "herk!: the real diagonal of strided and generic matrices" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    # The strided method stores the imaginary parts only; every layout,
    # including reversed and strided views, gets the diagonal of the generic
    # loop and keeps the other elements.
    rng = StableRNG(5053)
    for T in (ComplexF32, ComplexF64), n in 0:9
        P = randn(rng, T, 2n + 3, 2n + 3)
        for idx in ((2:(n + 1), 3:(n + 2)), (1:2:2n, 2:2:2n), (n:-1:1, 1:n), (1:n, 2n:-2:1))
            expected, got = copy(P), copy(P)
            invoke(IB.real_diagonal!, Tuple{AbstractMatrix{T},Int}, view(expected, idx...), n)
            IB.real_diagonal!(view(got, idx...), n)
            @test isequal(got, expected)
            C = P[idx...]
            E = copy(C)
            invoke(IB.real_diagonal!, Tuple{AbstractMatrix{T},Int}, E, n)
            IB.real_diagonal!(C, n)
            @test isequal(C, E)
        end
    end
    # Types whose elements are not two inline IEEE parts take the generic loop.
    for T in (ComplexF16, Complex{BigFloat}), n in (0, 1, 5)
        C = [T(i + j, i - j) for i in 1:(n + 1), j in 1:(n + 1)]
        expected = copy(C)
        invoke(IB.real_diagonal!, Tuple{AbstractMatrix{T},Int}, expected, n)
        IB.real_diagonal!(C, n)
        IB.real_diagonal!(view(C, 1:n, 2:(n + 1)), n)
        invoke(IB.real_diagonal!, Tuple{AbstractMatrix{T},Int}, view(expected, 1:n, 2:(n + 1)), n)
        GC.gc()
        @test isequal(C, expected)
    end
    A = Complex{BigFloat}.(randn(rng, ComplexF64, 4, 3))
    C = Complex{BigFloat}.(randn(rng, ComplexF64, 4, 4))
    R = IB.her2k!('L', 'N', 1, A, A, 0.5, copy(C))
    GC.gc()
    expected = 2 * A * A' + C / 2
    @test all(iszero(imag(R[i, i])) for i in 1:4)
    @test all(abs(R[i, j] - expected[i, j]) < 1e-60 for j in 1:4 for i in (j + 1):4)
    @test all(abs(R[i, i] - real(expected[i, i])) < 1e-60 for i in 1:4)
end

@testitem "Codegen: the real diagonal avoids gathers and scatters" tags = [:codegen, :other] begin
    using InteractiveUtils
    const IB = InnerBLAS
    # A loop of whole complex elements a run-time stride apart compiles to
    # gathers and scatters with AVX-512, about 30 cycles each on a Xeon
    # W-2145; the strided method stores one imaginary part at a time.
    for T in (ComplexF32, ComplexF64),
        M in (Matrix{T}, SubArray{T,2,Matrix{T},Tuple{UnitRange{Int},UnitRange{Int}},false},
              SubArray{T,2,Matrix{T},Tuple{StepRange{Int,Int},StepRange{Int,Int}},false})

        code = sprint(io -> code_native(io, IB.real_diagonal!, (M, Int); debuginfo=:none))
        @test !occursin("gather", code)
        @test !occursin("scatter", code)
    end
end
