# Run under each source revision with the same inputs. Validation is included
# in the timing because callers pay for it on every write to an indexed view.
using InnerBLAS, Random, Statistics, TOML
function indexed_trial(n, seed)
    rng = Xoshiro(seed)
    indices = randperm(rng, n)
    x = rand(rng, n)
    y = zeros(n)
    out = view(y, indices)
    update!() = InnerBLAS.axpy!(1.0, x, out)
    update!()
    @assert out == x
    bytes = @allocated update!()
    times = Float64[]
    for _ in 1:7
        fill!(y, 0)
        push!(times, @elapsed update!())
        @assert out == x
    end
    indices[end] = indices[1]
    try
        update!()
        error("duplicate index accepted")
    catch e
        e isa ArgumentError || rethrow()
    end
    return Dict("n"=>n, "seed"=>seed, "bytes"=>bytes, "seconds"=>times)
end
root = dirname(dirname(pathof(InnerBLAS)))
open(only(ARGS),"w") do io
    TOML.print(io, Dict("commit"=>readchomp(`git -C $root rev-parse HEAD`),
        "cpu"=>Sys.CPU_NAME, "julia"=>string(VERSION),
        "rows"=>[indexed_trial(n, 2791) for n in (1000,10000,30000)]))
end
