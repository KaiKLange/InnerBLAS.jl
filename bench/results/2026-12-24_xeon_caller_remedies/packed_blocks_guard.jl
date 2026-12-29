# The kernels around the block rules `triangle_blocks` and `symmetric_blocks`
# of the `:avx512` profile, timed with `Fast(gemm_profile(T, :avx512))` and
# with `Fast` of the same profile without these two rules, with one caller
# and with every Julia thread as a caller, for the four BLAS types: `gemm!`
# and `potrf!`, a rank-k product with 100 steps, the products on a triangle
# at an order of `TRIANGLE_ORDERS`, left `trmm!` of Float64 at the orders of
# its rule, and four products of order 512 that the rules can reach.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench packed_blocks_guard.jl OUT.csv LABEL [ROUNDS] [FILTER]
#
# The arguments, the timing and the columns are those of
# `block_rules_guard.jl`, whose functions this script uses; FILTER is a
# regular expression. The column `case` holds the shape and the flags.
include(joinpath(@__DIR__, "triangle_route_guard.jl"))

# The kernel, the type and the shape with the flags of a case.
shape(c::Case{SyrkKernel,T}) where {T<:Number} =
    (c.kernel.herm ? "herk" : "syrk", string(T),
     @sprintf("%dx%d %s%s", c.n, c.kernel.k, c.kernel.uplo, c.kernel.trans))
shape(c::Case) = describe(c)

function blocks_guard_cases()
    list = Case[]
    for T in GUARD_TYPES
        herm = T <: Complex
        tc = herm ? 'C' : 'T'
        scalars = (; alpha=1.0, beta=0.5)
        push!(list, Case(GemmKernel('N', 'N', 512), T, 512, 512; scalars...))
        push!(list, Case(PotrfKernel('L'), T, 1024, 1024))
        push!(list, Case(SyrkKernel(herm, 'L', 'N', 100), T, 1000, 1000; scalars...))
        push!(list, Case(SyrkKernel(herm, 'L', tc, 100), T, 1000, 1000; scalars...))
        n = last(IB.triangle_orders(T, :avx512)) ÷ 8 * 6
        push!(list, Case(SyrkKernel(herm, 'L', 'N', n), T, n, n; scalars...))
        push!(list, Case(SyrkKernel(herm, 'U', 'N', n), T, n, n; scalars...))
        if T === Float64
            for n in (768, 1000), (uplo, trans) in (('L', 'N'), ('U', 'T'))
                push!(list, Case(TrmmKernel('L', uplo, trans, 'N'), T, n, n; alpha=1.0))
            end
        end
        push!(list, Case(SyrkKernel(herm, 'L', 'N', 512), T, 512, 512; scalars...))
        push!(list, Case(SyrkKernel(herm, 'U', tc, 512), T, 512, 512; scalars...))
        push!(list, Case(Syr2kKernel(herm, 'L', 'N', 512), T, 512, 512; scalars...))
        push!(list, Case(SymmKernel(herm, 'L', 'L'), T, 512, 512; scalars...))
    end
    return list
end

function blocks_guard_variants()
    names = Tuple(type_key.(GUARD_TYPES))
    table = map(T -> IB.gemm_profile(T, :avx512), GUARD_TYPES)
    none = IB.PackedBlocks()
    plain = map(p -> IB.GemmProfile(p.register_file, p.unpacked, p.packed,
                                    IB.with_fields(p.bysize; triangle_blocks=none,
                                                   symmetric_blocks=none), p.trsm), table)
    return (("fast avx512", InnerBLASBackend{:tuned}(NamedTuple{names}(table))),
            ("fast avx512, no blocks", InnerBLASBackend{:tuned}(NamedTuple{names}(plain))))
end

function blocks_guard_main(args)
    out, label = args[1], args[2]
    rounds = length(args) >= 3 ? parse(Int, args[3]) : 25
    threads = Threads.nthreads()
    BLAS.set_num_threads(1)
    list = collect(enumerate(blocks_guard_cases()))
    length(args) >= 4 && filter!(l -> occursin(Regex(args[4]), join(shape(l[2]), ' ')), list)
    vs = blocks_guard_variants()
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
            t.allocated && error("$name allocates in $(shape(c))")
            d, bytes = digests[(index, name)]
            @printf(io, "%s,%s,%s,%s,\"%s\",%d,%d,%d,%.4f,%.4f,%.4f,%.4f,%d,%s\n", label,
                    shape(c)..., name, callers, pass, t.batch, 1e6 * t.slowest_min,
                    1e6 * t.slowest_median, 1e6 * t.seconds_min, 1e6 * t.seconds_median, bytes,
                    d)
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && blocks_guard_main(ARGS)
