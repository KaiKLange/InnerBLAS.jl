# Block sizes of the packed gemm! with concurrent callers: for each type,
# tile, number of callers, `mc` and `nc`, every caller multiplies its own
# n × n matrices with `Packed` and its own workspace, all callers starting
# together after a barrier in each round. `kc` is `PROFILE_KC`, so every
# configuration gives the same bits; `mc` and `nc` change only the speed.
# `mc` is chosen for packed blocks of `op(A)` of `A_KIB` KiB, rounded down to
# whole micro-panels; `nc` is the number of columns of the packed block of
# `op(B)`. Writes tab-separated lines: type, tile, callers, mc, nc, A block
# KiB, nominal B capacity KiB (kc*nc*sizeof(T), before clipping nc to N),
# the median over the rounds of the mean time per call over
# the callers (s), the median of the slowest caller's time (s), and the
# aggregate GF/s from the median span of the round.
#
# The tiles are the default and the profile of a register file
# (`gemm_profile`), `:avx512` unless named.
#
# Usage, from the repository root; the optional arguments are the numbers of
# callers (default 1,2,4,8), Julia with as many threads as the largest, and
# the register file of the profile:
#   taskset -c 0-7 julia --project=bench -t8 <this file> > blocks.tsv
#   julia --project=bench -t4 <this file> 1,2,4 neon > blocks.tsv     # Apple M1
# On macOS each caller requests the user-interactive scheduling class, as in
# doc/measurements/m1_concurrent_callers_20261005/concurrent.jl.

include(joinpath(@__DIR__, "..", "..", "..", "bench", "barrier.jl"))
using InnerBLAS, Random, Statistics, Printf
const IB = InnerBLAS

const N = 1024
const CALLERS = Tuple(parse.(Int, split(get(ARGS, 1, "1,2,4,8"), ",")))
const PROFILE = Symbol(get(ARGS, 2, "avx512"))
const A_KIB = (96, 192, 384, 768)
const NCS = (256, 512, 1024, 2048, 4096)
const ROUNDS = 5

function set_qos()
    Sys.isapple() || return nothing
    status = ccall(:pthread_set_qos_class_self_np, Cint, (Cuint, Cint), 0x21, 0)
    status == 0 || error("pthread_set_qos_class_self_np failed with $status")
    return nothing
end

function measure(::Type{T}, tile, callers, mc, nc) where {T}
    W, R, NR, KU = tile
    alg = IB.Packed{W,R,NR,KU}(mc, IB.PROFILE_KC, nc)
    bar = SpinBarrier(callers)
    times = zeros(ROUNDS, callers)
    starts = zeros(UInt64, ROUNDS, callers)
    ends = zeros(UInt64, ROUNDS, callers)
    Threads.@threads :static for w in 1:callers
        try
            set_qos()
            rng = Xoshiro(w)
            A, B, C = randn(rng, T, N, N), randn(rng, T, N, N), zeros(T, N, N)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, N, N, N, alg))
            IB.gemm!('N', 'N', one(T), A, B, zero(T), C, ws, alg)
            for r in 1:ROUNDS
                wait_barrier(bar)
                t0 = time_ns()
                IB.gemm!('N', 'N', one(T), A, B, zero(T), C, ws, alg)
                t1 = time_ns()
                starts[r, w], ends[r, w], times[r, w] = t0, t1, (t1 - t0) / 1e9
                wait_barrier(bar)
            end
        catch
            abort_barrier!(bar)
            rethrow()
        end
    end
    spans = [(maximum(ends[r, :]) - minimum(starts[r, :])) / 1e9 for r in 1:ROUNDS]
    flops = (T <: Complex ? 8 : 2) * N^3 * callers
    return (median(vec(mean(times; dims=2))), median(vec(maximum(times; dims=2))),
            flops / median(spans) / 1e9)
end

Threads.nthreads() >= maximum(CALLERS) || error("start Julia with -t $(maximum(CALLERS))")
for T in (Float64, ComplexF64)
    F = real(T)
    tiles = (("default", typeof(IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;]).unpacked).parameters),
             (string(PROFILE), typeof(IB.gemm_profile(T, PROFILE).unpacked).parameters))
    for (name, tile) in tiles, callers in CALLERS, akib in A_KIB, nc in NCS
        W, R = tile[1], tile[2]
        MR = R * W
        mc = max(MR, (akib * 1024 ÷ (IB.PROFILE_KC * sizeof(T))) ÷ MR * MR)
        t, slow, gf = measure(T, tile, callers, mc, nc)
        @printf("%s\t%s\t%d\t%d\t%d\t%d\t%d\t%.6f\t%.6f\t%.1f\n", T, name, callers, mc, nc,
                mc * IB.PROFILE_KC * sizeof(T) ÷ 1024, IB.PROFILE_KC * nc * sizeof(T) ÷ 1024,
                t, slow, gf)
        flush(stdout)
    end
end
