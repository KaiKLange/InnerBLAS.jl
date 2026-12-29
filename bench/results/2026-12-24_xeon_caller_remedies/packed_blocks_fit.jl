# Blocks of the packed driver for the products on a triangle and the
# symmetric products under the `:avx512` profile: the blocks of the packed
# algorithm of the profile against block rules (`PackedBlocks`) of its
# `BySize`.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench packed_blocks_fit.jl MODE OUT.csv PROCESS TYPE [FILTER]
#
# TYPE is Float32, Float64, ComplexF32 or ComplexF64. FILTER is a regular
# expression that keeps the cases whose label contains a match; a label is
# the kernel, the flags and the shape, as in `syrk LN 512x512x512` (order,
# order, inner dimension) and `symm LL 256x512` (rows and columns of the
# output).
#
# The variants of a product on a triangle (`syrk!`, `herk!`, `gemmt!`,
# `syr2k!`, `her2k!`), each an explicit algorithm with the workspace of its
# query:
#
# - `base`: the `BySize` of the profile without the rules `triangle_blocks`
#   and `symmetric_blocks`: the blocks of its packed algorithm, `mc` rows
#   from 384 KiB and blocks of 2048 columns.
# - `rule`: the same `BySize` with a rule at every order: for Float64 and
#   ComplexF64 blocks of `op(A)` of 192 KiB and the columns in equal blocks
#   of at most 258, at least two (`PackedBlocks(192 KiB, 258, 2, orders)`);
#   for Float32 and ComplexF32 blocks of `op(A)` of 128 KiB and the columns
#   of the packed algorithm (`PackedBlocks(128 KiB, 0, 1, orders)`).
# - `mc-only` (Float64, ComplexF64): the rule without its columns, blocks of
#   `op(A)` of 192 KiB.
# - `a128` (Float64, ComplexF64): the rule with blocks of `op(A)` of 128
#   KiB, and `a128 mc-only`: these blocks without the columns.
# - `literal` (Float64, ComplexF64): the packed algorithm of the profile
#   with a third of its rows and blocks of 126 columns to order 384 and of
#   252 columns above, so that the last block of columns is a short one.
# - `columns` (Float32, ComplexF32): the rule with the columns in equal
#   blocks of at most 258, at least two.
# - `fast rule`: `Fast` with the profile whose `BySize` is that of `rule`,
#   at order 512.
# - `mkl`: MKL at one thread.
#
# The variants of a symmetric product (`symm!`, `hemm!`): `base`; `rule`,
# blocks of `op(A)` of 128 KiB; `a192`, blocks of 192 KiB; `fast rule` at
# order 512; `mkl`.
#
# MODE `orders` times the orders 192 to 1024: `syrk!` or `herk!` with both
# triangles and both flags, `gemmt!` with three pairs of flags, `syr2k!` or
# `her2k!` with three forms and `symm!` or `hemm!` with both sides and both
# triangles, each with the inner dimension of the order; `syrk!` or `herk!`
# on the lower triangle with three times the inner dimension to order 512
# and with 192 steps at orders 512 and 1000; and symmetric products of
# 256 x 512 and 512 x 256. A complex type takes the orders 960 and 1024
# with three forms only and not the order 1000. MODE `shapes` times, per
# type, three products `syrk!` or `herk!` on the lower triangle with an
# inner dimension below or above the order (`TRIANGLE_SHAPES`), with both
# flags, and four to six symmetric products with a rectangular output
# (`SYMMETRIC_SHAPES`), on the left with the lower and on the right with
# the upper triangle. MODE `large` times order
# 2048 with three forms and 10 rounds. MODE `confirm` times the cases of
# `orders` with three variants: `base`, `mkl` and `profile`, the `BySize` of
# the profile as the table `PACKED_BLOCKS` gives it. MODE `verify` times
# these three variants at orders between those of `orders`
# (`VERIFY_TRIANGLE`, `VERIFY_SYMMETRIC`): the ends of each entry of the
# table, orders inside it, the orders next to its ends, products on a
# triangle with an inner dimension of three times the order, of the first
# order of the entry and of one less, and symmetric products with a
# rectangular output at the ends of the entry and one row outside it. MODE
# `forms` times them for the forms of the products on a triangle that
# `orders` leaves out, at two orders inside each entry (`FORM_ORDERS`):
# `gemmt!` with both factors plain, with both transposed and on the upper
# triangle with a transposed first factor, and the upper transposed
# rank-2k product.
#
# A case has `alpha = 1` and `beta = 0.5`. A time is that of `time_rounds`:
# the least over the rounds of the slowest caller (`slowest`) and of any
# caller (`least`), over 60 rounds below order 256 and 20 from it. Each
# cell is timed in two passes of opposite variant order, each with new
# operands, with one caller and with 8, or with 16 when Julia has 16
# threads. The column `equal` is 1 when the output of one call of the
# variant is `isequal` to that of `base` (MKL: empty), `digest` a hash of
# that output and `bytes` the workspace of the variant.
const BENCH = joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "matrix_callers.jl"))
using Printf

const TYPES = Dict("Float32" => Float32, "Float64" => Float64, "ComplexF32" => ComplexF32,
                   "ComplexF64" => ComplexF64)
const ORDERS = (192, 240, 256, 288, 320, 384, 480, 500, 512, 768, 960, 1000, 1024)
const EVERY_ORDER = 1:(typemax(Int) >> 1)
const KiB = 1024

# An explicit algorithm with the workspace of its query.
struct BlockVariant{A} <: Backend
    name::String
    alg::A
end
backend_name(b::BlockVariant) = b.name
function call!(b::BlockVariant, c::Case{SyrkKernel}, o)
    k = c.kernel
    f = k.herm ? IB.herk! : IB.syrk!
    return f(k.uplo, k.trans, c.alpha, o.A, c.beta, o.y, o.ws, b.alg)
end
function call!(b::BlockVariant, c::Case{Syr2kKernel}, o)
    k = c.kernel
    f = k.herm ? IB.her2k! : IB.syr2k!
    return f(k.uplo, k.trans, c.alpha, o.A, o.B, c.beta, o.y, o.ws, b.alg)
end
function call!(b::BlockVariant, c::Case{GemmtKernel}, o)
    k = c.kernel
    return IB.gemmt!(k.uplo, k.transA, k.transB, c.alpha, o.A, o.B, c.beta, o.y, o.ws, b.alg)
end
function call!(b::BlockVariant, c::Case{SymmKernel}, o)
    k = c.kernel
    f = k.herm ? IB.hemm! : IB.symm!
    return f(k.side, k.uplo, c.alpha, o.A, o.B, c.beta, o.y, o.ws, b.alg)
end
query(b::BlockVariant, c::Case{SyrkKernel,T}) where {T} =
    IB.syrk_workspace_size(T, c.n, c.kernel.k, b.alg)
query(b::BlockVariant, c::Case{SymmKernel,T}) where {T} =
    IB.symm_workspace_size(T, c.kernel.side, c.m, c.n, b.alg)
query(b::BlockVariant, c::Case{K,T}) where {K,T} =
    IB.gemmt_workspace_size(T, c.n, c.kernel.k, b.alg)

double(::Type{T}) where {T} = real(T) === Float64
blocks(bytes, columns) = IB.PackedBlocks(bytes, columns, columns > 0 ? 2 : 1, EVERY_ORDER)
function with_rule(p, family::Symbol, rule)
    none = IB.PackedBlocks()
    return family === :triangle ?
           IB.with_fields(p.bysize; triangle_blocks=rule, symmetric_blocks=none) :
           IB.with_fields(p.bysize; triangle_blocks=none, symmetric_blocks=rule)
end
fast(p, bysize) = IB.Fast(IB.GemmProfile(p.register_file, p.unpacked, p.packed, bysize, p.trsm))

# The variants of a case of a family, `base` first.
function variants(::Type{T}, family::Symbol, c::Case, mkl, table::Bool=false) where {T}
    p = IB.gemm_profile(T, :avx512)
    v(name, rule) = BlockVariant(name, with_rule(p, family, rule))
    list = Any[v("base", IB.PackedBlocks())]
    table && return push!(list, BlockVariant("profile", p.bysize), mkl)
    if family === :symmetric
        rule = blocks(128KiB, 0)
        push!(list, v("rule", rule), v("a192", blocks(192KiB, 0)))
    elseif double(T)
        rule = blocks(192KiB, 258)
        q = p.packed
        mc = max(q.mc ÷ 3, 1)
        literal = typeof(q)(mc, q.kc, c.n <= 384 ? 126 : 252)
        push!(list, v("rule", rule), v("mc-only", blocks(192KiB, 0)),
              v("a128", blocks(128KiB, 258)), v("a128 mc-only", blocks(128KiB, 0)),
              BlockVariant("literal", literal))
    else
        rule = blocks(128KiB, 0)
        push!(list, v("rule", rule), v("columns", blocks(128KiB, 258)))
    end
    c.m == c.n == 512 && inner(c) == 512 &&
        push!(list, BlockVariant("fast rule", fast(p, with_rule(p, family, rule))))
    push!(list, mkl)
    return list
end

inner(c::Case{SymmKernel}) = c.kernel.side == 'L' ? c.m : c.n
inner(c::Case) = c.kernel.k

scalars() = (; alpha=1.0, beta=0.5)
rank_k(::Type{T}, uplo, trans, n, k=n) where {T} =
    Case(SyrkKernel(T <: Complex, uplo, trans, k), T, n, n; scalars()...)
rank_2k(::Type{T}, uplo, trans, n) where {T} =
    Case(Syr2kKernel(T <: Complex, uplo, trans, n), T, n, n; scalars()...)
triangle(::Type{T}, uplo, ta, tb, n) where {T} =
    Case(GemmtKernel(uplo, ta, tb, n), T, n, n; scalars()...)
symmetric(::Type{T}, side, uplo, m, n=m) where {T} =
    Case(SymmKernel(T <: Complex, side, uplo), T, m, n; scalars()...)

# The cases of a mode: `(case, family)`.
function order_cases(::Type{T}) where {T}
    tc = T <: Complex ? 'C' : 'T'
    list = Any[]
    tri(c) = push!(list, (c, :triangle))
    sym(c) = push!(list, (c, :symmetric))
    for n in ORDERS
        if T <: Complex && n >= 960
            n == 1000 && continue
            tri(rank_k(T, 'L', 'N', n))
            tri(rank_k(T, 'U', tc, n))
            sym(symmetric(T, 'L', 'L', n))
            continue
        end
        for trans in ('N', tc), uplo in ('L', 'U')
            tri(rank_k(T, uplo, trans, n))
        end
        tri(triangle(T, 'L', 'N', tc, n))
        tri(triangle(T, 'U', 'N', tc, n))
        tri(triangle(T, 'L', tc, 'N', n))
        tri(rank_2k(T, 'L', 'N', n))
        tri(rank_2k(T, 'U', 'N', n))
        tri(rank_2k(T, 'L', tc, n))
        for side in ('L', 'R'), uplo in ('L', 'U')
            sym(symmetric(T, side, uplo, n))
        end
    end
    for n in (192, 256, 384, 512), trans in ('N', tc)
        tri(rank_k(T, 'L', trans, n, 3n))
    end
    for n in (512, 1000), trans in ('N', tc)
        T <: Complex && n == 1000 && continue
        tri(rank_k(T, 'L', trans, n, 192))
    end
    for (m, n) in ((256, 512), (512, 256))
        sym(symmetric(T, 'L', 'L', m, n))
        sym(symmetric(T, 'R', 'U', m, n))
    end
    return list
end
# Products with an inner dimension below and above the order, and symmetric
# products with a rectangular output, between the orders 192 and 768.
const TRIANGLE_SHAPES = (Float32=((512, 320), (768, 256), (768, 1536)),
                         Float64=((384, 288), (480, 288), (320, 960)),
                         ComplexF32=((384, 192), (512, 256), (320, 960)),
                         ComplexF64=((256, 192), (288, 192), (240, 720)))
const SYMMETRIC_SHAPES = (Float32=((288, 512), (512, 288), (384, 512), (512, 384), (288, 480),
                                   (320, 512)),
                          Float64=((192, 384), (384, 192), (256, 384), (384, 256), (192, 320),
                                   (240, 384)),
                          ComplexF32=((192, 288), (288, 192), (240, 288), (288, 240)),
                          ComplexF64=((192, 256), (256, 192), (240, 256), (256, 240)))
function shape_cases(::Type{T}) where {T}
    tc = T <: Complex ? 'C' : 'T'
    list = Any[]
    for (n, k) in TRIANGLE_SHAPES[Symbol(T)], trans in ('N', tc)
        push!(list, (rank_k(T, 'L', trans, n, k), :triangle))
    end
    for (m, n) in SYMMETRIC_SHAPES[Symbol(T)]
        push!(list, (symmetric(T, 'L', 'L', m, n), :symmetric))
        push!(list, (symmetric(T, 'R', 'U', m, n), :symmetric))
    end
    return list
end
# Orders between those of `ORDERS` for the entries of `PACKED_BLOCKS` under
# `:avx512`: the ends of the entry, orders inside it, the orders next to its
# ends, and the order `kn` of the products with other inner dimensions.
const VERIFY_TRIANGLE = (Float32=(ends=(256, 768), inside=(257, 511, 513, 600, 640, 704),
                                  outside=(255, 769), kn=640),
                         Float64=(ends=(288, 480), inside=(352, 400, 416, 448),
                                  outside=(287, 481), kn=400),
                         ComplexF32=(ends=(192, 512), inside=(255, 257, 416, 448, 511),
                                     outside=(191, 513), kn=448),
                         ComplexF64=(ends=(192, 288), inside=(208, 224, 255, 257, 272),
                                     outside=(191, 289), kn=272))
const VERIFY_SYMMETRIC = (Float32=(ends=(384, 512), inside=(416, 448, 511), outside=(383, 513),
                                   rect=((384, 512), (512, 384)), rectout=((383, 512),)),
                          Float64=(ends=(192, 320), inside=(208, 224, 255, 257, 272, 304),
                                   outside=(191, 321), rect=((192, 320), (320, 192)),
                                   rectout=((191, 320),)))
function verify_cases(::Type{T}) where {T}
    tc = T <: Complex ? 'C' : 'T'
    list = Any[]
    tri(c) = push!(list, (c, :triangle))
    sym(c) = push!(list, (c, :symmetric))
    s = VERIFY_TRIANGLE[Symbol(T)]
    lo = first(IB.packed_blocks(T, :avx512).triangle.orders)
    for n in s.inside
        for trans in ('N', tc), uplo in ('L', 'U')
            tri(rank_k(T, uplo, trans, n))
        end
        tri(triangle(T, 'L', 'N', tc, n))
        tri(triangle(T, 'U', 'N', tc, n))
        tri(triangle(T, 'L', tc, 'N', n))
        tri(rank_2k(T, 'L', 'N', n))
        tri(rank_2k(T, 'U', 'N', n))
        tri(rank_2k(T, 'L', tc, n))
    end
    for n in s.ends
        tri(rank_k(T, 'L', 'N', n))
        tri(rank_k(T, 'U', tc, n))
        tri(triangle(T, 'L', 'N', tc, n))
        tri(rank_2k(T, 'L', 'N', n))
        tri(rank_2k(T, 'L', tc, n))
    end
    for k in (3 * s.kn, lo, lo - 1), trans in ('N', tc)
        tri(rank_k(T, 'L', trans, s.kn, k))
    end
    for n in s.outside
        tri(rank_k(T, 'L', 'N', n))
        tri(rank_k(T, 'U', tc, n))
    end
    if T === ComplexF64     # the rank-2k products of the order 256
        tri(rank_2k(T, 'L', 'N', 256))
        tri(rank_2k(T, 'U', 'N', 256))
        tri(rank_2k(T, 'L', tc, 256))
    end
    if haskey(VERIFY_SYMMETRIC, Symbol(T))
        s = VERIFY_SYMMETRIC[Symbol(T)]
        for n in (s.ends..., s.inside...), side in ('L', 'R'), uplo in ('L', 'U')
            sym(symmetric(T, side, uplo, n))
        end
        for (m, n) in (s.rect..., s.rectout...)
            sym(symmetric(T, 'L', 'L', m, n))
            sym(symmetric(T, 'R', 'U', m, n))
        end
        for n in s.outside
            sym(symmetric(T, 'L', 'L', n))
            sym(symmetric(T, 'R', 'U', n))
        end
    end
    return list
end
# The forms of the products on a triangle that `order_cases` leaves out, at
# two orders inside each entry.
const FORM_ORDERS = (Float32=(384, 640), Float64=(320, 448), ComplexF32=(256, 448),
                     ComplexF64=(208, 272))
function form_cases(::Type{T}) where {T}
    tc = T <: Complex ? 'C' : 'T'
    list = Any[]
    for n in FORM_ORDERS[Symbol(T)]
        push!(list, (triangle(T, 'L', 'N', 'N', n), :triangle))
        push!(list, (triangle(T, 'U', 'N', 'N', n), :triangle))
        push!(list, (triangle(T, 'L', tc, tc, n), :triangle))
        push!(list, (triangle(T, 'U', tc, 'N', n), :triangle))
        push!(list, (rank_2k(T, 'U', tc, n), :triangle))
    end
    return list
end
function large_cases(::Type{T}) where {T}
    tc = T <: Complex ? 'C' : 'T'
    n = 2048
    return Any[(rank_k(T, 'L', 'N', n), :triangle), (rank_k(T, 'U', tc, n), :triangle),
               (symmetric(T, 'L', 'L', n), :symmetric)]
end

function operands(b::BlockVariant, c, index)
    o = make_operands(c, input_rng(1, index))
    return merge(o, (; ws=Vector{UInt8}(undef, query(b, c))))
end
operands(b, c, index) = backend_operands(b, c, make_operands(c, input_rng(1, index)))
bytes(b::BlockVariant, o) = length(o.ws)
bytes(b, o) = 0
digest(y) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(y));
                         init=0xcbf29ce484222325); base=16)

describe(c::Case{SyrkKernel}) =
    (c.kernel.herm ? "herk" : "syrk", string(c.kernel.uplo, c.kernel.trans), c.kernel.k)
describe(c::Case{Syr2kKernel}) =
    (c.kernel.herm ? "her2k" : "syr2k", string(c.kernel.uplo, c.kernel.trans), c.kernel.k)
describe(c::Case{GemmtKernel}) =
    ("gemmt", string(c.kernel.uplo, c.kernel.transA, c.kernel.transB), c.kernel.k)
describe(c::Case{SymmKernel}) =
    (c.kernel.herm ? "hemm" : "symm", string(c.kernel.side, c.kernel.uplo), inner(c))
label(c::Case{SymmKernel}) = (d = describe(c); @sprintf("%s %s %dx%d", d[1], d[2], c.m, c.n))
label(c::Case) = (d = describe(c); @sprintf("%s %s %dx%dx%d", d[1], d[2], c.m, c.n, d[3]))

function fit_main(args)
    mode, out, process = args[1], args[2], args[3]
    T = TYPES[args[4]]
    threads = Threads.nthreads()
    callers = threads >= 16 ? (16,) : threads >= 8 ? (1, 8) : (1,)
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    check_measurement_settings()
    list = mode in ("orders", "confirm") ? order_cases(T) :
           mode == "shapes" ? shape_cases(T) :
           mode == "large" ? large_cases(T) :
           mode == "verify" ? verify_cases(T) :
           mode == "forms" ? form_cases(T) : error("unknown mode $mode")
    length(args) >= 5 && filter!(l -> occursin(Regex(args[5]), label(l[1])), list)
    new = !isfile(out)
    open(out, "a") do io
        new && println(io, "mode,process,type,family,kernel,flags,m,n,k,variant,callers,pass,",
                       "slowest,least,batch,allocated,bytes,equal,digest")
        for (index, (c, family)) in enumerate(list)
            vs = variants(T, family, c, mkl, mode in ("confirm", "verify", "forms"))
            outputs = map(vs) do b    # compile, warm and keep the output of one call
                o = operands(b, c, index)
                call!(b, c, restore!(c, o))
                copy(o.y)
            end
            equal = Dict(backend_name(b) => b isa BlockVariant ?
                                            string(Int(isequal(y, outputs[1]))) : ""
                         for (b, y) in zip(vs, outputs))
            rounds = mode == "large" ? 10 : c.n < 256 ? 60 : 20
            for n in callers, pass in 1:2, b in (pass == 1 ? vs : reverse(vs))
                make = () -> operands(b, c, index)
                t = time_rounds(b, c, make, n; rounds)
                kernel, flags, k = describe(c)
                println(io, join((mode, process, T, family, kernel, flags, c.m, c.n, k,
                                  backend_name(b), n, pass, @sprintf("%.6e", t.slowest_min),
                                  @sprintf("%.6e", t.seconds_min), t.batch, t.allocated,
                                  bytes(b, make()), equal[backend_name(b)],
                                  digest(t.results[1])), ','))
                flush(io)
            end
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && fit_main(ARGS)
