# Compare block sizes on the same matrices, rotating their measurement order.
# The 2048-column case exercises nc=2048 without the cap at n=1024.
# Run from the repository root with --project=bench -t4; writes CSV to stdout.
using InnerBLAS, Random, Statistics, Printf, Dates
include(joinpath(@__DIR__, "..", "..", "..", "bench", "barrier.jl"))
const IB = InnerBLAS
const ROUNDS = 7

function set_qos()
    Sys.isapple() || return nothing
    status = ccall(:pthread_set_qos_class_self_np, Cint, (Cuint, Cint), 0x21, 0)
    status == 0 || error("pthread_set_qos_class_self_np failed with $status")
    return nothing
end

function confirm(::Type{T}, n, callers) where {T}
    m = k = 1024
    W, R, NR, KU = typeof(IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;]).packed).parameters
    choices = ((384, 2048), (96, 256), (96, 512), (96, 1024), (192, 1024))
    algorithms = map(choices) do (akib, nc)
        mc = max(R * W, (akib * 1024 ÷ (IB.PROFILE_KC * sizeof(T))) ÷ (R * W) * (R * W))
        IB.Packed{W,R,NR,KU}(mc, IB.PROFILE_KC, nc)
    end
    bytes = maximum(alg -> IB.gemm_workspace_size(T, m, n, k, alg), algorithms)
    data = map(1:callers) do w
        rng = Xoshiro(100 + w)
        (; A=randn(rng, T, m, k), B=randn(rng, T, k, n), C=zeros(T, m, n),
           expected=zeros(T, m, n), ws=zeros(UInt8, bytes))
    end
    orders = [circshift(collect(eachindex(algorithms)), r - 1) for r in 1:ROUNDS]
    starts = zeros(UInt64, ROUNDS, length(choices), callers)
    ends = similar(starts)
    bar = SpinBarrier(callers)
    Threads.@threads :static for w in 1:callers
        try
            set_qos()
            d = data[w]
            for (i, alg) in enumerate(algorithms)
                IB.gemm!('N', 'N', one(T), d.A, d.B, zero(T), d.C, d.ws, alg)
                if i == 1
                    copyto!(d.expected, d.C)
                else
                    isequal(d.expected, d.C) || error("block sizes changed the result for $T")
                end
            end
            for r in 1:ROUNDS, i in orders[r]
                wait_barrier(bar)
                t0 = time_ns()
                IB.gemm!('N', 'N', one(T), d.A, d.B, zero(T), d.C, d.ws, algorithms[i])
                t1 = time_ns()
                starts[r, i, w], ends[r, i, w] = t0, t1
                wait_barrier(bar)
            end
        catch
            abort_barrier!(bar)
            rethrow()
        end
    end
    for r in 1:ROUNDS, (i, (akib, nc)) in enumerate(choices)
        wall = (maximum(@view ends[r, i, :]) - minimum(@view starts[r, i, :])) / 1e9
        gf = (T <: Complex ? 8 : 2) * m * n * k * callers / wall / 1e9
        @printf("%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%.9f,%.3f\n",
                T, W, R, NR, KU, m, n, k, callers, akib, nc, r, wall, gf)
    end
    flush(stdout)
    return nothing
end

Threads.nthreads() >= 4 || error("start Julia with -t4")
println("# time_utc=", now(UTC), " commit=", strip(read(`git rev-parse HEAD`, String)),
        " cpu=", Sys.CPU_NAME, " julia=", VERSION,
        " qos=", Sys.isapple() ? "user_interactive" : "none")
println("type,W,R,NR,KU,m,n,k,callers,A_KiB,nc,round,wall_s,aggregate_GFs")
for T in (Float64, ComplexF64), n in (1024, 2048), callers in (1, 4)
    println(stderr, "$T, n=$n, callers=$callers")
    confirm(T, n, callers)
end
