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
                         fast_peeled(d, peel_size(gemv!, d, flag, A)))
end

function symv_checked!(kernel::Symbol, herm::Val, uplo::UpLo, alpha::Number,
                       A::AbstractMatrix, x::AbstractVector, beta::Number,
                       y::AbstractVector, ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(kernel, A, x, y)
    n = check_symv_dims(kernel, A, x, y)
    T = promote_type(eltype(A), eltype(x), eltype(y))
    ws === nothing || check_workspace(kernel, ws, symv_workspace_size(T, n, alg))
    f = herm === Val(true) ? hemv! : symv!
    return symv_checked!(kernel, herm, uplo, alpha, A, x, beta, y, ws,
                         fused_symv(default_algorithm(f, A, x, y), T))
end

function triangular_checked!(f::Union{typeof(trsv!),typeof(trmv!)}, upper::Bool,
                             flag::OpFlag, unit::Bool, A::AbstractMatrix,
                             x::AbstractVector, ws::Union{Workspace,Nothing}, alg::Fast)
    kernel = f === trsv! ? :trsv! : :trmv!
    check_arrays(kernel, A, x)
    n = check_triangular_dims(kernel, A, x)
    T = promote_type(eltype(A), eltype(x))
    ws === nothing || check_workspace(kernel, ws, trsv_workspace_size(T, n, alg))
    d = default_algorithm(f, A, x)
    narrow = fast_narrow(f, d, flag, n)
    f === trsv! &&
        return triangular_checked!(f, upper, flag, unit, A, x, ws, fast_trsv(narrow, flag))
    narrow === d || return triangular_checked!(f, upper, flag, unit, A, x, ws, narrow)
    return triangular_checked!(f, upper, flag, unit, A, x, ws,
                               fast_peeled(d, peel_size(f, d, flag, A)))
end

"""
    FAST_NARROW_ORDERS = (trmv = 256, trsv = 128)

The orders below which `trmv!` and `trsv!` with `op(A)` transposed and `Fast`
take vectors of 8 lanes for the types whose default has 16 (Float32 and
ComplexF32): the inner products and the reductions of a column then cost
half the lanes. On a Xeon W-2145 with AVX-512 code `trmv!` took 0.60 to 0.99
times the time of the default below order 256 and 0.96 to 1.19 times from
it, and `trsv!` took 0.67 to 0.95 times up to order 64 and, by blocks
(`BlockedTrsv`), 0.85 to 0.97 times the time of blocks of 16 lanes at
orders 96 and 127, and up to 1.09 times from order 160 for ComplexF32. The
types with 8 lanes took up to 2.2 times as long with 4.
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

for f in (:ger!, :geru!, :gerc!)
    @eval $f(alpha::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
             ::Fast) = $f(alpha, x, y, A, default_algorithm($f, x, y, A))
end
for f in (:syr!, :her!)
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, A::AbstractMatrix,
             ::Fast) = $f(uplo, alpha, x, A, default_algorithm($f, x, A))
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, A::AbstractMatrix,
             ws::Workspace, ::Fast) = $f(uplo, alpha, x, A, ws, default_algorithm($f, x, A))
end
for f in (:syr2!, :her2!)
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, y::AbstractVector,
             A::AbstractMatrix, ::Fast) = $f(uplo, alpha, x, y, A,
                                           default_algorithm($f, x, y, A))
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, y::AbstractVector,
             A::AbstractMatrix, ws::Workspace, ::Fast) =
        $f(uplo, alpha, x, y, A, ws, default_algorithm($f, x, y, A))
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
              rounding_depth(trsv!, Reference(), T, TRSV_FAST_BLOCK)
    return max(d, blocked)
end
function underflow_weight(f::Union{typeof(trsv!),typeof(trmv!)}, ::Fast, ::Type{T},
                          n::Integer) where {T<:Number}
    w = max(underflow_weight(f, default_algorithm(f, T), T, n),
            underflow_weight(f, Reference(), T, n))
    f === trsv! && trsv_blocked(T, n) || return w
    blocked = underflow_weight(gemv!, Reference(), T, 1, 1, n) +
              underflow_weight(trsv!, Reference(), T, TRSV_FAST_BLOCK)
    return max(w, blocked)
end
@inline trsv_blocked(::Type{T}, n::Integer) where {T} =
    is_blas_type(T) && n > TRSV_FAST_ORDER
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

function gemv_batch_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                             X::AbstractMatrix, beta::Number, Y::AbstractMatrix,
                             ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:gemv_batch!, A, X, Y)
    m, n, b = check_gemv_batch_dims(flag, A, X, Y)
    T = promote_type(eltype(A), eltype(X), eltype(Y))
    ws === nothing || check_workspace(:gemv_batch!, ws, gemv_workspace_size(T, m, n, alg))
    d = default_algorithm(gemv_batch!, A, X, Y)
    # A product adds α times the sum of each block of the inner dimension, so
    # an infinite α would turn the zero sum of a block into NaN.
    if batch_gemm(d, T, flag, b) && m >= alg.gemv_batch_rows &&
       n >= GEMV_BATCH_GEMM_ROWS && n <= 2m && m <= 2n &&
       batch_gemm_size(flag, T, m, n) && isfinite(alpha)
        # One product of `op(A)`, `m × n`, with the columns of X: `gemm!` packs with a
        # workspace that it accepts and runs unpacked otherwise, with the same
        # bits (src/level3/gemm/bysize.jl).
        g = default_algorithm(gemm!, A, X, Y)
        gws = ws !== nothing && length(ws) >= gemm_minimum_workspace(T, m, b, n, g) ? ws :
              nothing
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

The batch columns and the columns of `op(A)` from which `gemv_batch!` with
`Fast` computes the batch as one `gemm!`, for an `op(A)` of `m × n` with
`n <= 2m` and `m <= 2n`, and `m >= alg.gemv_batch_rows`: for a real BLAS
type with every `trans`, and for ComplexF32 with `'T'` or `'C'`; with
`'N'` while a column of the output takes fewer than
`GEMV_BATCH_GEMM_N_BYTES` bytes (63 rows of Float32, 31 of Float64), and
with `'T'` or `'C'` for at most `GEMV_BATCH_GEMM_INNER` columns of `op(A)`,
or for an `op(A)` of at least `GEMV_BATCH_GEMM_BYTES` bytes (1 MiB for the
real types, 1.5 MiB for ComplexF32) with every `trans`.
The default batch takes its columns in pairs that share the loads of `A`
(`gemv_pair_kernel!`). On a Xeon W-2145 with AVX-512 code, at 4 and 16
batch columns and 468 near-square `op(A)` from 16 to 192 inside these
bounds, the product took 0.26 to 1.19 times the time of that batch
(geometric mean 0.60; above 1.0 only for Float32 `'T'` with 4 columns and
48 or 64 columns of `op(A)`). Outside them it took 0.66 to 1.57 times
(geometric mean 1.01), most for rows of `'N'` that are a multiple of four
vectors and from 112 columns of `op(A)` with `'T'` and `'C'`; these shapes
keep the batch up to `GEMV_BATCH_GEMM_BYTES`. At 4 and 16 batch columns
and square `op(A)` of orders 192 to 1024, with β of 0 and 0.5, the product
took 0.19 to 1.08 times the time of the batch from 1 MiB for the real
types (most in 0.2 to 0.7, the batch then reading `A` once per pair of
columns or per column) and 0.70 to 0.95 times from 1.5 MiB for
ComplexF32 with `'T'`, which took up to 1.38 times at 1 MiB; between
512 KiB and 1 MiB it took 0.68 to 1.53 times.
ComplexF64, and the complex types with `'N'`, took up to 2.7 times as long
at order 128, and other shapes up to 1.7 times as long (`op(A)` of
300 × 8, 8 × 300, 40 × 160, 50 × 1000 and 3 × 3); they keep the batch.
So does a non-finite α: the product adds α times the
sum of each block of the inner dimension, and an infinite α would turn a
zero block sum into NaN where the batch gives an infinity. The accuracy
queries of `gemv!` with `Fast` cover the bound of the product.
"""
const GEMV_BATCH_GEMM_COLUMNS = 4
const GEMV_BATCH_GEMM_ROWS = 16
const GEMV_BATCH_GEMM_N_BYTES = 256
const GEMV_BATCH_GEMM_INNER = 64
const GEMV_BATCH_GEMM_BYTES = (real=2^20, complex=3 * 2^19)
@inline batch_gemm_bytes(::Type{T}) where {T} =
    T <: Complex ? GEMV_BATCH_GEMM_BYTES.complex : GEMV_BATCH_GEMM_BYTES.real
@inline batch_gemm_short(::NoTrans, ::Type{T}, m::Int, n::Int) where {T} =
    m * sizeof(T) < GEMV_BATCH_GEMM_N_BYTES
@inline batch_gemm_short(::OpFlag, ::Type, m::Int, n::Int) = n <= GEMV_BATCH_GEMM_INNER
@inline batch_gemm_size(flag::OpFlag, ::Type{T}, m::Int, n::Int) where {T} =
    batch_gemm_short(flag, T, m, n) || m * n * sizeof(T) >= batch_gemm_bytes(T)
@inline batch_gemm(::Vectorized, ::Type{T}, ::OpFlag, b::Int) where {T<:Real} =
    b >= GEMV_BATCH_GEMM_COLUMNS
@inline batch_gemm(::Vectorized, ::Type{ComplexF32}, ::Union{Trans,ConjTrans}, b::Int) =
    b >= GEMV_BATCH_GEMM_COLUMNS
@inline batch_gemm(::Algorithm, ::Type, ::OpFlag, ::Int) = false
