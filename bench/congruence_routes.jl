# Compare the routes of `Fast` for `sycong!` and `hecong!`
# (src/fast_congruence.jl) with the default composition in panels of 256: the
# composition in panels of 1024, the split form of `Split`, and `Fast()`
# itself, over orders `n` of C and ratios `m/n` of the order of A, with the
# default algorithm of `gemm!` as the inner algorithm. Each line
# prints the minimum time of the default in microseconds and the ratios of
# the minimum times of the others, measured interleaved; a ratio below one is
# faster. Run one type and flag per process, pinned to one core:
#
#     taskset -c 7 julia -t1 --project=bench bench/congruence_routes.jl Float64 T
#
# The flag is `T` (`'C'` for `hecong!` of a complex type), `N`, or `S` for
# `sycong!` with `'T'` of a complex type. Shapes with `max(m, n) <= 64` and
# above 2048 are skipped.
using InnerBLAS, Chairmarks, Printf, Random
const IB = InnerBLAS

function route_variants(::Type{T}, herm::Bool, left::Bool) where {T}
    alg = IB.default_gemm(T)
    h = herm ? Val(true) : Val(false)
    composition(panel) = (A, U, C, ws, m, n) -> GC.@preserve ws begin
        IB.panel_congruence!(T, h, left, IB.Upper(), IB.Upper(), 1.0, A, U, 0.5, C, ws, alg,
                             m, n, panel)
    end
    split = (A, U, C, ws, m, n) -> GC.@preserve ws begin
        IB.split_congruence!(T, h, left, IB.Upper(), IB.Upper(), 1.0, A, U, 0.5, C, ws, alg,
                             m, n)
    end
    f = herm ? IB.hecong! : IB.sycong!
    trans = left ? (herm ? 'C' : 'T') : 'N'
    fast = (A, U, C, ws, m, n) -> f('U', trans, 'U', 1.0, A, U, 0.5, C, ws, IB.Fast())
    return ["panel-256" => composition(256), "panel-1024" => composition(1024),
            "split" => split, "fast" => fast]
end

function route_workspace(::Type{T}, trans::Char, m::Int, n::Int) where {T}
    alg = IB.default_gemm(T)
    return maximum((IB.panel_workspace_size(T, trans, m, n, alg, 1024),
                    IB.sycong_workspace_size(T, trans, m, n, IB.Split(alg)),
                    IB.sycong_workspace_size(T, trans, m, n, IB.Fast())))
end

function main(args)
    T = Dict("Float32" => Float32, "Float64" => Float64, "ComplexF32" => ComplexF32,
             "ComplexF64" => ComplexF64)[args[1]]
    flag = args[2][1]
    herm = T <: Complex && flag != 'S'
    left = flag != 'N'
    trans = left ? (herm ? 'C' : 'T') : 'N'
    variants = route_variants(T, herm, left)
    println("# $T trans=$trans ", herm ? "hecong!" : "sycong!",
            ": panel-256 in us, then ratios to it")
    println(rpad("m", 6), rpad("n", 6), join(rpad.(first.(variants), 13)), "route")
    rng = Xoshiro(1)
    for n in (32, 64, 128, 256, 512, 1024), r in (1 // 8, 1 // 4, 1 // 2, 1, 2, 4, 8)
        m = Int(r * n)
        (m < 1 || max(m, n) <= 64 || max(m, n) > 2048) && continue
        A = randn(rng, T, m, m)
        U = randn(rng, T, left ? m : n, left ? n : m)
        C = randn(rng, T, n, n)
        ws = zeros(UInt8, route_workspace(T, trans, m, n))
        for (_, g) in variants
            g(A, U, C, ws, m, n)
        end
        seconds = clamp(6 * (@elapsed last(variants[1])(A, U, C, ws, m, n)), 0.05, 2.0)
        best = fill(Inf, length(variants))
        for _ in 1:2, (k, (_, g)) in enumerate(variants)
            best[k] = min(best[k], (@b $g($A, $U, $C, $ws, $m, $n) seconds = seconds).time)
        end
        cells = [k == 1 ? @sprintf("%.1f", 1e6 * best[1]) : @sprintf("%.3f", best[k] / best[1])
                 for k in eachindex(best)]
        println(rpad(m, 6), rpad(n, 6), join(rpad.(cells, 13)),
                IB.congruence_fast_route(T, left, m, n))
        flush(stdout)
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
