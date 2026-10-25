"""
    Fast(; qr_crossover=64, trmm_pack_order=128, trmm_pack_columns=128,
         trmm_unpacked_max=512) <: Algorithm

An explicit performance policy for [`geqrf!`](@ref) and [`trmm!`](@ref).
It selects existing algorithms by dimensions, element types, layout and
workspace availability. It does not detect the machine, allocate workspace,
change the compute precision or enable compiler fast-math transformations.
Other kernels and compositions do not accept it.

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

function fast_qr(::Type{T}, alg::Fast) where {T}
    is_blas_type(T) || return default_geqrf(T)
    b = blocked_geqrf(T)
    return Blocked(b.nb, b.update, b.solve, b.panel; crossover=alg.qr_crossover)
end

function geqrf_checked!(A::AbstractMatrix, tau::AbstractVector,
                        ws::Union{Workspace,Nothing}, alg::Fast)
    inner = ws === nothing ? default_geqrf(eltype(A)) : fast_qr(eltype(A), alg)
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
