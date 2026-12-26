# Solves whose code the rules of `trsm!` with `Fast` do not change, timed in
# the images of several trees or of several builds of one tree: right
# squares with `op(A) = A` and one transposed left square, for Float32 and
# Float64, with `Fast()` and with the explicit default algorithm, with one
# caller and with every Julia thread as a caller.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=TREE/bench trsm_blocks_builds.jl TREE LABEL PROCESS OUT.csv [FILTER]
#
# TREE is a checkout with the bench environment instantiated, whose harness
# and package the process loads; the script itself can lie elsewhere. The
# lines are appended to OUT.csv: label, process, type, case, variant,
# callers, the least over the rounds of the time of the slowest caller and
# of the fastest in microseconds, and a digest of the output. An even
# PROCESS times the variants in the opposite order. FILTER is a regular
# expression on "type case". Further arguments are ignored: they pad the
# command line to the same length for every TREE.
include(joinpath(ARGS[1], "bench", "matrix_callers.jl"))
using Printf
struct Solve{A} <: Backend
    name::String
    alg::A
end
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
workspace(b::Solve, c::Case{K,T}) where {K,T} =
    IB.trsm_workspace_size(T, c.kernel.side, c.m, c.n, b.alg)
operands(b, c, index) = merge(inputs(c, index), (; ws=Vector{UInt8}(undef, workspace(b, c))))
digest(X) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(X));
                         init=0xcbf29ce484222325); base=16)
solve(::Type{T}, flags::String, m, n=m) where {T} =
    Case(TrsmKernel(flags[1], flags[2], flags[3], flags[4]), T, m, n; alpha=0.7)
function main(args)
    tree, label, process, out = args[1:4]
    filter = Regex(get(args, 5, ""))
    p = parse(Int, process)
    threads = Threads.nthreads()
    open(out, "a") do io
        println(io, "# image ", basename(Base.pkgorigins[Base.PkgId(IB)].cachepath), " ", label, " p", process)
        index = 0
        for T in (Float32, Float64)
            small = zeros(T, 2, 2)
            vs = [Solve("fast", IB.Fast()), Solve("default", IB.default_algorithm(IB.trsm!, small, small))]
            isodd(p) || reverse!(vs)
            for (flags, m) in (("RLNN", 240), ("RLNN", 480), ("RLNN", 512), ("RLNN", 704),
                               ("RLNN", 1024), ("LLTN", 256))
                index += 1
                c = solve(T, flags, m)
                occursin(filter, string(T, " ", flags, m, "x", m)) || continue
                ds = map(vs) do b
                    o = operands(b, c, index)
                    digest(copy(call!(b, c, restore!(c, o))))
                end
                for callers in unique((1, threads)), (i, b) in enumerate(vs)
                    rounds = c.m * c.n >= 2^18 ? 20 : 40
                    t = time_rounds(b, c, () -> operands(b, c, index), callers; rounds)
                    t.allocated && error("allocates")
                    @printf(io, "%s,%s,%s,%s%dx%d,%s,%d,%.4f,%.4f,%s\n", label, process, T, flags, c.m,
                            c.n, b.name, callers, 1e6 * t.slowest_min, 1e6 * t.seconds_min, ds[i])
                    flush(io)
                end
                empty!(INPUTS)
            end
        end
    end
end
main(ARGS)
