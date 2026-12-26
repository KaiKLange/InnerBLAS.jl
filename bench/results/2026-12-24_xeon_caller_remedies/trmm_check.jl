# Second measurement of the rules of the left `trmm!` under the `:avx512`
# profile, with shapes and flags beside those of `trmm_fit.jl`, whose harness
# and helpers it takes, and the times of `trtri!` and `potri!`.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench trmm_check.jl MODE OUT.csv LABEL PROCESS TYPE [ROUNDS]
#
# MODE `blocks` (Float64) times `Fast` with the profile of the table, with
# the same profile without its block rule and with a rule of the same blocks
# over orders 640 to 1024, at orders 704 to 1024 with four flags and at two
# rectangles; `blocks768` holds six of these cells and orders 800 and 832;
# `blocks16` the squares of 768 and 1000. MODE `packs` (complex types) times
# `Fast` with the profile, its `BySize` with and without a workspace, the
# default algorithm and the packed algorithm of the profile on left products
# at the ends of the ranges of `TRMM_LEFT_TILE_PACK`; `packs16` holds five of
# these cells. MODE `tile` (complex types) times `Fast()`, `Fast` with the
# profile of the table and with the same profile under the label
# `:measured`. MODE `guard` times cells whose route did not change. MODE
# `inverses` (complex types) times `trtri!` and `potri!` of both triangles at
# orders 256 and 1000 with `Fast()` and with `Fast` and the profile, each
# with the workspace of its query. Every mode adds MKL except `guard` and
# `inverses`. The times, passes and columns are those of `trmm_fit.jl`,
# without the column `placement`.
include(joinpath(@__DIR__, "trmm_fit.jl"))

prof_with(p, b) = IB.GemmProfile(:avx512, p.unpacked, p.packed, b, p.trsm)
function v_blocks(::Type{T}, mkl) where {T}
    p = profile(T)
    plain = IB.with_fields(p.bysize; left_blocks=IB.PackedBlocks())
    wide = IB.with_fields(p.bysize; left_blocks=IB.PackedBlocks(0, 512, 1, 640:1024))
    vs = Any[V("Fast plain", IB.Fast(prof_with(p, plain))), V("Fast table", IB.Fast(p)),
             V("Fast wide", IB.Fast(prof_with(p, wide))), mkl]
    list = Any[]
    for m in (704, 768, 896, 1000, 1024), flags in ("LLNN", "LUNN", "LLTN", "LUTU")
        push!(list, (trmm_case(T, flags, m, m), vs, (0,)))
    end
    for (m, n) in ((768, 1000), (1000, 768)), flags in ("LLNN", "LUTU")
        push!(list, (trmm_case(T, flags, m, n), vs, (0,)))
    end
    return list
end
function v_blocks768(::Type{T}, mkl) where {T}
    l = v_blocks(T, mkl)
    vs = l[1][2]
    list = Any[]
    for (m, flags) in ((768, "LUTU"), (800, "LUTU"), (832, "LUTU"), (768, "LLTN"), (1000, "LUTU"), (1000, "LUNN"))
        push!(list, (trmm_case(T, flags, m, m), vs, (0,)))
    end
    return list
end
function v_blocks16(::Type{T}, mkl) where {T}
    l = v_blocks(T, mkl)
    return filter(x -> (x[1].m, x[1].n) in ((768, 768), (1000, 1000)) , l)
end
function v_packs(::Type{T}, mkl) where {T}
    p = profile(T)
    vs = Any[V("Fast(table) ws", IB.Fast(p), true), V("BySize ws", p.bysize, true),
             V("BySize nows", p.bysize, false), V("default nows", IB.default_triangular(T), false),
             V("packed", p.packed, true), mkl]
    list = Any[]
    add(flags, m, n) = push!(list, (trmm_case(T, flags, m, n), vs, (0,)))
    if T === ComplexF64
        for (m, n) in ((448, 448), (480, 480), (480, 479), (500, 500), (512, 128), (512, 127), (1000, 250), (1000, 1000))
            add("LLTN", m, n)
        end
        for (m, n) in ((320, 320), (480, 480), (512, 128), (512, 512), (1024, 1024))
            add("LUCU", m, n)
        end
        for (m, n) in ((896, 896), (960, 960), (960, 240), (960, 239), (1000, 1000), (1024, 1024), (1024, 256))
            add("LLNN", m, n)
        end
        for (m, n) in ((960, 960), (1000, 250))
            add("LUNN", m, n)
        end
    else
        for (m, n) in ((160, 160), (192, 192), (192, 48), (192, 47), (240, 240), (256, 256), (500, 125), (1000, 1000))
            add("LLTN", m, n)
        end
        for (m, n) in ((192, 192), (192, 48), (256, 64), (512, 512), (1024, 256))
            add("LUCU", m, n)
        end
        for (m, n) in ((896, 896), (960, 960), (960, 240), (1000, 1000), (1024, 1024))
            add("LLNN", m, n)
        end
        for (m, n) in ((960, 960), (1000, 250))
            add("LUNN", m, n)
        end
    end
    return list
end
function v_packs16(::Type{T}, mkl) where {T}
    keep = T === ComplexF64 ? (("LLTN", 480, 480), ("LUCU", 512, 128), ("LLNN", 960, 240), ("LLNN", 1000, 1000), ("LLTN", 1000, 250)) :
           (("LLTN", 192, 192), ("LUCU", 192, 48), ("LLNN", 960, 240), ("LLNN", 1000, 1000), ("LLTN", 500, 125))
    key(c) = (string(c.kernel.side, c.kernel.uplo, c.kernel.trans, c.kernel.diag), c.m, c.n)
    return filter(x -> key(x[1]) in keep, v_packs(T, mkl))
end
function v_tile(::Type{T}, mkl) where {T}
    p = profile(T)
    measured = IB.GemmProfile(:measured, p.unpacked, p.packed, p.bysize, p.trsm)
    vs = Any[V("Fast()", IB.Fast(), false), V("Fast(table)", IB.Fast(p), false),
             V("Fast(measured)", IB.Fast(measured), false),
             V("Fast(measured) ws", IB.Fast(measured), true), V("BySize nows", p.bysize, false),
             V("default nows", IB.default_triangular(T), false), mkl]
    least = T === ComplexF64 ? 32 : 96
    return Any[(trmm_case(T, flags, m, m), vs, (0,))
               for m in (least, 128, 240, 256, 500, 512, 768) for flags in ("LLNN", "LUNN")]
end
function v_guard(::Type{T}, mkl) where {T}
    p = profile(T)
    vs = Any[V("Fast()", IB.Fast()), V("Fast(table)", IB.Fast(p)), V("BySize", p.bysize)]
    cases = T === ComplexF64 ? (("RLNN", 64, 64), ("RLNN", 128, 128), ("RLTN", 64, 64), ("RUNN", 64, 64), ("LUCU", 320, 320), ("LLNN", 512, 512)) :
            T === ComplexF32 ? (("LLNN", 512, 512), ("RLNN", 64, 64), ("LLTN", 160, 160)) :
            T === Float64 ? (("LLNN", 704, 704), ("LLNN", 1024, 1024), ("LUTU", 1024, 1024), ("RLNN", 256, 256)) :
            (("LLNN", 768, 768), ("LUTU", 512, 512), ("RLNN", 256, 256))
    return Any[(trmm_case(T, f, m, n), vs, (0,)) for (f, m, n) in cases]
end

function v_inverses(::Type{T}, mkl) where {T}
    vs = Any[V("Fast()", IB.Fast()), V("Fast(table)", IB.Fast(profile(T)))]
    list = Any[]
    for n in (256, 1000), uplo in ('L', 'U')
        push!(list, (Case(TrtriKernel(uplo, 'N'), T, n, n), vs, (0,)))
        push!(list, (Case(PotriKernel(uplo), T, n, n), vs, (0,)))
    end
    return list
end
# The inverses take the workspace of the query of their algorithm.
function operands(b::FocusVariant, c::Case{<:Union{TrtriKernel,PotriKernel}}, index)
    o = make_operands(c, input_rng(1, index))
    return merge(o, (; ws=Vector{UInt8}(undef, workspace_bytes(c, b.alg))))
end
function call!(b::FocusVariant, c::Case{TrtriKernel}, o)
    A, info = IB.trtri!(c.kernel.uplo, c.kernel.diag, o.A, o.ws, b.alg)
    info == 0 || error("trtri!: the diagonal element $info is zero")
    return A
end
function call!(b::FocusVariant, c::Case{PotriKernel}, o)
    A, info = IB.potri!(c.kernel.uplo, o.A, o.ws, b.alg)
    info == 0 || error("potri!: the diagonal element $info of the factor is zero")
    return A
end
case_flags(k::TrmmKernel) = string(k.side, k.uplo, k.trans, k.diag)
case_flags(k::TrtriKernel) = string("trtri", k.uplo, k.diag)
case_flags(k::PotriKernel) = string("potri", k.uplo)
output_digest(y) = y isa AbstractArray ? digest(y) : "-"

function v_main(args)
    mode, out, label, process = args[1], args[2], args[3], args[4]
    T = TYPES[args[5]]
    rounds = length(args) >= 6 ? parse(Int, args[6]) : 12
    threads = Threads.nthreads()
    callers = threads >= 16 ? (16,) : threads >= 8 ? (1, 8) : (1,)
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    check_measurement_settings()
    list = mode == "blocks" ? v_blocks(T, mkl) : mode == "blocks16" ? v_blocks16(T, mkl) : mode == "blocks768" ? v_blocks768(T, mkl) :
           mode == "packs" ? v_packs(T, mkl) : mode == "packs16" ? v_packs16(T, mkl) :
           mode == "tile" ? v_tile(T, mkl) : mode == "guard" ? v_guard(T, mkl) :
           mode == "inverses" ? v_inverses(T, mkl) : error("unknown mode $mode")
    shape(c) = @sprintf("%s %dx%d", case_flags(c.kernel), c.m, c.n)
    new = !isfile(out)
    open(out, "a") do io
        new && println(io, "mode,label,process,type,flags,m,n,variant,callers,pass,slowest,least,batch,allocated,bytes,digest")
        indices = Dict{String,Int}()
        for (c, variants, placements) in list
            index = get!(indices, shape(c), length(indices) + 1)
            for b in variants
                o = operands(b, c, index)
                call!(b, c, restore!(c, o))
            end
            for n in callers, pass in 1:2
                for b in (pass == 1 ? variants : reverse(variants))
                    make = () -> operands(b, c, index)
                    t = time_rounds(b, c, make, n; rounds)
                    flags, dims = split(shape(c), ' ')
                    println(io, join((mode, label, process, T, flags, c.m, c.n, name(b), n, pass,
                                      @sprintf("%.6e", t.slowest_min), @sprintf("%.6e", t.seconds_min),
                                      t.batch, t.allocated, bytes(b, make()), output_digest(t.results[1])), ','))
                    flush(io)
                end
            end
        end
    end
    return nothing
end
abspath(PROGRAM_FILE) == @__FILE__() && v_main(ARGS)
