# The kernels around the route of `triangle_orders` under the `:avx512`
# profile, timed with `Fast(gemm_profile(T, :avx512))` and with `Fast` of
# the same profile with an empty range of orders, with one caller and with
# every Julia thread as a caller: the products on a triangle with a
# transposed `A`, those with `op(A) = A` at orders 128, 480 and 512, the
# weighted rank-k products, `potrf!` and `gemm!`, for the four BLAS types.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench triangle_route_guard.jl OUT.csv LABEL [ROUNDS] [FILTER]
#
# The arguments, the timing and the columns are those of
# `block_rules_guard.jl`, whose functions this script uses; FILTER is a
# regular expression.
include(joinpath(@__DIR__, "route_fields_guard.jl"))

const GUARD_TYPES = (Float64, Float32, ComplexF32, ComplexF64)

describe(c::Case{WeightedCaseKernel,T}) where {T} =
    (c.kernel.herm ? "herkw" : "syrkw", string(T), @sprintf("%d LN", c.n))
describe(c::Case{PotrfKernel,T}) where {T} =
    ("potrf", string(T), @sprintf("%d %s", c.n, c.kernel.uplo))
output(c::Case{PotrfKernel}, o) = o.A

function triangle_guard_cases()
    list = Case[]
    for T in GUARD_TYPES
        herm = T <: Complex
        tc = herm ? 'C' : 'T'
        scalars = (; alpha=1.0, beta=0.5)
        for n in (128, 480, 512)
            push!(list, Case(SyrkKernel(herm, 'L', 'N', n), T, n, n; scalars...))
        end
        for n in (64, 128, 256), uplo in ('L', 'U')
            push!(list, Case(SyrkKernel(herm, uplo, tc, n), T, n, n; scalars...))
        end
        push!(list, Case(Syr2kKernel(herm, 'L', tc, 128), T, 128, 128; scalars...))
        push!(list, Case(GemmtKernel('L', tc, 'N', 128), T, 128, 128; scalars...))
        for n in (128, 512)
            push!(list, Case(WeightedCaseKernel(true, herm, 'N', n), T, n, n; scalars...))
        end
        for (uplo, n) in (('L', 512), ('U', 512), ('L', 1024))
            push!(list, Case(PotrfKernel(uplo), T, n, n))
        end
        push!(list, Case(GemmKernel('N', 'N', 512), T, 512, 512; scalars...))
    end
    return list
end

function triangle_guard_variants()
    names = Tuple(type_key.(GUARD_TYPES))
    table = map(T -> IB.gemm_profile(T, :avx512), GUARD_TYPES)
    empty = map(p -> IB.GemmProfile(p.register_file, p.unpacked, p.packed,
                                    IB.with_fields(p.bysize; triangle_orders=1:0), p.trsm),
                table)
    return (("fast avx512", InnerBLASBackend{:tuned}(NamedTuple{names}(table))),
            ("fast avx512, no orders", InnerBLASBackend{:tuned}(NamedTuple{names}(empty))))
end

function triangle_guard_main(args)
    out, label = args[1], args[2]
    rounds = length(args) >= 3 ? parse(Int, args[3]) : 25
    threads = Threads.nthreads()
    BLAS.set_num_threads(1)
    list = collect(enumerate(triangle_guard_cases()))
    length(args) >= 4 && filter!(l -> occursin(Regex(args[4]), join(describe(l[2]), ' ')), list)
    vs = triangle_guard_variants()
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
            @printf(io, "%s,%s,%s,%s,\"%s\",%d,%d,%d,%.4f,%.4f,%.4f,%.4f,%d,%s\n", label,
                    describe(c)..., name, callers, pass, t.batch, 1e6 * t.slowest_min,
                    1e6 * t.slowest_median, 1e6 * t.seconds_min, 1e6 * t.seconds_median, bytes,
                    d)
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && triangle_guard_main(ARGS)
