"""
    Fast(; qr_crossover=DEFAULT_QR_CROSSOVER, trmm_pack_order=16, trmm_pack_columns=128,
         trmm_unpacked_max=0) <: Algorithm

Select implementations for vector, matrix–vector, matrix and batch
kernels, factorizations, inverses, factor solves, weighted and triple products,
congruences, generalized reductions and direct pullbacks. Selection depends
on explicit policy fields, dimensions, element types, layout and workspace
availability. Generic and mixed-type fallbacks remain supported. The policy
does not detect the machine, allocate workspace, change compute precision or
enable compiler fast math. Coverage does not imply a speedup for every call.

Most calls resolve to their type-specific defaults. Batches resolve once
before the loop. Matrix products use their packing and triangle rules; TRSM and
factor solves retain substitution and pivot order. Factorizations retain
panel widths, branch rules, failure indices and partial-output behavior.
Compositions retain their stated association and panel boundaries, except
the congruences below. The QR and TRMM thresholds below affect their direct
selections.

Pass the same policy to execution and its workspace query. Queries cover
selected drivers and their reference fallbacks, so mixed operands can use
fewer bytes than the query reserves. A supplied workspace must meet the
mandatory minimum; GEMM and SYMM queries also reserve optional copies. Accuracy queries bound all selected paths. Direct pullbacks select
their supported derivative compositions. The direct QR pullback additionally
requires `primal_workspace=true` or `false`, matching the primal call, and
factors and cotangents of one element type.

Prepacking with `pack_b` or `pack_triangle` resolves once and stores a concrete
packed algorithm. Reuse calls take that packed operand without another Fast
argument. Triangle packing requires `Val('L')` or `Val('R')`; its size query
also accepts a character side. Packing retains its native-type restrictions
and has no Enzyme rules.

Supported inner roles of [`Blocked`](@ref), QR's [`Unblocked`](@ref) and
[`Sided`](@ref) resolve Fast to their type-specific defaults before
validation and sizing. Outer block sizes and crossovers remain explicit;
inner Fast threshold fields do not override them. [`Split`](@ref) retains
its split-triangle composition.

`Widened{F}(Fast())` selects widened implementations where supported,
including reference fallbacks and compute-type composition intermediates.
See [`Widened`](@ref) for supported families, storage rounding and workspace
requirements. Unsupported precision combinations remain errors.

For QR of a BLAS element type, a call with workspace uses [`blocked_geqrf`](@ref)
with the stated `qr_crossover`: at most that many remaining reflectors use the
unblocked panel. Without workspace it uses [`vectorized_geqrf`](@ref). Other
element types use the default algorithm. Query [`geqrf_workspace_size`](@ref)
with this policy before allocating the workspace.

For left TRMM with transposed real BLAS operands of the same type and
unit-stride columns, a call with workspace uses the default [`Packed`](@ref)
algorithm when the order `m` is at least `trmm_pack_order` and the number of
output columns at least `min(trmm_pack_columns, m ÷ 4)`. For left TRMM with transposed complex BLAS
operands of the same type, packing is skipped when both output dimensions are
at most `trmm_unpacked_max`, which is 0 by default, so that these calls keep
the default decision. Other cases use the default algorithm and its
workspace decision. The workspace query covers every flag combination for the
given side and dimensions, including calls that do not use all those bytes.

For [`sycong!`](@ref) and [`hecong!`](@ref) with arrays of one BLAS element
type, `A` of order `m` and `C` of order `n`, a tall basis takes the split
form, [`Split`](@ref) with the default of `gemm!`, and its bits: for
`trans = 'N'` when `m >= 2n` and `m >= 128`; for `'T'` or `'C'` and a complex
type when `m >= 4n` and `m >= 128`, or `m >= 2n` and `m >= 256`; and for a
real type when `m >= 8n` and `m >= 256`, `m >= 4n` and `m >= 512`, or
`m >= 2n` and `m >= 1024`. When both orders are at most 64, the call takes
the small routes that the `sycong!` docstring states: tiles that give the
triangle of [`gemm3!`](@ref) with the order `'L'` and round otherwise than
the default, and, with the bits of the default, the loops of the reference
kernels for both orders at most 2 and the composition for a complex type at
the larger of these orders. Other calls take the
composition in panels of
1024 columns of `C` (rows for `'N'`) instead of 256, with the bits of the
default. The split form needs `m² + mn` elements of workspace, and the wider
panels up to four times the intermediate of the default; the workspace query
covers the route of its dimensions, and the accuracy query the routes of
both flags. On a Xeon W-2145 with AVX-512 code
(`bench/congruence_routes.jl`), the split form took 0.43 to 1.03 of the time
of the default composition at the selected shapes, and the wider panels 0.82
to 1.03 for real and 0.92 to 1.06 for complex types from `n = 1024` to 2048.

The QR crossover is [`DEFAULT_QR_CROSSOVER`](@ref), measured on a Xeon
W-2145 and checked by exploratory Apple M1 measurements of Float64 and
ComplexF64, and the real TRMM rule from measurements of Float32 and Float64 on
a Xeon W-2145 with AVX-512 code (`bench/trmm_pack.jl`), where the packed
product took 0.1 to 0.98 times the default with the same workspace inside the
rule and up to 2.1 times outside it, with few columns of a large upper
triangle; on the M1 it took 0.53 to 0.66 times at orders 128 and 512. They are
performance choices, not a guarantee of a speedup on every machine or
shape. Skipping the packing of
complex transposed products saved time on the M1 up to order 512
(`trmm_unpacked_max=512`), and took 1.2 to 1.6 times as long as the default
with the same workspace on a Xeon W-2145 with AVX-512 code from order 128 to
512, so the portable default leaves it off. All thresholds are nonnegative
`Int` values. A zero `trmm_unpacked_max` disables the complex unpacked
preference for nonempty outputs. A crossover of `typemax(Int)` disables the corresponding selection
below that size.

Fast permits reassociation and trailing-bit differences between targets,
layouts, workspace choices and package versions. It does not promise portable
bit identity. The current implementation selects existing kernels without
host detection. Accuracy queries must cover every selected path. Compute
precision, robust division and norms, exceptional-value handling, zero-scalar
access rules, structure, pivot rules and partial-output behavior remain
required. Integer overflow and dual-number branch rules are unchanged.
Use an explicit reproducible algorithm when matching bits is required.
The usual argument, aliasing and allocation contracts still apply.
"""
struct Fast <: Algorithm
    qr_crossover::Int
    trmm_pack_order::Int
    trmm_pack_columns::Int
    trmm_unpacked_max::Int
    function Fast(; qr_crossover::Integer=DEFAULT_QR_CROSSOVER, trmm_pack_order::Integer=16,
                  trmm_pack_columns::Integer=128, trmm_unpacked_max::Integer=0)
        values = (qr_crossover, trmm_pack_order, trmm_pack_columns, trmm_unpacked_max)
        all(v -> 0 <= v <= typemax(Int), values) ||
            throw(ArgumentError("Fast thresholds must be nonnegative Int values"))
        return new(Int(qr_crossover), Int(trmm_pack_order), Int(trmm_pack_columns),
                   Int(trmm_unpacked_max))
    end
end

# Resolve at the public boundary, retaining the selected implementation's
# validation, scalar conversion and alias handling. No arithmetic is duplicated.
for f in (:dot, :dotc, :dotu, :copy!, :swap!)
    @eval $f(x::AbstractVector, y::AbstractVector, ::Fast) =
        $f(x, y, default_algorithm($f, x, y))
end
for f in (:asum, :iamax, :nrm2, :sumsq)
    @eval $f(x::AbstractVector, ::Fast) = $f(x, default_algorithm($f, x))
end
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
axpy_dot!(alpha::Number, x::AbstractVector, y::AbstractVector, z::AbstractVector, ::Fast) =
    axpy_dot!(alpha, x, y, z, default_algorithm(axpy_dot!, x, y, z))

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

function fast_qr(::Type{T}, alg::Fast) where {T}
    is_blas_type(T) || return default_geqrf(T)
    b = blocked_geqrf(T)
    return Blocked(b.nb, b.update, b.solve, b.panel; crossover=alg.qr_crossover)
end

fast_qr(::Type{T}, ::Nothing, ::Fast) where {T} = default_geqrf(T)
fast_qr(::Type{T}, ::Workspace, alg::Fast) where {T} = fast_qr(T, alg)

function geqrf_checked!(A::AbstractMatrix, tau::AbstractVector,
                        ws::Union{Workspace,Nothing}, alg::Fast)
    inner = fast_qr(eltype(A), ws, alg)
    return geqrf_checked!(A, tau, ws, inner)
end

geqrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast) where {T} =
    geqrf_workspace_size(T, m, n, fast_qr(T, alg))

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:trmm!, A, B)
    left = side isa Bool ? side : side === Val(true)
    m, n = check_trmm_dims(left, A, B)
    T = promote_type(eltype(A), eltype(B))
    ws === nothing || check_workspace(:trmm!, ws,
        trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    inner = default_algorithm(trmm!, A, B)
    if ws !== nothing && left && !(fa isa NoTrans) &&
       eltype(A) === eltype(B) && is_blas_type(T)
        if T <: Real && fast_trmm_packs(alg, m, n) && layout(A, B) isa UnitStride
            inner = default_gemm(T).packed
        elseif T <: Complex && m <= alg.trmm_unpacked_max && n <= alg.trmm_unpacked_max
            ws = nothing
        end
    end
    return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, inner)
end

# Whether a left TRMM of order m with n columns and op(A) transposed packs.
fast_trmm_packs(alg::Fast, m::Integer, n::Integer) =
    m >= alg.trmm_pack_order && n >= min(alg.trmm_pack_columns, m ÷ 4)

function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Fast) where {T}
    bytes = trmm_workspace_size(T, side, m, n, default_triangular(T))
    if side_flag(side) && is_blas_type(T) && T <: Real && fast_trmm_packs(alg, m, n)
        bytes = max(bytes, trmm_workspace_size(T, side, m, n, default_gemm(T).packed))
    end
    return bytes
end

function rounding_depth(::typeof(geqrf!), alg::Fast, ::Type{T}, m::Integer,
                         n::Integer) where {T<:Number}
    return max(rounding_depth(geqrf!, default_geqrf(T), T, m, n),
               rounding_depth(geqrf!, fast_qr(T, alg), T, m, n))
end
function underflow_weight(::typeof(geqrf!), alg::Fast, ::Type{T}, m::Integer,
                           n::Integer) where {T<:Number}
    return max(underflow_weight(geqrf!, default_geqrf(T), T, m, n),
               underflow_weight(geqrf!, fast_qr(T, alg), T, m, n))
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
