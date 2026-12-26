# The solves that the rules of `trsm!` with `Fast` decide on x86-64, timed
# with `Fast()`, with `Fast(gemm_profile(T, :avx512))` and with MKL in the
# same process, with one caller and with every Julia thread as a caller.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench trsm_blocks_times.jl OUT.csv LABEL TYPE GROUPS ORDER [FILTER]
#
# TYPE is one BLAS element type. GROUPS is a comma-separated list of
#     right    right solves of orders 448 to 1024, squares and four shapes
#     between  right solves of the orders 576, 640, 704 and 896, squares
#     far      thin left solves and factor solves of the orders 1536 and 2048
#     thin     left solves of orders 448 to 1024 with 8 to 64 right-hand sides
#     square   Float32 left solves of orders 449 to 1024 with 32 to k right-hand sides
#     guard    squares of orders 240, 256 and 448 on both sides, a left square
#              of order 512, and `potrs!` and `getrs!` of a square
#     potrs    `potrs!` of orders 480 to 1024 with 8 to 64 right-hand sides
#     getrs    `getrs!` of the same shapes
#     extra    thin complex left solves of 2 to 7 columns and of the orders
#              640 and 768, and right solves of a `B` of more rows than the
#              order and of 448 rows
#     rows     right solves with `op(A) = A` on both sides of the bound of
#              the rows of `B`, and of a `B` of more rows with `op(A)` conjugated
# and can end in `+candidates`, which adds the variants that state a rule as
# an explicit algorithm, so that a tree without the rule times it:
#     favx-kc128     the `trsm` of the profile with `kc = 128` in the right packed solve
#     favx-kc256     the `trsm` of the profile as an explicit algorithm, which
#                    runs its `kc = 256` in a tree with the rules
#     favx-kc64      the same with `kc = 64` in the left packed solve
#     packed-kc64    the packed algorithm of the profile with `kc = 64`
#     blocks, blocks-avx512    the blocks of `TRSM_FAST_BLOCK` rows for every
#                    left solve, with the default tiles and with those of the profile
# ORDER is `forward` or `reverse`, the order of the variants within a cell;
# two processes of opposite order time each variant on both sides of the
# others. FILTER is a regular expression on "kernel case".
#
# A time is that of `time_rounds`: the least over the rounds of the slowest
# caller, over 20 rounds for a `B` of at least 2^18 elements and 40 below.
# The column `digest` is a hash of the output of one call, which a rule that
# keeps the bits leaves equal, `workspace` the bytes of the workspace query,
# and `error` the relative distance of the output from that of the first
# variant.
include(joinpath(@__DIR__, "..", "..", "matrix_callers.jl"))
using LinearAlgebra, Printf

struct Solve{A} <: Backend
    name::String
    alg::A
end
struct Blocks{S,G} <: Backend
    name::String
    trsm::S
    gemm::G
end
variant_name(b::Union{Solve,Blocks}) = b.name
variant_name(::MKLBackend) = "mkl"

function call!(b::Solve, c::Case{TrsmKernel}, o)
    k = c.kernel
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

# One factorization per case: every caller takes copies.
const INPUTS = Dict{Int,Any}()
const INPUT_LOCK = ReentrantLock()
function inputs(c::Case, index)
    o = lock(INPUT_LOCK) do
        get!(() -> make_operands(c, input_rng(1, index)), INPUTS, index)
    end
    return map(copy, o)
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
workspace(::MKLBackend, c::Case) = 0
operands(b::MKLBackend, c, index) = backend_operands(b, c, inputs(c, index))
operands(b, c, index) = merge(inputs(c, index), (; ws=Vector{UInt8}(undef, workspace(b, c))))

describe(c::Case{TrsmKernel}) =
    ("trsm", @sprintf("%dx%d %s%s%s%s", c.m, c.n, c.kernel.side, c.kernel.uplo,
                      c.kernel.trans, c.kernel.diag))
describe(c::Case{PotrsKernel}) = ("potrs", @sprintf("%dx%d %s", c.m, c.n, c.kernel.uplo))
describe(c::Case{GetrsKernel}) = ("getrs", @sprintf("%dx%d %s", c.m, c.n, c.kernel.trans))

function output(b, c, index)
    o = operands(b, c, index)
    return copy(call!(b, c, restore!(c, o)))
end
digest(X) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(X));
                         init=0xcbf29ce484222325); base=16)
distance(X, Y) = Float64(norm(X - Y) / max(norm(Y), floatmin(Float64)))

# The flags as "side uplo trans diag"; 'C' stands for the transpose of a real type.
function solve(::Type{T}, flags::String, m, n=m) where {T}
    trans = flags[3] == 'C' && T <: Real ? 'T' : flags[3]
    return Case(TrsmKernel(flags[1], flags[2], trans, flags[4]), T, m, n; alpha=0.7)
end

const ORDERS = (448, 480, 500, 512, 768, 960, 1000, 1024)
const COUNTS = (8, 12, 16, 24, 31, 32, 64)

# The cases of a group with the names of the candidate variants of each.
function group_cases(group::String, ::Type{T}) where {T}
    list = Tuple{Case,Vector{String}}[]
    add(c, names...) = push!(list, (c, collect(String, names)))
    tc = T <: Complex ? 'C' : 'T'
    if group == "right" || group == "between"
        for n in (group == "right" ? ORDERS : (576, 640, 704, 896))
            for flags in ("RLNN", "RUNN")
                add(solve(T, flags, n), "favx-kc128")
            end
            for flags in (T <: Complex ? ("RLTN", "RUCU") : ("RLCN",))
                add(solve(T, flags, n), (T <: Complex ? ("favx-kc128",) : ())...)
            end
        end
        for (m, n) in (group == "right" ? ((480, 512), (512, 480), (64, 512), (128, 1000)) : ())
            add(solve(T, "RLCN", m, n), "favx-kc128")
            add(solve(T, "RLNN", m, n), "favx-kc128")
        end
    elseif group == "thin"
        if T <: Complex
            for m in ORDERS, n in COUNTS
                m == 768 && continue
                add(solve(T, "LLNN", m, n), "favx-kc64", "packed-kc64")
                add(solve(T, "LUNN", m, n), "favx-kc64", "packed-kc64")
            end
            for m in (480, 512, 1000), n in (16, 31)
                add(solve(T, "LLCN", m, n), "favx-kc64", "packed-kc64")
            end
        elseif T === Float64
            for m in ORDERS, n in COUNTS, flags in ("LLNN", "LLCN", "LUNN", "LUCU")
                add(solve(T, flags, m, n), "blocks", "blocks-avx512")
            end
        else
            for m in (480, 512, 1000), n in (16, 32, 64)
                add(solve(T, "LLNN", m, n), "blocks", "blocks-avx512")
            end
        end
    elseif group == "far"
        for m in (1536, 2048)
            if T <: Complex
                for n in (8, 16, 31), flags in ("LLNN", "LUNN")
                    add(solve(T, flags, m, n), "favx-kc64")
                end
                add(Case(PotrsKernel('L'), T, m, 16), "favx-kc64")
                add(Case(GetrsKernel('N'), T, m, 16), "favx-kc64")
            elseif T === Float64
                for n in (24, 31), flags in ("LLNN", "LLCN", "LUCU")
                    add(solve(T, flags, m, n), "blocks", "blocks-avx512")
                end
            end
        end
    elseif group == "square"
        for m in (449, 464, 480, 500, 512, 576, 640, 704, 768, 896, 960, 1000, 1024)
            for flags in ("LLNN", "LLCN", "LUNN", "LUCU")
                add(solve(T, flags, m), "blocks", "blocks-avx512")
            end
            for n in (m < 512 ? (32, m ÷ 4, m ÷ 2) : (m ÷ 2,)), flags in ("LLNN", "LUCU")
                add(solve(T, flags, m, n), "blocks", "blocks-avx512")
            end
            m in (512, 1024) && add(solve(T, "LLNN", m, m ÷ 4))
        end
    elseif group == "guard"
        for m in (240, 256, 448), flags in ("LLNN", "LLCN", "RLNN", "RLCN")
            (m == 448 && flags[1] == 'R') || add(solve(T, flags, m))
        end
        add(solve(T, "LLNN", 512))
        add(Case(PotrsKernel('L'), T, 256, 256))
        add(Case(GetrsKernel('N'), T, 256, 256))
    elseif group == "potrs" || group == "getrs"
        for m in (480, 512, 1000, 1024), n in (8, 16, 31, 64)
            names = T <: Complex && n < 32 ? ("favx-kc64",) : ()
            if group == "potrs"
                add(Case(PotrsKernel('L'), T, m, n), names...)
                (m, n) == (512, 16) && add(Case(PotrsKernel('U'), T, m, n), names...)
            else
                add(Case(GetrsKernel('N'), T, m, n), names...)
                (m, n) == (512, 16) && add(Case(GetrsKernel(tc), T, m, n), names...)
            end
        end
    elseif group == "extra"
        if T <: Complex
            for (m, n) in ((1024, 4), (1536, 2), (1536, 4), (768, 7), (768, 16), (640, 31)),
                flags in ("LLNN", "LUNN")

                add(solve(T, flags, m, n), "favx-kc64")
            end
            for (m, n) in ((2048, 512), (1500, 640), (448, 896)), flags in ("RLTN", "RUCU")
                add(solve(T, flags, m, n), "favx-kc128")
            end
            add(solve(T, "RLNN", 1500, 640), "favx-kc128")
            add(solve(T, "RUNN", 2048, 512), "favx-kc128")
        else
            for (m, n) in ((2048, 512), (1500, 640), (448, 576)), flags in ("RLNN", "RUNN")
                add(solve(T, flags, m, n), "favx-kc128")
            end
        end
    elseif group == "rows"
        shapes = T <: Complex ? ((448, 448), (512, 512), (640, 640), (480, 512), (512, 480)) :
                 ((512, 512), (640, 640), (576, 640), (640, 576))
        for (m, n) in (shapes..., (1500, 640)), flags in ("RLNN", "RUNN")
            add(solve(T, flags, m, n), "favx-kc128", "favx-kc256")
        end
        T <: Complex && add(solve(T, "RLCN", 1500, 640), "favx-kc128", "favx-kc256")
    else
        error("unknown group $group")
    end
    return list
end

# The `trsm` of the profile with `kc` in the packed algorithm of one side.
function with_kc(s, left::Bool, kc::Int)
    l, r = IB.trsm_side_algorithm(s, Val(true)), IB.trsm_side_algorithm(s, Val(false))
    f(a) = IB.with_fields(a; packed=IB.reblocked(a.packed, a.packed.mc, kc, a.packed.nc))
    return left ? IB.Sided(f(l), r) : IB.Sided(l, f(r))
end

function candidate(name::String, ::Type{T}) where {T}
    p = IB.gemm_profile(T, :avx512)
    name == "favx-kc128" && return Solve(name, with_kc(p.trsm, false, 128))
    name == "favx-kc256" && return Solve(name, p.trsm)
    name == "favx-kc64" && return Solve(name, with_kc(p.trsm, true, 64))
    name == "packed-kc64" &&
        return Solve(name, IB.reblocked(p.packed, p.packed.mc, 64, p.packed.nc))
    name == "blocks" && return Blocks(name, IB.default_trsm(T), IB.default_gemm(T))
    name == "blocks-avx512" && return Blocks(name, p.trsm, p.bysize)
    error("unknown variant $name")
end
candidate_applies(b::Blocks, c::Case) = c.kernel isa TrsmKernel && c.kernel.side == 'L'
candidate_applies(b::Solve, c::Case) = !(b.alg isa IB.Packed) || c.kernel isa TrsmKernel

function times_main(args)
    out, label, type, groups, order = args[1:5]
    filter = length(args) >= 6 && !isempty(args[6]) ? Regex(args[6]) : r""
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
        println(io, "label,group,type,kernel,case,variant,callers,batch,slowest_min_us,",
                "slowest_median_us,fastest_us,workspace,digest,error")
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
                t.allocated && error("$(variant_name(b)) allocates in $(describe(c))")
                @printf(io, "%s,%s,%s,%s,%s,%s,%d,%d,%.4f,%.4f,%.4f,%d,%s,%.3g\n", label, group,
                        type, describe(c)..., variant_name(b), callers, t.batch,
                        1e6 * t.slowest_min, 1e6 * t.slowest_median, 1e6 * t.seconds_min,
                        workspace(b, c), checks[i]...)
                flush(io)
            end
            empty!(INPUTS)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && times_main(ARGS)
