@testitem "profile algorithms: allocation checks for every BLAS type" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), target in (:avx2, :avx512, :neon)
        profile = IB.gemm_profile(T, target)
        M, Ws, R = Matrix{T}, Vector{UInt8}, real(T)
        product, solve = typeof(profile.bysize), typeof(profile.trsm)
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, Ws, product))
        @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, M, Ws, product))
        @test isempty(allocations(IB.herk!, Char, Char, R, M, R, M, Ws, product))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, T, M, M, Ws, solve))
    end
end

@testitem "reversed vectors: allocation checks for every BLAS type" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = typeof(view(zeros(T, 4), 4:-1:1))
        for f in (IB.dot, IB.dotc, IB.dotu, IB.copy!, IB.swap!)
            @test isempty(allocations(f, V, V))
        end
        for f in (IB.nrm2, IB.asum, IB.iamax)
            @test isempty(allocations(f, V))
        end
        @test isempty(allocations(IB.fill!, V, T))
        @test isempty(allocations(IB.scal!, T, V))
        @test isempty(allocations(IB.axpy!, T, V, V))
        @test isempty(allocations(IB.axpby!, T, V, T, V))
        @test isempty(allocations(IB.rot!, V, V, real(T), T))
    end
end
