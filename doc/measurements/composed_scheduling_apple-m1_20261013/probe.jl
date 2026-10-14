# Run from the repository root with Julia --project=bench -t 4.
using Statistics, TOML, SHA, StableRNGs
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "common.jl"))
include(joinpath(ROOT, "bench", "backends.jl"))
include(joinpath(ROOT, "bench", "kernels.jl"))
include(joinpath(ROOT, "bench", "rounds.jl"))
BLAS.set_num_threads(1)

function samples(f; n=51)
    for _ in 1:5
        f()
    end
    GC.gc()
    allocation = @allocated f()
    times = Float64[]
    for _ in 1:n
        t = time_ns()
        Base.donotdelete(f())
        push!(times, (time_ns() - t) / 1e9)
    end
    return (; minimum_seconds=minimum(times), median_seconds=median(times), allocation)
end
function two_phases(callers, slots)
    for _ in 1:2
        on_chunks(callers, length(slots)) do r
            slots[r] += 1
        end
    end
    return slots
end
b = InnerBLASBackend()
load_before = load_snapshot()
rows = Dict{String,Any}[]
for T in (Float64, ComplexF32), n in (1024, 16384), callers in (1, 2, 4)
    c = Case(ComposedKernel(256), T, n, 4)
    ops = make_operands(c, StableRNG(915); callers)
    one = make_operands(c, StableRNG(915); callers=1)
    expected = call!(b, c, one)
    actual = call!(b, c, ops)
    @assert isequal(expected, actual) && isequal(one.y, ops.y)
    persistent = time_composed_rounds(b, c, ops; rounds=51)
    @assert isequal(persistent.result, expected) && isequal(one.y, ops.y)
    timed = samples(() -> call!(b, c, ops))
    slots = zeros(Int, n ÷ 256)
    overhead = samples(() -> two_phases(callers, slots))
    push!(rows, Dict("type"=>string(T), "n"=>n, "k"=>4, "chunk"=>256,
                     "callers"=>callers, "minimum_seconds"=>timed.minimum_seconds,
                     "median_seconds"=>timed.median_seconds,
                     "allocated_bytes"=>timed.allocation,
                     "persistent_minimum_seconds"=>persistent.seconds_min,
                     "persistent_median_seconds"=>persistent.seconds_median,
                     "two_phase_minimum_seconds"=>overhead.minimum_seconds,
                     "two_phase_median_seconds"=>overhead.median_seconds,
                     "two_phase_allocated_bytes"=>overhead.allocation))
end
record = Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
              "threads"=>Threads.nthreads(), "load_before"=>load_before,
              "load_after"=>load_snapshot(), "rows"=>rows,
              "source_sha256"=>Dict(p=>bytes2hex(sha256(read(joinpath(ROOT,p))))
                  for p in ("bench/kernels.jl", "bench/backends.jl", "bench/rounds.jl")))
open(joinpath(@__DIR__, "results.toml"), "w") do io
    TOML.print(io, record; sorted=true)
end
println("12 cases passed bitwise checks; results.toml written")
