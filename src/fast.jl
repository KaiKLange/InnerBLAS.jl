# The default of the field `gemm_dots_max` of `Fast` (the other limits of the
# route are in src/fast_level3.jl).
const GEMM_DOTS_OUTPUT = 32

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
[`Tuned`](@ref)`()` to resolve a profile on the host. A tiled profile must use
`BySize` with `kc = PROFILE_KC` for GEMM and both TRSM sides. An all-reference
profile selects the portable defaults. Profiles do not change level 1 or 2
selection, batch selection, prepacking, direct pullbacks, Enzyme derivative
kernels.
When `Widened{F}(Fast(profile))` increases precision, the widened kernels
ignore the profile. Calls that keep the storage type and delegate to the
inner `Fast` use its profile and workspace rules.

`Fast(Tuned())` measures on first use and can allocate through dynamic dispatch.
For allocation-free repeated calls, build `Fast(tuned_profile(T))` once and
pass it to a worker specialized on its concrete type. Fast itself does not
detect the host, enable compiler fast math, or guarantee a speedup for every
call.

Ordinary primal calls without an algorithm run `Fast()`. Eligible Level 3
calls on arrays of one BLAS type can borrow the calling task's workspace.
[`task_workspace`](@ref) describes the work thresholds and allocation on
first use or growth.

The nonnegative `Int` thresholds control these choices:

- `qr_crossover`: remaining reflector count for switching blocked QR to its panel;
- `trmm_pack_order` and `trmm_pack_columns`: packing cutoffs for real left TRMM;
- `gemv_batch_rows`: minimum output rows for the shared-matrix GEMM batch route;
- `gemm_dots_max`: maximum output rows for the inner-product routes of GEMM
  and of the products on a triangle, and maximum output columns, except for a
  single output row with untransposed `A` and a small enough `B`; zero
  disables these routes for nonempty outputs.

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
                  gemm_dots_max::Integer=GEMM_DOTS_OUTPUT)
        values = (qr_crossover, trmm_pack_order, trmm_pack_columns, gemv_batch_rows,
                  gemm_dots_max)
        all(v -> 0 <= v <= typemax(Int), values) ||
            throw(ArgumentError("Fast thresholds must be nonnegative Int values"))
        # Element types without tiles have an all-Reference profile.
        # Keep the ordinary Fast selection, including when reused on BLAS arrays.
        profile isa GemmProfile{Reference,Reference,Reference,Reference} && (profile = nothing)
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

# The orders from which a complex left `trmm!` with `op(A) = A` keeps the
# default tile under a profile whose unpacked tile was measured against it,
# up to the order from which a call with a workspace packs
# (`TRMM_LEFT_PACK_ORDER`). On the Xeon W-2145, at orders up to 512, the
# first complex tile of the `:avx512` register file took 1.03 to 1.36 times
# the time of the default tile from these orders for ComplexF64 and 1.01 to
# 1.17 times for ComplexF32, with or without a workspace; Float64 took 0.53
# to 0.79 of it with the profile's tile at every order from 32
# (bench/results/2026-12-03_xeon_small_rules). Both tiles give the bits of
# the default `Vectorized`.
#
# The rule holds for a profile of the register file `:avx512`, on every
# architecture, and on x86-64 also for a profile of another label whose
# `BySize` has that unpacked tile (`first_avx512_tile`), as a measured
# profile that keeps the tile has; its row block does not enter. `arch` lets
# a test take either branch on any host.
const TRMM_WIDE_PROFILE_ORDERS = (ComplexF32=96, ComplexF64=32)
keeps_default_tile(::Fast, ::Type, m::Integer, arch::Symbol=Sys.ARCH) = false
keeps_default_tile(alg::Fast{<:GemmProfile}, ::Type{T}, m::Integer,
                   arch::Symbol=Sys.ARCH) where {T<:Union{ComplexF32,ComplexF64}} =
    (alg.profile.register_file === :avx512 ||
     (arch === :x86_64 && measured_left_tile(alg.profile.bysize, T))) &&
    type_entry(TRMM_WIDE_PROFILE_ORDERS, T) <= m < TRMM_LEFT_PACK_ORDER
measured_left_tile(alg::BySize, ::Type{T}) where {T} = first_avx512_tile(alg.unpacked, T)
measured_left_tile(::Algorithm, ::Type) = false
# Whether such a product with a workspace and contiguous operands packs
# under the profile in place of the default tile (`trmm_tile_packs`), on the
# architecture `arch`.
fast_tile_packs(::Fast, ::Type, m::Integer, n::Integer, arch::Symbol) = false
fast_tile_packs(alg::Fast{<:GemmProfile}, ::Type{T}, m::Integer, n::Integer,
                arch::Symbol) where {T<:Union{ComplexF32,ComplexF64}} =
    trmm_tile_packs(trmm_gemm(alg.profile.bysize, T).packed, T, true, NoTrans(), m, n, arch)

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

# The blocked QR of the policy for an `m × n` matrix with the default inner
# algorithms, which bounds and the pullback take, and with those of its
# profile.
function fast_qr_blocked(::Type{T}, alg::Fast, m::Integer, n::Integer) where {T}
    is_blas_type(T) || return default_geqrf(T)
    b = blocked_geqrf(T)
    nb = min(m, n) >= QR_WIDE_BLOCK.order ? QR_WIDE_BLOCK.nb : b.nb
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
                       ws::Union{Workspace,Nothing}, alg::Fast,
                       ::Val{Arch}=Val(Sys.ARCH)) where {Arch}
    check_arrays(:trmm!, A, B)
    left = side isa Bool ? side : side === Val(true)
    m, n = check_trmm_dims(left, A, B)
    T = promote_type(eltype(A), eltype(B))
    ws === nothing || check_workspace(:trmm!, ws,
        trmm_workspace_bytes(T, left ? 'L' : 'R', m, n, alg, Arch))
    d = default_algorithm(trmm!, A, B)
    # Same bits with either tile; see `TRMM_WIDE_PROFILE_ORDERS`.
    if left && fa isa NoTrans && d isa Vectorized && keeps_default_tile(alg, T, m, Arch) &&
       !(ws !== nothing && layout(A, B) isa UnitStride &&
         fast_tile_packs(alg, T, m, n, Arch))
        return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, d, Val(Arch))
    end
    inner = fast_triangular(alg, d, T)
    if left && !(fa isa NoTrans) && eltype(A) === eltype(B) && is_blas_type(T)
        lower = op_lower(upper, fa)
        if T <: Real && layout(A, B) isa UnitStride
            if ws !== nothing && fast_trmm_packs(alg, lower, m, n)
                inner = trmm_packed_algorithm(fast_tiles(alg, default_gemm(T), T), T, true,
                                              m, n)
            end
        end
    end
    return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, inner, Val(Arch))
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

trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                    alg::Fast) where {T} = trmm_workspace_bytes(T, side, m, n, alg, Sys.ARCH)
function trmm_workspace_bytes(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Fast, arch::Symbol) where {T}
    bytes = trmm_workspace_bytes(T, side, m, n,
                                 fast_triangular(alg, default_triangular(T), T), arch)
    if side_flag(side) && is_blas_type(T) && keeps_default_tile(alg, T, m, arch)
        bytes = max(bytes, trmm_workspace_bytes(T, side, m, n, default_triangular(T), arch))
    end
    if side_flag(side) && is_blas_type(T) && T <: Real &&
       (fast_trmm_packs(alg, false, m, n) || fast_trmm_packs(alg, true, m, n))
        p = trmm_packed_algorithm(fast_tiles(alg, default_gemm(T), T), T, true, m, n)
        bytes = max(bytes, trmm_workspace_size(T, side, m, n, p))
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

"""
    PLAIN_WIDE_TILE = (register_file=:avx512, row_bytes=64, transposed_row_bytes=128,
                       transposed_columns=(Float32=12, Float64=1, ComplexF32=1, ComplexF64=1),
                       transposed_inner=(Float32=1, Float64=1, ComplexF32=8, ComplexF64=1),
                       order=96, calls=5, gain=0.9)

The second tile of `gemm!` with unprofiled [`Fast`](@ref), on x86-64, for
arrays of one BLAS element type: the profile of
[`gemm_profile`](@ref)`(T, :avx512)`, whose tile takes 32 registers of 64
bytes. A call without an algorithm and a call with `Fast()` both run
unprofiled Fast and take the same choice. The wide tile gives the bits of
the default tile and changes the speed only. The first such call without a
workspace in a process, for each element type, times both tiles on a
product of order `order`, each as the least time of `calls` calls, on the
calling thread. The process then runs the wide tile in these calls when its
time is below `gain` times that of the default tile, for the shapes of this
rule; the others keep the default tile:

- `op(A) = A`: the columns of the `m × n` output exceed `row_bytes` bytes.
- Both operands transposed: its rows exceed `row_bytes` bytes, `n` elements,
  and the inner dimension is at least `transposed_inner`, by element type.
- `op(A)` transposed and `op(B) = B`: its columns have at least
  `transposed_row_bytes` bytes and it has at least `transposed_columns`
  columns, by element type.

The rule follows the times of both tiles on a Xeon W-2145 for the
dimensions 1 to 200 and the four combinations of the flags: its choice
takes 1.00 to 1.03 times the time of the faster tile in the geometric mean
for each element type and combination, and more than 1.15 times in 2% of
the cases.
The timing measures the code variant that the process loaded. It takes about
a millisecond and allocates its operands. Calls before or during the
timing, from any thread, run the default tile and do not wait. A call with a
workspace reads the choice and never times. The workspace must meet the
default tile's minimum. If it falls short of the wide tile's minimum, the
call keeps the default tile. The workspace query of unprofiled Fast covers
both tiles. Work on other threads of the same
core during the timing can change the choice. The choice is not saved in
the package image, and other architectures have the default tile only.
A call with another algorithm bypasses this tile decision, including Fast
with a profile: `Fast(gemm_profile(T, :default))` keeps the default tile.
Other kernels and compositions under Fast do not read the choice.
"""
const PLAIN_WIDE_TILE = (register_file=:avx512, row_bytes=64, transposed_row_bytes=128,
                         transposed_columns=(Float32=12, Float64=1, ComplexF32=1,
                                             ComplexF64=1),
                         transposed_inner=(Float32=1, Float64=1, ComplexF32=8, ComplexF64=1),
                         order=96, calls=5, gain=0.9)

# The state of the choice for one element type: not timed, timing, the
# default tile, the wide tile. The image holds `PLAIN_TILE_OPEN`: no process
# that writes an image stores another state (`resolve_plain_tile!`).
const PLAIN_TILE_OPEN, PLAIN_TILE_TIMING, PLAIN_TILE_DEFAULT, PLAIN_TILE_WIDE = 0, 1, 2, 3
mutable struct PlainTileChoice
    @atomic state::Int
end
plain_wide(::Type) = nothing
plain_tile_choice(::Type) = nothing
@static if Sys.ARCH === :x86_64
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        wide = Symbol(:PLAIN_WIDE_, T)
        choice = Symbol(:PLAIN_TILE_, T)
        @eval begin
            const $wide = Fast(gemm_profile($T, PLAIN_WIDE_TILE.register_file))
            const $choice = PlainTileChoice(PLAIN_TILE_OPEN)
            plain_wide(::Type{$T}) = $wide
            plain_tile_choice(::Type{$T}) = $choice
        end
    end
end

# Whether the wide tile is faster than the default tile in the code that runs.
function measure_wide_tile(::Type{T}) where {T}
    wide = plain_wide(T)
    wide === nothing && return false
    n = PLAIN_WIDE_TILE.order
    A, B, C = Matrix{T}(undef, n, n), Matrix{T}(undef, n, n), Matrix{T}(undef, n, n)
    for j in 1:n, i in 1:n
        A[i, j] = T((i + 2j) % 7 - 3) / 4
        B[i, j] = T((3i + j) % 5 - 2) / 4
    end
    ws = Vector{UInt8}(undef, gemm_workspace_size(T, n, n, n, PLAIN_FAST))
    return least_gemm_time(A, B, C, ws, wide) <
           PLAIN_WIDE_TILE.gain * least_gemm_time(A, B, C, ws, PLAIN_FAST)
end
# The checked entry point runs the tile of `alg`: the public call with
# unprofiled Fast reads the choice that this timing makes.
@noinline function least_gemm_time(A, B, C, ws, alg::Fast)
    gemm_checked!(NoTrans(), NoTrans(), 1, A, B, 0, C, ws, alg)
    least = typemax(UInt64)
    for _ in 1:PLAIN_WIDE_TILE.calls
        start = time_ns()
        gemm_checked!(NoTrans(), NoTrans(), 1, A, B, 0, C, ws, alg)
        least = min(least, time_ns() - start)
    end
    return least
end

# Time the tiles when no call has: one caller takes the timing, and the
# others, and a process that writes a package image, keep the default tile.
@noinline function resolve_plain_tile!(choice::PlainTileChoice, ::Type{T}) where {T}
    ccall(:jl_generating_output, Cint, ()) == 1 && return PLAIN_TILE_DEFAULT
    (@atomicreplace choice.state PLAIN_TILE_OPEN => PLAIN_TILE_TIMING).success ||
        return PLAIN_TILE_DEFAULT
    state = PLAIN_TILE_DEFAULT
    try
        measure_wide_tile(T) && (state = PLAIN_TILE_WIDE)
    finally
        @atomic choice.state = state
    end
    return state
end

# Whether the process chose the wide tile for a product of this shape:
# arrays of one element type, a process that chose the tile, and a shape of
# the rule of `PLAIN_WIDE_TILE`. `ta` and `tb` state whether `op(A)` and
# `op(B)` are transposed, and `k` is the inner dimension. `time` permits the
# timing, in a call without a workspace.
@inline function plain_gemm_wide(ta::Bool, tb::Bool, k::Int, ::AbstractMatrix{T},
                                 ::AbstractMatrix{T}, C::AbstractMatrix{T},
                                 time::Bool) where {T}
    choice = plain_tile_choice(T)
    choice === nothing && return false
    state = @atomic choice.state
    state == PLAIN_TILE_OPEN && time && (state = resolve_plain_tile!(choice, T))
    return state == PLAIN_TILE_WIDE &&
           plain_wide_shape(T, ta, tb, size(C, 1), size(C, 2), k)
end
@inline plain_gemm_wide(::Bool, ::Bool, ::Int, ::AbstractMatrix, ::AbstractMatrix,
                        ::AbstractMatrix, ::Bool) = false
@inline function plain_wide_shape(::Type{T}, ta::Bool, tb::Bool, m::Int, n::Int,
                                  k::Int) where {T}
    rule = PLAIN_WIDE_TILE
    ta || return m * sizeof(T) > rule.row_bytes
    tb && return n * sizeof(T) > rule.row_bytes &&
                 k >= type_entry(rule.transposed_inner, T)
    return m * sizeof(T) >= rule.transposed_row_bytes &&
           n >= type_entry(rule.transposed_columns, T)
end
# Whether a flag or a wrapped operand selects a transposed operand. Another
# character than `'N'` counts as one; the checked entry point rejects an
# invalid flag.
@inline plain_transposed(trans::AbstractChar) = !(trans == 'N' || trans == 'n')
@inline plain_transposed(::Union{Adjoint,Transpose}) = true
@inline plain_transposed(::AbstractMatrix) = false
# The inner dimension of a product from its first operand, with a flag or
# wrapped.
@inline plain_inner(trans::AbstractChar, A::AbstractMatrix) =
    size(A, plain_transposed(trans) ? 1 : 2)
@inline plain_inner(opA::AbstractMatrix) = size(opA, 2)

# The public call with unprofiled Fast, with `Fast()` or without an
# algorithm. Machine scalars are converted first, so that the call reuses
# the checked method compiled for the BLAS type of the arrays
# (`plain_scalar`). On x86-64 it reads the tile choice of the process
# (`fast_gemm_wide`).
@inline function gemm_unprofiled!(alg::Fast{Nothing}, transA::AbstractChar,
                                  transB::AbstractChar, α::Number, A::AbstractMatrix,
                                  B::AbstractMatrix, β::Number, C::AbstractMatrix,
                                  ws::Union{Workspace,Nothing})
    a, b = plain_scalar(:gemm!, :α, α, A, B, C), plain_scalar(:gemm!, :β, β, A, B, C)
    if fast_gemm_wide(alg, plain_transposed(transA), plain_transposed(transB),
                      plain_inner(transA, A), A, B, C, ws)
        ws === nothing && return gemm_wide!(alg, eltype(C), transA, transB, a, A, B, b, C)
        return gemm_wide!(alg, eltype(C), transA, transB, a, A, B, b, C, ws)
    end
    return gemm_flag_b!(op_flag(transA, eltype(A)), transB, a, A, B, b, C, ws, alg)
end
@inline function gemm_unprofiled!(alg::Fast{Nothing}, α::Number, opA::AbstractMatrix,
                                  opB::AbstractMatrix, β::Number, C::AbstractMatrix,
                                  ws::Union{Workspace,Nothing})
    a = plain_scalar(:gemm!, :α, α, opA, opB, C)
    b = plain_scalar(:gemm!, :β, β, opA, opB, C)
    if fast_gemm_wide(alg, plain_transposed(opA), plain_transposed(opB), plain_inner(opA),
                      opA, opB, C, ws)
        ws === nothing && return gemm_wide!(alg, eltype(C), a, opA, opB, b, C)
        return gemm_wide!(alg, eltype(C), a, opA, opB, b, C, ws)
    end
    fa, A = unwrap_op(opA)
    fb, B = unwrap_op(opB)
    return gemm_checked!(fa, fb, a, A, B, b, C, ws, alg)
end

# Whether a public call of `gemm!` with the algorithm `alg` runs the wide
# tile (`gemm_unprofiled!`): unprofiled Fast, the choice of the process for
# the shape, and a supplied workspace that meets both minima. Either tile
# can require more space because their packing thresholds differ. Fall back
# to the default tile for shorter buffers so it enforces its usual minimum
# regardless of the process choice. The dimensions are those of
# the arguments before the checks of the entry point, which the selected
# call runs.
@inline function fast_gemm_wide(alg::Fast{Nothing}, ta::Bool, tb::Bool, k::Int,
                                A::AbstractMatrix, B::AbstractMatrix, C::AbstractMatrix,
                                ws::Union{Workspace,Nothing})
    plain_gemm_wide(ta, tb, k, A, B, C, ws === nothing) || return false
    !ta && tb && thin_complex(alg, eltype(C), size(C, 1), size(C, 2), k) && return false
    ws === nothing && return true
    return holds_wide_tile(eltype(C), size(C, 1), size(C, 2), k, ws)
end
@noinline function holds_wide_tile(::Type{T}, m::Int, n::Int, k::Int, ws::Workspace) where {T}
    required = fast_gemm_bytes(tiles -> gemm_minimum_workspace(T, m, n, k, tiles),
                               PLAIN_FAST, T)
    return length(ws) >= required
end

# `gemm!` with the wide tile for element type `T` and the thresholds of
# `alg`. The algorithm is a large value with references: the call boundary
# keeps its copy and its GC frame out of the entry point, which runs the
# default tile without either.
@noinline function gemm_wide!(alg::Fast{Nothing}, ::Type{T},
                              args::Vararg{Any,N}) where {T,N}
    # The stored algorithm passes by reference. One expression for both
    # cases copies its 2.4 kB on every call (55 ns on a Xeon W-2145).
    alg === PLAIN_FAST && return gemm!(args..., plain_wide(T))
    return gemm!(args..., fast_wide(alg, T))
end
@inline fast_wide(alg::Fast{Nothing}, ::Type{T}) where {T} =
    with_policy_profile(alg, plain_wide(T).profile)

# The bytes of a workspace query of `gemm!` with Fast. For unprofiled Fast on
# x86-64 they cover both tiles.
@inline function fast_gemm_bytes(query::F, alg::Fast, ::Type{T}) where {F,T}
    bytes = query(fast_tiles(alg, default_gemm(T), T))
    wide = alg isa Fast{Nothing} ? plain_wide(T) : nothing
    wide === nothing && return bytes
    return max(bytes, query(fast_tiles(wide, default_gemm(T), T)))
end
