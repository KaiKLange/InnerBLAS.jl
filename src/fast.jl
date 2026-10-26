"""
    Fast(; qr_crossover=64, trmm_pack_order=128, trmm_pack_columns=128,
         trmm_unpacked_max=512) <: Algorithm

An explicit performance policy for the level 1 and level 2 kernels and their
batches, [`gemm!`](@ref), [`gemmt!`](@ref), [`symm!`](@ref), [`hemm!`](@ref),
[`syrk!`](@ref), [`herk!`](@ref), [`syr2k!`](@ref), [`her2k!`](@ref),
[`geqrf!`](@ref), [`trmm!`](@ref), [`trsm!`](@ref), [`potrs!`](@ref),
[`getrs!`](@ref), [`potrf!`](@ref), [`getrf!`](@ref), [`gemm3!`](@ref) and the
weighted products [`gemmw!`](@ref), [`syrkw!`](@ref) and [`herkw!`](@ref),
and the congruences [`sycong!`](@ref), [`hecong!`](@ref), [`sy2cong!`](@ref),
[`he2cong!`](@ref), [`pocong!`](@ref), [`congruence!`](@ref), and the
generalized reductions [`sygst!`](@ref) and [`hegst!`](@ref), and inverses
[`trtri!`](@ref) and [`potri!`](@ref).
It selects existing algorithms by dimensions, element types, layout and
workspace availability. It does not detect the machine, allocate workspace,
change the compute precision or enable compiler fast-math transformations.
The direct GEMM, SYMM/HEMM, SYRK/HERK, TRMM/TRSM, POTRF/GETRF and
POTRS/GETRS and TRTRI/POTRI pullbacks also accept it,
selecting the default derivative composition from the derivative operands.
Their workspace queries cover that composition and its reference fallback.
The direct QR pullback also accepts it with the required keyword
`primal_workspace=true` or `false`, matching whether the primal had workspace.
Its factors and cotangents must have the same element type. Prepacking with
`pack_b` and `pack_triangle` and their size queries also accepts Fast, resolving
the existing packed default once and storing it in the packed operand.
Fast triangle packing takes `Val('L')` or `Val('R')` to keep its returned
plan type concrete; its size query also accepts a character side.
Supported inner roles of `Blocked` and QR's `Unblocked` also accept Fast;
they resolve the existing default for that role, retaining the outer block
size and crossover. `Widened{F}(Fast())` covers the kernels and compositions
that support explicit widening, using existing widened implementations.
Unsupported precision combinations remain errors. Level 1 and level 2 calls
select their existing default implementation, including reference fallbacks for mixed or
generic element types. This provides policy coverage without changing their
arithmetic or claiming a speedup. Batches resolve their default once before the
loop. The QR/TRMM thresholds do not affect them.
GEMM uses its existing default, including its packing decisions when workspace
is available, and reference fallbacks for mixed or generic operands. Both
forms of `gemm_workspace_size` accept the policy. GEMM accuracy queries bound
the default and reference paths. SYMM and HEMM also use their existing defaults,
including packing at every size with workspace. Use `symm_workspace_size`,
which supports both forms with this policy, for their workspace. SYRK and HERK
retain their default rank-k packing thresholds and triangle updates; both
forms of `syrk_workspace_size` accept the policy. SYR2K and HER2K use their
existing two-product composition and `gemmt_workspace_size` with this policy.
Their accuracy queries include the stores of both products. Direct `gemmt!`
calls also accept the policy, retaining the triangle drivers and the same
workspace and accuracy query envelopes. TRSM retains its existing side-specific
defaults and reference fallback, with both forms of `trsm_workspace_size`.
Its substitution order and accuracy bounds are those of the reference solve.
`potrs!` and `getrs!` retain their existing solve compositions and pivot order,
with native precision, supported factorization types and their workspace queries.
`potrf!` and `getrf!` resolve the existing blocked or reference default, retaining
panel widths, pivot and positivity rules, failure reporting and partial outputs.
Their workspace and accuracy queries resolve the same default.
`trtri!` and `potri!` likewise retain their default inverse composition,
singularity preflight and unit-diagonal rules, with matching workspace and
accuracy queries. Their existing Enzyme rules accept the primal policy.
Weighted products select their existing default using matrix and weight types;
their workspace queries include the weighted intermediate and selected packing.
`gemm3!` retains its explicit association and selects each GEMM by its stage
dimensions, with a reference fallback for mixed or generic element types.
Congruences retain their existing structured drivers, panel boundaries and
reference fallbacks. Their workspace and depth queries compose the stage
requirements; `congruence!` keeps its wrapper and triangle semantics.
Generalized reductions retain the default whole-matrix composition and its
reference fallback; their queries cover the selected solve or product stages.

Workspace queries for these kernels cover the selected default and reference paths.
The direct pullbacks validate workspace against the selected composition;
their type-only queries may reserve more for mixed operands.

For QR of a BLAS element type, a call with workspace uses [`blocked_geqrf`](@ref)
with the stated `qr_crossover`: at most that many remaining reflectors use the
unblocked panel. Without workspace it uses [`vectorized_geqrf`](@ref). Other
element types use the default algorithm. Query [`geqrf_workspace_size`](@ref)
with this policy before allocating the workspace.

For left TRMM with transposed real BLAS operands of the same type and
unit-stride columns, a call with workspace uses the default [`Packed`](@ref)
algorithm when the order is at least `trmm_pack_order` and the number of output
columns at least `trmm_pack_columns`. For left TRMM with transposed complex BLAS
operands of the same type, packing is skipped when both output dimensions are
at most `trmm_unpacked_max`. Other cases use the default algorithm and its
workspace decision. The workspace query covers every flag combination for the
given side and dimensions, including calls that do not use all those bytes.

The defaults come from exploratory M1 measurements of Float64 and ComplexF64;
they are performance choices, not a guarantee of a speedup on every machine or
shape. All thresholds are nonnegative `Int` values. A zero
`trmm_unpacked_max` disables the complex unpacked preference for nonempty
outputs. A crossover of `typemax(Int)` disables the corresponding selection
below that size.

Results need not match the default algorithm's bits. In particular, blocked QR
and packed real transposed TRMM change the accumulation order. Fixed inputs,
policy fields and workspace availability select the same arithmetic on every
machine. The accuracy queries cover both workspace and no-workspace paths.
The usual argument, zero-scalar, aliasing and allocation contracts still apply.
"""
struct Fast <: Algorithm
    qr_crossover::Int
    trmm_pack_order::Int
    trmm_pack_columns::Int
    trmm_unpacked_max::Int
    function Fast(; qr_crossover::Integer=64, trmm_pack_order::Integer=128,
                  trmm_pack_columns::Integer=128, trmm_unpacked_max::Integer=512)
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
# Cover both paths without inspecting arrays or introducing a new bound.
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
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trmm_dims(left, size(A), size(B))
    T = promote_type(eltype(A), eltype(B))
    ws === nothing || check_workspace(:trmm!, ws,
        trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    inner = default_algorithm(trmm!, A, B)
    if ws !== nothing && left && !(fa isa NoTrans) &&
       eltype(A) === eltype(B) && is_blas_type(T)
        if T <: Real && m >= alg.trmm_pack_order && n >= alg.trmm_pack_columns &&
           layout(A, B) isa UnitStride
            inner = default_gemm(T).packed
        elseif T <: Complex && m <= alg.trmm_unpacked_max && n <= alg.trmm_unpacked_max
            ws = nothing
        end
    end
    return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, inner)
end

function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Fast) where {T}
    bytes = trmm_workspace_size(T, side, m, n, default_triangular(T))
    if side_flag(side) && is_blas_type(T) && T <: Real &&
       m >= alg.trmm_pack_order && n >= alg.trmm_pack_columns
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
