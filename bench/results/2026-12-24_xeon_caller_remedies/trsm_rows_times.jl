# The left solves of `trsm!` that run on the rows of `B` (`TRSM_LEFT_ROWS`,
# `TRSM_PROFILE_ROWS`, `TRSM_FAST_ROWS`) and the Float32 left solves that take the blocks of
# `TRSM_FAST_SINGLE`, timed with `Fast()`, with
# `Fast(gemm_profile(T, :avx512))` and with MKL in the same process, with one
# caller and with every Julia thread as a caller.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench trsm_rows_times.jl OUT.csv LABEL TYPE GROUPS ORDER [PLACEMENT [FILTER]]
#
# TYPE is one BLAS element type. GROUPS is a comma-separated list of
#     rows     left solves of orders 9 to 448 with 32 right-hand sides and
#              more, the grid of Float32 and of the complex types, and
#              `potrs!` of orders 128 and 256
#     wide     the grid of Float64: orders 64 to 320 with 32 to 512
#              right-hand sides, and `potrs!` of orders 128 and 256
#     low      orders 8 to 48 with 32, 64 and 512 right-hand sides
#     blocks   Float32 left solves of orders 449 to 1024 with 32 to k
#              right-hand sides
#     columns  Float32 left solves of orders 704 to 896 with 32 to 3k/8
#              right-hand sides
#     guard    solves that no rule of the row form reaches: fewer than 32
#              right-hand sides, right solves, a left square of order 512,
#              and `getrs!` of a square
#     va       Float32 left solves of orders 640 to 1280 with 16 to 96
#              right-hand sides, with the blocks of `Fast` and without
#     vc       Float64 left solves at the ends of the orders of
#              `TRSM_PROFILE_ROWS` and next to them, and `potrs!`
#     vx       complex left solves at the ends of the orders of
#              `TRSM_FAST_ROWS` and next to them, and `potrs!`
# and can end in `+candidates`, which adds the variants that state a rule by
# calls of the internal kernels, so that a tree without the rule times it:
#     rows-avx512    the row form with the packed tile of the `:avx512`
#                    profile, the products of a complex type in the order of
#                    the reference left solve
#     rows-default   the row form with the right tile of the default algorithm
#     rows-whole     as rows-avx512 with chunks of whole tiles of right-hand
#                    sides; the other two take chunks of whole vectors
#     avx-plain, default-plain    the `trsm` of the profile and the default
#                    one as explicit algorithms, which take no blocks
#     avx-bare       the `trsm` of the profile without a workspace
#     blocks, blocks-avx512    the blocks of `TRSM_FAST_BLOCK` rows, with the
#                    default tiles and with those of the profile
# ORDER is `forward` or `reverse`, the order of the variants within a cell.
# PLACEMENT is 0, 1 or 2. The entries of OFFSETS give the byte offsets of
# each caller's A and each timed copy of B from their storage. Zero leaves
# both where the allocator puts them. FILTER matches "kernel case".
# input_index is the index passed to input_rng before filtering.
#
# A time is that of `time_rounds`: the least over the rounds of the slowest
# caller, over 20 rounds for a `B` of at least 2^18 elements and 40 below.
# The column `digest` is a hash of the output of one call, which is equal
# for variants of equal bits, `workspace` the bytes of the workspace query,
# `error` the relative distance of the output from that of the first
# variant, and `allocated` whether a timed call allocated.
include(joinpath(@__DIR__, "..", "..", "matrix_callers.jl"))
using LinearAlgebra, Printf

struct Solve{A} <: Backend
    name::String
    alg::A
    workspace::Bool
end
Solve(name, alg) = Solve(name, alg, true)
struct Blocks{S,G} <: Backend
    name::String
    trsm::S
    gemm::G
end
# The row form with the tile of `tile`; `SWAP` is the factor order of the
# complex products. With `whole` a chunk holds whole tiles of right-hand
# sides, and otherwise whole vectors of them.
struct Rows{A,SWAP} <: Backend
    name::String
    tile::A
    whole::Bool
end
Rows(name, tile, whole=false) = Rows{typeof(tile),true}(name, tile, whole)
variant_name(b::Union{Solve,Blocks,Rows}) = b.name
variant_name(::MKLBackend) = "mkl"

# The row form of a left solve with a chosen right tile, as
# `trsm_left_rows!` of src/level3/trsm/unpacked.jl runs it: the transpose of
# a chunk of columns of `B` in a buffer on the stack, the right tile on it,
# and the copy back. `S` is the factor order of the complex products
# (`TileProduct`): with `true` the element of `op(A)` is the first factor,
# as in the reference left solve. `op(A) = A'` runs with the conjugate of
# `A` as the broadcast operand.
@noinline function rows_buffer!(::Val{N}, ::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, ::Val{S},
                                flags::IB.TrsmFlags, fa::IB.OpFlag, α::Number, pa::Ptr{T},
                                lda::Int, pb::Ptr{T}, ldb::Int, m::Int, n::Int,
                                chunk::Int) where {N,W,R,NR,KU,S,T}
    buffer = Ref{NTuple{N + 8,UInt64}}()
    GC.@preserve buffer begin
        p = Ptr{UInt8}(pointer_from_objref(buffer))
        pt = Ptr{T}(p + IB.aligned_offset(UInt(p), 64))
        ft = fa isa IB.NoTrans ? IB.Trans() : IB.NoTrans()
        form = IB.tile_product(T, IB.NoTrans(), fa isa IB.ConjTrans ? fa : IB.NoTrans(), Val(S))
        αt = IB.tile_scalar(T, α)
        rows = IB.ColumnAddress{T}(pt, 1, chunk)
        j = 0
        while j < n
            nc = min(chunk, n - j)
            columns = IB.ColumnAddress{T}(pb + j * ldb * sizeof(T), 1, ldb)
            IB.copy_transposed!(Val(false), rows, columns, nc, m)
            IB.trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward, form, flags.unit,
                           ft, αt, pa, lda, pt, chunk, nc, m)
            IB.copy_transposed!(Val(false), columns, rows, m, nc)
            j += nc
        end
    end
    return nothing
end

# The chunk of right-hand sides: all of `B` in the first buffer of
# `TRSM_LEFT_ROW_BYTES`, else a multiple of `step` in the second where it
# holds `least` right-hand sides, else in the third.
@inline function rows_solve!(tile::Tuple{Val,Val,Val,Val}, swap::Val, least::Int, step::Int,
                             flags::IB.TrsmFlags, fa::IB.OpFlag, α::Number, pa::Ptr{T},
                             lda::Int, pb::Ptr{T}, ldb::Int, m::Int, n::Int) where {T}
    bytes = IB.TRSM_LEFT_ROW_BYTES
    if m * n * sizeof(T) <= bytes[1]
        rows_buffer!(Val(bytes[1] >> 3), tile..., swap, flags, fa, α, pa, lda, pb, ldb, m, n, n)
    else
        chunk = (bytes[2] ÷ (m * sizeof(T))) ÷ step * step
        if chunk >= least
            rows_buffer!(Val(bytes[2] >> 3), tile..., swap, flags, fa, α, pa, lda, pb, ldb, m,
                         n, chunk)
        else
            chunk = (bytes[3] ÷ (m * sizeof(T))) ÷ step * step
            rows_buffer!(Val(bytes[3] >> 3), tile..., swap, flags, fa, α, pa, lda, pb, ldb, m,
                         n, chunk)
        end
    end
    return nothing
end

tile_values(::Union{IB.Unpacked{W,R,NR,KU},IB.Packed{W,R,NR,KU}}) where {W,R,NR,KU} =
    (Val(W), Val(R), Val(NR), Val(KU))
tile_rows(::Union{IB.Unpacked{W,R,NR,KU},IB.Packed{W,R,NR,KU}}) where {W,R,NR,KU} = R * W

@inline function rows_call!(b::Rows{A,SWAP}, upper::Bool, fa::IB.OpFlag, unit::Bool, α,
                            X::Matrix{T}, B::Matrix{T}) where {A,SWAP,T}
    flags = IB.TrsmFlags(Val(true), IB.op_lower(upper, fa), unit)
    m, n = size(B)
    lanes = IB.DEFAULT_VECTOR_BYTES ÷ sizeof(T)
    least = max(2lanes, tile_rows(b.tile))
    step = b.whole ? tile_rows(b.tile) : lanes
    GC.@preserve X B rows_solve!(tile_values(b.tile), Val(SWAP), least, step, flags, fa,
                                 IB.convert_scalar(:trsm!, :α, T, α), pointer(X),
                                 stride(X, 2), pointer(B), stride(B, 2), m, n)
    return B
end
function rows_flag!(b::Rows, upper::Bool, trans::Char, unit::Bool, α, X::Matrix{T},
                    B::Matrix{T}) where {T}
    trans == 'N' && return rows_call!(b, upper, IB.NoTrans(), unit, α, X, B)
    (trans == 'T' || T <: Real) && return rows_call!(b, upper, IB.Trans(), unit, α, X, B)
    return rows_call!(b, upper, IB.ConjTrans(), unit, α, X, B)
end

function call!(b::Solve, c::Case{TrsmKernel}, o)
    k = c.kernel
    b.workspace ||
        return IB.trsm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, b.alg)
    return IB.trsm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, o.ws, b.alg)
end
call!(b::Solve, c::Case{PotrsKernel}, o) = IB.potrs!(c.kernel.uplo, o.A, o.B, o.ws, b.alg)
call!(b::Solve, c::Case{GetrsKernel}, o) =
    IB.getrs!(c.kernel.trans, o.A, o.ipiv, o.B, o.ws, b.alg)
function call!(b::Blocks, c::Case{TrsmKernel,T}, o) where {T<:Number}
    k = c.kernel
    IB.trsm_blocks!(k.uplo == 'U', IB.op_flag(k.trans, T), k.diag == 'U', c.alpha, o.A, o.B,
                    o.ws, b.trsm, b.gemm, c.m)
    return o.B
end
function call!(b::Rows, c::Case{TrsmKernel}, o)
    k = c.kernel
    return rows_flag!(b, k.uplo == 'U', k.trans, k.diag == 'U', c.alpha, o.A, o.B)
end
# The two solves of `potrs!` in the row form.
function call!(b::Rows, c::Case{PotrsKernel}, o)
    upper = c.kernel.uplo == 'U'
    rows_flag!(b, upper, upper ? 'C' : 'N', false, 1.0, o.A, o.B)
    return rows_flag!(b, upper, upper ? 'N' : 'C', false, 1.0, o.A, o.B)
end

# One set of inputs per case: every caller takes copies, which lie
# `PLACEMENT[]` steps from where the allocator puts them.
const INPUTS = Dict{Int,Any}()
const INPUT_LOCK = ReentrantLock()
const PLACEMENT = Ref(0)
const OFFSETS = ((0, 0), (2112, 1088), (704, 3136))
function placed(X::Matrix{T}, bytes::Int) where {T}
    bytes == 0 && return (copy(X), nothing)
    store = Vector{T}(undef, length(X) + cld(bytes, sizeof(T)))
    Y = unsafe_wrap(Array, Ptr{T}(pointer(store)) + bytes, size(X))
    copyto!(Y, X)
    return (Y, store)
end
function inputs(c::Case, index)
    o = lock(INPUT_LOCK) do
        get!(() -> make_operands(c, input_rng(1, index)), INPUTS, index)
    end
    a, b = OFFSETS[PLACEMENT[] + 1]
    A, keep_a = placed(o.A, a)
    B, keep_b = placed(o.B, b)
    return merge(map(copy, o), (; A, B, keep=(keep_a, keep_b)))
end
# time_rounds copies the output even for a batch of one. Each copy needs
# its own backing store for B and must keep the shared store for A alive.
function with_output_copy(::Case{<:Union{TrsmKernel,PotrsKernel,GetrsKernel}}, o)
    B, keep_b = placed(o.B, last(OFFSETS[PLACEMENT[] + 1]))
    return merge(o, (; B, keep=(first(o.keep), keep_b)))
end
function workspace(b::Solve, c::Case{K,T}) where {K,T}
    k = c.kernel
    k isa TrsmKernel && return IB.trsm_workspace_size(T, k.side, c.m, c.n, b.alg)
    k isa PotrsKernel && return IB.potrs_workspace_size(T, c.m, c.n, b.alg)
    return IB.getrs_workspace_size(T, c.m, c.n, b.alg)
end
function workspace(b::Blocks, c::Case{TrsmKernel,T}) where {T}
    nb = IB.TRSM_FAST_BLOCK
    return max(IB.trsm_workspace_size(T, 'L', c.m, c.n, b.trsm),
               IB.trsm_workspace_size(T, 'L', nb, c.n, b.trsm),
               IB.gemm_workspace_size(T, max(c.m - nb, 0), c.n, nb, b.gemm))
end
workspace(::Union{MKLBackend,Rows}, c::Case) = 0
operands(b::MKLBackend, c, index) = backend_operands(b, c, inputs(c, index))
operands(b, c, index) = merge(inputs(c, index), (; ws=Vector{UInt8}(undef, workspace(b, c))))

describe(c::Case{TrsmKernel}) =
    ("trsm", @sprintf("%dx%d %s%s%s%s", c.m, c.n, c.kernel.side, c.kernel.uplo,
                      c.kernel.trans, c.kernel.diag))
describe(c::Case{PotrsKernel}) = ("potrs", @sprintf("%dx%d %s", c.m, c.n, c.kernel.uplo))
describe(c::Case{GetrsKernel}) = ("getrs", @sprintf("%dx%d %s", c.m, c.n, c.kernel.trans))

function output(b, c, index)
    o = operands(b, c, index)
    return GC.@preserve o copy(call!(b, c, restore!(c, o)))
end
digest(X) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(X));
                         init=0xcbf29ce484222325); base=16)
distance(X, Y) = Float64(norm(X - Y) / max(norm(Y), floatmin(Float64)))

# The flags as "side uplo trans diag"; 'C' stands for the transpose of a real type.
function solve(::Type{T}, flags::String, m, n=m) where {T}
    trans = flags[3] == 'C' && T <: Real ? 'T' : flags[3]
    return Case(TrsmKernel(flags[1], flags[2], trans, flags[4]), T, m, n; alpha=0.7)
end

const ROW_ORDERS = (64, 96, 120, 128, 192, 240, 256, 320, 448)

# The cases of a group with the names of the candidate variants of each.
function group_cases(group::String, ::Type{T}) where {T}
    list = Tuple{Case,Vector{String}}[]
    add(c, names...) = push!(list, (c, collect(String, names)))
    rows = ("rows-avx512", "rows-default", "rows-whole")
    if group == "rows"
        if T <: Real
            for m in ROW_ORDERS, flags in ("LLNN", "LLTN", "LUNN", "LUTU")
                add(solve(T, flags, m), rows...)
            end
            for (m, n) in ((16, 512), (64, 2048), (128, 32), (448, 32), (9, 32), (9, 48),
                           (9, 64), (16, 32), (16, 48), (16, 64), (32, 32), (32, 48), (32, 64),
                           (48, 32), (48, 48), (48, 64)), flags in ("LLNN", "LUTU")
                add(solve(T, flags, m, n), rows...)
            end
        else
            for m in ROW_ORDERS, n in (32, m, 512),
                flags in ("LLNN", "LLTN", "LLCN", "LUNN", "LUCU")

                add(solve(T, flags, m, n), rows...)
            end
            for (m, n) in ((16, 512), (32, 32), (32, 64), (48, 48), (512, 512), (512, 64)),
                flags in ("LLNN", "LLTN", "LUCU")

                add(solve(T, flags, m, n), rows...)
            end
        end
        for m in (128, 256), uplo in ('L', 'U')
            add(Case(PotrsKernel(uplo), T, m, m), rows...)
        end
    elseif group == "low"
        fl = T <: Real ? ("LLNN", "LLTN", "LUTU") : ("LLNN", "LLTN", "LUCU")
        for (m, n) in ((8, 32), (8, 512), (16, 32), (16, 64), (24, 32), (24, 64), (24, 512),
                       (32, 512), (48, 32), (48, 512)), flags in fl
            add(solve(T, flags, m, n), rows...)
        end
    elseif group == "wide"
        for m in (64, 80, 96, 120, 128, 160, 192, 240, 256, 320)
            for n in unique((32, m ÷ 2, m, 2m, 512)), flags in ("LLNN", "LLTN")
                add(solve(T, flags, m, n), rows..., "avx-bare")
            end
            for flags in ("LUNN", "LUTU")
                add(solve(T, flags, m), rows..., "avx-bare")
            end
        end
        for flags in ("LLNN", "LLTN")
            add(solve(T, flags, 16, 512), rows..., "avx-bare")
        end
        for m in (128, 256), uplo in ('L', 'U')
            add(Case(PotrsKernel(uplo), T, m, m), rows...)
        end
    elseif group == "columns"
        # The columns of `B` between 32 and half the order at the upper
        # orders of `TRSM_FAST_SINGLE`.
        names = ("avx-plain", "default-plain")
        for m in (704, 768, 832, 896),
            n in unique((32, 48, 64, 96, 128, 192, m ÷ 4, 3m ÷ 8)),
            flags in ("LLNN", "LUNN", "LLTN")

            add(solve(T, flags, m, n), names...)
        end
    elseif group == "va"
        # The blocks of `Fast` against the solve without blocks at the upper
        # orders of the blocks of Float32, with 16 to 96 columns.
        names = ("avx-plain", "default-plain", "blocks", "blocks-avx512")
        for m in (640, 704, 768, 832, 896), n in (16, 24, 32, 48, 64, 96)
            for flags in ("LLNN", "LLTN")
                add(solve(T, flags, m, n), names...)
            end
            n in (32, 48, 64) || continue
            for flags in ("LUNN", "LUTU")
                add(solve(T, flags, m, n), names...)
            end
        end
        for m in (960, 1024, 1280), n in (32, 48, 64, 96)
            add(solve(T, "LLNN", m, n), names...)
        end
    elseif group == "vc"
        # The Float64 shapes at the ends of `TRSM_PROFILE_ROWS` and next to
        # them.
        for m in (96, 120, 128, 160, 192), n in (32, m), flags in ("LLNN", "LUNN")
            add(solve(T, flags, m, n), rows...)
        end
        for m in (96, 192, 240, 320), n in (32, m, 512), flags in ("LLTN",)
            add(solve(T, flags, m, n), rows...)
        end
        for m in (96, 320)
            add(solve(T, "LUTU", m, m), rows...)
        end
        for (m, n, flags) in ((80, 80, "LLTN"), (384, 384, "LLTN"), (128, 256, "LLNN"),
                              (96, 31, "LLTN"), (16, 512, "LLTN"), (128, 128, "RLNN"))
            add(solve(T, flags, m, n), rows...)
        end
        for m in (128, 256), uplo in ('L', 'U')
            add(Case(PotrsKernel(uplo), T, m, m), rows...)
        end
    elseif group == "vx"
        # The ends of the orders of `TRSM_FAST_ROWS`, one inner order and the
        # neighbours outside.
        orders = T === ComplexF32 ? (8, 16, 128, 240, 320, 448, 512) :
                 (32, 48, 64, 96, 128, 192, 240, 320, 448, 512)
        for m in orders, n in (32, 512), flags in ("LLNN", "LLTN", "LLCN")
            add(solve(T, flags, m, n), rows...)
        end
        for m in (128, 320), flags in ("LUNN", "LUCU")
            add(solve(T, flags, m, m), rows...)
        end
        for (m, n) in ((128, 31), (128, 24)), flags in ("LLNN", "LLCN")
            add(solve(T, flags, m, n), rows...)
        end
        for m in (128, 256), uplo in ('L', 'U')
            add(Case(PotrsKernel(uplo), T, m, m), rows...)
        end
    elseif group == "blocks"
        names = ("avx-plain", "default-plain", "blocks", "blocks-avx512")
        for m in (449, 464, 480, 500, 512, 576, 640, 704, 768, 896, 960, 1000, 1024)
            for flags in ("LLNN", "LLTN", "LUNN", "LUTU")
                add(solve(T, flags, m), names...)
            end
            for n in (32, m ÷ 2), flags in ("LLNN", "LUTU")
                add(solve(T, flags, m, n), names...)
            end
        end
    elseif group == "guard"
        tc = T <: Complex ? 'C' : 'T'
        for (m, n) in ((128, 16), (256, 31), (64, 24)), flags in ("LLNN", "LL$(tc)N")
            add(solve(T, flags, m, n))
        end
        for m in (128, 256), flags in ("RLNN", "RL$(tc)N")
            add(solve(T, flags, m))
        end
        add(solve(T, "LLNN", 512))
        add(solve(T, "LLNN", 512, 16))
        add(Case(GetrsKernel('N'), T, 256, 256))
    else
        error("unknown group $group")
    end
    return list
end

function candidate(name::String, ::Type{T}) where {T}
    p = IB.gemm_profile(T, :avx512)
    name == "rows-avx512" && return Rows(name, p.packed)
    name == "rows-whole" && return Rows(name, p.packed, true)
    name == "rows-default" &&
        return Rows(name, IB.trsm_side_algorithm(IB.default_trsm(T), Val(false)).unpacked)
    name == "avx-plain" && return Solve(name, p.trsm)
    name == "default-plain" && return Solve(name, IB.default_trsm(T))
    name == "avx-bare" && return Solve(name, p.trsm, false)
    name == "blocks" && return Blocks(name, IB.default_trsm(T), IB.default_gemm(T))
    name == "blocks-avx512" && return Blocks(name, p.trsm, p.bysize)
    error("unknown variant $name")
end
candidate_applies(b::Blocks, c::Case) = c.kernel isa TrsmKernel && c.kernel.side == 'L'
candidate_applies(b::Rows, c::Case) =
    c.kernel isa PotrsKernel || (c.kernel isa TrsmKernel && c.kernel.side == 'L')
candidate_applies(b::Solve, c::Case) = b.workspace || c.kernel isa TrsmKernel

function times_main(args)
    out, label, type, groups, order = args[1:5]
    PLACEMENT[] = length(args) >= 6 ? parse(Int, args[6]) : 0
    filter = length(args) >= 7 && !isempty(args[7]) ? Regex(args[7]) : r""
    T = Dict("Float64" => Float64, "Float32" => Float32, "ComplexF64" => ComplexF64,
             "ComplexF32" => ComplexF32)[type]
    candidates = endswith(groups, "+candidates")
    groups = split(replace(groups, "+candidates" => ""), ',')
    order in ("forward", "reverse") || error("ORDER is forward or reverse")
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    base = Backend[Solve("fast", IB.Fast()), Solve("favx", IB.Fast(IB.gemm_profile(T, :avx512))),
                   mkl]
    threads = Threads.nthreads()
    open(out, "w") do io
        println(io, "label,group,type,kernel,case,variant,callers,placement,batch,",
                "slowest_min_us,slowest_median_us,fastest_us,workspace,digest,error,allocated,input_index")
        index = 0
        for group in groups, (c, names) in group_cases(String(group), T)
            index += 1
            occursin(filter, join(describe(c), ' ')) || continue
            vs = copy(base)
            if candidates
                for name in names
                    b = candidate(name, T)
                    candidate_applies(b, c) && push!(vs, b)
                end
            end
            first_output = output(vs[1], c, index)
            checks = map(vs) do b                # compilation, bits and values
                X = output(b, c, index)
                (digest(X), distance(X, first_output))
            end
            for callers in unique((1, threads)), i in (order == "forward" ? eachindex(vs) :
                                                       reverse(eachindex(vs)))
                b = vs[i]
                rounds = c.m * c.n >= 2^18 ? 20 : 40
                t = time_rounds(b, c, () -> operands(b, c, index), callers; rounds)
                @printf(io, "%s,%s,%s,%s,%s,%s,%d,%d,%d,%.4f,%.4f,%.4f,%d,%s,%.3g,%s,%d\n", label,
                        group, type, describe(c)..., variant_name(b), callers, PLACEMENT[],
                        t.batch, 1e6 * t.slowest_min, 1e6 * t.slowest_median,
                        1e6 * t.seconds_min, workspace(b, c), checks[i]..., t.allocated, index)
                flush(io)
            end
            empty!(INPUTS)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && times_main(ARGS)
