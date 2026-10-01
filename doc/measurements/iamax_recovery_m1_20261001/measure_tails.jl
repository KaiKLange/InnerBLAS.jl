include(joinpath(@__DIR__, "..", "level1_m1_20260930", "focused.jl"))
include(joinpath(@__DIR__, "..", "level1_m1_20260930", "proto_iamax.jl"))
include(joinpath(@__DIR__, "proto_iamax_recovery.jl"))

struct TailBackend <: Backend end
bl_iamax(::TailBackend, x) = VectorIamaxRecovery.block_iamax(
    x, Val(256), IB.Vectorized{8,2}(), Val(:hybrid))

open(joinpath(@__DIR__, "tails.csv"), "w") do io
    println(io, "type,stride,profile,n,expected,actual,median_ns,allocated")
    for T in (Float32, ComplexF32, Float64, ComplexF64), stride in (1, 2),
        profile in ("increasing_nan", "prefix_tie", "block_records")
        c = makecase(IamaxKernel(), T, 4099; stride)
        ops = make_operands(c, StableRNG(20260930))
        ops.x .= T.(1:length(ops.x))
        if profile == "increasing_nan"
            ops.x[end - 1] = T(NaN)
        elseif profile == "prefix_tie"
            ops.x[256:end] .= T(256)
        else
            # Consecutive improving blocks with maxima away from the last lane.
            ops.x[256:256:end] .= zero(T)
        end
        expected = IB.iamax(ops.x)
        actual = bl_iamax(TailBackend(), ops.x)
        t = fixed_time(TailBackend(), c, ops; seconds=0.01)
        println(io, join((T, stride, profile, c.n, expected, actual,
                         t.seconds_median * 1e9, t.allocated), ','))
    end
end
println("tail workload measurements complete")
