# Products whose packed tiles pad the last columns of the output, timed by
# the state of the memory pages that follow the output: `gemm!`, `syrk!` and
# `herk!` with the packed tiles of the profile `:avx512` and of the default
# profile, the default algorithm, `Fast()`, the tuned profile and MKL, with
# one caller and with every Julia thread as a caller.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench padmask_callers.jl OUT.csv LABEL [ROUNDS] [FILTER]
#
# FILTER keeps the cases whose kernel, type and shape contain it. A caller
# of `time_rounds` times its own copy of the output (`with_output_copy`), or
# for a case that does not read its output (`beta = 0`) the output of its
# operands; this script places that output:
# - `present`: the output ends at a page boundary of an anonymous mapping
#   and the pages after it are written;
# - `absent`: the same, with the pages after it released to the system
#   (`MADV_DONTNEED`), so that no memory backs them;
# - `none`: the same, with the pages after it inaccessible (`PROT_NONE`);
# - `natural`: the array that the harness allocates.
# A case has `alpha = 1` and `beta = 0.5`, or the complex scalars
# `1 + 0.5im` and `0.5 - 0.25im` where its name states them, and `beta = 0`
# where its name ends in `beta=0`.
# A time is that of `time_rounds`: the least over the rounds of the slowest
# caller, and the least of any caller. Each cell is timed in two passes of
# opposite variant order. The columns `placed_present_min` and
# `placed_present_max` hold the least and the largest count over the callers
# of the pages after the output that memory backs, of `tail_pages`, read
# when the output is made, and `tail_present_min` and `tail_present_max` the
# counts after the rounds; a caller allocates a copy of its result between
# the two. `tail_access` holds the access rights of the memory at the first
# byte after the output, read after the rounds. The column `digest` is a hash
# of the output of one call, which a change that keeps the bits leaves equal.
const BENCH = joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "matrix_callers.jl"))
using Printf

const PAGE = 4096
const MADV_DONTNEED = 4
const MADV_NOHUGEPAGE = 15

# An output placed in a mapping: `tail` bytes follow its last element.
struct Placed
    base::UInt
    bytes::Int
    tail_start::UInt
    tail::Int
    mapped::Bool
    present::Int    # pages of the tail that memory backs at the placement
end
const PLACED = Placed[]
const PLACED_LOCK = ReentrantLock()
const PLACEMENT = Ref(:natural)

function map_anonymous(bytes::Int)
    p = ccall(:mmap, Ptr{Cvoid}, (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64), C_NULL, bytes,
              3, 0x22, -1, 0)
    p == Ptr{Cvoid}(-1) && error("mmap failed")
    return UInt(p)
end
advise(p::UInt, bytes::Int, advice::Int) =
    ccall(:madvise, Cint, (Ptr{Cvoid}, Csize_t, Cint), Ptr{Cvoid}(p), bytes, advice) == 0 ||
    error("madvise failed")
fill_bytes(p::UInt, bytes::Int) =
    ccall(:memset, Ptr{Cvoid}, (Ptr{Cvoid}, Cint, Csize_t), Ptr{Cvoid}(p), 0, bytes)

# The bytes of five columns after the output, in whole pages: the columns
# without lanes of a tile of six columns, and the page that a masked vector
# of the last row can reach.
tail_bytes(y::Matrix) = (cld(5 * size(y, 1) * sizeof(eltype(y)), PAGE) + 1) * PAGE

function place_output(y::Matrix{T}, placement::Symbol) where {T}
    tail = tail_bytes(y)
    if placement === :natural
        e = UInt(pointer(y)) + sizeof(y)
        @lock PLACED_LOCK push!(PLACED, Placed(0, 0, e, tail, false, present_pages(e, tail)))
        return y
    end
    head = (cld(sizeof(y), PAGE) + 1) * PAGE
    base = map_anonymous(head + tail)
    advise(base, head + tail, MADV_NOHUGEPAGE)
    e = base + UInt(head)
    fill_bytes(base, head + tail)
    placement === :absent && advise(e, tail, MADV_DONTNEED)
    if placement === :none
        ccall(:mprotect, Cint, (Ptr{Cvoid}, Csize_t, Cint), Ptr{Cvoid}(e), tail, 0) == 0 ||
            error("mprotect failed")
    end
    placed = unsafe_wrap(Array, Ptr{T}(e - sizeof(y)), size(y))
    copyto!(placed, y)
    @lock PLACED_LOCK push!(PLACED, Placed(base, head + tail, e, tail, true,
                                           present_pages(e, tail)))
    return placed
end

# The whole pages among the `tail` bytes from `start` that memory backs.
function present_pages(start::UInt, tail::Int)
    first = (start + UInt(PAGE - 1)) >> 12
    return open("/proc/self/pagemap") do io
        sum(first:(first + UInt(tail ÷ PAGE) - 1); init=0) do page
            seek(io, 8 * page)
            Int(read(io, UInt64) >> 63)
        end
    end
end
# The least and the largest count over the placed outputs of the pages of
# the tail that memory backed at the placement and backs now, and the pages
# of a tail.
function tail_presence()
    before = map(p -> p.present, PLACED)
    now = map(p -> present_pages(p.tail_start, p.tail), PLACED)
    return minimum(before), maximum(before), minimum(now), maximum(now), PLACED[1].tail ÷ PAGE
end

# The access rights of the memory at the first byte after each placed
# output, as `/proc/self/maps` states them (`unmapped` outside every
# mapping): the distinct values over the outputs.
function tail_access()
    maps = map(eachline("/proc/self/maps")) do line
        range, rights = split(line)[1:2]
        lo, hi = parse.(UInt, split(range, '-'); base=16)
        (lo, hi, String(rights))
    end
    rights = map(PLACED) do p
        i = findfirst(m -> m[1] <= p.tail_start < m[2], maps)
        i === nothing ? "unmapped" : maps[i][3]
    end
    return join(sort!(unique(rights)), '/')
end

function release_placed!()
    for p in PLACED
        p.mapped || continue
        ccall(:munmap, Cint, (Ptr{Cvoid}, Csize_t), Ptr{Cvoid}(p.base), p.bytes)
    end
    empty!(PLACED)
    return nothing
end

operands(b::FocusVariant, c, index) = variant_operands(b, c, index)
operands(b, c, index) = backend_operands(b, c, make_operands(c, input_rng(1, index)))
# The output that a caller of `time_rounds` times: a copy for a case that
# reads its output, and otherwise the output of the operands of the caller.
with_output_copy(::Case{<:Union{GemmKernel,SyrkKernel}}, ops) =
    merge(ops, (; y=place_output(layout_copy(ops.y), PLACEMENT[])))
function caller_operands(b, c)
    ops = operands(b, c, 1)
    return reads_output(c) ? ops : merge(ops, (; y=place_output(ops.y, PLACEMENT[])))
end

describe(c::Case{GemmKernel,T}) where {T} =
    ("gemm", string(T), @sprintf("%dx%dx%d %s%s", c.m, c.n, c.kernel.k, c.kernel.transA,
                                 c.kernel.transB) * (c.alpha isa Complex ? " complex scalars" : "") *
                        (iszero(c.beta) ? " beta=0" : ""))
describe(c::Case{SyrkKernel,T}) where {T} =
    (c.kernel.herm ? "herk" : "syrk", string(T),
     @sprintf("%dx%d %s%s", c.n, c.kernel.k, c.kernel.uplo, c.kernel.trans))

gemm_case(T, m, n, k, ta='N', tb='N'; alpha=1.0, beta=0.5) =
    Case(GemmKernel(ta, tb, k), T, m, n; alpha, beta)

# A rank-k case of order `n` with the least inner dimension from 64 for which
# the rounds time one call each, so that every timed output is the placed one.
function rank_k_case(T, uplo, n)
    for k in (64, 128, 256, 512, 1024)
        c = Case(SyrkKernel(T <: Complex, uplo, 'N', k), T, n, n; alpha=1.0, beta=0.5)
        protocol_batch(c, make_operands(c, input_rng(1, 1))) == 1 && return c
    end
    error("no inner dimension for order $n")
end

function case_list()
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    V(name, alg) = FocusVariant(name, alg, true)
    profile(T) = V("profile packed", IB.gemm_profile(T, :avx512).packed)
    default(T) = V("default packed", IB.default_gemm(T).packed)
    tuned(T) = resolve_backend(InnerBLASBackend{:tuned}(), [T])
    fast(T) = resolve_backend(InnerBLASBackend{:fast}(), [T])
    placed = (:present, :absent, :none)
    short = (:present, :absent)
    list = Tuple{Any,Vector{Any},Tuple}[]
    for T in (Float32, Float64)
        W = 64 ÷ sizeof(T)
        both = Any[profile(T), default(T)]
        push!(list, (gemm_case(T, 4096, 8, 8, 'T', 'N'),
                     Any[tuned(T), fast(T), both..., V("unpacked", IB.Unpacked{W,4,6,2,4}()), mkl],
                     (placed..., :natural)))
        push!(list, (gemm_case(T, 1024, 16, 16, 'T', 'N'), Any[tuned(T), fast(T), both..., mkl],
                     (placed..., :natural)))
        small = T === Float64 ? 32 : 44    # the output of a call is not batched from 16 KiB
        push!(list, (gemm_case(T, small, small, small, 'T', 'N'),
                     Any[tuned(T), both..., mkl], (placed..., :natural)))
        push!(list, (gemm_case(T, 4096, 8, 8), both, placed))
        push!(list, (gemm_case(T, 4096, 12, 8, 'T', 'N'), both, placed))
        push!(list, (gemm_case(T, 4095, 8, 8, 'T', 'N'), both, placed))
        push!(list, (gemm_case(T, 1000, 16, 16, 'T', 'N'), both, placed))
        push!(list, (gemm_case(T, 8, 8, 4096), both, placed))
        for n in ((T === Float64 ? (30, 33) : (40, 46))..., 100, 128, 240, 500)
            push!(list, (gemm_case(T, n, n, n), both, placed))
        end
        push!(list, (gemm_case(T, 128, 128, 128, 'T', 'N'), both, placed))
        # The columns of the padded tile of six columns that exist: 1 to 5
        # for 13 to 17 columns, 2 and 4 for 20 and 22, and for 8 inner steps
        # 1 and 5 for 7 and 11 columns. 18 columns have no padded tile.
        for n in (13, 14, 15, 17, 18, 20, 22)
            variants = n == 17 ? Any[tuned(T), fast(T), both...] : both
            push!(list, (gemm_case(T, 1024, n, 16, 'T', 'N'), variants, short))
        end
        push!(list, (gemm_case(T, 4096, 7, 8, 'T', 'N'), both, short))
        push!(list, (gemm_case(T, 4096, 11, 8, 'T', 'N'), both, short))
        # Other row counts of 16 columns, and the product without a transpose.
        for m in (480, 500, 512, 960, 2048)
            push!(list, (gemm_case(T, m, 16, 16, 'T', 'N'), both, short))
        end
        push!(list, (gemm_case(T, 1024, 16, 16), both, short))
        # Products that do not read the output.
        for (m, n, k) in ((1024, 16, 16), (1024, 17, 16), (4096, 8, 8))
            push!(list, (gemm_case(T, m, n, k, 'T', 'N'; beta=0.0), both, short))
        end
    end
    for T in (ComplexF32, ComplexF64)
        both = Any[profile(T), default(T)]
        push!(list, (gemm_case(T, 4096, 8, 8, 'T', 'N'), Any[tuned(T), both..., mkl],
                     (placed..., :natural)))
        push!(list, (gemm_case(T, 4096, 8, 8, 'T', 'N'; alpha=1.0 + 0.5im, beta=0.5 - 0.25im),
                     both, placed))
        push!(list, (gemm_case(T, 1024, 16, 16, 'T', 'N'), both, placed))
        for n in (32, 100, 240)
            push!(list, (gemm_case(T, n, n, n), both, placed))
        end
    end
    for T in (Float64, Float32, ComplexF32), uplo in ('U', 'L'), n in (20, 32, 50, 100)
        push!(list, (rank_k_case(T, uplo, n),
                     Any[profile(T), default(T), V("default", IB.default_algorithm(IB.syrk!, T)),
                         V("fast", IB.Fast())], placed))
    end
    return list
end

function digest(b, c)
    o = operands(b, c, 1)
    call!(b, c, restore!(c, o))
    h = foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(o.y));
              init=0xcbf29ce484222325)
    return string(h; base=16)
end

function callers_main(args)
    out, label = args[1], args[2]
    rounds = length(args) >= 3 ? parse(Int, args[3]) : 25
    threads = Threads.nthreads()
    list = case_list()
    length(args) >= 4 && filter!(l -> occursin(args[4], join(describe(l[1]), ' ')), list)
    digests = Dict{Any,String}()
    for (c, variants, _) in list, b in variants    # compilation
        digests[(c, b)] = digest(b, c)
    end
    open(out, "w") do io
        println(io, "label,kernel,type,case,variant,placement,callers,pass,batch,",
                "slowest_min_us,slowest_median_us,fastest_us,median_us,",
                "placed_present_min,placed_present_max,tail_present_min,tail_present_max,",
                "tail_pages,tail_access,digest")
        for pass in 1:2, (c, variants, placements) in list, callers in unique((1, threads)),
            placement in placements, repeat in 1:(placement === :natural ? 4 : 1),
            b in (isodd(pass) ? variants : reverse(variants))

            PLACEMENT[] = placement
            t = time_rounds(b, c, () -> caller_operands(b, c), callers; rounds)
            t.allocated && error("$(backend_name(b)) allocates")
            # Each call of a round of several calls has an output of its
            # own unless the case does not read its output.
            t.batch == 1 || !reads_output(c) ||
                error("a round of $(describe(c)) times $(t.batch) calls")
            present = tail_presence()
            access = tail_access()
            release_placed!()
            @printf(io, "%s,%s,%s,%s,%s,%s,%d,%d,%d,%.4f,%.4f,%.4f,%.4f,%d,%d,%d,%d,%d,%s,%s\n", label,
                    describe(c)..., backend_name(b), placement, callers, pass, t.batch,
                    1e6 * t.slowest_min, 1e6 * t.slowest_median, 1e6 * t.seconds_min,
                    1e6 * t.seconds_median, present..., access, digests[(c, b)])
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && callers_main(ARGS)
