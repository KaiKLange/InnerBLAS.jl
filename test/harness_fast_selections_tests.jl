@testsetup module FastSelectionsHarness
include(joinpath(@__DIR__, "..", "bench", "fast_selections.jl"))
end

@testitem "harness: explicit Fast selections restore valid nonallocating calls" tags = [:other, :allocation] setup = [FastSelectionsHarness] begin
    const H = FastSelectionsHarness
    pairs = H.selection_pairs()
    @test length(pairs) == 14
    @test length(unique(p.label for p in pairs)) == length(pairs)
    orders = H.selection_orders(H.Xoshiro(721), length(pairs), 30)
    @test all(count(identity, order) == 15 && length(order) == 30 for order in orders)
    @test orders == H.selection_orders(H.Xoshiro(721), length(pairs), 30)
    @test_throws ErrorException H.selection_orders(H.Xoshiro(721), 1, 1)
    @test_throws ErrorException H.selection_orders(H.Xoshiro(721), 1, 3)
    for p in pairs, t in p.trials
        @test t.check()["check_passed"]
        @test H.trial_allocated(t) == 0
        timed = H.trial_time(t; seconds=0.0001)
        @test !timed["allocated"] && timed["evals"] == 1
        @test t.check()["check_passed"]
    end
end
