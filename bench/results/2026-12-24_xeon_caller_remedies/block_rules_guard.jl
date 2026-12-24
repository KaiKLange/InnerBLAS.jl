# The products that read the block rules of `BySize`, timed with `Fast()` and
# with `Fast(gemm_profile(T, :avx512))`, with one caller and with every Julia
# thread as a caller: the products on a triangle (`syrk!`, `herk!`, `syr2k!`,
# `gemmt!`), the symmetric products (`symm!`, `hemm!`) and `trmm!` on both
# sides, at orders 64 to 512 for Float64 and ComplexF64.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench block_rules_guard.jl OUT.csv LABEL [ROUNDS] [FILTER]
#
# FILTER keeps the cases whose kernel, type and shape contain it. A time is
# that of `time_rounds`: the least over the rounds of the slowest caller and
# the least of any caller, over ROUNDS rounds (25) from order 256 and eight
# times as many below, where a round is one call of a few microseconds. Each
# cell is timed in two passes of opposite variant order. The column `digest` is a hash of the output of one call,
# which a change that keeps the bits leaves equal, and `workspace` the bytes
# of the workspace query of the call.
const BENCH = joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "run.jl"))
using Printf
const IB = InnerBLAS

const ORDERS = (64, 128, 256, 480, 512)

describe(c::Case{SyrkKernel,T}) where {T} =
    (c.kernel.herm ? "herk" : "syrk", string(T),
     @sprintf("%d %s%s", c.n, c.kernel.uplo, c.kernel.trans))
describe(c::Case{Syr2kKernel,T}) where {T} =
    ("syr2k", string(T), @sprintf("%d %s%s", c.n, c.kernel.uplo, c.kernel.trans))
describe(c::Case{GemmtKernel,T}) where {T} =
    ("gemmt", string(T),
     @sprintf("%d %s%s%s", c.n, c.kernel.uplo, c.kernel.transA, c.kernel.transB))
describe(c::Case{SymmKernel,T}) where {T} =
    (c.kernel.herm ? "hemm" : "symm", string(T),
     @sprintf("%d %s%s", c.n, c.kernel.side, c.kernel.uplo))
describe(c::Case{TrmmKernel,T}) where {T} =
    ("trmm", string(T),
     @sprintf("%d %s%s%s%s", c.n, c.kernel.side, c.kernel.uplo, c.kernel.trans, c.kernel.diag))

function case_list()
    list = Case[]
    for T in (Float64, ComplexF64), n in ORDERS
        herm = T <: Complex
        tc = herm ? 'C' : 'T'
        scalars = (; alpha=1.0, beta=0.5)
        push!(list, Case(SyrkKernel(herm, 'L', 'N', n), T, n, n; scalars...))
        push!(list, Case(SyrkKernel(herm, 'U', tc, n), T, n, n; scalars...))
        push!(list, Case(Syr2kKernel(false, 'L', 'N', n), T, n, n; scalars...))
        push!(list, Case(GemmtKernel('L', 'N', 'T', n), T, n, n; scalars...))
        push!(list, Case(SymmKernel(herm, 'L', 'L'), T, n, n; scalars...))
        push!(list, Case(SymmKernel(herm, 'R', 'U'), T, n, n; scalars...))
        for (side, uplo, trans) in (('L', 'L', 'N'), ('L', 'L', 'T'), ('R', 'L', 'N'),
                                    ('R', 'U', 'T'))
            push!(list, Case(TrmmKernel(side, uplo, trans, 'N'), T, n, n; alpha=1.0))
        end
    end
    return list
end

# `Fast()` with the tile of `gemm!` that the process chose, and `Fast` with
# the profile `:avx512` of each type.
function variants()
    types = (Float64, ComplexF64)
    profiles = NamedTuple{Tuple(type_key.(types))}(map(T -> IB.gemm_profile(T, :avx512), types))
    return (("fast", resolve_backend(InnerBLASBackend{:fast}(), collect(types))),
            ("fast avx512", InnerBLASBackend{:tuned}(profiles)))
end

operands(b, c, index) = backend_operands(b, c, make_operands(c, input_rng(1, index)))

output(c::Case{TrmmKernel}, o) = o.B
output(c::Case, o) = o.y

function digest(b, c, index)
    o = operands(b, c, index)
    call!(b, c, restore!(c, o))
    h = foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(output(c, o)));
              init=0xcbf29ce484222325)
    return string(h; base=16), length(o.ws)
end

function guard_main(args)
    out, label = args[1], args[2]
    rounds = length(args) >= 3 ? parse(Int, args[3]) : 25
    threads = Threads.nthreads()
    BLAS.set_num_threads(1)
    list = collect(enumerate(case_list()))
    length(args) >= 4 && filter!(l -> occursin(args[4], join(describe(l[2]), ' ')), list)
    vs = variants()
    digests = Dict{Any,Tuple{String,Int}}()
    for (index, c) in list, (name, b) in vs    # compilation
        digests[(index, name)] = digest(b, c, index)
    end
    open(out, "w") do io
        println(io, "label,kernel,type,case,variant,callers,pass,batch,slowest_min_us,",
                "slowest_median_us,fastest_us,median_us,workspace,digest")
        for pass in 1:2, (index, c) in list, callers in unique((1, threads)),
            (name, b) in (isodd(pass) ? vs : reverse(vs))

            t = time_rounds(b, c, () -> operands(b, c, index), callers;
                            rounds=c.n < 256 ? 8 * rounds : rounds)
            t.allocated && error("$name allocates in $(describe(c))")
            d, bytes = digests[(index, name)]
            @printf(io, "%s,%s,%s,%s,%s,%d,%d,%d,%.4f,%.4f,%.4f,%.4f,%d,%s\n", label,
                    describe(c)..., name, callers, pass, t.batch, 1e6 * t.slowest_min,
                    1e6 * t.slowest_median, 1e6 * t.seconds_min, 1e6 * t.seconds_median, bytes,
                    d)
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && guard_main(ARGS)
