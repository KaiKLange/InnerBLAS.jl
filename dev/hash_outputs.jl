# Hash selected Level 1, Level 2 and Level 3 kernels over a grid of element
# types, algorithms, flags, layouts, scalar kinds and sizes, with Inf and NaN
# inputs, so that two checkouts can be compared bit for bit: a change that
# keeps the arithmetic gives identical hashes, and a changed hash
# names the case whose bits changed. Every NaN is mapped to one bit pattern
# before hashing, because the sign and payload of an arithmetic NaN are not
# part of the contract.
#
# Usage, from the repository root:
#
#     julia --project=bench dev/hash_outputs.jl [out.tsv] [pattern...]
#     julia --project=bench dev/hash_outputs.jl --with-source out.tsv
#
# The second form runs the full catalogue and records the Git revision and
# working-tree fingerprint in the footer for cross-machine queue verification.
#
# The bench environment has StableRNGs and loads InnerBLAS from the checkout.
# Each line of the output is a case name and the SHA-256 of its outputs; a
# case whose call raises is recorded with the type and the first line of the
# exception. The last line is the hash of all lines and the number of cases.
# Patterns are regular expressions that select the cases by name. Compare
# two checkouts with `diff` of their outputs. A case name states the kernel,
# element type, algorithm, flags, scalar kinds, input kind, layouts and sizes,
# in that order. The inputs are the same on every machine; the selection of
# the tuned profile is not, so `Tuned()` is not a case. The time of each
# kernel goes to standard error.
#
# Each case is a runner function with its arguments, not a closure, so that
# the cases of one kernel share the specializations of their argument types.
# Disjoint name patterns, such as '^gemv' and '^trsm', can split compilation
# across processes. Compare their output lines by case name; the final digest
# depends on which cases each process selected.
#
# Beyond the four BLAS types on small sizes, the grid has the cases of the
# profiles of every register file of `GEMM_TILES` (`gemm_profile`), so that
# the claim that the same parameters give the same bits on every machine is
# checked for tiles wider than the host's registers; products, rank-k updates
# and solves with `k` and orders of about 300, more than one `PROFILE_KC`
# block of the packed drivers and more than one block of rows of `A`; and
# Float16, ComplexF16 and BFloat16 storage computed in Float32 (`Widened`),
# with inputs scaled so that results fall in the subnormal range of the
# storage type (scale `t`) or not (scale `u`). dev/digests/README.md states
# how the digests of a commit are stored and compared.

# Capture source identity before loading the package whose code will run.
module DigestSource
using SHA
include(joinpath(@__DIR__, "..", "bench", "source.jl"))
end
const DIGEST_SOURCE_AT_LOAD = if abspath(PROGRAM_FILE) == @__FILE__() &&
                                 !isempty(ARGS) && first(ARGS) == "--with-source"
    DigestSource.git_state()
end

using InnerBLAS
using BFloat16s
using LinearAlgebra
using SHA
using StableRNGs

const IB = InnerBLAS
const SEED = 20261015

# Generic layouts: arrays that are not strided.
struct GenericVector{T} <: AbstractVector{T}
    data::Vector{T}
end
Base.size(v::GenericVector) = size(v.data)
Base.getindex(v::GenericVector, i::Int) = v.data[i]
Base.setindex!(v::GenericVector, x, i::Int) = (v.data[i] = x; v)
struct GenericMatrix{T} <: AbstractMatrix{T}
    data::Matrix{T}
end
Base.size(A::GenericMatrix) = size(A.data)
Base.getindex(A::GenericMatrix, i::Int, j::Int) = A.data[i, j]
Base.setindex!(A::GenericMatrix, x, i::Int, j::Int) = (A.data[i, j] = x; A)

# Random values from one stream: for a complex type, independent normal
# parts.
function draw(rng, ::Type{T}, dims...) where {T}
    T <: Real && return randn(rng, T, dims...)
    R = real(T)
    return T.(randn(rng, R, dims...), randn(rng, R, dims...))
end

# A copy of a vector or matrix in the named layout.
function layout_copy(name::AbstractString, x::AbstractVector{T}) where {T}
    n = length(x)
    name == "contiguous" && return collect(x)
    name == "generic" && return GenericVector(collect(x))
    if name == "stride2"
        s = zeros(T, 2n + 1); v = view(s, 1:2:(2n - 1))
    elseif name == "offset1"
        s = zeros(T, n + 1); v = view(s, 2:(n + 1))
    elseif name == "reversed"
        s = zeros(T, n); v = view(s, n:-1:1)
    else
        error("unknown vector layout $name")
    end
    copyto!(v, x)
    return v
end
function layout_copy(name::AbstractString, A::AbstractMatrix{T}) where {T}
    m, n = size(A)
    name == "contiguous" && return collect(A)
    name == "generic" && return GenericMatrix(collect(A))
    if name == "submatrix"
        P = zeros(T, m + 3, n + 2); V = view(P, 2:(m + 1), 2:(n + 1))
    elseif name == "rowstride2"
        P = zeros(T, 2m + 1, n); V = view(P, 1:2:(2m - 1), :)
    else
        error("unknown matrix layout $name")
    end
    copyto!(V, A)
    return V
end
const VECTOR_LAYOUTS = ("contiguous", "stride2", "offset1", "reversed", "generic")
const MATRIX_LAYOUTS = ("contiguous", "submatrix", "rowstride2", "generic")

# Exceptional variants of an operand: Inf at the first entry and -Inf at the
# middle one, or NaN at the last; for a complex type the second value goes
# into the imaginary part.
function exceptional(A::AbstractArray{T}, kind::AbstractString) where {T}
    B = copy(A)
    (isempty(B) || kind == "finite") && return B
    n = length(B)
    R = real(T)
    if kind == "inf"
        B[1] = T(R(Inf))
        mid = cld(n, 2)
        B[mid] = T <: Complex ? T(real(B[mid]), R(-Inf)) : T(R(-Inf))
    elseif kind == "nan"
        B[n] = T(R(NaN))
        n > 1 && T <: Complex && (B[1] = T(real(B[1]), R(NaN)))
    else
        error("unknown input kind $kind")
    end
    return B
end
const INPUT_KINDS = ("finite", "inf", "nan")

# The scalars of each kind for element type `T`: zero, one, another real
# value, and for a complex type a complex value.
function scalars(::Type{T}) where {T}
    R = real(T)
    s = Any[zero(R), one(R), R(0.75)]
    T <: Complex && push!(s, T(0.5, -0.25))
    return s
end
scalar_name(a::Real) = iszero(a) ? "0" : isone(a) ? "1" : "r"
scalar_name(a::Complex) = "c"
# The pairs (α, β) of a product or update: every pair of kinds on the
# default algorithm with contiguous finite operands, and otherwise the kind
# that the type adds last with β of each kind.
function scalar_pairs(::Type{T}, default_only::Bool) where {T}
    s = scalars(T)
    default_only || return [(α, β) for α in s for β in s]
    return [(s[end], β) for β in s]
end

# The output of a product or update: NaN-filled when `β == 0`, which the
# kernel must not read, and a copy of `y` otherwise.
output(β, y::AbstractArray{T}) where {T} = iszero(β) ? fill(T(real(T)(NaN)), size(y)) : copy(y)

# Hashing. Every NaN maps to the quiet NaN of its type with a positive sign.
canonical(a::Real) = isnan(a) ? typeof(a)(NaN) : a
canonical(a::Complex) = typeof(a)(canonical(real(a)), canonical(imag(a)))
canonical(a::Integer) = a
canonicalize!(v) = map!(canonical, v, v)
# LLVM on AArch64 with SVE cannot always lower a vector select on bfloat.
# Work on the stored bits so that only NaNs change, including in subnormal
# arithmetic modes. A magnitude above the encoding of infinity is a NaN.
function canonicalize!(v::Array{Core.BFloat16})
    bits = reinterpret(UInt16, vec(v))
    nan = reinterpret(UInt16, Core.BFloat16(NaN))
    for i in eachindex(bits)
        (bits[i] & 0x7fff) > 0x7f80 && (bits[i] = nan)
    end
    return v
end
function feed!(ctx, x::AbstractArray{T}) where {T<:Number}
    v = collect(T, x)
    canonicalize!(v)
    update!(ctx, reinterpret(UInt8, vec(v)))
    return nothing
end
feed!(ctx, x::Number) = feed!(ctx, [x])
feed!(ctx, x::Tuple) = foreach(v -> feed!(ctx, v), x)

# Run the case and return the hash of its outputs, or the exception.
function case_hash(f, args)
    ctx = SHA256_CTX()
    try
        feed!(ctx, f(args...))
    catch e
        message = first(split(sprint(showerror, e), '\n'))
        return "error:" * string(nameof(typeof(e))) * ":" * first(message, 120)
    end
    return bytes2hex(digest!(ctx))
end

# Runners. Each copies its operands into the named layouts, calls the kernel
# and returns the values to hash.
run_reduce(f, lay, x, alg) = f(layout_copy(lay, x), alg)
run_dot(f, lay, x, y, alg) = f(layout_copy(lay, x), layout_copy(lay, y), alg)
run_copy(lay, x, y, alg) = (v = layout_copy(lay, y); IB.copy!(v, layout_copy(lay, x), alg); v)
function run_swap(lay, x, y, alg)
    u, v = layout_copy(lay, x), layout_copy(lay, y)
    IB.swap!(u, v, alg)
    return (u, v)
end
function run_rot(lay, x, y, c, s, alg)
    u, v = layout_copy(lay, x), layout_copy(lay, y)
    IB.rot!(u, v, c, s, alg)
    return (u, v)
end
run_fill(lay, x, α, alg) = (v = layout_copy(lay, x); IB.fill!(v, α, alg); v)
run_scal(lay, x, α, alg) = (v = layout_copy(lay, x); IB.scal!(α, v, alg); v)
run_axpy(lay, x, y, α, alg) = (v = layout_copy(lay, y); IB.axpy!(α, layout_copy(lay, x), v, alg); v)
function run_axpby(lay, x, y, α, β, alg)
    v = layout_copy(lay, output(β, y))
    IB.axpby!(α, layout_copy(lay, x), β, v, alg)
    return v
end
run_rotg(a, b) = IB.rotg(a, b)
function run_gemv(trans, lay, vlay, α, A, x, β, y, alg)
    v = layout_copy(vlay, output(β, y))
    IB.gemv!(trans, α, layout_copy(lay, A), layout_copy(vlay, x), β, v, alg)
    return v
end
function run_gemv_columns(α, A, x, β, y)
    T = eltype(A)
    ws = zeros(UInt8, IB.gemv_workspace_size(T, size(A)...))
    v = output(β, y)
    IB.gemv!('N', α, A, x, β, v, ws)
    return v
end
wrapped(trans, A) = trans == 'N' ? A : trans == 'T' ? transpose(A) : adjoint(A)
function run_gemv_wrapper(trans, α, A, x, β, y)
    v = output(β, y)
    IB.gemv!(α, wrapped(trans, A), x, β, v)
    return v
end
function run_ger(f, lay, vlay, α, x, y, A, alg)
    M = layout_copy(lay, A)
    f(α, layout_copy(vlay, x), layout_copy(vlay, y), M, alg)
    return M
end
function run_triangular(f, uplo, trans, diag, lay, vlay, A, x, alg)
    v = layout_copy(vlay, x)
    f(uplo, trans, diag, layout_copy(lay, A), v, alg)
    return v
end
function run_gemm(ta, tb, lay, α, A, B, β, C, alg)
    T = eltype(C)
    m, n = size(C)
    k = ta == 'N' ? size(A, 2) : size(A, 1)
    ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
    M = layout_copy(lay, output(β, C))
    IB.gemm!(ta, tb, α, layout_copy(lay, A), layout_copy(lay, B), β, M, ws, alg)
    return M
end
function run_gemm_wrapper(ta, tb, α, A, B, β, C)
    M = output(β, C)
    IB.gemm!(α, wrapped(ta, A), wrapped(tb, B), β, M)
    return M
end
function run_rank_k(f, uplo, trans, lay, α, A, β, C, alg)
    T = eltype(C)
    n = size(C, 1)
    k = trans == 'N' ? size(A, 2) : size(A, 1)
    ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
    M = layout_copy(lay, output(β, C))
    f(uplo, trans, α, layout_copy(lay, A), β, M, ws, alg)
    return M
end
function run_trsm(side, uplo, trans, diag, lay, α, A, B, alg)
    T = eltype(B)
    m, n = size(B)
    ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg))
    M = layout_copy(lay, B)
    IB.trsm!(side, uplo, trans, diag, α, layout_copy(lay, A), M, ws, alg)
    return M
end

# The algorithms of each level for element type `T`, with names.
function vector_algorithms(f, args...)
    default = IB.default_algorithm(f, args...)
    algs = Any["reference" => IB.Reference(), "default" => default]
    if default isa IB.Vectorized
        W, U = typeof(default).parameters
        push!(algs, "vectorized_w$(W)_u1" => IB.Vectorized{W,1}())
        W > 1 && push!(algs, "vectorized_w$(W ÷ 2)_u$(U)" => IB.Vectorized{W ÷ 2,U}())
    elseif default isa IB.Streaming
        W, U = typeof(default).parameters
        push!(algs, "vectorized_w$(W)_u$(U)" => IB.Vectorized{W,U}())
        push!(algs, "streaming_min64" => IB.Streaming{W,U}(64))
    end
    return algs
end
function gemm_algorithms(::Type{T}) where {T}
    default = IB.default_algorithm(IB.gemm!, zeros(T, 1, 1), zeros(T, 1, 1), zeros(T, 1, 1))
    algs = Any["reference" => IB.Reference(), "default" => default]
    if default isa IB.BySize
        push!(algs, "unpacked" => default.unpacked, "packed" => default.packed)
        neon = IB.gemm_profile(T, :neon)
        push!(algs, "neon_unpacked" => neon.unpacked, "neon_packed" => neon.packed)
    end
    return algs
end
function rank_k_algorithms(f, ::Type{T}) where {T}
    default = IB.default_algorithm(f, zeros(T, 1, 1), zeros(T, 1, 1))
    algs = Any["reference" => IB.Reference(), "default" => default]
    default isa IB.BySize && push!(algs, "packed" => default.packed,
                                  "neon" => IB.gemm_profile(T, :neon).unpacked)
    return algs
end
function trsm_algorithms(::Type{T}) where {T}
    default = IB.default_algorithm(IB.trsm!, zeros(T, 1, 1), zeros(T, 1, 1))
    algs = Any["reference" => IB.Reference(), "default" => default]
    default isa IB.Sided &&
        push!(algs, "packed" => IB.Sided(default.left.packed, default.right.packed),
              "unpacked" => IB.Sided(default.left.unpacked, default.right.unpacked))
    return algs
end

const TYPES = (Float32, Float64, ComplexF32, ComplexF64)
const LENGTHS = (0, 1, 7, 33, 100, 257)
const PRODUCT_SIZES = ((1, 1, 1), (5, 3, 4), (33, 17, 20), (70, 66, 67))
const TRIANGLE_SIZES = (1, 5, 33, 70)

const cases = Tuple{String,Function,Tuple}[]
add!(name, f, args...) = push!(cases, (name, f, args))
alpha_name(a) = "a$(scalar_name(a))"
pair_name(α, β) = "a$(scalar_name(α))_b$(scalar_name(β))"

function level1_cases!()
    for T in TYPES, n in LENGTHS
        rng = StableRNG(SEED)
        tn = string(T)
        x0, y0 = draw(rng, T, n), draw(rng, T, n)
        c, s = real(T)(0.6), T <: Complex ? T(0.8, 0.1) : T(0.8)
        for kind in INPUT_KINDS, lay in VECTOR_LAYOUTS
            # Every algorithm with finite contiguous operands; the default
            # otherwise.
            default_only = !(kind == "finite" && lay == "contiguous")
            x = exceptional(x0, kind)
            y = y0
            tail = "$(kind)_$(lay)_n$(n)"
            for (f, name) in ((IB.dot, "dot"), (IB.dotc, "dotc"), (IB.dotu, "dotu")),
                (an, alg) in vector_algorithms(IB.dotc, x, y)

                default_only && an != "default" && continue
                add!("$(name)_$(tn)_$(an)_$(tail)", run_dot, f, lay, x, y, alg)
            end
            for (f, name) in ((IB.nrm2, "nrm2"), (IB.asum, "asum"), (IB.iamax, "iamax")),
                (an, alg) in vector_algorithms(f, x)

                default_only && an != "default" && continue
                add!("$(name)_$(tn)_$(an)_$(tail)", run_reduce, f, lay, x, alg)
            end
            for (an, alg) in vector_algorithms(IB.copy!, y, x)
                default_only && an != "default" && continue
                add!("copy!_$(tn)_$(an)_$(tail)", run_copy, lay, x, y, alg)
            end
            for (an, alg) in vector_algorithms(IB.swap!, x, y)
                default_only && an != "default" && continue
                add!("swap!_$(tn)_$(an)_$(tail)", run_swap, lay, x, y, alg)
            end
            for (an, alg) in vector_algorithms(IB.rot!, x, y)
                default_only && an != "default" && continue
                add!("rot!_$(tn)_$(an)_$(tail)", run_rot, lay, x, y, c, s, alg)
            end
            for α in scalars(T)
                for (an, alg) in vector_algorithms(IB.fill!, x)
                    default_only && an != "default" && continue
                    add!("fill!_$(tn)_$(an)_$(alpha_name(α))_$(tail)", run_fill, lay, x, α, alg)
                end
                for (an, alg) in vector_algorithms(IB.scal!, x)
                    default_only && an != "default" && continue
                    add!("scal!_$(tn)_$(an)_$(alpha_name(α))_$(tail)", run_scal, lay, x, α, alg)
                end
                for (an, alg) in vector_algorithms(IB.axpy!, x, y)
                    default_only && an != "default" && continue
                    add!("axpy!_$(tn)_$(an)_$(alpha_name(α))_$(tail)", run_axpy, lay, x, y, α,
                         alg)
                end
            end
            for (α, β) in scalar_pairs(T, default_only),
                (an, alg) in vector_algorithms(IB.axpby!, x, y)

                default_only && an != "default" && continue
                add!("axpby!_$(tn)_$(an)_$(pair_name(α, β))_$(tail)", run_axpby, lay, x, y, α,
                     β, alg)
            end
        end
        n == 1 && for (a, b) in ((x0[1], y0[1]), (zero(T), y0[1]), (x0[1], zero(T)),
                                 (zero(T), zero(T)))
            add!("rotg_$(tn)_$(iszero(a) ? 0 : 1)$(iszero(b) ? 0 : 1)", run_rotg, a, b)
        end
    end
end

function level2_cases!()
    for T in TYPES, (m, n, _) in PRODUCT_SIZES
        rng = StableRNG(SEED)
        tn = string(T)
        A0 = draw(rng, T, m, n)
        x0, y0 = draw(rng, T, n), draw(rng, T, m)
        for kind in INPUT_KINDS, lay in MATRIX_LAYOUTS, vlay in VECTOR_LAYOUTS
            default_only = !(kind == "finite" && lay == "contiguous" && vlay == "contiguous")
            A = exceptional(A0, kind)
            tail = "$(kind)_$(lay)_$(vlay)_m$(m)_n$(n)"
            for (α, β) in scalar_pairs(T, default_only), trans in ('N', 'T', 'C')
                x, y = trans == 'N' ? (x0, y0) : (y0, x0)
                for (an, alg) in vector_algorithms(IB.gemv!, A, x, y)
                    default_only && an != "default" && continue
                    add!("gemv!_$(tn)_$(an)_$(trans)_$(pair_name(α, β))_$(tail)", run_gemv,
                         trans, lay, vlay, α, A, x, β, y, alg)
                end
                default_only && continue
                add!("gemv!_$(tn)_default_$(trans)_wrapper_$(pair_name(α, β))_$(tail)",
                     run_gemv_wrapper, trans, α, A, x, β, y)
            end
            for α in scalars(T), (f, name) in ((IB.ger!, "ger!"), (IB.geru!, "geru!"),
                                                (IB.gerc!, "gerc!"))
                for (an, alg) in vector_algorithms(f, y0, x0, A)
                    default_only && an != "default" && continue
                    add!("$(name)_$(tn)_$(an)_$(alpha_name(α))_$(tail)", run_ger, f, lay, vlay,
                         α, y0, x0, A, alg)
                end
            end
        end
    end
    # The column form of gemv!('N'): a matrix of at least GEMV_COLUMNS_BYTES
    # with a workspace.
    for T in TYPES
        rng = StableRNG(SEED)
        tn = string(T)
        m = 512
        n = (1 << 20) ÷ (m * sizeof(T)) + 8
        A, x, y = draw(rng, T, m, n), draw(rng, T, n), draw(rng, T, m)
        for (α, β) in scalar_pairs(T, false)
            add!("gemv!_$(tn)_default_N_columns_$(pair_name(α, β))_finite_contiguous_m$(m)_n$(n)",
                 run_gemv_columns, α, A, x, β, y)
        end
    end
    # Triangular solves and products.
    for T in TYPES, n in TRIANGLE_SIZES
        rng = StableRNG(SEED)
        tn = string(T)
        A0 = draw(rng, T, n, n) + n * I
        x0 = draw(rng, T, n)
        for kind in INPUT_KINDS, lay in MATRIX_LAYOUTS, vlay in VECTOR_LAYOUTS
            default_only = !(kind == "finite" && lay == "contiguous" && vlay == "contiguous")
            A = exceptional(A0, kind)
            tail = "$(kind)_$(lay)_$(vlay)_n$(n)"
            for (f, name) in ((IB.trsv!, "trsv!"), (IB.trmv!, "trmv!")),
                uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N'),
                (an, alg) in vector_algorithms(f, A, x0)

                default_only && an != "default" && continue
                add!("$(name)_$(tn)_$(an)_$(uplo)$(trans)$(diag)_$(tail)", run_triangular, f,
                     uplo, trans, diag, lay, vlay, A, x0, alg)
            end
        end
    end
end

function level3_cases!()
    for T in TYPES, (m, n, k) in PRODUCT_SIZES
        rng = StableRNG(SEED)
        tn = string(T)
        A0, At0 = draw(rng, T, m, k), draw(rng, T, k, m)
        B0, Bt0 = draw(rng, T, k, n), draw(rng, T, n, k)
        C0 = draw(rng, T, m, n)
        for kind in INPUT_KINDS, lay in MATRIX_LAYOUTS
            default_only = !(kind == "finite" && lay == "contiguous")
            tail = "$(kind)_$(lay)_m$(m)_n$(n)_k$(k)"
            A, At = exceptional(A0, kind), exceptional(At0, kind)
            for (α, β) in scalar_pairs(T, default_only), ta in ('N', 'T', 'C'),
                tb in ('N', 'T', 'C')

                a = ta == 'N' ? A : At
                b = tb == 'N' ? B0 : Bt0
                for (an, alg) in gemm_algorithms(T)
                    default_only && an != "default" && continue
                    add!("gemm!_$(tn)_$(an)_$(ta)$(tb)_$(pair_name(α, β))_$(tail)", run_gemm, ta,
                         tb, lay, α, a, b, β, C0, alg)
                end
                default_only && continue
                add!("gemm!_$(tn)_default_$(ta)$(tb)_wrapper_$(pair_name(α, β))_$(tail)",
                     run_gemm_wrapper, ta, tb, α, a, b, β, C0)
            end
        end
    end
    # Rank-k updates: C is n × n, A is n × k or k × n. syrk! takes 'N' and
    # 'T', herk! 'N' and 'C' with real scalars.
    for T in TYPES, (n, k) in ((1, 1), (5, 4), (33, 20), (70, 67))
        rng = StableRNG(SEED)
        tn = string(T)
        A0, At0 = draw(rng, T, n, k), draw(rng, T, k, n)
        C0 = draw(rng, T, n, n)
        for kind in INPUT_KINDS, lay in MATRIX_LAYOUTS
            default_only = !(kind == "finite" && lay == "contiguous")
            tail = "$(kind)_$(lay)_n$(n)_k$(k)"
            A, At = exceptional(A0, kind), exceptional(At0, kind)
            for (f, name, flags, S) in ((IB.syrk!, "syrk!", ('N', 'T'), T),
                                        (IB.herk!, "herk!", ('N', 'C'), real(T))),
                (α, β) in scalar_pairs(S, default_only), uplo in ('U', 'L'), trans in flags

                a = trans == 'N' ? A : At
                for (an, alg) in rank_k_algorithms(f, T)
                    default_only && an != "default" && continue
                    add!("$(name)_$(tn)_$(an)_$(uplo)$(trans)_$(pair_name(α, β))_$(tail)",
                         run_rank_k, f, uplo, trans, lay, α, a, β, C0, alg)
                end
            end
        end
    end
    # Triangular solves with a matrix right-hand side.
    for T in TYPES, (m, n) in ((1, 1), (5, 3), (33, 17), (70, 66))
        rng = StableRNG(SEED)
        tn = string(T)
        AL0 = draw(rng, T, m, m) + m * I
        AR0 = draw(rng, T, n, n) + n * I
        B0 = draw(rng, T, m, n)
        for kind in INPUT_KINDS, lay in MATRIX_LAYOUTS
            default_only = !(kind == "finite" && lay == "contiguous")
            tail = "$(kind)_$(lay)_m$(m)_n$(n)"
            AL, AR = exceptional(AL0, kind), exceptional(AR0, kind)
            for α in (default_only ? scalars(T)[end:end] : scalars(T)), side in ('L', 'R'),
                uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N'),
                (an, alg) in trsm_algorithms(T)

                default_only && an != "default" && continue
                add!("trsm!_$(tn)_$(an)_$(side)$(uplo)$(trans)$(diag)_$(alpha_name(α))_$(tail)",
                     run_trsm, side, uplo, trans, diag, lay, α, side == 'L' ? AL : AR, B0, alg)
            end
        end
    end
end

# The profiles of the register files of `GEMM_TILES`. The `:neon` profile
# also has the older cases named `neon_*` above.
const REGISTER_FILES = (:avx512, :avx2, :neon)
# The flags of the products and solves of the profile and large cases: both
# real flags, and for a complex type also a conjugated operand.
product_flags(::Type{T}) where {T} =
    T <: Complex ? (('N', 'N'), ('T', 'N'), ('N', 'C'), ('C', 'T')) :
    (('N', 'N'), ('T', 'N'), ('N', 'T'), ('T', 'T'))
solve_flags(::Type{T}) where {T} = T <: Complex ? ('N', 'C') : ('N', 'T')
function profile_gemm_algorithms(::Type{T}, files) where {T}
    algs = Any[]
    for file in files
        p = IB.gemm_profile(T, file)
        push!(algs, "$(file)_unpacked" => p.unpacked, "$(file)_packed" => p.packed,
              "$(file)_bysize" => p.bysize)
    end
    return algs
end

# The profiles of the register files on the small sizes: products, rank-k
# updates and solves with finite contiguous operands, with the last kind of
# scalar.
function profile_cases!()
    files = filter(!=(:neon), REGISTER_FILES)
    for T in TYPES, (m, n, k) in PRODUCT_SIZES
        rng = StableRNG(SEED)
        tn = string(T)
        A0, At0 = draw(rng, T, m, k), draw(rng, T, k, m)
        B0, Bt0 = draw(rng, T, k, n), draw(rng, T, n, k)
        C0 = draw(rng, T, m, n)
        α, β = scalars(T)[end], scalars(T)[end]
        tail = "finite_contiguous_m$(m)_n$(n)_k$(k)"
        for (ta, tb) in product_flags(T), (an, alg) in profile_gemm_algorithms(T, files)
            a = ta == 'N' ? A0 : At0
            b = tb == 'N' ? B0 : Bt0
            add!("gemm!_$(tn)_$(an)_$(ta)$(tb)_$(pair_name(α, β))_$(tail)", run_gemm, ta, tb,
                 "contiguous", α, a, b, β, C0, alg)
        end
    end
    for T in TYPES, (n, k) in ((5, 4), (33, 20), (70, 67))
        rng = StableRNG(SEED)
        tn = string(T)
        A0, At0 = draw(rng, T, n, k), draw(rng, T, k, n)
        C0 = draw(rng, T, n, n)
        tail = "finite_contiguous_n$(n)_k$(k)"
        for (f, name, flags, S) in ((IB.syrk!, "syrk!", ('N', 'T'), T),
                                    (IB.herk!, "herk!", ('N', 'C'), real(T))),
            uplo in ('U', 'L'), trans in flags, file in files,
            (an, alg) in ("$(file)_unpacked" => IB.gemm_profile(T, file).unpacked,
                          "$(file)_packed" => IB.gemm_profile(T, file).packed)

            α, β = scalars(S)[end], scalars(S)[end]
            add!("$(name)_$(tn)_$(an)_$(uplo)$(trans)_$(pair_name(α, β))_$(tail)", run_rank_k,
                 f, uplo, trans, "contiguous", α, trans == 'N' ? A0 : At0, β, C0, alg)
        end
    end
    for T in TYPES, (m, n) in ((5, 3), (33, 17), (70, 66))
        rng = StableRNG(SEED)
        tn = string(T)
        AL, AR = draw(rng, T, m, m) + m * I, draw(rng, T, n, n) + n * I
        B0 = draw(rng, T, m, n)
        α = scalars(T)[end]
        tail = "finite_contiguous_m$(m)_n$(n)"
        for side in ('L', 'R'), uplo in ('U', 'L'), trans in solve_flags(T), diag in ('U', 'N'),
            file in REGISTER_FILES

            add!("trsm!_$(tn)_$(file)_trsm_$(side)$(uplo)$(trans)$(diag)_$(alpha_name(α))_$(tail)",
                 run_trsm, side, uplo, trans, diag, "contiguous", α, side == 'L' ? AL : AR, B0,
                 IB.gemm_profile(T, file).trsm)
        end
    end
end

# Products, rank-k updates and solves of order about 300 with `k = 300`:
# two blocks of `PROFILE_KC = 256` steps in the packed drivers, and more than
# one block of rows of `A`, with the default algorithm, its packed and
# unpacked parts and the profiles of every register file.
const LARGE_PRODUCT = (300, 280, 300)
const LARGE_ORDER = 300
function large_cases!()
    for T in TYPES
        rng = StableRNG(SEED)
        tn = string(T)
        m, n, k = LARGE_PRODUCT
        A0, At0 = draw(rng, T, m, k), draw(rng, T, k, m)
        B0, Bt0 = draw(rng, T, k, n), draw(rng, T, n, k)
        C0 = draw(rng, T, m, n)
        s = scalars(T)
        tail = "finite_contiguous_m$(m)_n$(n)_k$(k)"
        # gemm_algorithms has the unpacked and packed algorithms of `:neon`.
        algs = unique(first, [gemm_algorithms(T); profile_gemm_algorithms(T, REGISTER_FILES)])
        for (ta, tb) in product_flags(T), (α, β) in ((s[end], s[end]), (s[end], s[1])),
            (an, alg) in algs

            add!("gemm!_$(tn)_$(an)_$(ta)$(tb)_$(pair_name(α, β))_$(tail)", run_gemm, ta, tb,
                 "contiguous", α, ta == 'N' ? A0 : At0, tb == 'N' ? B0 : Bt0, β, C0, alg)
        end
        n = k = LARGE_ORDER
        A0, At0 = draw(rng, T, n, k), draw(rng, T, k, n)
        C0 = draw(rng, T, n, n)
        tail = "finite_contiguous_n$(n)_k$(k)"
        for (f, name, flags, S) in ((IB.syrk!, "syrk!", ('N', 'T'), T),
                                    (IB.herk!, "herk!", ('N', 'C'), real(T))),
            uplo in ('U', 'L'), trans in flags,
            (an, alg) in [rank_k_algorithms(f, T);
                          ["$(file)_packed" => IB.gemm_profile(T, file).packed
                           for file in REGISTER_FILES]]

            α, β = scalars(S)[end], scalars(S)[end]
            add!("$(name)_$(tn)_$(an)_$(uplo)$(trans)_$(pair_name(α, β))_$(tail)", run_rank_k,
                 f, uplo, trans, "contiguous", α, trans == 'N' ? A0 : At0, β, C0, alg)
        end
        m, n = LARGE_ORDER, LARGE_PRODUCT[2]
        AL, AR = draw(rng, T, m, m) + m * I, draw(rng, T, n, n) + n * I
        B0 = draw(rng, T, m, n)
        α = s[end]
        tail = "finite_contiguous_m$(m)_n$(n)"
        algs = [trsm_algorithms(T);
                ["$(file)_trsm" => IB.gemm_profile(T, file).trsm for file in REGISTER_FILES]]
        for side in ('L', 'R'), uplo in ('U', 'L'), trans in solve_flags(T), (an, alg) in algs
            add!("trsm!_$(tn)_$(an)_$(side)$(uplo)$(trans)N_$(alpha_name(α))_$(tail)", run_trsm,
                 side, uplo, trans, 'N', "contiguous", α, side == 'L' ? AL : AR, B0, alg)
        end
    end
end

# Storage in Float16, ComplexF16 and BFloat16 computed in Float32 or
# ComplexF32 (`Widened{Float32}`). The inputs are drawn in the compute type
# and rounded to the storage type here, BFloat16 by integer rounding to
# nearest even, so that they do not depend on the conversions of the host.
const HALF_TYPES = ((Float16, "Float16"), (ComplexF16, "ComplexF16"),
                    (Core.BFloat16, "BFloat16"))
function bf16(x::Float32)
    b = reinterpret(UInt32, x)
    isnan(x) && return reinterpret(Core.BFloat16, ((b >> 16) | 0x0040) % UInt16)
    return reinterpret(Core.BFloat16, ((b + 0x7fff + ((b >> 16) & 1)) >> 16) % UInt16)
end
to_storage(::Type{Core.BFloat16}, x::Float32) = bf16(x)
to_storage(::Type{T}, x) where {T} = T(x)
# The draws of `draw` in the compute type, multiplied by `scale`, a power of
# two, and rounded to the storage type `T`.
function half_draw(rng, ::Type{T}, scale, dims...) where {T}
    S = T <: Complex ? ComplexF32 : Float32
    return to_storage.(T, draw(rng, S, dims...) .* real(S)(scale))
end
# The scale `t` of an operand of a kernel whose result has degree `d` in the
# scaled operands: the product of `d` scaled values of size one is below the
# smallest normal number of the storage type, in the subnormal range of
# Float32 for BFloat16 and of Float16 for the Float16 types.
tiny_scale(::Type{Core.BFloat16}, d) = 2.0^-(132 ÷ d)
tiny_scale(::Type{T}, d) where {T} = 2.0^-(18 ÷ d)
half_scales(::Type{T}, d, kind) where {T} =
    kind == "finite" ? (("u", 1.0), ("t", tiny_scale(T, d))) : (("u", 1.0),)
compute_of(::Type{T}) where {T} = T <: Complex ? ComplexF32 : Float32
const W32 = IB.Widened{Float32}
# The widened algorithms of a kernel: over Reference, and over the default
# algorithm of the compute type where the kernel widens it (`vec`: a
# Vectorized default; `default`, `packed`, `unpacked`: the tiled drivers).
function widened_algorithms(f, ::Type{S}; tiled=false) where {S}
    algs = Any["w32ref" => W32(IB.Reference())]
    d = IB.default_algorithm(f, S)
    if tiled
        push!(algs, "w32default" => W32(d))
        d isa IB.BySize &&
            push!(algs, "w32packed" => W32(d.packed), "w32unpacked" => W32(d.unpacked))
        d isa IB.Sided && push!(algs, "w32packed" => W32(IB.Sided(d.left.packed, d.right.packed)))
    elseif d isa IB.Vectorized
        push!(algs, "w32vec" => W32(d))
    end
    return algs
end
function run_triangular_ws(f, uplo, trans, diag, lay, vlay, A, x, alg)
    v = layout_copy(vlay, x)
    ws = zeros(UInt8, IB.trsv_workspace_size(eltype(x), length(x), alg))
    f(uplo, trans, diag, layout_copy(lay, A), v, ws, alg)
    return v
end
function run_trmm(side, uplo, trans, diag, lay, α, A, B, alg)
    m, n = size(B)
    ws = zeros(UInt8, IB.trmm_workspace_size(eltype(B), side, m, n, alg))
    M = layout_copy(lay, B)
    IB.trmm!(side, uplo, trans, diag, α, layout_copy(lay, A), M, ws, alg)
    return M
end

const HALF_VECTOR_LAYOUTS = ("contiguous", "stride2")
const HALF_MATRIX_LAYOUTS = ("contiguous", "submatrix")
function half_cases!()
    for (T, tn) in HALF_TYPES
        S = compute_of(T)
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        # Level 1.
        for n in LENGTHS, kind in INPUT_KINDS, lay in HALF_VECTOR_LAYOUTS,
            (sn, scale) in half_scales(T, 1, kind)

            # The dots have degree 2, the updates degree 1.
            rng = StableRNG(SEED)
            x = exceptional(half_draw(rng, T, scale, n), kind)
            y = half_draw(rng, T, scale, n)
            dx = exceptional(half_draw(rng, T, sqrt(scale), n), kind)
            dy = half_draw(rng, T, sqrt(scale), n)
            c, s = 0.6f0, T <: Complex ? ComplexF32(0.8, 0.1) : 0.8f0
            tail = "$(kind)_$(lay)_n$(n)"
            for (f, name) in ((IB.dot, "dot"), (IB.dotc, "dotc"), (IB.dotu, "dotu")),
                (an, alg) in widened_algorithms(f, S)

                add!("$(name)_$(tn)_$(an)_$(sn)_$(tail)", run_dot, f, lay, dx, dy, alg)
            end
            for (f, name) in ((IB.nrm2, "nrm2"), (IB.asum, "asum"), (IB.iamax, "iamax"))
                add!("$(name)_$(tn)_w32ref_$(sn)_$(tail)", run_reduce, f, lay, x, W32(IB.Reference()))
            end
            alg = W32(IB.Reference())
            add!("rot!_$(tn)_w32ref_$(sn)_$(tail)", run_rot, lay, x, y, c, s, alg)
            for α in scalars(T)
                add!("scal!_$(tn)_w32ref_$(sn)_$(alpha_name(α))_$(tail)", run_scal, lay, x, α,
                     alg)
                add!("axpy!_$(tn)_w32ref_$(sn)_$(alpha_name(α))_$(tail)", run_axpy, lay, x, y,
                     α, alg)
            end
            for (α, β) in scalar_pairs(T, kind != "finite")
                add!("axpby!_$(tn)_w32ref_$(sn)_$(pair_name(α, β))_$(tail)", run_axpby, lay, x,
                     y, α, β, alg)
            end
        end
        # Level 2: gemv! and ger! have degree 2, the solves degree 1 in x.
        for (m, n, _) in PRODUCT_SIZES, kind in INPUT_KINDS, lay in HALF_MATRIX_LAYOUTS
            vlay = lay == "contiguous" ? "contiguous" : "stride2"
            for (sn, scale) in half_scales(T, 2, kind)
                rng = StableRNG(SEED)
                A = exceptional(half_draw(rng, T, scale, m, n), kind)
                x0, y0 = half_draw(rng, T, scale, n), half_draw(rng, T, scale, m)
                tail = "$(kind)_$(lay)_$(vlay)_m$(m)_n$(n)"
                for (α, β) in scalar_pairs(T, kind != "finite"), trans in flags
                    x, y = trans == 'N' ? (x0, y0) : (y0, x0)
                    for (an, alg) in widened_algorithms(IB.gemv!, S)
                        add!("gemv!_$(tn)_$(an)_$(sn)_$(trans)_$(pair_name(α, β))_$(tail)",
                             run_gemv, trans, lay, vlay, α, A, x, β, y, alg)
                    end
                end
                for α in scalars(T)
                    add!("ger!_$(tn)_w32ref_$(sn)_$(alpha_name(α))_$(tail)", run_ger, IB.ger!,
                         lay, vlay, α, y0, x0, A, W32(IB.Reference()))
                end
            end
        end
        for n in TRIANGLE_SIZES, kind in INPUT_KINDS, lay in HALF_MATRIX_LAYOUTS,
            (sn, scale) in half_scales(T, 1, kind)

            vlay = lay == "contiguous" ? "contiguous" : "stride2"
            rng = StableRNG(SEED)
            A = exceptional(to_storage.(T, draw(rng, S, n, n) + n * I), kind)
            x = half_draw(rng, T, scale, n)
            tail = "$(kind)_$(lay)_$(vlay)_n$(n)"
            for (f, name) in ((IB.trsv!, "trsv!"), (IB.trmv!, "trmv!")), uplo in ('U', 'L'),
                trans in flags, diag in ('U', 'N'), (an, alg) in widened_algorithms(f, S)

                add!("$(name)_$(tn)_$(an)_$(sn)_$(uplo)$(trans)$(diag)_$(tail)",
                     run_triangular_ws, f, uplo, trans, diag, lay, vlay, A, x, alg)
            end
        end
        # Level 3: products of degree 2, solves and triangular products of
        # degree 1 in B. The product with k = 300 runs two blocks of the
        # packed driver, each stored into C.
        for (m, n, k) in (PRODUCT_SIZES..., (33, 17, 300)), kind in INPUT_KINDS,
            lay in HALF_MATRIX_LAYOUTS, (sn, scale) in half_scales(T, 2, kind)

            rng = StableRNG(SEED)
            A0, At0 = half_draw(rng, T, scale, m, k), half_draw(rng, T, scale, k, m)
            B0, Bt0 = half_draw(rng, T, scale, k, n), half_draw(rng, T, scale, n, k)
            C0 = half_draw(rng, T, scale^2, m, n)
            A, At = exceptional(A0, kind), exceptional(At0, kind)
            tail = "$(kind)_$(lay)_m$(m)_n$(n)_k$(k)"
            for (α, β) in scalar_pairs(T, kind != "finite"), ta in flags, tb in flags,
                (an, alg) in widened_algorithms(IB.gemm!, S; tiled=true)

                add!("gemm!_$(tn)_$(an)_$(sn)_$(ta)$(tb)_$(pair_name(α, β))_$(tail)", run_gemm,
                     ta, tb, lay, α, ta == 'N' ? A : At, tb == 'N' ? B0 : Bt0, β, C0, alg)
            end
        end
        for (n, k) in ((5, 4), (33, 20), (33, 300)), kind in INPUT_KINDS,
            lay in HALF_MATRIX_LAYOUTS, (sn, scale) in half_scales(T, 2, kind)

            rng = StableRNG(SEED)
            A = exceptional(half_draw(rng, T, scale, n, k), kind)
            At = exceptional(half_draw(rng, T, scale, k, n), kind)
            C0 = half_draw(rng, T, scale^2, n, n)
            tail = "$(kind)_$(lay)_n$(n)_k$(k)"
            for (f, name, tflags) in ((IB.syrk!, "syrk!", ('N', 'T')),
                                      (IB.herk!, "herk!", ('N', 'C'))),
                (α, β) in scalar_pairs(real(T), kind != "finite"), uplo in ('U', 'L'),
                trans in tflags, (an, alg) in widened_algorithms(f, S; tiled=true)

                add!("$(name)_$(tn)_$(an)_$(sn)_$(uplo)$(trans)_$(pair_name(α, β))_$(tail)",
                     run_rank_k, f, uplo, trans, lay, α, trans == 'N' ? A : At, β, C0, alg)
            end
        end
        for (m, n) in ((5, 3), (33, 17), (70, 66)), kind in INPUT_KINDS,
            lay in HALF_MATRIX_LAYOUTS, (sn, scale) in half_scales(T, 1, kind)

            rng = StableRNG(SEED)
            AL = exceptional(to_storage.(T, draw(rng, S, m, m) + m * I), kind)
            AR = exceptional(to_storage.(T, draw(rng, S, n, n) + n * I), kind)
            B0 = half_draw(rng, T, scale, m, n)
            tail = "$(kind)_$(lay)_m$(m)_n$(n)"
            α = scalars(T)[end]
            for side in ('L', 'R'), uplo in ('U', 'L'), trans in flags, diag in ('U', 'N')
                A = side == 'L' ? AL : AR
                for (an, alg) in widened_algorithms(IB.trsm!, S; tiled=true)
                    add!("trsm!_$(tn)_$(an)_$(sn)_$(side)$(uplo)$(trans)$(diag)_" *
                         "$(alpha_name(α))_$(tail)", run_trsm, side, uplo, trans, diag, lay, α,
                         A, B0, alg)
                end
                for (an, alg) in widened_algorithms(IB.trmm!, S)
                    add!("trmm!_$(tn)_$(an)_$(sn)_$(side)$(uplo)$(trans)$(diag)_" *
                         "$(alpha_name(α))_$(tail)", run_trmm, side, uplo, trans, diag, lay, α,
                         A, B0, alg)
                end
            end
        end
    end
end

# Every kernel with array arguments has, for every element type, cases of
# every input kind, each with the layouts of its finite cases, so that a
# filter on the scalars cannot drop a kind or a layout of one kernel and
# type. The layout is the field after the input kind in the case name; rotg
# takes scalars only.
function check_coverage()
    layouts = Dict{Tuple{String,String},Set{String}}()
    for (name, _, _) in cases
        startswith(name, "rotg_") && continue
        m = match(r"^([^_]+_[^_]+)_.*_(finite|inf|nan)_([a-z0-9]+)_", name)
        m === nothing && error("no input kind and layout in the case name $name")
        push!(get!(layouts, (m[1], m[2]), Set{String}()), m[3])
    end
    for kernel in unique(first.(keys(layouts))), kind in INPUT_KINDS
        finite = get(layouts, (kernel, "finite"), Set{String}())
        length(finite) >= 2 || error("$kernel has finite cases of one layout only")
        get(layouts, (kernel, kind), Set{String}()) == finite ||
            error("the $kind cases of $kernel do not have the layouts of its finite cases")
    end
    return nothing
end

function main(args; source=nothing)
    source !== nothing && length(args) != 1 &&
        error("--with-source requires one output path and runs the full catalogue")
    patterns = [Regex(a) for a in args[2:end]]
    empty!(cases)
    level1_cases!()
    level2_cases!()
    level3_cases!()
    profile_cases!()
    large_cases!()
    half_cases!()
    allunique(first.(cases)) || error("duplicate case names")
    check_coverage()
    grid = isempty(patterns) ? cases :
           Iterators.filter(c -> any(p -> occursin(p, first(c)), patterns), cases)
    isempty(args) && return write_digest(stdout, grid, source)
    # Publish a complete file. A failed run leaves the preceding digest available.
    mktemp(dirname(abspath(args[1]))) do temporary, io
        write_digest(io, grid, source)
        close(io)
        Base.Filesystem.rename(temporary, args[1])
    end
    return nothing
end

function write_digest(out, grid, source)
    all = SHA256_CTX()
    count = 0
    seconds = Dict{String,Float64}()
    counts = Dict{String,Int}()
    for (name, f, fargs) in grid
        t = time()
        line = name * '\t' * case_hash(f, fargs)
        kernel = first(split(name, '_'))
        seconds[kernel] = get(seconds, kernel, 0.0) + (time() - t)
        counts[kernel] = get(counts, kernel, 0) + 1
        update!(all, codeunits(line * '\n'))
        println(out, line)
        count += 1
    end
    if source !== nothing && DigestSource.git_state() != source
        error("source changed during digest generation; rerun in a fresh output file")
    end
    identity = source === nothing ? "" :
               source.commit * "\t" * (source.dirty ? source.diff_hash : "clean") * "\t"
    println(out, "all\t", bytes2hex(digest!(all)), "\t", identity, count, " cases")
    for kernel in sort!(collect(keys(seconds)); by=k -> -seconds[k])
        println(stderr, rpad(kernel, 8), lpad(counts[kernel], 8), " cases",
                lpad(round(seconds[kernel]; digits=1), 8), " s")
    end
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__()
    DIGEST_SOURCE_AT_LOAD === nothing ? main(ARGS) : main(ARGS[2:end]; source=DIGEST_SOURCE_AT_LOAD)
end
