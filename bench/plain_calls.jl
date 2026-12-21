# Calls of `gemm!` without an algorithm and without a workspace: the cost of
# the first call of a process, warm calls against calls with an explicit
# algorithm and workspace, the growth of the workspace of the task, concurrent
# callers, and the choice of the timed tile on x86-64
# (`InnerBLAS.PLAIN_WIDE_TILE`; bench/README.md, "Calls without an
# algorithm").
#
# Usage: julia --project=. [-t N] bench/plain_calls.jl <part> [eltypes]
#
# Parts, each printing tab-separated rows with a header:
#   first    the first and the second call of this process for each type,
#            with scalars of the element type; `first-int` with integer
#            scalars, whose entry point the process compiles
#   warm     warm calls: without an algorithm, Fast with the default tile
#            and a workspace, and the default algorithm with a workspace
#   growth   the bytes that calls of growing and shrinking orders allocate
#            in a new task
#   callers  the time of a call with 1, 2, 4, ... tasks calling at once, one
#            per thread (start with `-t N`): the tasks start each round
#            together and call until all have finished, and a round counts
#            its slowest caller
#   order    the timed product of the choice, each tile first in turn, and
#            the choice of this process
#   shapes   the wide against the default tile for shapes, flags and layouts
#            other than the timed product
#   grid     the wide against the default tile for every combination of 13
#            values of each dimension from 1 to 200 and of the flags, with
#            dense operands: the measurement behind the shapes of the rule
#            of `PLAIN_WIDE_TILE` (`takes_wide`); about 20 minutes per type,
#            in batches of about 1 ms
#
# `eltypes` is a comma-separated list, by default the four BLAS types. Pin
# the process to one CPU (`taskset -c`) for every part but `callers`, and
# that one to as many cores as it has threads.

using InnerBLAS
using LinearAlgebra
const IB = InnerBLAS

const TYPES = (Float32, Float64, ComplexF32, ComplexF64)

function selected_types(args)
    length(args) < 2 && return TYPES
    names = split(args[2], ',')
    return Tuple(T for T in TYPES if string(T) in names)
end

function operands(::Type{T}, m, n, k) where {T}
    A, B, C = Matrix{T}(undef, m, k), Matrix{T}(undef, k, n), zeros(T, m, n)
    for j in 1:k, i in 1:m
        A[i, j] = T((i + 2j) % 7 - 3) / 4
    end
    for j in 1:n, i in 1:k
        B[i, j] = T((3i + j) % 5 - 2) / 4
    end
    return A, B, C
end

@noinline function plain_loop(ta, tb, A, B, C, N)
    start = time_ns()
    for _ in 1:N
        IB.gemm!(ta, tb, 1, A, B, 0, C)
    end
    return (time_ns() - start) / N
end
@noinline function explicit_loop(ta, tb, A, B, C, ws, alg, N)
    start = time_ns()
    for _ in 1:N
        IB.gemm!(ta, tb, 1, A, B, 0, C, ws, alg)
    end
    return (time_ns() - start) / N
end
# The least time per call in ns over `rounds` batches of about `seconds`.
function least(loop, args...; seconds=0.01, rounds=7)
    loop(args..., 1)
    N = max(1, round(Int, seconds * 1e9 / max(loop(args..., 3), 1.0)))
    return minimum(loop(args..., N) for _ in 1:rounds)
end

# Fast with the default tile: unprofiled Fast reads the tile choice of the
# process, and a profile bypasses it.
default_tile(::Type{T}) where {T} = IB.Fast(IB.gemm_profile(T, :default))

tile_state(::Type{T}) where {T} = (c = IB.plain_tile_choice(T);
                                   c === nothing ? "none" :
                                   ("open", "timing", "default", "wide")[(@atomic c.state) + 1])

function first_calls(types, integers::Bool)
    println("eltype\tscalars\tfirst_ms\tsecond_us\ttile")
    for T in types
        A, B, C = operands(T, 96, 96, 96)
        α, β = integers ? (1, 0) : (one(T), zero(T))
        t1 = @elapsed IB.gemm!('N', 'N', α, A, B, β, C)
        t2 = @elapsed IB.gemm!('N', 'N', α, A, B, β, C)
        println(T, '\t', integers ? "Int" : "eltype", '\t', round(1e3t1; digits=3), '\t',
                round(1e6t2; digits=2), '\t', tile_state(T))
    end
end

function warm_calls(types)
    println("eltype\tn\ttile\tplain_ns\tfast_ws_ns\tdefault_ws_ns\tplain/fast\tplain/default")
    for T in types
        IB.gemm!('N', 'N', 1, ones(T, 2, 2), ones(T, 2, 2), 0, zeros(T, 2, 2))
        d = IB.default_algorithm(IB.gemm!, T)
        fast = default_tile(T)
        for n in (2, 4, 8, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512)
            A, B, C = operands(T, n, n, n)
            ws = Vector{UInt8}(undef, max(IB.gemm_workspace_size(T, n, n, n, IB.Fast()),
                                          IB.gemm_workspace_size(T, n, n, n, d)))
            p = least(plain_loop, 'N', 'N', A, B, C)
            f = least(explicit_loop, 'N', 'N', A, B, C, ws, fast)
            e = least(explicit_loop, 'N', 'N', A, B, C, ws, d)
            println(T, '\t', n, '\t', tile_state(T), '\t', round(p; digits=1), '\t',
                    round(f; digits=1), '\t', round(e; digits=1), '\t', round(p / f; digits=3),
                    '\t', round(p / e; digits=3))
        end
    end
end

@noinline plain_bytes(A, B, C) = @allocated IB.gemm!('N', 'N', 1, A, B, 0, C)
function growth(types)
    println("eltype\tn\tallocated_bytes\tquery_bytes")
    for T in types
        IB.gemm!('N', 'N', 1, ones(T, 2, 2), ones(T, 2, 2), 0, zeros(T, 2, 2))
        orders = (8, 8, 64, 64, 200, 200, 64, 600, 600, 200, 8)
        ops = [operands(T, n, n, n) for n in orders]
        plain_bytes(ops[1]...)
        rows = fetch(Threads.@spawn [plain_bytes(o...) for o in ops])
        for (n, bytes) in zip(orders, rows)
            println(T, '\t', n, '\t', bytes, '\t', IB.gemm_workspace_size(T, n, n, n))
        end
    end
end

# One round of `c` callers, each with operands of its own: the tasks start
# their `N` timed calls together and keep calling until every task has
# finished its own, so that all `c` call during every timed call. The time
# of the round is that of the slowest caller, in ns per call.
function caller_round(ops, N, c)
    ready, finished = Threads.Atomic{Int}(0), Threads.Atomic{Int}(0)
    failed = Threads.Atomic{Bool}(false)
    tasks = map(ops) do (A, B, C)
        Threads.@spawn begin
            try
                IB.gemm!('N', 'N', 1, A, B, 0, C)
                Threads.atomic_add!(ready, 1)
                while ready[] < c && !failed[]
                    yield()
                end
                t = plain_loop('N', 'N', A, B, C, N)
                Threads.atomic_add!(finished, 1)
                while finished[] < c && !failed[]
                    IB.gemm!('N', 'N', 1, A, B, 0, C)
                    yield()
                end
                t
            catch
                failed[] = true
                rethrow()
            end
        end
    end
    Base.waitall(tasks)
    return maximum(fetch.(tasks))
end
# The least round of `rounds`, each of about `seconds`: `N` is the same for
# every number of callers of an order, from the time of one caller.
function callers(types; seconds=0.01, rounds=9)
    println("eltype\tn\tcallers\tns_per_call\tratio_to_one")
    for T in types
        IB.gemm!('N', 'N', 1, ones(T, 2, 2), ones(T, 2, 2), 0, zeros(T, 2, 2))
        for n in (32, 128, 512)
            counts = filter(<=(Threads.nthreads()), (1, 2, 4, 8, 16))
            all_ops = [operands(T, n, n, n) for _ in 1:maximum(counts)]
            N = max(1, round(Int, seconds * 1e9 / least(plain_loop, 'N', 'N', all_ops[1]...)))
            one = 0.0
            for c in counts
                ops = all_ops[1:c]
                caller_round(ops, N, c)
                t = minimum(caller_round(ops, N, c) for _ in 1:rounds)
                c == 1 && (one = t)
                println(T, '\t', n, '\t', c, '\t', round(t; digits=1), '\t',
                        round(t / one; digits=3))
            end
        end
    end
end

# The timed product with each tile first: the ratio that the choice compares
# with `PLAIN_WIDE_TILE.gain`.
function order(types)
    println("eltype\twide_first\tdefault_first\tchoice")
    for T in types
        wide = IB.plain_wide(T)
        wide === nothing && (println(T, "\tnone\tnone\tnone"); continue)
        n = IB.PLAIN_WIDE_TILE.order
        A, B, C = operands(T, n, n, n)
        ws = Vector{UInt8}(undef, max(IB.gemm_workspace_size(T, n, n, n, IB.PLAIN_FAST),
                                      IB.gemm_workspace_size(T, n, n, n, wide)))
        w1 = IB.least_gemm_time(A, B, C, ws, wide)
        d1 = IB.least_gemm_time(A, B, C, ws, default_tile(T))
        d2 = IB.least_gemm_time(A, B, C, ws, default_tile(T))
        w2 = IB.least_gemm_time(A, B, C, ws, wide)
        IB.gemm!('N', 'N', 1, A, B, 0, C)
        println(T, '\t', round(w1 / d1; digits=3), '\t', round(w2 / d2; digits=3), '\t',
                tile_state(T))
    end
end

# A matrix of `m × n` elements with columns `ld` elements apart.
function padded(M::Matrix{T}, ld) where {T}
    P = zeros(T, ld, size(M, 2))
    P[1:size(M, 1), :] .= M
    return view(P, 1:size(M, 1), :)
end
function shapes(types)
    println("eltype\tm\tn\tk\tflags\tlayout\tdefault_ns\twide_ns\twide/default\ttakes_wide")
    for T in types
        wide = IB.plain_wide(T)
        wide === nothing && continue
        dims = ((8, 8, 8), (16, 16, 16), (24, 24, 24), (48, 48, 48), (96, 96, 96),
                (200, 200, 200), (512, 512, 512), (1000, 1000, 1000), (4, 200, 200),
                (12, 200, 200), (200, 4, 200), (200, 12, 200), (200, 200, 4), (200, 200, 12),
                (17, 300, 40), (300, 17, 40), (1000, 30, 30), (30, 1000, 30), (30, 30, 1000),
                (129, 67, 255))
        for (m, n, k) in dims, (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'T'), ('T', 'T')),
            layout in ("dense", "padded")
            (layout == "padded" && (ta, tb) != ('N', 'N') && m != n) && continue
            A0 = first(operands(T, ta == 'N' ? m : k, 1, ta == 'N' ? k : m))
            B0 = first(operands(T, tb == 'N' ? k : n, 1, tb == 'N' ? n : k))
            C0 = zeros(T, m, n)
            A, B, C = layout == "dense" ? (A0, B0, C0) :
                      (padded(A0, size(A0, 1) + 3), padded(B0, size(B0, 1) + 5),
                       padded(C0, m + 7))
            ws = Vector{UInt8}(undef, max(IB.gemm_workspace_size(T, m, n, k, IB.PLAIN_FAST),
                                          IB.gemm_workspace_size(T, m, n, k, wide)))
            d = least(explicit_loop, ta, tb, A, B, C, ws, default_tile(T))
            w = least(explicit_loop, ta, tb, A, B, C, ws, wide)
            println(T, '\t', m, '\t', n, '\t', k, '\t', ta, tb, '\t', layout, '\t',
                    round(d; digits=1), '\t', round(w; digits=1), '\t', round(w / d; digits=3),
                    '\t', IB.plain_wide_shape(T, ta != 'N', tb != 'N', m, n, k))
        end
    end
end

function grid(types)
    println("eltype\tm\tn\tk\tflags\tdefault_ns\twide_ns\twide/default\ttakes_wide")
    S = (1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 96, 200)
    for T in types
        wide = IB.plain_wide(T)
        wide === nothing && continue
        for (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'T'), ('T', 'T')), m in S, n in S, k in S
            A = first(operands(T, ta == 'N' ? m : k, 1, ta == 'N' ? k : m))
            B = first(operands(T, tb == 'N' ? k : n, 1, tb == 'N' ? n : k))
            C = zeros(T, m, n)
            ws = Vector{UInt8}(undef, max(IB.gemm_workspace_size(T, m, n, k, IB.PLAIN_FAST),
                                          IB.gemm_workspace_size(T, m, n, k, wide)))
            d = least(explicit_loop, ta, tb, A, B, C, ws, default_tile(T); seconds=0.001,
                      rounds=5)
            w = least(explicit_loop, ta, tb, A, B, C, ws, wide; seconds=0.001, rounds=5)
            println(T, '\t', m, '\t', n, '\t', k, '\t', ta, tb, '\t', round(d; digits=1), '\t',
                    round(w; digits=1), '\t', round(w / d; digits=3), '\t',
                    IB.plain_wide_shape(T, ta != 'N', tb != 'N', m, n, k))
        end
    end
end

function main(args)
    isempty(args) &&
        error("usage: plain_calls.jl first|first-int|warm|growth|callers|order|shapes|grid [eltypes]")
    BLAS.set_num_threads(1)
    types = selected_types(args)
    part = args[1]
    part == "first" && return first_calls(types, false)
    part == "first-int" && return first_calls(types, true)
    part == "warm" && return warm_calls(types)
    part == "growth" && return growth(types)
    part == "callers" && return callers(types)
    part == "order" && return order(types)
    part == "shapes" && return shapes(types)
    part == "grid" && return grid(types)
    error("unknown part $part")
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
