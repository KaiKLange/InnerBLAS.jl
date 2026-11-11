"""
    Fast([profile]; qr_crossover=DEFAULT_QR_CROSSOVER, trmm_pack_order=4,
         trmm_pack_columns=128, gemv_batch_rows=0, gemm_dots_max=32) <: Algorithm

Select implementations using the explicit policy, dimensions, element types,
layout, and available workspace. Fast supports kernels, batches, factorizations,
inverses, factor solves, compositions, and direct pullbacks, with generic and
mixed-type fallbacks.

Fast permits reassociation and trailing-bit differences across targets, layouts,
operand addresses, workspace choices, and package versions. It preserves compute
precision, robust arithmetic, exceptional-value and zero-scalar handling,
structure, pivot rules, and partial-output behavior. Integer overflow and
dual-number branch rules are unchanged. Use a reproducible algorithm when
portable bit identity is required.

`profile` controls matrix register tiles and blocks: omit it for portable
defaults, pass a [`GemmProfile`](@ref) for explicit parameters, or pass
[`Tuned`](@ref)`()` to resolve a profile on the host. Accepted profiles have
`BySize` algorithms with `kc = PROFILE_KC` for GEMM and both TRSM sides;
other profiles raise `ArgumentError`. Profiles do not change level 1 or 2
selection, batch selection, prepacking, direct pullbacks, Enzyme derivative
kernels, or widened Fast selection.

`Fast(Tuned())` measures on first use and can allocate through dynamic dispatch.
For allocation-free repeated calls, build `Fast(tuned_profile(T))` once and
pass it to a worker specialized on its concrete type. Fast itself does not
detect the host, allocate workspace, enable compiler fast math, or guarantee
a speedup for every call.

The nonnegative `Int` thresholds control these choices:

- `qr_crossover`: remaining reflector count for switching blocked QR to its panel;
- `trmm_pack_order` and `trmm_pack_columns`: packing cutoffs for real left TRMM;
- `gemv_batch_rows`: minimum output rows for the shared-matrix GEMM batch route;
- `gemm_dots_max`: maximum output rows and columns for the GEMM inner-product
  route; zero disables it for nonempty outputs.

Pass the same policy to execution and its workspace query. Queries cover all
selected routes and reference fallbacks; some calls use fewer bytes. Accuracy
queries bound every selected accumulation order. Prepacking resolves to a
concrete packed algorithm, which subsequent reuse calls accept without Fast.
Supported inner Fast roles in [`Blocked`](@ref), [`Unblocked`](@ref), and
[`Sided`](@ref) resolve before validation and sizing while retaining the outer
block sizes and crossovers. [`Split`](@ref) retains its split composition.

[`Widened`](@ref)`{F}(Fast())` selects supported widened implementations and
reference fallbacks. See [Fast policy](@ref fast-policy) for the complete
selection rules, profile scope, and workspace requirements.
"""
struct Fast{P} <: Algorithm
    qr_crossover::Int
    trmm_pack_order::Int
    trmm_pack_columns::Int
    gemv_batch_rows::Int
    gemm_dots_max::Int
    profile::P
    function Fast(profile::Union{Nothing,Tuned,GemmProfile}=nothing;
                  qr_crossover::Integer=DEFAULT_QR_CROSSOVER, trmm_pack_order::Integer=4,
                  trmm_pack_columns::Integer=128, gemv_batch_rows::Integer=0,
                  gemm_dots_max::Integer=32)
        values = (qr_crossover, trmm_pack_order, trmm_pack_columns, gemv_batch_rows,
                  gemm_dots_max)
        all(v -> 0 <= v <= typemax(Int), values) ||
            throw(ArgumentError("Fast thresholds must be nonnegative Int values"))
        profile isa GemmProfile && !fast_profile(profile) && throw_fast_profile()
        return new{typeof(profile)}(Int(qr_crossover), Int(trmm_pack_order),
                                    Int(trmm_pack_columns), Int(gemv_batch_rows),
                                    Int(gemm_dots_max), profile)
    end
end

# Whether the profile gives the bits of `Fast()`: its `BySize` algorithms block
# `k` in steps of `PROFILE_KC`, as the defaults do. The profile of an element
# type without tiles holds `Reference()`, whose `gemm!` does not block `k`.
fast_profile(p::GemmProfile) =
    profile_kc(p.bysize) && p.trsm isa Sided && profile_kc(p.trsm.left) &&
    profile_kc(p.trsm.right)
profile_kc(alg) = alg isa BySize && alg.packed.kc == PROFILE_KC
@noinline throw_fast_profile() =
    throw(ArgumentError("Fast takes a profile whose BySize algorithms, of gemm! and of " *
                        "both sides of trsm!, have kc = PROFILE_KC = $PROFILE_KC"))

# The algorithm that `alg` runs where `Fast()` runs the default `d` of a level
# 3 kernel or composition for the compute type `T`: `d` itself for `Fast()`,
# and for a profile its algorithm in place of the default `BySize` of `gemm!`
# and the default `Sided` of `trsm!`, also in the roles of a default
# `Blocked`. Other defaults, such as the `Vectorized` panel of `trtri!`, which
# `fast_inversion` replaces, and `Reference()` for mixed or other element
# types, stay. `Fast()` resolves at
# compile time; `Tuned()` reads the boxed algorithms of `tuned_profile(T)`.
fast_tiles(::Fast{Nothing}, d::Algorithm, ::Type) = d
fast_tiles(alg::Fast, d::Algorithm, ::Type{T}) where {T} = with_profile(alg.profile, d, T)
with_profile(p, d::Algorithm, ::Type) = d
with_profile(p, ::BySize, ::Type{T}) where {T} = profile_bysize(p, T)
with_profile(p, ::Sided, ::Type{T}) where {T} = profile_trsm(p, T)
with_profile(p, d::Blocked, ::Type{T}) where {T} =
    Blocked(d.nb, with_profile(p, d.update, T), with_profile(p, d.solve, T), d.panel;
            crossover=d.crossover)
profile_bysize(::Tuned, ::Type{T}) where {T} = tuned_algorithm(T)
profile_bysize(p::GemmProfile, ::Type) = p.bysize
profile_trsm(::Tuned, ::Type{T}) where {T} = tuned_trsm(T)
profile_trsm(p::GemmProfile, ::Type) = p.trsm

# The algorithm of `trmm!` in place of its default `d`: for a profile and
# arrays of one BLAS type, the profile's `BySize`, which gives the bits of the
# default `Vectorized`, as `Tuned()` selects it.
fast_triangular(::Fast{Nothing}, d::Algorithm, ::Type) = d
fast_triangular(alg::Fast, d::Algorithm, ::Type{T}) where {T} =
    d isa Vectorized ? profile_bysize(alg.profile, T) : d

# `f` of the policy `alg` with `tuned_profile(T)` in place of `Tuned()`, behind
# a function barrier: one dynamic dispatch on the stored profile, inside which
# the selections resolve at compile time. Calls whose selections build or
# take apart profile algorithms, such as a `Blocked` with profile roles or the
# `packed` of the profile's `BySize`, take it: through the boxed algorithms,
# each of those steps boxes a copy of an algorithm of up to 1.5 KB. For an
# element type without a profile, the profile of `Reference()` changes no
# selection, so `f` takes the policy of no profile.
function with_tuned(f::F, alg::Fast{Tuned}, ::Type{T}) where {F,T}
    is_blas_type(T) || return f(with_policy_profile(alg, nothing))
    return with_tuned_profile(f, alg, tuned_profile(T))
end
@noinline with_tuned_profile(f::F, alg::Fast, p::GemmProfile) where {F} =
    f(with_policy_profile(alg, p))
with_policy_profile(alg::Fast, p) =
    Fast(p; qr_crossover=alg.qr_crossover, trmm_pack_order=alg.trmm_pack_order,
         trmm_pack_columns=alg.trmm_pack_columns, gemv_batch_rows=alg.gemv_batch_rows,
         gemm_dots_max=alg.gemm_dots_max)

# Resolve at the public boundary, retaining the selected implementation's
# validation, scalar conversion and alias handling. No arithmetic is duplicated.
# `asum` and the dot products take the head of a misaligned operand
# (`Peeled`, src/fast_peel.jl).
for f in (:copy!, :swap!)
    @eval $f(x::AbstractVector, y::AbstractVector, ::Fast) =
        $f(x, y, default_algorithm($f, x, y))
end
# The real dot products, `asum` and `axpy_dot!` take the masked tail of
# `Masked` below the sizes of `Peeled`, and the complex dot products the
# interleaved accumulators of `Interleaved` (src/fast_level1.jl). Each
# branch calls one algorithm type, which a union of them would box.
for f in (:dot, :dotc, :dotu)
    @eval @inline function $f(x::AbstractVector, y::AbstractVector, ::Fast)
        d = default_algorithm($f, x, y)
        d isa Vectorized || return $f(x, y, d)
        if eltype(x) <: Complex
            fast_interleaves(x) || return $f(x, y, d)
            return $f(x, y, fast_interleaved(eltype(x)))
        end
        peel_size($f, d, x) && return $f(x, y, fast_peeled(d, true))
        return masked_tail(d, x) ? $f(x, y, masked(d)) : $f(x, y, d)
    end
end
@inline function asum(x::AbstractVector, ::Fast)
    d = default_algorithm(asum, x)
    d isa Vectorized || return asum(x, d)
    peel_size(asum, x) && return asum(x, wide_peeled_asum(d))
    fast_asum_wide(x) && return asum(x, wide_asum(d))
    return masked_tail(d, x) ? asum(x, masked(d)) : asum(x, d)
end
# The norms call `Peeled` out of line: its address test keeps a view's
# parent in a GC frame, which the short calls would otherwise set up too.
for f in (:nrm2, :sumsq)
    @eval @inline function $f(x::AbstractVector, ::Fast)
        d = default_algorithm($f, x)
        peel_size($f, x) && return peeled_norm($f, x, d)
        return $f(x, d)
    end
end
@noinline peeled_norm(f::F, x::AbstractVector, d::Algorithm) where {F} =
    f(x, fast_peeled(d, true))
iamax(x::AbstractVector, ::Fast) = iamax(x, default_algorithm(iamax, x))
axpy!(alpha::Number, x::AbstractVector, y::AbstractVector, ::Fast) =
    axpy!(alpha, x, y, default_algorithm(axpy!, x, y))
scal!(alpha::Number, x::AbstractVector, ::Fast) =
    scal!(alpha, x, default_algorithm(scal!, x))
fill!(x::AbstractVector, a::Number, ::Fast) =
    fill!(x, a, default_algorithm(fill!, x))
axpby!(alpha::Number, x::AbstractVector, beta::Number, y::AbstractVector, ::Fast) =
    axpby!(alpha, x, beta, y, default_algorithm(axpby!, x, y))
rot!(x::AbstractVector, y::AbstractVector, c::Number, s::Number, ::Fast) =
    rot!(x, y, c, s, default_algorithm(rot!, x, y))
rotg(a::Number, b::Number, ::Fast) = rotg(a, b, default_algorithm(rotg, a, b))
@inline function axpy_dot!(alpha::Number, x::AbstractVector, y::AbstractVector,
                           z::AbstractVector, ::Fast)
    d = default_algorithm(axpy_dot!, x, y, z)
    d isa Vectorized || return axpy_dot!(alpha, x, y, z, d)
    peel_size(axpy_dot!, d, x) && return axpy_dot!(alpha, x, y, z, fast_peeled(d, true))
    masked_update_tail(d, x) && return axpy_dot!(alpha, x, y, z, masked(d))
    return axpy_dot!(alpha, x, y, z, d)
end

# A query knows the compute type, not whether mixed operands selected Reference.
# The bound covers both selections because the query cannot inspect arrays.
const FastLevel1BoundKernel = Union{DotKernel,typeof(asum),typeof(nrm2),
                                   typeof(axpy!),typeof(axpby!),typeof(scal!),typeof(rot!)}
function rounding_depth(f::FastLevel1BoundKernel, ::Fast, ::Type{T},
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, default_algorithm(f, T), T, n),
               rounding_depth(f, Reference(), T, n))
end
function underflow_weight(f::Union{DotKernel,typeof(nrm2)}, ::Fast,
                          ::Type{T}, n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, n),
               underflow_weight(f, Reference(), T, n))
end
underflow_weight(f::typeof(asum), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, n)
function underflow_weight(f::Union{typeof(axpy!),typeof(scal!)}, ::Fast,
                          ::Type{T}, alpha::Number, n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, alpha, n),
               underflow_weight(f, Reference(), T, alpha, n))
end
function underflow_weight(f::Union{typeof(axpby!),typeof(rot!)}, ::Fast,
                          ::Type{T}, a::Number, b::Number, n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, a, b, n),
               underflow_weight(f, Reference(), T, a, b, n))
end

"""
    FAST_QR_BLOCK = (order=512, nb=48)

Block width of the blocked QR of [`Fast`](@ref): `nb` reflector columns when
the matrix has at least `order` rows and columns, and `DEFAULT_QR_NB`
otherwise. The wider block shortens the trailing updates of large matrices;
below `order` the narrower default block is faster.
"""
const FAST_QR_BLOCK = (order=512, nb=48)

# The blocked QR of the policy for an `m × n` matrix with the default inner
# algorithms, which bounds and the pullback take, and with those of its
# profile.
function fast_qr_blocked(::Type{T}, alg::Fast, m::Integer, n::Integer) where {T}
    is_blas_type(T) || return default_geqrf(T)
    b = blocked_geqrf(T)
    nb = min(m, n) >= FAST_QR_BLOCK.order ? FAST_QR_BLOCK.nb : b.nb
    return Blocked(nb, b.update, b.solve, b.panel; crossover=alg.qr_crossover)
end
fast_qr(::Type{T}, alg::Fast, m::Integer, n::Integer) where {T} =
    fast_tiles(alg, fast_qr_blocked(T, alg, m, n), T)

fast_qr(::Type{T}, ::Nothing, ::Fast, m::Integer, n::Integer) where {T} = default_geqrf(T)
fast_qr(::Type{T}, ::Workspace, alg::Fast, m::Integer, n::Integer) where {T} =
    fast_qr(T, alg, m, n)

function geqrf_checked!(A::AbstractMatrix, tau::AbstractVector,
                        ws::Union{Workspace,Nothing}, alg::Fast)
    inner = fast_qr(eltype(A), ws, alg, size(A, 1), size(A, 2))
    # One call per algorithm type, which a union of the two would box.
    size(A, 1) >= QR_PEEL_ROWS && return geqrf_checked!(A, tau, ws, peeled_panel(inner))
    return geqrf_checked!(A, tau, ws, inner)
end

"""
    QR_PEEL_ROWS = 512

Minimum row count for alignment peeling in the reflector products of Fast
QR. The same rule applies to standalone unblocked QR and to blocked QR's
panels. A reflector starts below its diagonal, so successive columns can
have different offsets within a cache line. Eligible products use `Peeled`
when their length and column alignment meet its conditions.
"""
const QR_PEEL_ROWS = 512

# The unblocked QR, alone or as the panel of the blocked one, with the heads
# of rows of `Peeled` in its reflector products: the rows below the diagonal
# start one row lower at each step, so that their offset within a cache line
# changes from column to column.
peeled_panel(alg::Unblocked{N,Vectorized{W,U}}) where {N,W,U} =
    Unblocked(alg.norm, Peeled{W,U}(), alg.update)
peeled_panel(alg::Blocked) =
    Blocked(alg.nb, alg.update, alg.solve, peeled_panel(alg.panel); crossover=alg.crossover)
peeled_panel(alg::Algorithm) = alg

geqrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast) where {T} =
    geqrf_workspace_size(T, m, n, fast_qr(T, alg, m, n))

geqrf_checked!(A::AbstractMatrix, tau::AbstractVector, ws::Workspace, alg::Fast{Tuned}) =
    with_tuned(a -> geqrf_checked!(A, tau, ws, a), alg, eltype(A))
geqrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast{Tuned}) where {T} =
    with_tuned(a -> geqrf_workspace_size(T, m, n, a), alg, T)

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:trmm!, A, B)
    left = side isa Bool ? side : side === Val(true)
    m, n = check_trmm_dims(left, A, B)
    T = promote_type(eltype(A), eltype(B))
    ws === nothing || check_workspace(:trmm!, ws,
        trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    inner = fast_triangular(alg, default_algorithm(trmm!, A, B), T)
    if left && !(fa isa NoTrans) && eltype(A) === eltype(B) && is_blas_type(T)
        lower = op_lower(upper, fa)
        if T <: Real && layout(A, B) isa UnitStride
            if ws !== nothing && fast_trmm_packs(alg, lower, m, n)
                inner = fast_tiles(alg, default_gemm(T), T).packed
            elseif fast_trmm_tiles(lower, m, n)
                αT = convert_scalar(:trmm!, :α, T, alpha)
                (m == 0 || n == 0) && return B
                if exact_zero(αT)
                    scale_columns!(inner, B, αT, m, n)
                else
                    trmm_transposed_tiles!(default_gemm(T).unpacked, default_triangular(T),
                                           lower, unit, fa, αT, A, B, m, n)
                end
                return B
            end
        end
    end
    return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, inner)
end

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Workspace, alg::Fast{Tuned})
    check_arrays(:trmm!, A, B)
    check_trmm_dims(side isa Bool ? side : side === Val(true), A, B)
    return with_tuned(a -> trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, a), alg,
                      promote_type(eltype(A), eltype(B)))
end

"""
    TRMM_FAST_PACK_COLUMNS = (lower=(8, 16, 24), upper=(16, 12))

Smallest output column counts at which [`Fast`](@ref) packs a real left TRMM
with transposed `op(A)` of order `m >= alg.trmm_pack_order` when a workspace
is supplied (`fast_trmm_packs`). A lower triangular `op(A)` packs from 8
columns through order 32, from 16 through order 64 and from 24 above, and
from `m ÷ 8` columns when that is larger. An upper triangular one packs from
16 columns below order 12 and from 12 at larger orders, and from `m ÷ 32`
when that is larger. `alg.trmm_pack_columns` caps each count.
"""
const TRMM_FAST_PACK_COLUMNS = (lower=(8, 16, 24), upper=(16, 12))
function fast_trmm_packs(alg::Fast, lower::Bool, m::Integer, n::Integer)
    m >= alg.trmm_pack_order || return false
    c = TRMM_FAST_PACK_COLUMNS
    columns = lower ? max(m <= 32 ? c.lower[1] : m <= 64 ? c.lower[2] : c.lower[3], m ÷ 8) :
              max(m < 12 ? c.upper[1] : c.upper[2], m ÷ 32)
    return n >= min(alg.trmm_pack_columns, columns)
end

"""
    TRMM_FAST_TILES = (upper=384, lower=256, lower_columns=12, narrow=64,
                       narrow_columns=4)

Largest orders for using GEMM register tiles in an unpacked real left TRMM
with transposed `op(A)` under [`Fast`](@ref). An upper triangular `op(A)`
uses tiles through `upper`; a lower triangular one uses them through `lower`
when there are at least `lower_columns` output columns, and through `narrow`
from `narrow_columns` columns. This route follows the reference accumulation
order.
"""
const TRMM_FAST_TILES = (upper=384, lower=256, lower_columns=12, narrow=64,
                         narrow_columns=4)
function fast_trmm_tiles(lower::Bool, m::Integer, n::Integer)
    c = TRMM_FAST_TILES
    lower || return m <= c.upper
    return (m <= c.lower && n >= c.lower_columns) ||
           (m <= c.narrow && n >= c.narrow_columns)
end

function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Fast) where {T}
    bytes = trmm_workspace_size(T, side, m, n, fast_triangular(alg, default_triangular(T), T))
    if side_flag(side) && is_blas_type(T) && T <: Real &&
       (fast_trmm_packs(alg, false, m, n) || fast_trmm_packs(alg, true, m, n))
        bytes = max(bytes, trmm_workspace_size(T, side, m, n,
                                               fast_tiles(alg, default_gemm(T), T).packed))
    end
    return bytes
end
trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                    alg::Fast{Tuned}) where {T} =
    with_tuned(a -> trmm_workspace_size(T, side, m, n, a), alg, T)

function rounding_depth(::typeof(geqrf!), alg::Fast, ::Type{T}, m::Integer,
                         n::Integer) where {T<:Number}
    return max(rounding_depth(geqrf!, default_geqrf(T), T, m, n),
               rounding_depth(geqrf!, fast_qr_blocked(T, alg, m, n), T, m, n))
end
function underflow_weight(::typeof(geqrf!), alg::Fast, ::Type{T}, m::Integer,
                           n::Integer) where {T<:Number}
    return max(underflow_weight(geqrf!, default_geqrf(T), T, m, n),
               underflow_weight(geqrf!, fast_qr_blocked(T, alg, m, n), T, m, n))
end
function rounding_depth(::typeof(trmm!), ::Fast, ::Type{T}, k::Integer) where {T<:Number}
    return max(rounding_depth(trmm!, default_triangular(T), T, k),
               rounding_depth(trmm!, Reference(), T, k))
end
function underflow_weight(::typeof(trmm!), ::Fast, ::Type{T}, alpha::Number,
                           k::Integer) where {T<:Number}
    return max(underflow_weight(trmm!, default_triangular(T), T, alpha, k),
               underflow_weight(trmm!, Reference(), T, alpha, k))
end
