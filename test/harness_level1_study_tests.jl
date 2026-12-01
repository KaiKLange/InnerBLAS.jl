@testsetup module Level1StudyHarness
include(joinpath(@__DIR__, "..", "bench", "level1_study.jl"))
end

@testitem "harness: Level 1 peeling keeps a real scalar for complex operands" tags = [:other, :allocation] setup = [Level1StudyHarness] begin
    const H = Level1StudyHarness
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        cases = H.peeling_cases(T; ops=(:axpy_dot,), byte_sizes=(1024,))
        for c in cases
            @test c.fields["alpha_type"] == string(real(T))
            @test c.fields["alpha"] == string(real(T)(1e-6))
            c.validate()
            result = H.study_time(c.f, c.reset; seconds=0.0001)
            @test result.allocated_bytes == 0
        end
    end
end

@testitem "harness: cross-batch norm prototype preserves scaled and exceptional arithmetic" tags = [:sweep, :other] setup = [Level1StudyHarness] begin
    using Random
    const H = Level1StudyHarness
    rng = Xoshiro(410)
    for T in (Float32, Float64, ComplexF32, ComplexF64), m in (0, 1, 3, 8, 64),
        b in (0, 1, 3, 5), step in (1, 2), W in (2, 4)
        R = real(T)
        X = view(randn(rng, T, step*m, b), 1:step:step*m, :)
        r = zeros(R, b)
        for scale in (one(R), floatmin(R), nextfloat(zero(R)), sqrt(floatmax(R)))
            A = X .* scale
            H.cross_batch!(r, A, Val(W))
            expected = [InnerBLAS.nrm2(view(A,:,j), InnerBLAS.Reference()) for j in 1:b]
            @test all(zip(r, expected)) do (a, e)
                isapprox(a, e; rtol=32*max(m,1)*eps(R), atol=8*nextfloat(zero(R)))
            end
        end
        if m > 0 && b > 0
            for value in (T(Inf), T(NaN))
                X[1,1] = value
                H.cross_batch!(r, X, Val(W))
                @test isequal(r[1], InnerBLAS.nrm2(view(X,:,1)))
            end
        end
    end
    @test_throws DimensionMismatch H.cross_batch!(zeros(2), zeros(3,3), Val(2))
    @test_throws ArgumentError H.cross_batch!(zeros(3), zeros(65,3), Val(2))
end

@testitem "harness: Level 1 study restores mutable samples and retains results" tags = [:other, :allocation] setup = [Level1StudyHarness] begin
    const H = Level1StudyHarness
    result, value, max_seen = let value = Ref(0), max_seen = Ref(0)
        f = () -> begin
            value[] += 1
            max_seen[] = max(max_seen[], value[])
            value[]
        end
        reset = () -> (value[] = 0)
        H.study_time(f, reset; seconds=0.0001), value, max_seen
    end
    @test result.samples >= 7
    @test result.allocated_bytes == 0
    @test max_seen[] <= max(64, result.batch)
    @test value[] == 1
end

@testitem "harness: Level 1 norm confirmation checks new remainder lengths" tags = [:other, :allocation] setup = [Level1StudyHarness] begin
    const H = Level1StudyHarness
    for c in H.norm_confirmation_cases(Float64)
        c.fields["n"] in (10, 24, 96) || continue
        @test isnothing(c.validate())
        result = H.study_time(c.f, c.reset; seconds=0.0001)
        @test result.allocated_bytes == 0
    end
end
