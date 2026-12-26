# Routes of `trmm!` under the `:avx512` profile: the column blocks of the left
# packed driver, the packing of complex left products, the tile of complex
# left products with `op(A) = A` under `Fast` with a profile, and the packing
# of Float32 right products with `op(A) = A`.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench trmm_fit.jl MODE OUT.csv LABEL PROCESS TYPE [ROUNDS] [FILTER]
#
# TYPE is Float32, Float64, ComplexF32 or ComplexF64. FILTER is a regular
# expression that keeps the cases whose flags and shape contain a match, as
# in `LLTN 1024x1024`.
#
# MODE `blocks` (real types) times the packed driver on the left with the
# blocks of the packed algorithm of the profile and with equal column blocks
# of at most 192, 256, 384 and 512 columns (`PackedBlocks(0, columns, 1,
# orders)`), and MKL. MODE `left` (complex types) times the unpacked route
# of the profile's `BySize`, the packed driver with the same column blocks,
# and MKL; with `op(A) = A` also the default tile. MODE `tile` (complex
# types) times `Fast()`, `Fast` with the profile of the table and `Fast` with
# the same profile under the label `:measured`, without a workspace
# argument, and the last also with one. MODE `right` (Float32) times the
# unpacked route and the packed driver for right products with `op(A) = A`
# at four placements of the operands, and the default algorithm and MKL at
# the first. MODE `routes` times `Fast()`, `Fast` with the profile and the
# profile's `BySize`, each with a workspace, on a grid of both sides. MODE
# `packs` (complex types) times `Fast` with the profile and the profile's
# `BySize`, each with a workspace, and MKL on left products around the
# orders and shapes from which the products pack by the tile
# (`TRMM_LEFT_TILE_PACK`).
#
# A case has `alpha = 0.7`. A time is that of `time_rounds`: the least over
# the rounds of the slowest caller (`slowest`) and of any caller (`least`).
# Each cell is timed in two passes of opposite variant order, each with new
# operands, with one caller and with 8, or with 16 when Julia has 16
# threads. The column `digest` is a hash of the output of one call, `bytes`
# the workspace of the variant.
#
# Placements of the mode `right`: 0, matrices as allocated; 1, `A` and `B` as
# the first rows of matrices with 8 more rows; 2, with columns the next
# multiple of 64 bytes apart; 3, `B` from row 257 of a matrix with 256 more
# rows, 1 KiB after its start.
const BENCH = joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "matrix_callers.jl"))
using Printf

const TYPES = Dict("Float32" => Float32, "Float64" => Float64, "ComplexF32" => ComplexF32,
                   "ComplexF64" => ComplexF64)
const COLUMNS = (192, 256, 384, 512)

profile(::Type{T}) where {T} = IB.gemm_profile(T, :avx512)
trmm_case(::Type{T}, flags, m, n) where {T} =
    Case(TrmmKernel(flags[1], flags[2], flags[3], flags[4]), T, m, n; alpha=0.7)
V(name, alg, workspace=true) = FocusVariant(name, alg, workspace)

# The packed algorithm of the profile with equal column blocks of at most
# `columns` columns, as a rule `left_blocks` of these columns gives it.
blocked(p, ::Type{T}, columns, m, n) where {T} =
    IB.block_packed(p, IB.PackedBlocks(0, columns, 1, 1:(typemax(Int) >> 1)), T, n,
                    min(m, n), max(m, n))
function packed_variants(::Type{T}, m, n, columns=COLUMNS) where {T}
    p = profile(T).packed
    list = Any[V("nc=$(p.nc)", p)]
    seen = Any[p]
    for c in columns
        q = blocked(p, T, c, m, n)
        q in seen && continue
        push!(seen, q)
        push!(list, V("columns=$c", q))
    end
    return list
end

# The cases of a mode: `(case, variants, placements)`.
function block_cases(::Type{T}, mkl) where {T}
    list = Any[]
    add(flags, m, n) = push!(list, (trmm_case(T, flags, m, n),
                                    push!(packed_variants(T, m, n), mkl), (0,)))
    for m in (480, 500, 512, 768, 960, 1000, 1024, 1536, 2048)
        for flags in (m in (960, 1000, 1024) ? ("LLNN", "LUNN", "LLTN", "LUTU") :
                      ("LLNN", "LUTU"))
            add(flags, m, m)
        end
    end
    for (m, n) in ((512, 1024), (1000, 2000)), flags in ("LLNN", "LUTU")
        add(flags, m, n)
    end
    return list
end
function left_cases(::Type{T}, mkl) where {T}
    list = Any[]
    p = profile(T)
    function transposed(flags, m, n)
        vs = Any[V("unpacked", p.bysize, false)]
        append!(vs, packed_variants(T, m, n))
        push!(list, (trmm_case(T, flags, m, n), push!(vs, mkl), (0,)))
    end
    for m in (192, 240, 256, 320, 480, 500, 512, 768, 960, 1000, 1024)
        for flags in ("LLTN", "LUCU")
            transposed(flags, m, m)
            transposed(flags, m, m ÷ 4)
            (m <= 512 || flags == "LLTN") && transposed(flags, m, 4m)
        end
    end
    transposed("LLTN", 1536, 1536)
    transposed("LLTN", 2048, 2048)
    function stored(flags, m, n)
        vs = Any[V("default tile", IB.default_triangular(T), false),
                 V("profile tile", p.bysize, false)]
        append!(vs, packed_variants(T, m, n, (192, 384)))
        push!(list, (trmm_case(T, flags, m, n), push!(vs, mkl), (0,)))
    end
    for m in (768, 960, 1000, 1024, 1100, 1536, 2048)
        stored("LLNN", m, m)
        m in (960, 1000, 1024) && (stored("LUNN", m, m); stored("LLNN", m, m ÷ 4))
    end
    return list
end
function tile_cases(::Type{T}, mkl) where {T}
    p = profile(T)
    measured = IB.GemmProfile(:measured, p.unpacked, p.packed, p.bysize, p.trsm)
    vs = Any[V("Fast()", IB.Fast(), false), V("Fast(table)", IB.Fast(p), false),
             V("Fast(measured)", IB.Fast(measured), false),
             V("Fast(measured), workspace", IB.Fast(measured), true), mkl]
    return Any[(trmm_case(T, flags, m, m), vs, (0,))
               for m in (32, 64, 96, 128, 240, 256, 320, 480, 512, 960)
               for flags in ("LLNN", "LUNN")]
end
function right_cases(::Type{T}, mkl) where {T}
    list = Any[]
    p = profile(T)
    for n in (384, 448, 480, 500, 512, 544, 576, 640, 704, 768, 896, 960, 1000)
        for m in unique((256, 384, n)), flags in (m == n ? ("RLNN", "RUNN") : ("RLNN",))
            c = trmm_case(T, flags, m, n)
            push!(list, (c, Any[V("unpacked", p.bysize, false), V("packed", p.packed)],
                         (0, 1, 2, 3)))
            push!(list, (c, Any[V("default", IB.default_triangular(T), false), mkl], (0,)))
        end
    end
    return list
end
function route_cases(::Type{T}, mkl) where {T}
    p = profile(T)
    fast = InnerBLASBackend{:fast}(resolve_backend(InnerBLASBackend{:fast}(), [T]).profiles)
    vs = Any[fast, V("Fast(table)", IB.Fast(p)), V("BySize", p.bysize)]
    tc = T <: Complex ? "LUCU" : "LUTU"
    return Any[(trmm_case(T, flags, m, m), vs, (0,))
               for m in (64, 128, 256, 384, 512, 1024)
               for flags in ("LLNN", "LLTN", tc, "RLNN", "RLTN")]
end
function pack_cases(::Type{T}, mkl) where {T}
    p = profile(T)
    vs = Any[V("Fast(table)", IB.Fast(p)), V("BySize", p.bysize), mkl]
    list = Any[]
    add(flags, m, n) = push!(list, (trmm_case(T, flags, m, n), vs, (0,)))
    for m in (512, 768, 960, 1000, 1024), flags in (m == 512 ? ("LLNN",) : ("LLNN", "LUNN"))
        add(flags, m, m)
    end
    for m in (768, 960, 1000, 1024)
        add("LLNN", m, m ÷ 4)
    end
    for m in (128, 192, 240, 320, 480, 500, 512, 768, 1000), flags in ("LLTN", "LUCU")
        add(flags, m, m)
        m in (192, 480, 512, 1000) && add(flags, m, m ÷ 4)
    end
    add("LLNN", 1000, 4000)
    add("LLTN", 1000, 4000)
    return list
end

name(b::FocusVariant) = b.name
name(b::MKLBackend) = "mkl"
name(b::InnerBLASBackend) = "fast backend"
bytes(b::FocusVariant, o) = b.workspace ? length(o.ws) : 0
bytes(b, o) = b isa InnerBLASBackend ? length(o.ws) : 0

# `A` in rows `first` and after of a matrix whose columns are `rows` elements
# apart.
function placed(A::Matrix, rows::Int, first::Int=1)
    parent = zeros(eltype(A), rows, size(A, 2))
    result = view(parent, first:(first + size(A, 1) - 1), :)
    copyto!(result, A)
    return result
end
aligned_rows(A) = (lines = 64 ÷ sizeof(eltype(A)); lines * (size(A, 1) ÷ lines + 1))
function place(o, placement::Int)
    placement == 0 && return o
    placement == 1 &&
        return merge(o, (; A=placed(o.A, size(o.A, 1) + 8), B=placed(o.B, size(o.B, 1) + 8)))
    placement == 2 &&
        return merge(o, (; A=placed(o.A, aligned_rows(o.A)), B=placed(o.B, aligned_rows(o.B))))
    return merge(o, (; B=placed(o.B, size(o.B, 1) + 256, 257)))
end
operands(b::FocusVariant, c, index) = variant_operands(b, c, index)
operands(b, c, index) = backend_operands(b, c, make_operands(c, input_rng(1, index)))
digest(y) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(y));
                         init=0xcbf29ce484222325); base=16)

function fit_main(args)
    mode, out, label, process = args[1], args[2], args[3], args[4]
    T = TYPES[args[5]]
    rounds = length(args) >= 6 ? parse(Int, args[6]) : 12
    threads = Threads.nthreads()
    callers = threads >= 16 ? (16,) : threads >= 8 ? (1, 8) : (1,)
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    check_measurement_settings()
    list = mode == "blocks" ? block_cases(T, mkl) : mode == "left" ? left_cases(T, mkl) :
           mode == "tile" ? tile_cases(T, mkl) : mode == "right" ? right_cases(T, mkl) :
           mode == "routes" ? route_cases(T, mkl) :
           mode == "packs" ? pack_cases(T, mkl) : error("unknown mode $mode")
    shape(c) = @sprintf("%s%s%s%s %dx%d", c.kernel.side, c.kernel.uplo, c.kernel.trans,
                        c.kernel.diag, c.m, c.n)
    length(args) >= 7 && filter!(l -> occursin(Regex(args[7]), shape(l[1])), list)
    new = !isfile(out)
    open(out, "a") do io
        new && println(io, "mode,label,process,type,flags,m,n,variant,placement,callers,pass,",
                       "slowest,least,batch,allocated,bytes,digest")
        indices = Dict{String,Int}()
        for (c, variants, placements) in list
            # Lists of variants of one case take the same operands.
            index = get!(indices, shape(c), length(indices) + 1)
            for b in variants    # compile and warm
                o = operands(b, c, index)
                call!(b, c, restore!(c, o))
            end
            for n in callers, pass in 1:2, placement in placements
                for b in (pass == 1 ? variants : reverse(variants))
                    make = () -> place(operands(b, c, index), placement)
                    t = time_rounds(b, c, make, n; rounds)
                    flags, dims = split(shape(c), ' ')
                    println(io, join((mode, label, process, T, flags, c.m, c.n, name(b),
                                      placement, n, pass, @sprintf("%.6e", t.slowest_min),
                                      @sprintf("%.6e", t.seconds_min), t.batch, t.allocated,
                                      bytes(b, make()), digest(t.results[1])), ','))
                    flush(io)
                end
            end
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && fit_main(ARGS)
