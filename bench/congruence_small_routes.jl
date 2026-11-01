# Compare the small routes of `Fast` for `sycong!` and `hecong!`
# (`congruence_fast_route` in src/fast_congruence.jl) with each other and
# with `gemm3!` with the order 'L' on the dense matrix of A, over orders `m`
# of A and `n` of C up to 64. Each line prints the minimum time of `gemm3!`
# in microseconds, the ratios of the minimum times of each route to it, and
# the route that `Fast` selects; a ratio below one is faster. The routes are
# called through `fast_congruence!`, past the entry checks, which take about
# 0.05 us. The variants are timed interleaved, by loops of calls through a
# function that is not inlined, which time only the call. Run one type and
# flag per process, pinned to one core:
#
#     taskset -c 7 julia -t1 --project=bench bench/congruence_small_routes.jl ComplexF64 C
#
# The flag is `T` (`'C'` for `hecong!` of a complex type), `N`, or `S` for
# `sycong!` with `'T'` of a complex type. Optional third and fourth
# arguments list the orders of A and of C, comma-separated. A fifth argument
# `profile` runs the routes, and the composition also for a real type, with
# the `bysize` of `tuned_profile(T)`, measured at the start, and prints the
# route of `Fast` with a profile (`congruence_profile_composition`):
#
#     taskset -c 7 julia -t1 --project=bench bench/congruence_small_routes.jl Float64 N 8,16,32,48,64 4,8,16,32,48,64 profile
using InnerBLAS, Printf, Random
const IB = InnerBLAS

@noinline function route_call(route::Symbol, kernel::Symbol, h::Val, left::Bool, A, U, C,
                              ws, inner, m::Int, n::Int)
    IB.fast_congruence!(kernel, h, IB.Lower(), IB.Lower(), 0.75, A, U, 0.5, C, ws, inner,
                        route, left, m, n)
    return nothing
end
@noinline function gemm3_call(tv::Char, tu::Char, A, U, C, ws)
    IB.gemm3!('L', tv, tu, 0.75, U, A, U, 0.5, C, ws)
    return nothing
end
function call_loop(g::G, args::Tuple, calls::Int) where {G}
    for _ in 1:calls
        g(args...)
    end
    return nothing
end
# The minimum time of one call over 9 loops of about 4 ms each, in seconds.
function call_time(g::G, args::Tuple) where {G}
    call_loop(g, args, 2)
    calls = max(1, round(Int, 0.004 / max(@elapsed(call_loop(g, args, 1)), 1e-9)))
    return minimum(@elapsed(call_loop(g, args, calls)) for _ in 1:9) / calls
end

function main(args)
    T = Dict("Float32" => Float32, "Float64" => Float64, "ComplexF32" => ComplexF32,
             "ComplexF64" => ComplexF64)[args[1]]
    flag = args[2][1]
    herm = T <: Complex && flag != 'S'
    left = flag != 'N'
    trans = left ? (herm ? 'C' : 'T') : 'N'
    orders(k, default) = length(args) >= k ? parse.(Int, split(args[k], ",")) : default
    ms = orders(3, [8, 16, 24, 31, 32, 36, 40, 44, 47, 48, 52, 56, 60, 64])
    ns = orders(4, [1, 2, 3, 4, 8, 16, 24, 31, 32, 36, 40, 44, 47, 48, 52, 56, 60, 64])
    profile = length(args) >= 5 && args[5] == "profile"
    routes = T <: Complex ? [:tiled, :composition] :
             profile ? [:tiled, :columns, :composition] : [:tiled, :columns]
    f = herm ? IB.hecong! : IB.sycong!
    kernel = herm ? :hecong! : :sycong!
    tt = herm ? 'C' : 'T'
    tv, tu = left ? (tt, 'N') : ('N', tt)
    println("# $T trans=$trans ", herm ? "hecong!" : "sycong!",
            ": gemm3! in us, then ratios to it")
    println(rpad("m", 6), rpad("n", 6), rpad("gemm3!", 10), join(rpad.(routes, 13)), "route")
    rng = Xoshiro(1)
    for m in ms, n in ns
        A = randn(rng, T, m, m)
        A = A + (herm ? A' : transpose(A))
        U = randn(rng, T, left ? m : n, left ? n : m)
        C = randn(rng, T, n, n)
        inner = profile ? IB.tuned_profile(T).bysize : IB.default_algorithm(f, A, U, C)
        bytes = maximum((IB.sycong_workspace_size(T, trans, m, n, IB.Fast()),
                         IB.panel_workspace_size(T, trans, m, n, inner,
                                                 IB.FAST_CONGRUENCE_PANEL),
                         IB.small_congruence_bytes(T, :tiled, m, n)))
        ws = zeros(UInt8, bytes)
        wg = zeros(UInt8, IB.gemm3_workspace_size(T, 'L', n, m, m, n))
        # The column form takes C of order at most CONGRUENCE_COLUMN_ORDER.
        valid = [r !== :columns || n <= IB.CONGRUENCE_COLUMN_ORDER for r in routes]
        variants = Any[(route_call, (r, kernel, Val(herm), left, A, U, C, ws, inner, m, n))
                    for r in routes]
        push!(variants, (gemm3_call, (tv, tu, A, U, C, wg)))
        push!(valid, true)
        best = fill(Inf, length(variants))
        for _ in 1:3, (k, (g, a)) in enumerate(variants)
            valid[k] && (best[k] = min(best[k], call_time(g, a)))
        end
        cells = [valid[k] ? @sprintf("%.3f", best[k] / best[end]) : "-"
                 for k in 1:length(routes)]
        println(rpad(m, 6), rpad(n, 6), rpad(@sprintf("%.3f", 1e6 * best[end]), 10),
                join(rpad.(cells, 13)), IB.congruence_fast_route(T, left, m, n, profile))
        flush(stdout)
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
