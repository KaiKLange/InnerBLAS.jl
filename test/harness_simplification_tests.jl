@testsetup module SimplificationStudy
include(joinpath(@__DIR__, "..", "bench", "simplification_study.jl"))
end

@testitem "harness: triangle reuse checks and allocation" tags = [:other, :allocation] setup = [SimplificationStudy] begin
    const S = SimplificationStudy
    cases = S.triangle_reuse_trials(Float64; shapes=((8, 2),), counts=(1, 2))
    @test length(cases) == 24
    for c in cases
        @test c.check()["check_passed"]
        @test S.trial_allocated(c) == 0
        @test c.fields["packing_included"]
        c.reset()
        @test all(isequal.(c.fixture.outputs, c.fixture.originals))
    end
end
