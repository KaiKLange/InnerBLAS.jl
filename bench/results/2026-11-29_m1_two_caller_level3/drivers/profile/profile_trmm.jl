# Statistical stack samples of the ordinary Fast TRMM path from two callers.
using Profile
include(joinpath(pwd(), "bench", "matrix_callers.jl"))

# This boundary lets the reader separate kernel stacks from input restoration,
# scheduler activity and the profiling machinery.
@noinline function measured_trmm!(b, c, o)
    Base.donotdelete(call!(b, c, o))
    return nothing
end

function exercise(b, c, ops, duration)
    counts = zeros(Int, 2)
    Threads.@threads :static for w in 1:2
        o = ops[w]
        start = time_ns()
        while (time_ns() - start) < duration
            restore!(c, o)
            measured_trmm!(b, c, o)
            counts[w] += 1
        end
    end
    return counts
end

function kernel_stacks()
    data, info = Profile.retrieve(; include_meta=false)
    counts = Dict{String,Int}()
    frames = String[]
    total = 0
    inside = false
    for ip in data
        if iszero(ip)
            total += 1
            if inside
                stack = join(frames, "|")
                counts[stack] = get(counts, stack, 0) + 1
            end
            empty!(frames)
            inside = false
        elseif !inside
            for f in info[ip]
                if f.func === :measured_trmm!
                    inside = true
                    break
                end
                # Caller ancestry survives inlining in Julia's line-info table.
                # Store names and source lines rather than process addresses.
                f.from_c || push!(frames, string(f.func, "@", basename(string(f.file)), ":", f.line))
            end
        end
    end
    @assert sum(values(counts)) >= 500
    return (; counts, total)
end

function main(seed, outfile)
    source = measurement_source_state()
    @assert !source.dirty && Sys.CPU_NAME == image_target() == "apple-m1" && image_threads() == 1
    check_measurement_settings()
    BLAS.set_num_threads(1)
    @assert Threads.nthreads()==2
    b = FocusVariant("fast", IB.Fast(), true)
    suites = Dict{String,Any}()
    for n in shuffle(StableRNG(seed), [32, 128, 256, 512])
        c = Case(TrmmKernel('L','L','N','N'), Float32, n, n; alpha=0.7)
        ops = [caller_operands(b, c, w, "dense", seed) for w in 1:2]
        exercise(b, c, ops, 100_000_000)
        for o in ops
            @assert allocated_bytes(b, c, o)==0 && check_results(b, c, o, [o.B]; λ=6).passed
        end
        GC.gc()
        Profile.init(n=2_000_000, delay=0.001)
        Profile.clear()
        counts = Profile.@profile exercise(b, c, ops, 3_000_000_000)
        stacks = kernel_stacks()
        @assert all(o -> check_results(b, c, o, [o.B]; λ=6).passed, ops)
        suites[string(n)] = Dict("calls"=>counts, "total_stacks"=>stacks.total,
            "kernel_stacks"=>stacks.counts, "checked_callers"=>2, "allocated_bytes"=>0)
    end
    @assert git_state()==source
    open(outfile, "w") do io
        TOML.print(io, Dict("source"=>source.commit, "script_sha256"=>file_hash(@__FILE__),
            "julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME, "image"=>image_target(),
            "image_threads"=>image_threads(), "callers"=>Threads.nthreads(), "seed"=>seed,
            "sampling_interval_seconds"=>0.001, "seconds_per_case"=>3, "cases"=>suites); sorted=true)
    end
end

main(parse(Int, ARGS[1]), ARGS[2])
