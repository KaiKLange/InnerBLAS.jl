# Blocks of the rows of `A` (`KB` of `Unpacked{W,R,NR,KU,KB}`) for the first
# tiles of the register file `:avx512`: products with `op(A)` transposed and
# a stored `B`, and transposed rank-k updates, timed with one caller and with
# every Julia thread as a caller.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench kb_fit.jl MODE OUT.csv LABEL [ROUNDS] [FILTER]
#
# MODE `fit` times the unpacked algorithm of the tile with each candidate
# block, called directly, and MKL; the rank-k cases also time the packed
# algorithm of the profile. MODE `profile` times the algorithms that the
# source tree selects: the unpacked algorithm of `gemm_profile(T, :avx512)`,
# its `bysize` with a workspace, the tuned profile, `Fast()` and MKL, and for
# two right solves the `trsm` of the profile. FILTER is a regular expression
# that keeps the cases whose type, kernel and shape contain a match, as in
# `Float32 gemm 4096x8x8 TN`.
#
# A case has `alpha = 1` and `beta = 0.5`. A time is that of `time_rounds`:
# the least over the rounds of the slowest caller, and the least of any
# caller. Each cell is timed in two passes of opposite variant order; with
# one caller each pass times `ONE_CALLER_REPEATS` sets of operands, allocated
# after a block of another size, so that the operands of the repeats lie at
# other addresses. The column `class` names the part of the grid: `thin`,
# `small` and `few rows` are the shapes that the row blocks are chosen for,
# `guard` and `rank-k` the shapes that a choice must not slow, and
# `threshold` the orders around the packing thresholds of the transposed
# rank-k updates. In the mode `fit` the output of every candidate block is
# compared with that of `Reference()` (`isequal`) before the timing; the
# column `digest` is a hash of the output of one call.
const BENCH = joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "matrix_callers.jl"))
using Printf

const ONE_CALLER_REPEATS = 2
const TYPES = (Float32, Float64, ComplexF32, ComplexF64)

tile(::Type{T}) where {T} = first(IB.gemm_tiles(T, :avx512))
function unpacked(::Type{T}, KB::Int) where {T}
    bytes, R, NR, KU = tile(T)
    return IB.Unpacked{bytes ÷ sizeof(real(T)),R,NR,KU,KB}()
end
# The candidate blocks: the steps of 16, 32 and 64 bytes of a real type and
# of ComplexF32. The tiles of ComplexF64 load elements for every block, so
# that its two candidates run the same code.
candidates(::Type{Float32}) = (4, 8, 16)
candidates(::Type{Float64}) = (2, 4, 8)
candidates(::Type{ComplexF32}) = (2, 4, 8)
candidates(::Type{ComplexF64}) = (4, 8)

gemm_case(T, m, n, k, ta) = Case(GemmKernel(ta, 'N', k), T, m, n; alpha=1.0, beta=0.5)
rank_k_case(T, herm, n, k) =
    Case(SyrkKernel(herm, 'U', herm ? 'C' : 'T', k), T, n, n; alpha=1.0, beta=0.5)

function gemm_shapes()
    list = Tuple{String,Int,Int,Int}[]
    for n in (8, 12, 16), k in (4, 8, 12, 16, 24, 64)
        push!(list, ("thin", 4096, n, k))
    end
    for m in (1000, 1024), k in (8, 16, 64)
        push!(list, ("thin", m, 16, k))
    end
    for s in (8, 16, 24, 31), k in (8, 16, 24, 64, 256)
        push!(list, ("small", s, s, k))
    end
    push!(list, ("few rows", 8, 8, 256), ("few rows", 8, 8, 4096), ("few rows", 24, 8, 1024))
    # A long inner dimension, and outputs of many columns.
    push!(list, ("guard", 64, 64, 1024), ("guard", 128, 128, 256), ("guard", 256, 8, 2048),
          ("guard", 256, 256, 256), ("guard", 512, 512, 512), ("guard", 4096, 4096, 8))
    # The same with rows of `A` that are not a power of two of bytes apart.
    push!(list, ("few rows", 8, 8, 250), ("few rows", 8, 8, 4000), ("few rows", 24, 8, 1000))
    push!(list, ("guard", 64, 64, 1000), ("guard", 120, 120, 250), ("guard", 250, 8, 2000),
          ("guard", 250, 250, 250), ("guard", 500, 500, 500))
    return list
end
const RANK_K_ORDERS = (16, 24, 40, 47)
const THRESHOLD_ORDERS = (32, 48, 56, 64, 80, 96, 128)
const RANK_K_STEPS = (8, 24, 64, 256)

# The cases with their class: `(class, case)`.
function cases(::Type{T}) where {T}
    list = Tuple{String,Any}[]
    control = T === ComplexF64
    for (class, m, n, k) in gemm_shapes(), ta in (T <: Complex ? ('T', 'C') : ('T',))
        control && !((m, n, k) in ((4096, 8, 8), (24, 24, 24), (256, 256, 256))) && continue
        push!(list, (class, gemm_case(T, m, n, k, ta)))
    end
    control && return list
    for n in (RANK_K_ORDERS..., THRESHOLD_ORDERS...), k in RANK_K_STEPS
        class = n in RANK_K_ORDERS ? "rank-k" : "threshold"
        push!(list, (class, rank_k_case(T, T <: Complex, n, k)))
        T <: Complex && n in (24, 40) && push!(list, (class, rank_k_case(T, false, n, k)))
    end
    return list
end
const TRSM_CASES = ((64, 16), (512, 16))
trsm_cases(::Type{T}) where {T} =
    [("trsm", Case(TrsmKernel('R', 'U', 'N', 'N'), T, m, n; alpha=1.0)) for (m, n) in TRSM_CASES]

describe(c::Case{GemmKernel,T}) where {T} =
    ("gemm", string(T), @sprintf("%dx%dx%d %s%s", c.m, c.n, c.kernel.k, c.kernel.transA,
                                 c.kernel.transB))
describe(c::Case{SyrkKernel,T}) where {T} =
    (c.kernel.herm ? "herk" : "syrk", string(T),
     @sprintf("%dx%d %s%s", c.n, c.kernel.k, c.kernel.uplo, c.kernel.trans))
describe(c::Case{TrsmKernel,T}) where {T} =
    ("trsm", string(T), @sprintf("%dx%d %s%s%s%s", c.m, c.n, c.kernel.side, c.kernel.uplo,
                                 c.kernel.trans, c.kernel.diag))

V(name, alg) = FocusVariant(name, alg, true)
function fit_variants(::Type{T}, c, mkl) where {T}
    variants = Any[V("KB=$KB", unpacked(T, KB)) for KB in candidates(T)]
    c isa Case{SyrkKernel} && push!(variants, V("packed", IB.gemm_profile(T, :avx512).packed))
    return push!(variants, mkl)
end
function profile_variants(::Type{T}, c, mkl) where {T}
    p = IB.gemm_profile(T, :avx512)
    c isa Case{TrsmKernel} && return Any[V("profile", p.trsm), mkl]
    return Any[V("profile unpacked", p.unpacked), V("profile", p.bysize),
               resolve_backend(InnerBLASBackend{:tuned}(), [T]),
               resolve_backend(InnerBLASBackend{:fast}(), [T]), mkl]
end

operands(b::FocusVariant, c, index) = variant_operands(b, c, index)
operands(b, c, index) = backend_operands(b, c, make_operands(c, input_rng(1, index)))
output(b, c, index) = (o = operands(b, c, index); call!(b, c, restore!(c, o)); copy(o.y))
output(b, c::Case{TrsmKernel}, index) =
    (o = operands(b, c, index); copy(call!(b, c, restore!(c, o))))
digest(y) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt32, vec(y));
                         init=0xcbf29ce484222325); base=16)

# Blocks kept between the sets of operands of one caller.
const SPACERS = Vector{UInt8}[]

function fit_main(args)
    mode, out, label = args[1], args[2], args[3]
    mode in ("fit", "profile") || error("MODE is fit or profile")
    rounds = length(args) >= 4 ? parse(Int, args[4]) : 20
    threads = Threads.nthreads()
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    list = Tuple{String,Any,Vector{Any}}[]
    for T in TYPES
        for (class, c) in cases(T)
            push!(list, (class, c, mode == "fit" ? fit_variants(T, c, mkl) :
                                   profile_variants(T, c, mkl)))
        end
        mode == "profile" && T !== ComplexF64 &&
            append!(list, [(class, c, profile_variants(T, c, mkl)) for (class, c) in trsm_cases(T)])
    end
    length(args) >= 5 && filter!(l -> occursin(Regex(args[5]),
                                               join(reverse(describe(l[2])[1:2]), ' ') * ' ' *
                                               describe(l[2])[3]), list)
    for T in TYPES
        p = IB.gemm_profile(T, :avx512)
        println("# ", T, ": profile unpacked ", p.unpacked, ", tuned unpacked ",
                IB.tuned_profile(T).unpacked)
    end
    digests = Dict{Any,String}()
    compared = 0
    for (_, c, variants) in list    # compilation, and the bits of the candidates
        reference = mode == "fit" ? output(V("reference", IB.Reference()), c, 1) : nothing
        for b in variants
            y = output(b, c, 1)
            digests[(c, b)] = digest(y)
            if mode == "fit" && b isa FocusVariant && startswith(backend_name(b), "KB=")
                isequal(y, reference) ||
                    error("$(backend_name(b)) differs from Reference for $(describe(c))")
                compared += 1
            end
        end
    end
    println("# outputs equal to those of Reference(): ", compared)
    flush(stdout)
    open(out, "w") do io
        println(io, "label,mode,class,kernel,type,case,variant,callers,pass,repeat,batch,",
                "slowest_min_us,slowest_median_us,fastest_us,median_us,digest")
        for pass in 1:2, (class, c, variants) in list, callers in unique((1, threads)),
            repeat in 1:(callers == 1 ? ONE_CALLER_REPEATS : 1)

            push!(SPACERS, Vector{UInt8}(undef, 2896 * (2 * pass + repeat) + 64 * length(SPACERS)))
            index = 2 * (pass - 1) + repeat
            for b in (isodd(pass) ? variants : reverse(variants))
                t = time_rounds(b, c, () -> operands(b, c, index), callers; rounds)
                t.allocated && error("$(backend_name(b)) allocates")
                @printf(io, "%s,%s,%s,%s,%s,%s,%s,%d,%d,%d,%d,%.4f,%.4f,%.4f,%.4f,%s\n", label,
                        mode, class, describe(c)..., backend_name(b), callers, pass, repeat,
                        t.batch, 1e6 * t.slowest_min, 1e6 * t.slowest_median,
                        1e6 * t.seconds_min, 1e6 * t.seconds_median, digests[(c, b)])
            end
            flush(io)
            length(SPACERS) > 64 && empty!(SPACERS)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && fit_main(ARGS)
