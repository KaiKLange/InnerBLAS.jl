@testitem "profile algorithms: allocation Float32 avx2" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(Float32, :avx2)
end

@testitem "profile algorithms: allocation Float32 avx512" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(Float32, :avx512)
end

@testitem "profile algorithms: allocation Float32 neon" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(Float32, :neon)
end

@testitem "profile algorithms: allocation Float64 avx2" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(Float64, :avx2)
end

@testitem "profile algorithms: allocation Float64 avx512" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(Float64, :avx512)
end

@testitem "profile algorithms: allocation Float64 neon" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(Float64, :neon)
end

@testitem "profile algorithms: allocation ComplexF32 avx2" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(ComplexF32, :avx2)
end

@testitem "profile algorithms: allocation ComplexF32 avx512" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(ComplexF32, :avx512)
end

@testitem "profile algorithms: allocation ComplexF32 neon" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(ComplexF32, :neon)
end

@testitem "profile algorithms: allocation ComplexF64 avx2" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(ComplexF64, :avx2)
end

@testitem "profile algorithms: allocation ComplexF64 avx512" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(ComplexF64, :avx512)
end

@testitem "profile algorithms: allocation ComplexF64 neon" tags = [:sweep, :products, :allocation] setup = [TestUtils] begin
    include("support/profile_allocation_checks.jl")
    check_profile_allocations(ComplexF64, :neon)
end

@testitem "reversed vectors: allocation checks for every BLAS type" tags = [:other, :allocation] setup = [TestUtils] begin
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
