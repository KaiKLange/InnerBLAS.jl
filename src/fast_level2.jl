# Resolve after flag parsing so wrapper and character forms share selection.
function gemv_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                       x::AbstractVector, beta::Number, y::AbstractVector,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:gemv!, A, x, y)
    m, n = check_gemv_dims(flag, A, x, y)
    T = promote_type(eltype(A), eltype(x), eltype(y))
    ws === nothing || check_workspace(:gemv!, ws, gemv_workspace_size(T, m, n, alg))
    d = default_algorithm(gemv!, A, x, y)
    return gemv_checked!(flag, alpha, A, x, beta, y, ws,
                         fast_peeled(d, peel_size(gemv!, d, flag, A)), true)
end

function symv_checked!(kernel::Symbol, herm::Val, uplo::UpLo, alpha::Number,
                       A::AbstractMatrix, x::AbstractVector, beta::Number,
                       y::AbstractVector, ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(kernel, A, x, y)
    n = check_symv_dims(kernel, A, x, y)
    T = promote_type(eltype(A), eltype(x), eltype(y))
    ws === nothing || check_workspace(kernel, ws, symv_workspace_size(T, n, alg))
    f = herm === Val(true) ? hemv! : symv!
    d = default_algorithm(f, A, x, y)
    alg = n <= fast_symv_default_order(T, uplo) ? d : fused_symv(d, T)
    return symv_checked!(kernel, herm, uplo, alpha, A, x, beta, y, ws, alg)
end

"""
    FAST_SYMV_DEFAULT_ORDERS

The orders up to which `symv!` and `hemv!` with [`Fast`](@ref) keep the
default algorithm for a BLAS element type, for the upper and the lower
triangle; larger orders take `FusedSymv`. Full row blocks can still
beat fused columns when neighboring orders have expensive remainders.
Float32 keeps two complete 16-row blocks on AArch64 and x86-64. The
default has reference depth, within the Fast bound.
"""
const FAST_SYMV_DEFAULT_ORDERS = @static if Sys.ARCH === :x86_64
    (Float32=(upper=32, lower=32), Float64=(upper=16, lower=16),
     ComplexF32=(upper=64, lower=64), ComplexF64=(upper=16, lower=16))
else
    (Float32=Sys.ARCH === :aarch64 ? (upper=32, lower=32) : (upper=64, lower=80),
     Float64=(upper=24, lower=24),
     ComplexF32=(upper=64, lower=64), ComplexF64=(upper=16, lower=16))
end
@inline function fast_symv_default_order(::Type{T}, uplo::UpLo) where {T}
    is_blas_type(T) || return 0
    orders = type_entry(FAST_SYMV_DEFAULT_ORDERS, T)
    return uplo isa Upper ? orders.upper : orders.lower
end

function triangular_checked!(f::Union{typeof(trsv!),typeof(trmv!)}, upper::Bool,
                             flag::OpFlag, unit::Bool, A::AbstractMatrix,
                             x::AbstractVector, ws::Union{Workspace,Nothing}, alg::Fast)
    kernel = f === trsv! ? :trsv! : :trmv!
    check_arrays(kernel, A, x)
    n = check_triangular_dims(kernel, A, x)
    T = promote_type(eltype(A), eltype(x))
    ws === nothing || check_workspace(kernel, ws, trsv_workspace_size(T, n, alg))
    if ws !== nothing && !(flag isa NoTrans) && A isa StridedMatrix{T} &&
       x isa StridedVector{T} && is_blas_type(T) && stride(A, 1) == 1 &&
       stride(x, 1) != 1 && fast_copy_order(f, T, n)
        # A contiguous vector also admits the blocked transposed solve.
        check_result_type(kernel, T, x, :x)
        GC.@preserve ws begin
            offset = aligned_offset(UInt(pointer(ws)), 64)
            tmp = view(workspace_matrix(T, ws, offset, n, 1), :, 1)
            copyto!(tmp, x)
            triangular_checked!(f, upper, flag, unit, A, tmp, nothing, alg)
            copyto!(x, tmp)
        end
        return x
    end
    d = default_algorithm(f, A, x)
    narrow = fast_narrow(f, d, flag, n)
    f === trsv! &&
        return triangular_checked!(f, upper, flag, unit, A, x, ws, fast_trsv(narrow, flag))
    narrow === d || return triangular_checked!(f, upper, flag, unit, A, x, ws, narrow)
    return triangular_checked!(f, upper, flag, unit, A, x, ws,
                               fast_peeled(d, peel_size(f, d, flag, A)))
end

# Orders at which copying a strided vector was measured to gain. On x86-64
# they are those of the Xeon W-2145 at orders up to 1024: the copy took no
# longer in either triangle and step and less time in most, and a Float64
# solve above order 512 took 2 to 7% longer with it
# (bench/results/2026-12-03_xeon_small_rules). Elsewhere they are those of
# the M1.
@static if Sys.ARCH === :x86_64
    fast_copy_order(::typeof(trsv!), T, n) =
        T === Float64 ? 160 <= n <= 512 :
        n >= (T === Float32 ? 95 : T === ComplexF64 ? 128 : 160)
    fast_copy_order(::typeof(trmv!), T, n) =
        n >= (T === Float64 ? 64 : T === ComplexF64 ? 112 : 48)
elseif Sys.ARCH === :aarch64
    # Below these orders the vectorized multiply can already use scratch.
    # The explicit copy also lets a strided solve enter the blocked driver.
    fast_copy_order(::typeof(trsv!), T, n) = n >= 87
    fast_copy_order(::typeof(trmv!), T, n) =
        (T === Float64 && n >= 143) || (T === Float32 && n >= 256)
else
    fast_copy_order(::typeof(trsv!), T, n) = n >= 95
    fast_copy_order(::typeof(trmv!), T, n) =
        (T === Float64 && n >= 193) || (T === Float32 && n >= 511)
end

"""
    FAST_NARROW_ORDERS = (trmv = 256, trsv = 128)

Orders below which Fast transposed `trmv!` and `trsv!` use eight lanes for
Float32 and ComplexF32, whose default width is sixteen. The narrower vectors
reduce the work of each horizontal reduction. Other element types keep their
default width.
"""
const FAST_NARROW_ORDERS = (trmv=256, trsv=128)
@inline fast_narrow_order(::typeof(trmv!)) = FAST_NARROW_ORDERS.trmv
@inline fast_narrow_order(::typeof(trsv!)) = FAST_NARROW_ORDERS.trsv
@inline fast_narrow(f, ::Vectorized{16,U}, ::Union{Trans,ConjTrans}, n::Int) where {U} =
    n < fast_narrow_order(f) ? Vectorized{8,U}() : Vectorized{16,U}()
@inline fast_narrow(f, d::Algorithm, ::OpFlag, ::Int) = d
# The algorithm of a transposed call for the type-only queries.
@inline fast_transposed(f, ::Type{T}, n::Integer) where {T} =
    fast_narrow(f, default_algorithm(f, T), Trans(), Int(n))

for f in (:ger!, :geru!)
    @eval $f(alpha::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
             ::Fast) = $f(alpha, x, y, A, default_algorithm($f, x, y, A))
end
function gerc!(α::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix, ::Fast)
    ger_checked!(:gerc!, Val(eltype(y) <: Complex), α, x, y, A,
                 default_algorithm(gerc!, x, y, A), true)
    return A
end
for f in (:syr!, :her!)
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, A::AbstractMatrix,
             ::Fast) = $f(uplo, alpha, x, A, default_algorithm($f, x, A))
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, A::AbstractMatrix,
             ws::Workspace, ::Fast) = $f(uplo, alpha, x, A, ws, default_algorithm($f, x, A))
end
function syr2_checked!(kernel::Symbol, herm::Val, uplo::UpLo, α::Number, x::AbstractVector,
                       y::AbstractVector, A::AbstractMatrix, ws::Union{Workspace,Nothing},
                       ::Fast)
    f = herm === Val(true) ? her2! : syr2!
    return syr2_checked!(kernel, herm, uplo, α, x, y, A, ws, default_algorithm(f, x, y, A), true)
end

# Queries cover the homogeneous default and the mixed-type reference fallback.
# The reference needs no scratch, so the homogeneous query bounds both paths.
gemv_workspace_size(::Type{T}, m::Integer, n::Integer, ::Fast) where {T} =
    gemv_workspace_size(T, m, n, default_algorithm(gemv!, T))
symv_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    symv_workspace_size(T, n, default_algorithm(symv!, T))
trsv_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    trsv_workspace_size(T, n, default_algorithm(trsv!, T))
syr_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    syr_workspace_size(T, n, default_algorithm(syr!, T))

function rounding_depth(f::Union{typeof(gemv!),GerKernel}, ::Fast, ::Type{T},
                        m::Integer, n::Integer) where {T<:Number}
    d = max(rounding_depth(f, default_algorithm(f, T), T, m, n),
            rounding_depth(f, Reference(), T, m, n))
    f === gemv! && is_blas_type(T) || return d
    # The batches that `gemv_batch!` computes as one `gemm!`, whose bounds do
    # not depend on the number of columns (`GEMV_BATCH_GEMM_COLUMNS`).
    return max(d, rounding_depth(gemm!, Fast(), T, m, GEMV_BATCH_GEMM_COLUMNS, n))
end
function underflow_weight(f::Union{typeof(gemv!),GerKernel}, ::Fast, ::Type{T},
                          alpha::Number, m::Integer, n::Integer) where {T<:Number}
    μ = max(underflow_weight(f, default_algorithm(f, T), T, alpha, m, n),
            underflow_weight(f, Reference(), T, alpha, m, n))
    f === gemv! && is_blas_type(T) || return μ
    # `gemm!` stores the sum of each block of the inner dimension.
    return max(μ, underflow_weight(gemm!, Fast(), T, alpha, m, GEMV_BATCH_GEMM_COLUMNS, n))
end
function rounding_depth(f::Union{typeof(trsv!),typeof(trmv!)}, ::Fast, ::Type{T},
                        n::Integer) where {T<:Number}
    d = max(rounding_depth(f, default_algorithm(f, T), T, n),
            rounding_depth(f, Reference(), T, n))
    is_blas_type(T) || return d
    # The narrow vectors of a transposed call (`FAST_NARROW_ORDERS`).
    narrow = fast_transposed(f, T, n)
    d = max(d, rounding_depth(f, narrow, T, n))
    f === trsv! && trsv_blocked(T, n) || return d
    # The blocks of `trsv!` with op(A) transposed (src/level2/trsv_blocked.jl):
    # the inner products of `gemv!` over the unknowns before a block, their
    # store, then the reference chain of the diagonal block.
    W = vector_width(narrow)
    blocked = rounding_depth(dotc, Vectorized{W,1}(), T, n) + (T <: Complex ? 2 : 1) +
              rounding_depth(trsv!, Reference(), T, trsv_fast_block(T, W))
    return max(d, blocked)
end
function underflow_weight(f::Union{typeof(trsv!),typeof(trmv!)}, ::Fast, ::Type{T},
                          n::Integer) where {T<:Number}
    w = max(underflow_weight(f, default_algorithm(f, T), T, n),
            underflow_weight(f, Reference(), T, n))
    f === trsv! && trsv_blocked(T, n) || return w
    W = vector_width(fast_transposed(f, T, n))
    blocked = underflow_weight(gemv!, Reference(), T, 1, 1, n) +
              underflow_weight(trsv!, Reference(), T, trsv_fast_block(T, W))
    return max(w, blocked)
end
@inline trsv_blocked(::Type{T}, n::Integer) where {T} =
    is_blas_type(T) && n > trsv_fast_order(T)
# Each element passes the terms of its column's lane sum, at most one per
# vector of W rows, the tree of `hsum` and the addition of the rows left and,
# for the lower triangle, of the sum before them: at most
# `trailing_zeros(W) + 2` roundings beyond the reference, whose chain has one
# rounding per term.
function rounding_depth(f::SymvKernel, ::Fast, ::Type{T}, n::Integer) where {T<:Number}
    reference = rounding_depth(f, Reference(), T, n)
    (n == 0 || !is_blas_type(T)) && return reference
    W = vector_width(default_gemv(T))
    return reference + trailing_zeros(W) + 2
end
@inline vector_width(::Vectorized{W}) where {W} = W

# SYMV/HEMV use a common reference bound for every algorithm except Fast
# (src/level2/symv_fused.jl). The rank-1/2 bounds delegate to GER, whose
# Fast methods cover both selections.

# Resolve once for the whole batch, including the output type of batched norms.
for f in (:ger_batch!, :gerc_batch!)
    @eval $f(alpha::Number, X::AbstractMatrix, Y::AbstractMatrix,
             A::AbstractArray{<:Any,3}, ::Fast) =
        $f(alpha, X, Y, A, default_algorithm($f, X, Y, A))
end
trsv_batch!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
            A::AbstractArray{<:Any,3}, X::AbstractMatrix, ::Fast) =
    trsv_batch!(uplo, trans, diag, A, X, default_algorithm(trsv_batch!, A, X))
nrm2_batch!(r::AbstractVector, X::AbstractMatrix, ::Fast) =
    nrm2_batch!(r, X, default_algorithm(nrm2_batch!, r, X))

# Packing the shared matrix costs more than reuse across a narrow batch
# repays on AArch64. Transposed products benefit from the packed row loads.
@inline function batch_skip_packing(flag, A, X, Y, m, n, b, arch=Sys.ARCH)
    T = eltype(A)
    return arch === :aarch64 && flag isa NoTrans && T <: Union{Float32,Float64} &&
           eltype(X) === T && eltype(Y) === T && 8 <= b <= (T === Float32 ? 32 : 16) &&
           480 <= m <= 608 && 480 <= n <= 608 && layout(A, X, Y) isa UnitStride &&
           stride(A, 2) == m && stride(X, 2) == n && stride(Y, 2) == m
end

function gemv_batch_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                             X::AbstractMatrix, beta::Number, Y::AbstractMatrix,
                             ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:gemv_batch!, A, X, Y)
    m, n, b = check_gemv_batch_dims(flag, A, X, Y)
    T = promote_type(eltype(A), eltype(X), eltype(Y))
    ws === nothing || check_workspace(:gemv_batch!, ws, gemv_workspace_size(T, m, n, alg))
    alpha = convert_scalar(:gemv_batch!, :α, T, alpha)
    d = default_algorithm(gemv_batch!, A, X, Y)
    # A product adds α times the sum of each block of the inner dimension, so
    # an infinite α would turn the zero sum of a block into NaN.
    if batch_gemm_eligible(d, alg, T, flag, m, n, b) && isfinite(alpha)
        # One product of `op(A)`, `m × n`, with the columns of X: `gemm!` packs with a
        # workspace that it accepts and runs unpacked otherwise, with the same
        # bits (src/level3/gemm/bysize.jl).
        g = default_algorithm(gemm!, A, X, Y)
        use_ws = ws !== nothing && length(ws) >= gemm_minimum_workspace(T, m, b, n, g) &&
                 !batch_skip_packing(flag, A, X, Y, m, n, b)
        gws = use_ws ? ws : nothing
        return gemm_checked!(flag, NoTrans(), alpha, A, X, beta, Y, gws, g)
    end
    return gemv_batch_checked!(flag, alpha, A, X, beta, Y, ws, d)
end

"""
    GEMV_BATCH_GEMM_COLUMNS = 4
    GEMV_BATCH_GEMM_ROWS = 16
    GEMV_BATCH_GEMM_N_BYTES = 256
    GEMV_BATCH_GEMM_INNER = 64
    GEMV_BATCH_GEMM_BYTES = (real=2^20, complex=3 * 2^19)

Conditions for replacing a shared-matrix `gemv_batch!` by one `gemm!` under
`Fast`. The matrix `op(A)` has shape `m × n` with `n >= 16`, `n <= 2m`,
`m <= 2n`, and `m >= alg.gemv_batch_rows`; the batch has at least four columns.
Eligible types are real BLAS types with any transpose flag, or ComplexF32
with `'T'` or `'C'`.

The route applies when the output column occupies fewer than 256 bytes for
`'N'`, when `n <= 64` for `'T'` or `'C'`, or when `op(A)` occupies at least
1 MiB for a real type or 1.5 MiB for ComplexF32. Other inputs retain the
ordinary batch loop, which shares matrix loads between pairs of columns.

`α` must be finite after conversion to the compute type. GEMM scales each inner-block sum by `α`; an infinite `α`
could turn a zero block sum into NaN when the batch would return an infinity.
Fast GEMV accuracy queries cover both routes.
"""
const GEMV_BATCH_GEMM_COLUMNS = 4
const GEMV_BATCH_GEMM_ROWS = 16
const GEMV_BATCH_GEMM_N_BYTES = 256
const GEMV_BATCH_GEMM_INNER = 64
const GEMV_BATCH_GEMM_BYTES = (real=2^20, complex=3 * 2^19)
@inline batch_gemm_bytes(::Type{T}) where {T} =
    T <: Complex ? GEMV_BATCH_GEMM_BYTES.complex : GEMV_BATCH_GEMM_BYTES.real
@inline batch_gemm_short(::NoTrans, ::Type{T}, m::Int, n::Int) where {T} =
    m <= (GEMV_BATCH_GEMM_N_BYTES - 1) ÷ sizeof(T)
@inline batch_gemm_short(::OpFlag, ::Type, m::Int, n::Int) = n <= GEMV_BATCH_GEMM_INNER
@inline batch_gemm_size(flag::OpFlag, ::Type{T}, m::Int, n::Int) where {T} =
    batch_gemm_short(flag, T, m, n) || widemul(m, n) >= cld(batch_gemm_bytes(T), sizeof(T))
@inline batch_gemm(::Vectorized, ::Type{T}, ::OpFlag, b::Int) where {T<:Real} =
    b >= GEMV_BATCH_GEMM_COLUMNS
@inline batch_gemm(::Vectorized, ::Type{ComplexF32}, ::Union{Trans,ConjTrans}, b::Int) =
    b >= GEMV_BATCH_GEMM_COLUMNS
@inline batch_gemm(::Algorithm, ::Type, ::OpFlag, ::Int) = false

@inline function batch_gemm_eligible(d, alg, T, flag, m, n, b)
    return batch_gemm(d, T, flag, b) && m >= alg.gemv_batch_rows &&
           n >= GEMV_BATCH_GEMM_ROWS && cld(n, 2) <= m && cld(m, 2) <= n &&
           batch_gemm_size(flag, T, m, n)
end

function gemv_batch_workspace_size(::Type{T}, m::Integer, n::Integer, b::Integer,
                                   alg::Fast) where {T}
    check_batch_workspace_dims(m, n, b)
    column = gemv_workspace_size(T, m, n, alg)
    d = default_algorithm(gemv_batch!, T)
    # The query has no transpose argument. Cover either operand orientation.
    if any(flag -> batch_gemm_eligible(d, alg, T, flag, Int(m), Int(n), Int(b)),
           (NoTrans(), Trans()))
        return max(column, gemm_workspace_size(T, m, b, n, default_algorithm(gemm!, T)))
    end
    return column
end
