# Routes of the products on a triangle with `op(A) = A` under the `:avx512`
# profile: the packed driver, the unpacked driver with the tile of the
# profile and the unpacked driver with a tile of fewer rows and 8 columns.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench triangle_route_fit.jl MODE OUT.csv PROCESS TYPE [FILTER]
#
# TYPE is Float32, Float64, ComplexF32 or ComplexF64. FILTER is a regular
# expression that keeps the cases whose kernel, flags and shape contain a
# match, as in `syrk LN 128x128`.
#
# The variants, each an explicit algorithm:
#
# - `old`: the `BySize` of the profile with an empty range of orders, with
#   the workspace of its query. It selects by the thresholds `rank_k` and
#   by the conflict rule of 1024 bytes.
# - `tile`: the same `BySize` with every order in `triangle_orders`, without
#   a workspace: the unpacked driver with the tile of the profile, on a
#   tree whose route runs that tile (`b4f9d4d4` and before). On a later
#   tree the route replaces the tile and this variant runs as `narrow`.
# - `narrow`: the same with the narrow tile as its unpacked algorithm,
#   without a workspace: the unpacked driver with 3 vectors by 8 columns for
#   a real type and 1 vector by 8 columns for a complex one, with the block
#   of the rows of `A` of the profile.
# - `narrow+workspace`: the same with the workspace of its query. Columns
#   of `A` a multiple of the conflict stride of the route apart pack (1024
#   bytes on `b4f9d4d4`); other operands run as `narrow`.
# - `packed`: the packed algorithm of the profile with its workspace.
# - `plain`: the `BySize` of `old` without a workspace: the unpacked driver
#   with the tile of the profile at every size, the route of a call
#   without a workspace on every tree, and that of `tile` on `b4f9d4d4`.
# - `profile` and `profile+workspace`: the `BySize` of the profile as the
#   table gives it, without a workspace and with the workspace of its
#   query: `old` on a tree whose table holds no order.
# - `mkl`: MKL at one thread.
#
# MODE `orders` times every variant on dense operands: `syrk!` or `herk!` on
# both triangles with `k = n`, on the lower triangle with other inner
# dimensions, `syr2k!` or `her2k!`, and `gemmt!` with `op(B)` transposed and
# with `op(B) = B`; a few cases also with the padded layout of
# `bench/matrix_callers.jl`. MODE `strides` times `old`, `tile`, `narrow` and
# `packed` for `syrk!` or `herk!` on the lower triangle with `A` in the first
# rows of a matrix whose columns are 1024, 2048, 3072, 4096 and 8192 bytes apart,
# and 8 elements more; with `k = 64` the output lies in a matrix of the same
# leading dimension, as a trailing update of a factorization has it.
#
# A case has `alpha = 1` and `beta = 0.5`. A time is that of `time_rounds`:
# the least over the rounds of the slowest caller (`slowest`) and of any
# caller (`least`), over 60 rounds below order 256 and 20 from it. Each cell
# is timed in two passes of opposite variant order, each with new operands,
# with one caller and with 8, or with 16 when Julia has 16 threads. The
# column `digest` is a hash of the output of one call, `bytes` the workspace
# of the variant, `ld` the leading dimension of `A` in elements (0: as
# allocated) and `layout` one of `dense`, `padded`, `a` (`A` placed) and
# `ac` (`A` and the output placed).
const BENCH = joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "matrix_callers.jl"))
using Printf

const TYPES = Dict("Float32" => Float32, "Float64" => Float64, "ComplexF32" => ComplexF32,
                   "ComplexF64" => ComplexF64)
const ORDERS = (24, 32, 48, 64, 96, 120, 128, 136, 192, 200, 240, 256, 264, 288, 320, 352, 384,
                480, 512)
const EVERY_ORDER = 1:(typemax(Int) >> 1)

# An explicit algorithm with the workspace of its query or without one.
struct RouteVariant{A} <: Backend
    name::String
    alg::A
    workspace::Bool
end
backend_name(b::RouteVariant) = b.name
function call!(b::RouteVariant, c::Case{SyrkKernel}, o)
    k = c.kernel
    f = k.herm ? IB.herk! : IB.syrk!
    b.workspace && return f(k.uplo, k.trans, c.alpha, o.A, c.beta, o.y, o.ws, b.alg)
    return f(k.uplo, k.trans, c.alpha, o.A, c.beta, o.y, b.alg)
end
function call!(b::RouteVariant, c::Case{Syr2kKernel}, o)
    k = c.kernel
    f = k.herm ? IB.her2k! : IB.syr2k!
    b.workspace && return f(k.uplo, k.trans, c.alpha, o.A, o.B, c.beta, o.y, o.ws, b.alg)
    return f(k.uplo, k.trans, c.alpha, o.A, o.B, c.beta, o.y, b.alg)
end
function call!(b::RouteVariant, c::Case{GemmtKernel}, o)
    k = c.kernel
    b.workspace && return IB.gemmt!(k.uplo, k.transA, k.transB, c.alpha, o.A, o.B, c.beta, o.y,
                                    o.ws, b.alg)
    return IB.gemmt!(k.uplo, k.transA, k.transB, c.alpha, o.A, o.B, c.beta, o.y, b.alg)
end
query(b::RouteVariant, c::Case{SyrkKernel,T}) where {T} =
    IB.syrk_workspace_size(T, c.n, c.kernel.k, b.alg)
query(b::RouteVariant, c::Case{K,T}) where {K,T} =
    IB.gemmt_workspace_size(T, c.n, c.kernel.k, b.alg)

# The narrow tile of the type: 3 vectors of 64 bytes by 8 columns for a real
# type and 1 vector of each part by 8 columns for a complex one, with the
# block of the rows of `A` of the profile.
narrow_tile(::Type{T}) where {T} =
    first(IB.profile_algorithms(T, T <: Complex ? (64, 1, 8, 1) : (64, 3, 8, 1),
                                IB.row_block_bytes(T, :avx512)))

function route_variants(::Type{T}, mkl) where {T}
    p = IB.gemm_profile(T, :avx512)
    old = IB.with_fields(p.bysize; triangle_orders=1:0)
    tile = IB.with_fields(p.bysize; triangle_orders=EVERY_ORDER)
    narrow = IB.with_fields(p.bysize; unpacked=narrow_tile(T), triangle_orders=EVERY_ORDER)
    return (; old=RouteVariant("old", old, true), tile=RouteVariant("tile", tile, false),
            narrow=RouteVariant("narrow", narrow, false),
            narrow_ws=RouteVariant("narrow+workspace", narrow, true),
            packed=RouteVariant("packed", p.packed, true),
            plain=RouteVariant("plain", old, false),
            profile=RouteVariant("profile", p.bysize, false),
            profile_ws=RouteVariant("profile+workspace", p.bysize, true), mkl)
end

scalars() = (; alpha=1.0, beta=0.5)
rank_k(::Type{T}, uplo, n, k=n) where {T} =
    Case(SyrkKernel(T <: Complex, uplo, 'N', k), T, n, n; scalars()...)
rank_2k(::Type{T}, uplo, n) where {T} =
    Case(Syr2kKernel(T <: Complex, uplo, 'N', n), T, n, n; scalars()...)
triangle(::Type{T}, uplo, tb, n) where {T} =
    Case(GemmtKernel(uplo, 'N', tb, n), T, n, n; scalars()...)

# The cases of a mode: `(case, variants, layout, ld)`.
function order_cases(::Type{T}, mkl) where {T}
    v = route_variants(T, mkl)
    all = Any[v.old, v.tile, v.narrow, v.narrow_ws, v.packed, v.plain, v.profile, v.profile_ws,
              v.mkl]
    list = Any[]
    add(c, layout="dense") = push!(list, (c, all, layout, 0))
    tc = T <: Complex ? 'C' : 'T'
    for n in ORDERS, uplo in ('L', 'U')
        add(rank_k(T, uplo, n))
    end
    for n in (48, 64, 96, 128, 200, 256, 288, 320, 384), k in unique((32, 64, 128, n ÷ 4, 3n))
        k == n || add(rank_k(T, 'L', n, k))
    end
    for n in ORDERS
        n > 384 && continue
        add(rank_2k(T, 'L', n))
        add(triangle(T, 'L', tc, n))
    end
    for n in (64, 128, 200, 256, 320)
        add(rank_2k(T, 'U', n))
        add(triangle(T, 'U', tc, n))
    end
    for n in (64, 96, 128, 200, 256, 288, 320, 384)
        add(triangle(T, 'L', 'N', n))
    end
    if T <: Complex
        foreach(n -> add(triangle(T, 'L', 'T', n)), (64, 128, 200))
    end
    for n in (24, 32, 48, 64, 128, 200, 256, 320)
        add(rank_k(T, 'L', n), "padded")
    end
    return list
end
function stride_cases(::Type{T}, mkl) where {T}
    v = route_variants(T, mkl)
    some = Any[v.old, v.tile, v.narrow, v.packed, v.plain, v.profile, v.profile_ws]
    list = Any[]
    for bytes in (1024, 2048, 3072, 4096, 8192), extra in (0, 8),
        n in (T <: Complex ? (48, 64, 96, 120, 160) : (64, 120, 200, 248, 312))

        ld = bytes ÷ sizeof(T) + extra
        n <= bytes ÷ sizeof(T) || continue
        push!(list, (rank_k(T, 'L', n, 32), some, "a", ld))
        push!(list, (rank_k(T, 'L', n, 128), some, "a", ld))
        push!(list, (rank_k(T, 'L', n, 64), some, "ac", ld))
    end
    return list
end

# `A` in the first rows of a matrix whose columns are `ld` elements apart.
function placed(A::AbstractMatrix, ld::Int)
    result = view(zeros(eltype(A), ld, size(A, 2)), 1:size(A, 1), :)
    copyto!(result, A)
    return result
end
function place(o, layout, ld::Int)
    layout == "dense" && return o
    if layout == "padded"
        o = merge(o, (; A=caller_matrix_view(o.A, 1)))
        return haskey(o, :B) ? merge(o, (; B=caller_matrix_view(o.B, 1))) : o
    end
    o = merge(o, (; A=placed(o.A, ld)))
    return layout == "ac" ? merge(o, (; y=placed(o.y, ld))) : o
end
function operands(b::RouteVariant, c, index, layout, ld)
    o = make_operands(c, input_rng(1, index))
    bytes = b.workspace ? query(b, c) : 0
    return place(merge(o, (; ws=Vector{UInt8}(undef, bytes))), layout, ld)
end
operands(b, c, index, layout, ld) =
    place(backend_operands(b, c, make_operands(c, input_rng(1, index))), layout, ld)
bytes(b::RouteVariant, o) = length(o.ws)
bytes(b, o) = 0
digest(y) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(y));
                         init=0xcbf29ce484222325); base=16)

describe(c::Case{SyrkKernel}) =
    (c.kernel.herm ? "herk" : "syrk", string(c.kernel.uplo, c.kernel.trans), c.kernel.k)
describe(c::Case{Syr2kKernel}) =
    (c.kernel.herm ? "her2k" : "syr2k", string(c.kernel.uplo, c.kernel.trans), c.kernel.k)
describe(c::Case{GemmtKernel}) =
    ("gemmt", string(c.kernel.uplo, c.kernel.transA, c.kernel.transB), c.kernel.k)

function fit_main(args)
    mode, out, process = args[1], args[2], args[3]
    T = TYPES[args[4]]
    threads = Threads.nthreads()
    callers = threads >= 16 ? (16,) : threads >= 8 ? (1, 8) : (1,)
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    check_measurement_settings()
    list = mode == "orders" ? order_cases(T, mkl) :
           mode == "strides" ? stride_cases(T, mkl) : error("unknown mode $mode")
    label(l) = (d = describe(l[1]); @sprintf("%s %s %dx%d %s %d", d[1], d[2], l[1].n, d[3],
                                             l[3], l[4]))
    length(args) >= 5 && filter!(l -> occursin(Regex(args[5]), label(l)), list)
    new = !isfile(out)
    open(out, "a") do io
        new && println(io, "mode,process,type,kernel,flags,n,k,layout,ld,variant,callers,pass,",
                       "slowest,least,batch,allocated,bytes,digest")
        for (index, (c, variants, layout, ld)) in enumerate(list)
            for b in variants    # compile and warm
                o = operands(b, c, index, layout, ld)
                call!(b, c, restore!(c, o))
            end
            rounds = c.n < 256 ? 60 : 20
            for n in callers, pass in 1:2, b in (pass == 1 ? variants : reverse(variants))
                make = () -> operands(b, c, index, layout, ld)
                t = time_rounds(b, c, make, n; rounds)
                kernel, flags, k = describe(c)
                println(io, join((mode, process, T, kernel, flags, c.n, k, layout, ld,
                                  backend_name(b), n, pass, @sprintf("%.6e", t.slowest_min),
                                  @sprintf("%.6e", t.seconds_min), t.batch, t.allocated,
                                  bytes(b, make()), digest(t.results[1])), ','))
                flush(io)
            end
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && fit_main(ARGS)
