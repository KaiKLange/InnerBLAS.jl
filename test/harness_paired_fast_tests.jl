@testsetup module PairedFastHarness
include(joinpath(@__DIR__, "..", "bench", "paired_fast.jl"))
end

@testitem "harness: paired Fast study restores valid nonallocating calls" tags = [:other, :allocation] setup = [PairedFastHarness] begin
    const H = PairedFastHarness
    pairs = H.paired_cases()
    orders = H.paired_orders(H.Xoshiro(701), length(pairs))
    @test all(count(identity, order) == 15 && length(order) == 30 for order in orders)
    @test orders == H.paired_orders(H.Xoshiro(701), length(pairs))
    for p in pairs, t in p.trials
        # Check again after timing, which repeatedly mutates the operands.
        @test t.check()["check_passed"]
        @test H.trial_allocated(t) == 0
        timed = H.trial_time(t; seconds=0.0001)
        @test !timed["allocated"] && timed["evals"] == 1
        @test t.check()["check_passed"]
    end
end
