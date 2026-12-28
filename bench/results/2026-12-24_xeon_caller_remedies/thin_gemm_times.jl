# Thin and small `gemm!` routes under the `:avx512` profile: the times of the
# routes of `BySize` for products with a transposed `A` (packed, unpacked on
# the rows of `A`, copy of `op(A)`), of a schedule of 8 columns for outputs
# of few rows, and of the selections of a source tree, with one caller and
# with every Julia thread as a caller.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench thin_gemm_times.jl MODE OUT.csv LABEL TYPE [ROUNDS [FILTER]]
#
# MODE `rows` times, for `op(A)` transposed and `op(B) = B`, `Fast` with the
# profile of `:avx512` (`table`), with the threshold `a_rows` that packs no
# product (`unpacked`) and with the threshold `a_copy` that every product
# reaches (`copy`: the copy of `op(A)` where its other conditions hold), and
# for Float32 the first two with blocks of 4 steps of the rows of `A`
# (`KB=4`), as a measured profile of this host holds them.
# MODE `copy` times `table`, `copy` and `unpacked` on squares and rectangles.
# MODE `columns` times, for `op(A) = A` and `op(B) = B` of a real type, the
# unpacked algorithm of the profile (`profile`) and the schedule `eight`:
# the unpacked tile of 3 vectors by 8 columns on the leading groups of 8
# columns while the columns left are at least 8 and not a multiple of 6, in
# one call, and the tile of the profile on the others in a second call.
# MODE `check` times the selections of the source tree: the `BySize` of the
# profile with a workspace (`profile`), `Fast` with the profile
# (`fast-profile`), with the measured profile of the process (`tuned`),
# `Fast()` (`fast`), and MKL, on the shapes of the three rules and on guard
# shapes. MODE `eight` times these selections on outputs of 8 columns with
# `op(A) = A` and `op(B) = B` of a real type.
# Every mode times MKL at one thread. TYPE is an element type or `all`.
# FILTER is a regular expression that keeps the cases whose class, type,
# kernel and shape contain a match, as in `rows Float32 gemm! 4096x8x8 TN`.
#
# A case has `alpha = 1` and `beta = 0.5`. A time is that of `time_rounds`:
# the least over the rounds of the slowest caller, and the least of any
# caller. Each cell is timed in two passes of opposite variant order; with
# one caller each pass times `ONE_CALLER_REPEATS` sets of operands, allocated
# after a block of another size, so that the operands of the repeats lie at
# other addresses. The column `route` is the driver that the `BySize` of the
# variant selects for the shape with a workspace; `digest` is a hash of the
# output of one call. The modes `rows`, `copy` and `columns` compare the
# output of every variant of the package with that of the first (`isequal`).
const BENCH = joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "matrix_callers.jl"))
using Printf

const ONE_CALLER_REPEATS = 2
const TYPES = (Float32, Float64, ComplexF32, ComplexF64)
const NEVER = IB.PackThreshold(typemax(Int), 0, 0, 0)
const ALWAYS = IB.PackThreshold(0, 0, 0, 0)

table(::Type{T}) where {T} = IB.gemm_profile(T, :avx512)
# The profile with other fields of its `BySize`.
edit(p::IB.GemmProfile; fields...) =
    IB.GemmProfile(p.register_file, p.unpacked, p.packed, IB.with_fields(p.bysize; fields...),
                   p.trsm)
# The profile of the table with blocks of `KB` steps of the rows of `A`.
function row_blocks(::Type{T}, KB::Int) where {T}
    unpacked, packed = IB.profile_algorithms(T, first(IB.gemm_tiles(T, :avx512)), KB * sizeof(T))
    return IB.GemmProfile(:avx512, unpacked, packed, IB.trsm_left_unpacked(T, :avx512),
                          IB.gemm_thresholds(T, :avx512), IB.trsm_thresholds(T, :avx512);
                          IB.block_rules(T, :avx512)...)
end
# `Fast` with the profile on every kernel, and the `BySize` of the profile.
fast(::Type{T}, p) where {T} = InnerBLASBackend{:tuned}(NamedTuple{(Symbol(T),)}((p,)))
bysize(::Type{T}, p) where {T} = InnerBLASBackend{:profile}(NamedTuple{(Symbol(T),)}((p,)))

# The schedule of 8 columns: `first` on the leading groups, `rest` on the
# other columns.
struct Columns{A,B} <: Backend
    first::A
    rest::B
end
eight_columns(n::Int, NR::Int=6) = (j = 0; while n - j >= 8 && (n - j) % NR != 0; j += 8; end; j)
function call!(b::Columns, c::Case{GemmKernel}, o)
    n = c.n
    j = eight_columns(n)
    j == n && return IB.gemm!(c.alpha, o.A, o.B, c.beta, o.y, b.first)
    j == 0 && return IB.gemm!(c.alpha, o.A, o.B, c.beta, o.y, b.rest)
    IB.gemm!(c.alpha, o.A, view(o.B, :, 1:j), c.beta, view(o.y, :, 1:j), b.first)
    IB.gemm!(c.alpha, o.A, view(o.B, :, (j + 1):n), c.beta, view(o.y, :, (j + 1):n), b.rest)
    return o.y
end

gemm_case(T, m, n, k, ta, tb='N') = Case(GemmKernel(ta, tb, k), T, m, n; alpha=1.0, beta=0.5)
transposes(::Type{T}) where {T} = T <: Complex ? ('T', 'C') : ('T',)

function rows_cases(::Type{T}) where {T}
    list = Tuple{String,Any}[]
    for m in (128, 1000, 1024, 4096), n in (8, 12, 16, 32, 64, 256), k in (4, 8, 12, 16, 24, 64)
        push!(list, ("rows", gemm_case(T, m, n, k, 'T')))
    end
    for (m, n, k) in ((1024, 1024, 8), (1024, 1024, 16), (4096, 1024, 8), (4096, 4096, 8))
        push!(list, ("rows", gemm_case(T, m, n, k, 'T')))
    end
    if T <: Complex
        for (m, n, k) in ((4096, 8, 8), (4096, 16, 8), (4096, 8, 16), (4096, 16, 16),
                          (1024, 16, 16), (1024, 64, 8), (1024, 1024, 8))
            push!(list, ("rows", gemm_case(T, m, n, k, 'C')))
        end
    end
    return list
end
function copy_cases(::Type{T}) where {T}
    list = Tuple{String,Any}[]
    squares = T <: Complex ? (8, 12, 16, 20, 24, 28, 30, 32, 40, 48, 60, 64, 72, 80, 90, 95) :
              T === Float64 ? (64, 80, 96, 100, 104, 112, 120, 126, 128) :
              (64, 80, 96, 100, 104, 112, 120, 126, 128, 136, 144, 160, 176)
    for s in squares, ta in transposes(T)
        push!(list, ("copy", gemm_case(T, s, s, s, ta)))
    end
    shapes = T <: Complex ?
             ((16, 64, 32), (32, 16, 64), (64, 32, 16), (32, 64, 32), (64, 64, 32), (32, 32, 64),
              (64, 16, 64), (16, 16, 64), (48, 24, 24), (24, 48, 24), (24, 24, 48), (48, 96, 48),
              (1024, 16, 16), (4096, 8, 8)) :
             ((64, 256, 64), (128, 64, 64), (64, 64, 128), (128, 256, 32), (32, 128, 128),
              (256, 256, 32), (128, 128, 64), (64, 128, 256), (96, 48, 96), (96, 192, 96),
              (120, 120, 60), (112, 64, 128))
    for (m, n, k) in shapes
        push!(list, ("copy", gemm_case(T, m, n, k, 'T')))
    end
    return list
end
column_rows(::Type{Float64}) = (4, 8, 12, 16, 24, 32)
column_rows(::Type{Float32}) = (8, 16, 24, 32, 48, 64)
function columns_cases(::Type{T}) where {T}
    T <: Real || return Tuple{String,Any}[]
    return [("columns", gemm_case(T, m, n, k, 'N'))
            for m in column_rows(T) for n in (8, 9, 10, 11, 13, 14, 15, 16, 17, 20, 26, 32)
            for k in (8, 64, 256, 1000, 4096)]
end
# Outputs of 8 columns on the routes of the algorithms of the tree.
function eight_cases(::Type{T}) where {T}
    T <: Real || return Tuple{String,Any}[]
    return [("columns", gemm_case(T, m, 8, k, 'N'))
            for m in column_rows(T) for k in (8, 64, 256, 1000, 4096)]
end
function check_cases(::Type{T}) where {T}
    list = Tuple{String,Any}[]
    if T in (Float32, ComplexF32)
        for n in (8, 12, 16), k in (8, 12, 16, 64), ta in transposes(T)
            push!(list, ("rows", gemm_case(T, 4096, n, k, ta)))
        end
        for (m, n, k) in ((1000, 16, 16), (1024, 16, 16), (256, 256, 8), (1024, 1024, 8),
                          (1024, 1024, 16), (4096, 4096, 8))
            push!(list, ("rows", gemm_case(T, m, n, k, 'T')))
        end
    end
    if T <: Real
        for (m, n, k) in ((8, 8, 256), (8, 8, 1024), (8, 8, 4096), (8, 14, 4096), (8, 20, 4096),
                          (16, 8, 4096), (24, 8, 4096), (16, 16, 1024), (8, 6, 4096),
                          (8, 12, 4096), (32, 8, 1024), (100, 100, 100))
            push!(list, ("columns", gemm_case(T, m, n, k, 'N')))
        end
    end
    orders = T === Float64 ? (96, 100, 112, 120, 126, 128) :
             T === ComplexF32 ? (20, 24, 28, 30, 32, 40, 48, 60, 64, 72, 80, 95) : ()
    for s in orders, ta in transposes(T)
        push!(list, ("copy", gemm_case(T, s, s, s, ta)))
    end
    for s in (64, 128, 512), (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'T'))
        push!(list, ("guard", gemm_case(T, s, s, s, ta, tb)))
    end
    herm = T <: Complex
    for n in (128, 512)
        push!(list, ("guard", Case(SyrkKernel(herm, 'L', 'N', n), T, n, n; alpha=1.0, beta=0.5)),
              ("guard", Case(SyrkKernel(herm, 'U', herm ? 'C' : 'T', n), T, n, n; alpha=1.0,
                             beta=0.5)),
              ("guard", Case(Syr2kKernel(herm, 'L', 'N', n), T, n, n; alpha=1.0, beta=0.5)),
              ("guard", Case(GemmtKernel('L', 'N', 'N', n), T, n, n; alpha=1.0, beta=0.5)))
    end
    push!(list, ("guard", Case(PotrfKernel('L'), T, 1024, 1024)))
    return list
end

shape(c::Case{GemmKernel}) =
    @sprintf("%dx%dx%d %s%s", c.m, c.n, c.kernel.k, c.kernel.transA, c.kernel.transB)
shape(c::Case{<:Union{SyrkKernel,Syr2kKernel}}) =
    @sprintf("%dx%d %s%s", c.n, c.kernel.k, c.kernel.uplo, c.kernel.trans)
shape(c::Case{GemmtKernel}) =
    @sprintf("%dx%d %s%s%s", c.n, c.kernel.k, c.kernel.uplo, c.kernel.transA, c.kernel.transB)
shape(c::Case{PotrfKernel}) = @sprintf("%d %s", c.n, c.kernel.uplo)

flag(x::Char) = x == 'N' ? IB.NoTrans() : x == 'T' ? IB.Trans() : IB.ConjTrans()
# The driver that `alg` selects for the shape with a workspace.
function route(alg, c::Case{GemmKernel,T}) where {T}
    alg isa IB.BySize || return ""
    k = c.kernel
    k.transA != 'N' && k.transB == 'N' && IB.copy_a_bytes(alg, T, c.m, c.n, k.k) > 0 &&
        return "copy"
    return IB.packs(alg, flag(k.transA), flag(k.transB), c.m, c.n, k.k) ? "packed" : "unpacked"
end
route(alg, c) = ""

# The variants of a case: `(name, backend, BySize or nothing)`.
function variants(mode, ::Type{T}, c, mkl) where {T}
    p = table(T)
    list = Any[]
    add(name, q) = push!(list, (name, fast(T, q), q.bysize))
    if mode == "rows" || mode == "copy"
        add("table", p)
        add("unpacked", edit(p; a_rows=NEVER))
        add("copy", edit(p; a_copy=ALWAYS))
        if mode == "rows" && T === Float32
            q = row_blocks(T, 4)
            add("table KB=4", q)
            add("unpacked KB=4", edit(q; a_rows=NEVER))
        end
    elseif mode == "columns"
        W = typeof(p.unpacked).parameters[1]
        KB = typeof(p.unpacked).parameters[5]
        push!(list, ("profile", FocusVariant("profile", p.unpacked, false), nothing),
              ("eight", Columns(IB.Unpacked{W,3,8,1,KB}(), p.unpacked), nothing))
    else
        c.kernel isa PotrfKernel || push!(list, ("profile", bysize(T, p), p.bysize))
        add("fast-profile", p)
        t = resolve_backend(InnerBLASBackend{:tuned}(), [T])
        push!(list, ("tuned", t, IB.tuned_profile(T).bysize),
              ("fast", resolve_backend(InnerBLASBackend{:fast}(), [T]), nothing))
    end
    return push!(list, ("mkl", mkl, nothing))
end

operands(b::FocusVariant, c, index) = variant_operands(b, c, index)
operands(b, c, index) = backend_operands(b, c, make_operands(c, input_rng(1, index)))
function output(b, c, index)
    o = operands(b, c, index)
    call!(b, c, restore!(c, o))
    return copy(haskey(o, :y) ? o.y : o.A)
end
digest(y) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(y));
                         init=0xcbf29ce484222325); base=16)

# Blocks kept between the sets of operands of one caller.
const SPACERS = Vector{UInt8}[]

function times_main(args)
    mode, out, label, type = args[1], args[2], args[3], args[4]
    mode in ("rows", "copy", "columns", "check", "eight") ||
        error("MODE is rows, copy, columns, check or eight")
    rounds = length(args) >= 5 ? parse(Int, args[5]) : 20
    threads = Threads.nthreads()
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    list = Tuple{String,Any,Vector{Any}}[]
    for T in TYPES
        type in ("all", string(T)) || continue
        found = mode == "rows" ? rows_cases(T) : mode == "copy" ? copy_cases(T) :
                mode == "columns" ? columns_cases(T) :
                mode == "eight" ? eight_cases(T) : check_cases(T)
        for (class, c) in found
            push!(list, (class, c, variants(mode, T, c, mkl)))
        end
        println("# ", T, ": profile unpacked ", table(T).unpacked, ", tuned unpacked ",
                IB.tuned_profile(T).unpacked, ", plain tile ", plain_tile(T))
    end
    length(args) >= 6 && !isempty(args[6]) &&
        filter!(l -> occursin(Regex(args[6]), join((l[1], string(eltype_of(l[2])),
                                                    kernel_name(l[2]), shape(l[2])), ' ')), list)
    digests = Dict{Any,String}()
    compared = 0
    for (_, c, vs) in list    # compilation, and the bits of the variants
        first_output = nothing
        for (name, b, _) in vs
            y = output(b, c, 1)
            digests[(c, name)] = digest(y)
            (mode in ("check", "eight") || name == "mkl") && continue
            if first_output === nothing
                first_output = y
            else
                isequal(y, first_output) ||
                    error("$name differs from $(vs[1][1]) for $(eltype_of(c)) $(shape(c))")
                compared += 1
            end
        end
    end
    println("# outputs equal to those of the first variant: ", compared, "; cases: ", length(list))
    flush(stdout)
    open(out, "w") do io
        println(io, "label,mode,class,kernel,type,case,variant,route,callers,pass,repeat,batch,",
                "slowest_min_us,slowest_median_us,fastest_us,median_us,allocated,digest")
        for pass in 1:2, (class, c, vs) in list, callers in unique((1, threads)),
            repeat in 1:(callers == 1 ? ONE_CALLER_REPEATS : 1)

            push!(SPACERS, Vector{UInt8}(undef, 2896 * (2 * pass + repeat) + 64 * length(SPACERS)))
            index = 2 * (pass - 1) + repeat
            for (name, b, alg) in (isodd(pass) ? vs : reverse(vs))
                t = time_rounds(b, c, () -> operands(b, c, index), callers; rounds)
                @printf(io, "%s,%s,%s,%s,%s,%s,%s,%s,%d,%d,%d,%d,%.4f,%.4f,%.4f,%.4f,%d,%s\n",
                        label, mode, class, kernel_name(c), eltype_of(c), shape(c), name,
                        route(alg, c), callers, pass, repeat, t.batch, 1e6 * t.slowest_min,
                        1e6 * t.slowest_median, 1e6 * t.seconds_min, 1e6 * t.seconds_median,
                        t.allocated, digests[(c, name)])
            end
            flush(io)
            length(SPACERS) > 64 && empty!(SPACERS)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && times_main(ARGS)
