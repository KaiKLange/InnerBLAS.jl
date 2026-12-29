# The compositions around the block rules `triangle_blocks` and
# `symmetric_blocks` of the `:avx512` profile, with the two variants of
# `packed_blocks_guard.jl`: `Fast(gemm_profile(T, :avx512))` and `Fast` of the
# same profile without these two rules.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench packed_blocks_compositions.jl OUT.csv LABEL route|time [FILTER]
#
# Both modes write `OUT.csv.route`: per case and variant the digest of the
# output, the bytes of the workspace of the query and the bytes of it that
# one call wrote. A rule that an inner product reads gives its packed
# driver smaller blocks, so a case whose written bytes are equal in the two
# variants reads no rule. The mode `route` runs `potrf!` and `potri!` of the
# orders 512, 768 and 1024, `trtri!`, `getrf!`, `geqrf!`, `sygst!` or
# `hegst!` with both types of the problem at order 512, and the congruences
# of the orders 256, 320, 384 and 480, for the four BLAS types. The mode
# `time` runs `potrf!` and `potri!` of the orders 512 and 1024 and the
# congruence of order 384 and writes their times to `OUT.csv`, with one
# caller and with every Julia thread as a caller, 20 rounds and two passes,
# the second in reverse order; the columns are those of
# `packed_blocks_guard.jl`. FILTER is a regular expression on the kernel,
# the type and the case.
include(joinpath(@__DIR__, "packed_blocks_guard.jl"))

output(c::Case{<:Union{PotriKernel,TrtriKernel,GetrfKernel,GeqrfKernel,
                       GeneralizedCaseKernel}}, o) = o.A
triangle_shape(name, c::Case{<:Any,T}) where {T} =
    (name, string(T), @sprintf("%d %s", c.n, c.kernel.uplo))
shape(c::Case{PotrfKernel}) = triangle_shape("potrf", c)
shape(c::Case{PotriKernel}) = triangle_shape("potri", c)
shape(c::Case{TrtriKernel}) = triangle_shape("trtri", c)
shape(c::Case{GetrfKernel,T}) where {T<:Number} =
    ("getrf", string(T), @sprintf("%dx%d", c.m, c.n))
shape(c::Case{GeqrfKernel,T}) where {T<:Number} =
    ("geqrf", string(T), @sprintf("%dx%d", c.m, c.n))
shape(c::Case{GeneralizedCaseKernel,T}) where {T<:Number} =
    ("gst", string(T), @sprintf("%d itype %d", c.n, c.kernel.itype))
shape(c::Case{CongruenceCaseKernel,T}) where {T<:Number} =
    ("cong", string(T), @sprintf("%dx%d %s", c.m, c.n, c.kernel.trans))

function composition_time_cases()
    list = Case[]
    for T in GUARD_TYPES
        herm = T <: Complex
        for n in (512, 1024)
            push!(list, Case(PotrfKernel('L'), T, n, n))
            push!(list, Case(PotriKernel('L'), T, n, n))
        end
        push!(list, Case(CongruenceCaseKernel(herm, 'N'), T, 384, 384; alpha=1.0, beta=0.5))
    end
    return list
end
function composition_route_cases()
    list = composition_time_cases()
    for T in GUARD_TYPES
        herm = T <: Complex
        tc = herm ? 'C' : 'T'
        push!(list, Case(PotrfKernel('U'), T, 768, 768))
        push!(list, Case(PotriKernel('U'), T, 768, 768))
        push!(list, Case(TrtriKernel('L', 'N'), T, 512, 512))
        push!(list, Case(GetrfKernel(), T, 512, 512))
        push!(list, Case(GeqrfKernel(), T, 512, 512))
        push!(list, Case(GeneralizedCaseKernel(1), T, 512, 512))
        push!(list, Case(GeneralizedCaseKernel(2), T, 512, 512))
        for n in (256, 320, 480)
            push!(list, Case(CongruenceCaseKernel(herm, 'N'), T, n, n; alpha=1.0, beta=0.5))
        end
        push!(list, Case(CongruenceCaseKernel(herm, tc), T, 384, 384; alpha=1.0, beta=0.5))
    end
    return list
end
# The digest of the output, the bytes of the workspace and the bytes of it
# that the call wrote.
function route(b, c, index)
    o = operands(b, c, index)
    fill!(o.ws, 0xa5)
    call!(b, c, restore!(c, o))
    words = reinterpret(UInt32, vec(output(c, o)))
    h = foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, words; init=0xcbf29ce484222325)
    return string(h; base=16), length(o.ws), count(!=(0xa5), o.ws)
end

function compositions_main(args)
    out, label, mode = args[1], args[2], args[3]
    threads = Threads.nthreads()
    BLAS.set_num_threads(1)
    cases = mode == "route" ? composition_route_cases() : composition_time_cases()
    list = collect(enumerate(cases))
    length(args) >= 4 &&
        filter!(l -> occursin(Regex(args[4]), join(shape(l[2]), ' ')), list)
    vs = blocks_guard_variants()
    for T in GUARD_TYPES
        p = IB.gemm_profile(T, :avx512)
        println("# ", T, " potrf: ", IB.fast_tiles(IB.Fast(p), IB.default_potrf(T), T))
    end
    routes = Dict{Any,Any}()
    open(out * ".route", "w") do io
        println(io, "label,kernel,type,case,variant,digest,workspace,written")
        for (index, c) in list, (name, b) in vs
            r = routes[(index, name)] = route(b, c, index)
            @printf(io, "%s,%s,%s,%s,\"%s\",%s,%d,%d\n", label, shape(c)..., name, r...)
            flush(io)
        end
    end
    mode == "route" && return nothing
    open(out, "w") do io
        println(io, "label,kernel,type,case,variant,callers,pass,batch,slowest_min_us,",
                "slowest_median_us,fastest_us,median_us,workspace,digest")
        for pass in 1:2, (index, c) in list, callers in unique((1, threads)),
            (name, b) in (isodd(pass) ? vs : reverse(vs))

            t = time_rounds(b, c, () -> operands(b, c, index), callers; rounds=20)
            t.allocated && println("# $name allocates in $(shape(c))")
            d, bytes, _ = routes[(index, name)]
            @printf(io, "%s,%s,%s,%s,\"%s\",%d,%d,%d,%.4f,%.4f,%.4f,%.4f,%d,%s\n", label,
                    shape(c)..., name, callers, pass, t.batch, 1e6 * t.slowest_min,
                    1e6 * t.slowest_median, 1e6 * t.seconds_min, 1e6 * t.seconds_median,
                    bytes, d)
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && compositions_main(ARGS)
