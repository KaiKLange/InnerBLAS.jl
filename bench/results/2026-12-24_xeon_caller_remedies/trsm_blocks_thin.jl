# The left solves of a thin Float64 `B` at the shapes of `TRSM_FAST_THIN`
# and their neighbours, timed in the images of several trees: with `Fast()`
# and with `Fast(gemm_profile(Float64, :avx512))` and a workspace of the
# size of the query, with the explicit default algorithm, and, for
# `op(A) = A`, with a workspace of the size that the solve without blocks
# needs (`fast-own`, `favx-own`), with one caller and with every Julia
# thread as a caller.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=TREE/bench trsm_blocks_thin.jl TREE LABEL PROCESS OUT.csv
#
# TREE, the lines and PROCESS are those of `trsm_blocks_builds.jl`; each
# line ends with the bytes of the workspace and the count of its bytes that
# one call wrote. Further arguments are ignored.
include(joinpath(ARGS[1], "bench", "matrix_callers.jl"))
using Printf
struct Solve{A,Q} <: Backend
    name::String
    alg::A
    query::Q   # the algorithm whose query sizes the workspace
end
Solve(name, alg) = Solve(name, alg, alg)
variant_name(b::Solve) = b.name
function call!(b::Solve, c::Case{TrsmKernel}, o)
    k = c.kernel
    return IB.trsm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, o.ws, b.alg)
end
const INPUTS = Dict{Int,Any}()
const INPUT_LOCK = ReentrantLock()
function inputs(c::Case, index)
    o = lock(INPUT_LOCK) do
        get!(() -> make_operands(c, input_rng(1, index)), INPUTS, index)
    end
    return map(copy, o)
end
workspace(b::Solve, c::Case{K,T}) where {K,T} = IB.trsm_workspace_size(T, c.kernel.side, c.m, c.n, b.query)
operands(b, c, index) = merge(inputs(c, index), (; ws=Vector{UInt8}(undef, workspace(b, c))))
digest(X) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(X));
                         init=0xcbf29ce484222325); base=16)
solve(::Type{T}, flags::String, m, n=m) where {T} =
    Case(TrsmKernel(flags[1], flags[2], flags[3], flags[4]), T, m, n; alpha=0.7)
function main(args)
    tree, label, process, out = args[1:4]
    p = parse(Int, process)
    threads = Threads.nthreads()
    open(out, "a") do io
        println(io, "# image ", basename(Base.pkgorigins[Base.PkgId(IB)].cachepath), " ", label, " p", process)
        index = 0
        T = Float64
        small = zeros(T, 2, 2)
        d = IB.default_algorithm(IB.trsm!, small, small)
        profile = IB.gemm_profile(T, :avx512)
        fast, favx = IB.Fast(), IB.Fast(profile)
        cells = (("LUNN", 448, 24), ("LLNN", 448, 24), ("LUNN", 448, 31), ("LUNN", 512, 24), ("LLNN", 512, 31),
                 ("LUNN", 1000, 24), ("LLNN", 1024, 31), ("LUNN", 448, 16), ("LUNN", 448, 32),
                 ("LLTN", 448, 24), ("LUTU", 448, 31), ("LLTN", 512, 24), ("LUTU", 1000, 31), ("LLTN", 1024, 24))
        for (flags, m, n) in cells
            index += 1
            c = solve(T, flags, m, n)
            vs = Any[Solve("fast", fast), Solve("default", d), Solve("favx", favx)]
            # With `op(A) = A` and fewer than 32 columns the solve takes no blocks:
            # the workspace of the solve without blocks is sufficient.
            if flags[3] == 'N' && n < 32
                push!(vs, Solve("fast-own", fast, d), Solve("favx-own", favx, profile.trsm))
            end
            isodd(p) || reverse!(vs)
            rows = map(vs) do b
                o = operands(b, c, index); fill!(o.ws, 0x5a)
                X = copy(call!(b, c, restore!(c, o)))
                (digest(X), length(o.ws), count(!=(0x5a), o.ws))
            end
            for callers in unique((1, threads)), (i, b) in enumerate(vs)
                rounds = c.m * c.n >= 2^18 ? 20 : 40
                t = time_rounds(b, c, () -> operands(b, c, index), callers; rounds)
                t.allocated && error("allocates")
                @printf(io, "%s,%s,%s,%s%dx%d,%s,%d,%.4f,%.4f,%s,%d,%d\n", label, process, T, flags, c.m,
                        c.n, b.name, callers, 1e6 * t.slowest_min, 1e6 * t.seconds_min, rows[i]...)
                flush(io)
            end
            empty!(INPUTS)
        end
    end
end
main(ARGS)
