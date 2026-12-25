# The products that read the fields `triangle_orders` and `a_copy` of
# `BySize`, timed with `Fast()` and with `Fast(gemm_profile(T, :avx512))`,
# with one caller and with every Julia thread as a caller: the products on a
# triangle (`syrk!`, `herk!`, `syr2k!`, `her2k!`, `gemmt!`) and `gemm!` with a
# transposed `A`, at orders 24 to 512 for Float64 and ComplexF32, and two
# wide products that copy `op(A)` by the rule of every `BySize`.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench route_fields_guard.jl OUT.csv LABEL [ROUNDS] [FILTER]
#
# The arguments, the timing and the columns are those of
# `block_rules_guard.jl`, whose functions this script uses; FILTER is a
# regular expression.
include(joinpath(@__DIR__, "block_rules_guard.jl"))

const ROUTE_ORDERS = (24, 64, 96, 128, 256, 480, 512)
const ROUTE_TYPES = (Float64, ComplexF32)

describe(c::Case{GemmKernel,T}) where {T} =
    ("gemm", string(T),
     @sprintf("%dx%dx%d %s%s", c.m, c.n, c.kernel.k, c.kernel.transA, c.kernel.transB))

function route_cases()
    list = Case[]
    for T in ROUTE_TYPES
        herm = T <: Complex
        tc = herm ? 'C' : 'T'
        scalars = (; alpha=1.0, beta=0.5)
        for n in ROUTE_ORDERS
            push!(list, Case(SyrkKernel(herm, 'L', 'N', n), T, n, n; scalars...))
            push!(list, Case(SyrkKernel(herm, 'U', 'N', n), T, n, n; scalars...))
            push!(list, Case(SyrkKernel(herm, 'U', tc, n), T, n, n; scalars...))
            push!(list, Case(Syr2kKernel(herm, 'L', 'N', n), T, n, n; scalars...))
            push!(list, Case(GemmtKernel('L', 'N', tc, n), T, n, n; scalars...))
            push!(list, Case(GemmKernel(tc, 'N', n), T, n, n; scalars...))
            push!(list, Case(GemmKernel(tc, tc, n), T, n, n; scalars...))
        end
        for (m, n, k) in ((32, 128, 64), (32, 512, 256))
            push!(list, Case(GemmKernel(tc, 'N', k), T, m, n; scalars...))
        end
    end
    return list
end

function route_variants()
    profiles = NamedTuple{Tuple(type_key.(ROUTE_TYPES))}(map(T -> IB.gemm_profile(T, :avx512),
                                                             ROUTE_TYPES))
    return (("fast", resolve_backend(InnerBLASBackend{:fast}(), collect(ROUTE_TYPES))),
            ("fast avx512", InnerBLASBackend{:tuned}(profiles)))
end

function route_main(args)
    out, label = args[1], args[2]
    rounds = length(args) >= 3 ? parse(Int, args[3]) : 25
    threads = Threads.nthreads()
    BLAS.set_num_threads(1)
    list = collect(enumerate(route_cases()))
    length(args) >= 4 && filter!(l -> occursin(Regex(args[4]), join(describe(l[2]), ' ')), list)
    vs = route_variants()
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

abspath(PROGRAM_FILE) == @__FILE__() && route_main(ARGS)
