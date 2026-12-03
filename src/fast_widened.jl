# Whether `alg` widens the promoted type of the arrays. Widened Fast `trmm!`
# and `trsm!` take the selection of `Fast` where it does not. Their workspace
# queries for a type that the widening keeps cover both selections, since the
# callers also pass the compute type of widened arrays.
widens(alg::Widened, arrays::AbstractArray...) =
    widened(alg, compute_type(arrays...)) !== compute_type(arrays...)
# Whether the arrays share one BLAS type that `alg` keeps. Widened Fast
# symmetric, rank-k and rank-2k products then take the selection of `Fast`;
# arrays of several types keep the widened tiles, which convert on packing.
function keeps_storage(alg::Widened, arrays::AbstractArray...)
    T = compute_type(arrays...)
    return is_blas_type(T) && widened(alg, T) === T && all(A -> eltype(A) === T, arrays)
end

# SIMD widths count compute lanes. Unsupported storage combinations retain
# the widened reference path, including dual and mixed element types.
function fast_widened_dot(f::DotKernel, alg::Widened{F,<:Fast}, x::AbstractVector,
                          y::AbstractVector) where {F}
    check_arrays(nameof(f), x, y)
    # A promotion without a concrete type raises the error of `widened`
    # before the product type is formed.
    compute_type(alg, x, y)
    S = dot_result_type(alg, x, y)
    # The native complex Fast path uses interleaved lanes for homogeneous operands.
    S <: Union{ComplexF32,ComplexF64} && eltype(x) === eltype(y) === S && return alg.inner
    inner = vectorized_supported(S, x, y) ? default_algorithm(f, S) : Reference()
    return Widened{F}(inner)
end
for f in (:dot, :dotc, :dotu)
    @eval begin
        $f(x::AbstractVector, y::AbstractVector, alg::Widened{F,<:Fast}) where {F} =
            $f(x, y, fast_widened_dot($f, alg, x, y))
        rounding_depth(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T},
                       n::Integer) where {F<:AbstractFloat,T<:Number} =
            rounding_depth(f, alg.inner, widened(alg, T), n)
        underflow_weight(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T},
                         n::Integer) where {F<:AbstractFloat,T<:Number} =
            underflow_weight(f, alg.inner, widened(alg, T), n)
    end
end

function fast_widened_gemv(alg::Widened{F,<:Fast}, arrays::AbstractArray...) where {F}
    S = compute_type(alg, arrays...)
    inner = vectorized_supported(S, arrays...) ? default_gemv(S) : Reference()
    return Widened{F}(inner)
end
function gemv_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                       x::AbstractVector, beta::Number, y::AbstractVector,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    check_arrays(:gemv!, A, x, y)
    m, n = check_gemv_dims(flag, A, x, y)
    T = compute_type(alg, A, x, y)
    ws === nothing || check_workspace(:gemv!, ws, gemv_workspace_size(T, m, n, alg))
    return gemv_checked!(flag, alpha, A, x, beta, y, ws, fast_widened_gemv(alg, A, x, y))
end
function gemv_workspace_size(::Type{T}, m::Integer, n::Integer,
                              alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return gemv_workspace_size(S, m, n, default_gemv(S))
end
rounding_depth(f::typeof(gemv!), alg::Widened{F,<:Fast}, ::Type{T},
               m::Integer, n::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), m, n)
underflow_weight(f::typeof(gemv!), alg::Widened{F,<:Fast}, ::Type{T}, alpha::Number,
                 m::Integer, n::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, m, n)

function gemv_batch_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                             X::AbstractMatrix, beta::Number, Y::AbstractMatrix,
                             ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    check_arrays(:gemv_batch!, A, X, Y)
    m, n, _ = check_gemv_batch_dims(flag, A, X, Y)
    T = compute_type(alg, A, X, Y)
    ws === nothing || check_workspace(:gemv_batch!, ws, gemv_workspace_size(T, m, n, alg))
    return gemv_batch_checked!(flag, alpha, A, X, beta, Y, ws,
                               fast_widened_gemv(alg, A, X, Y))
end

function triangular_checked!(f::Union{typeof(trsv!),typeof(trmv!)}, upper::Bool,
                             flag::OpFlag, unit::Bool, A::AbstractMatrix,
                             x::AbstractVector, ws::Union{Workspace,Nothing},
                             alg::Widened{F,<:Fast}) where {F}
    kernel = f === trsv! ? :trsv! : :trmv!
    check_arrays(kernel, A, x)
    # Without a widening, the selection of `Fast` computes in the same type
    # and needs no workspace.
    widens(alg, A, x) || return triangular_checked!(f, upper, flag, unit, A, x, ws, alg.inner)
    n = check_triangular_dims(kernel, A, x)
    T = compute_type(alg, A, x)
    # The check takes the bytes of the widened drivers; the query also
    # covers a call of the same type that takes the selection of `Fast`.
    ws === nothing || check_workspace(kernel, ws,
        trsv_workspace_size(T, n, Widened{F}(default_triangular(T))))
    inner = ws !== nothing && vectorized_supported(T, A, x) ?
            default_triangular(T) : Reference()
    return triangular_checked!(f, upper, flag, unit, A, x, ws, Widened{F}(inner))
end
function trsv_workspace_size(::Type{T}, n::Integer,
                              alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    bytes = trsv_workspace_size(S, n, Widened{F}(default_triangular(S)))
    S === T && return max(bytes, trsv_workspace_size(T, n, alg.inner))
    return bytes
end
for f in (:trsv!, :trmv!)
    @eval begin
        rounding_depth(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T},
                       n::Integer) where {F<:AbstractFloat,T<:Number} =
            rounding_depth(f, alg.inner, widened(alg, T), n)
        underflow_weight(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T},
                         n::Integer) where {F<:AbstractFloat,T<:Number} =
            underflow_weight(f, alg.inner, widened(alg, T), n)
    end
end

# The tiled products also take arrays of the compute type (`check_tiled`).
function fast_widened_gemm(alg::Widened{F,<:Fast}, arrays::AbstractArray...) where {F}
    S = compute_type(alg, arrays...)
    inner = tiled_supported(S, arrays...) ? default_gemm(S) : Reference()
    return Widened{F}(inner)
end
function gemm_checked!(fa::OpFlag, fb::OpFlag, alpha::Number, A::AbstractMatrix,
                       B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    check_arrays(:gemm!, A, B, C)
    m, n, k = check_gemm_dims(fa, fb, A, B, C)
    T = compute_type(alg, A, B, C)
    S = widened(alg, T)
    ws === nothing ||
        check_workspace(:gemm!, ws, gemm_minimum_workspace(S, m, n, k, default_gemm(S)))
    return gemm_checked!(fa, fb, alpha, A, B, beta, C, ws, fast_widened_gemm(alg, A, B, C))
end
function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                              alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return gemm_workspace_size(S, m, n, k, default_gemm(S))
end
function gemm_workspace_size(::Type{T}, alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return gemm_workspace_size(S, default_gemm(S))
end
rounding_depth(f::typeof(gemm!), alg::Widened{F,<:Fast}, ::Type{T}, m::Integer,
               n::Integer, k::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), m, n, k)
underflow_weight(f::typeof(gemm!), alg::Widened{F,<:Fast}, ::Type{T}, alpha::Number,
                 m::Integer, n::Integer, k::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, m, n, k)

# The batch interface has no workspace, matching standalone workspace-free solves.
trsv_batch!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
            A::AbstractArray{<:Any,3}, X::AbstractMatrix,
            ::Widened{F,<:Fast}) where {F} =
    trsv_batch!(uplo, trans, diag, A, X, Widened{F}(Reference()))

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trmm!, A, B)
    # Without a widening, the selection of `Fast` computes in the same type
    # without the compute-type copies of the widened drivers.
    widens(alg, A, B) ||
        return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, alg.inner)
    m, n = check_trmm_dims(left, A, B)
    ws === nothing || check_workspace(:trmm!, ws,
        trmm_workspace_size(compute_type(A, B), left ? 'L' : 'R', m, n, alg))
    T = compute_type(alg, A, B)
    inner = ws !== nothing && vectorized_supported(T, A, B) ?
            default_triangular(T) : Reference()
    return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, Widened{F}(inner))
end
function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    bytes = trmm_workspace_size(S, side, m, n, Widened{F}(default_triangular(S)))
    S === T && return max(bytes, trmm_workspace_size(T, side, m, n, alg.inner))
    return bytes
end
rounding_depth(f::typeof(trmm!), alg::Widened{F,<:Fast}, ::Type{T},
               k::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), k)
underflow_weight(f::typeof(trmm!), alg::Widened{F,<:Fast}, ::Type{T}, alpha::Number,
                 k::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, k)

function trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trsm!, A, B)
    widens(alg, A, B) ||
        return trsm_checked!(side, upper, fa, unit, alpha, A, B, ws, alg.inner)
    reference = Widened{F}(Reference())
    m, n, T, _ = trsm_entry(left, alpha, A, B, reference)
    ws === nothing || check_workspace(:trsm!, ws,
        trsm_workspace_size(compute_type(A, B), left ? 'L' : 'R', m, n, alg))
    inner = vectorized_supported(T, A, B) ? default_trsm(T) : Reference()
    return trsm_checked!(side, upper, fa, unit, alpha, A, B, ws, Widened{F}(inner))
end
function trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    inner = Widened{F}(default_trsm(S))
    # Keep the two query calls separate: merging the algorithms can box the
    # result when the side is known only at run time.
    if side_flag(side)
        bytes = trsm_workspace_size(S, side, m, n, trsm_side_algorithm(inner, Val(true)))
    else
        bytes = trsm_workspace_size(S, side, m, n, trsm_side_algorithm(inner, Val(false)))
    end
    S === T && return max(bytes, trsm_workspace_size(T, side, m, n, alg.inner))
    return bytes
end
function trsm_side_bound(::Type{T}, side::Char,
                          alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    bytes = trsm_side_bound(S, side, Widened{F}(default_trsm(S)))
    S === T && return max(bytes, trsm_side_bound(T, side, alg.inner))
    return bytes
end
storage_roundings(::typeof(trsm!), ::Widened{<:AbstractFloat,<:Fast}, side::AbstractChar,
                  m::Integer, n::Integer) = 1
rounding_depth(f::typeof(trsm!), alg::Widened{F,<:Fast}, ::Type{T},
               k::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), k)
underflow_weight(f::typeof(trsm!), alg::Widened{F,<:Fast}, ::Type{T}, alpha::Number,
                 k::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, k)

function symm_checked!(kernel::Symbol, herm::Val, left::Bool, uplo::UpLo, alpha::Number,
                       A::AbstractMatrix, B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    check_arrays(kernel, A, B, C)
    keeps_storage(alg, A, B, C) &&
        return symm_checked!(kernel, herm, left, uplo, alpha, A, B, beta, C, ws, alg.inner)
    m, n = check_symm_dims(kernel, left, A, B, C)
    T = compute_type(alg, A, B, C)
    # The check takes the bytes of the widened tiles; the query also covers
    # a call of the same type that takes the selection of `Fast`.
    ws === nothing || check_workspace(kernel, ws,
        symm_workspace_size(T, left ? 'L' : 'R', m, n, Widened{F}(default_gemm(T))))
    return symm_checked!(kernel, herm, left, uplo, alpha, A, B, beta, C, ws,
                         fast_widened_gemm(alg, A, B, C))
end
# The queries of the widened tiled algorithm that the call selects, which
# reserve no dense copy of a small order, as for every widened algorithm.
# A type that the algorithm keeps can also be the type of a call that takes
# the selection of `Fast`, so its queries cover both.
function symm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    bytes = symm_workspace_size(S, side, m, n, Widened{F}(default_gemm(S)))
    S === T && return max(bytes, symm_workspace_size(T, side, m, n, alg.inner))
    return bytes
end
function symm_workspace_size(::Type{T}, alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    bytes = symm_workspace_size(S, Widened{F}(default_gemm(S)))
    S === T && return max(bytes, symm_workspace_size(T, alg.inner))
    return bytes
end

# These families support widening through their reference arithmetic.
# Resolve before validation so execution and type-only queries use one policy.
fast_reference(::Widened{F,<:Fast}) where {F} = Widened{F}(Reference())
native_precision(alg::Widened, ::Type{T}) where {T} = is_blas_type(T) && widened(alg, T) === T
for f in (:asum, :nrm2)
    @eval function $f(x::AbstractVector{T}, alg::Widened{F,<:Fast}) where {T,F}
        return $f(x, native_precision(alg, T) ? alg.inner : fast_reference(alg))
    end
end
for f in (:iamax, :sumsq)
    @eval $f(x::AbstractVector, alg::Widened{F,<:Fast}) where {F} =
        $f(x, fast_reference(alg))
end
for f in (:copy!, :swap!)
    @eval $f(x::AbstractVector, y::AbstractVector, alg::Widened{F,<:Fast}) where {F} =
        $f(x, y, fast_reference(alg))
end
axpy!(a::Number, x::AbstractVector, y::AbstractVector, alg::Widened{F,<:Fast}) where {F} =
    axpy!(a, x, y, fast_reference(alg))
scal!(a::Number, x::AbstractVector, alg::Widened{F,<:Fast}) where {F} =
    scal!(a, x, fast_reference(alg))
fill!(x::AbstractVector, a::Number, alg::Widened{F,<:Fast}) where {F} =
    fill!(x, a, fast_reference(alg))
axpby!(a::Number, x::AbstractVector, b::Number, y::AbstractVector,
       alg::Widened{F,<:Fast}) where {F} = axpby!(a, x, b, y, fast_reference(alg))
rot!(x::AbstractVector, y::AbstractVector, c::Number, s::Number,
     alg::Widened{F,<:Fast}) where {F} = rot!(x, y, c, s, fast_reference(alg))
axpy_dot!(a::Number, x::AbstractVector, y::AbstractVector, z::AbstractVector,
          alg::Widened{F,<:Fast}) where {F} = axpy_dot!(a, x, y, z, fast_reference(alg))
for f in (:ger!, :geru!, :gerc!)
    @eval $f(a::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
             alg::Widened{F,<:Fast}) where {F} = $f(a, x, y, A, fast_reference(alg))
end
for f in (:syr!, :her!)
    @eval $f(u::AbstractChar, a::Number, x::AbstractVector, A::AbstractMatrix,
             alg::Widened{F,<:Fast}) where {F} = $f(u, a, x, A, fast_reference(alg))
    @eval $f(u::AbstractChar, a::Number, x::AbstractVector, A::AbstractMatrix,
             ws::Workspace, alg::Widened{F,<:Fast}) where {F} =
        $f(u, a, x, A, ws, fast_reference(alg))
end
for f in (:syr2!, :her2!)
    @eval $f(u::AbstractChar, a::Number, x::AbstractVector, y::AbstractVector,
             A::AbstractMatrix, alg::Widened{F,<:Fast}) where {F} =
        $f(u, a, x, y, A, fast_reference(alg))
    @eval $f(u::AbstractChar, a::Number, x::AbstractVector, y::AbstractVector,
             A::AbstractMatrix, ws::Workspace, alg::Widened{F,<:Fast}) where {F} =
        $f(u, a, x, y, A, ws, fast_reference(alg))
end
syr_workspace_size(::Type{T}, n::Integer, alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat} =
    syr_workspace_size(T, n, fast_reference(alg))
for f in (:ger_batch!, :gerc_batch!)
    @eval $f(a::Number, X::AbstractMatrix, Y::AbstractMatrix, A::AbstractArray{<:Any,3},
             alg::Widened{F,<:Fast}) where {F} = $f(a, X, Y, A, fast_reference(alg))
end
nrm2_batch!(r::AbstractVector, X::AbstractMatrix, alg::Widened{F,<:Fast}) where {F} =
    nrm2_batch!(r, X, fast_reference(alg))
function symv_checked!(kernel::Symbol, herm::Val, uplo::UpLo, a::Number,
                       A::AbstractMatrix, x::AbstractVector, b::Number, y::AbstractVector,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    T = eltype(A)
    eltype(x) === eltype(y) === T && native_precision(alg, T) &&
        return symv_checked!(kernel, herm, uplo, a, A, x, b, y, ws, alg.inner)
    return symv_checked!(kernel, herm, uplo, a, A, x, b, y, ws, fast_reference(alg))
end
symv_workspace_size(::Type{T}, n::Integer, alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat} =
    symv_workspace_size(T, n, native_precision(alg, T) ? alg.inner : fast_reference(alg))
for f in (:axpy!, :axpby!, :scal!, :rot!)
    @eval rounding_depth(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T},
                         n::Integer) where {F<:AbstractFloat,T<:Number} =
        rounding_depth(f, fast_reference(alg), widened(alg, T), n)
end
# A type that the algorithm widens is a storage type, whose call runs the
# widened reference. A type that it keeps can be the storage type of a native
# Fast call or the compute type of a widened one; Fast's reduction bounds
# cover both schedules.
widened_fast_bound(alg::Widened{F,<:Fast}, ::Type{T}) where {F,T} =
    native_precision(alg, T) ? alg.inner : fast_reference(alg)
for f in (:asum, :nrm2), query in (:rounding_depth, :underflow_weight)
    @eval $query(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T}, n::Integer) where
        {F<:AbstractFloat,T<:Number} =
        $query(f, widened_fast_bound(alg, T), widened(alg, T), n)
end
for (fs, args) in (((:axpy!, :scal!), :(a::Number, n::Integer)),
                    ((:axpby!, :rot!), :(a::Number, b::Number, n::Integer)),
                    ((:ger!, :geru!, :gerc!), :(a::Number, m::Integer, n::Integer)))
    params = args.head === :tuple ? args.args : [args]
    names = map(p -> p.args[1], params)
    for f in fs
        @eval underflow_weight(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T},
                               $(params...)) where {F<:AbstractFloat,T<:Number} =
            underflow_weight(f, fast_reference(alg), widened(alg, T), $(names...))
    end
end
for f in (:ger!, :geru!, :gerc!)
    @eval rounding_depth(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T}, m::Integer,
                         n::Integer) where {F<:AbstractFloat,T<:Number} =
        rounding_depth(f, fast_reference(alg), widened(alg, T), m, n)
end

function rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, a::Number,
                 A::AbstractMatrix, b::Number, C::AbstractMatrix,
                 ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    keeps_storage(alg, A, C) &&
        return rank_k!(kernel, herm, uplo, fa, a, A, b, C, ws, alg.inner)
    n, k, T = rank_k_entry(kernel, herm, fa, a, A, b, C, fast_reference(alg))
    ws === nothing ||
        check_workspace(kernel, ws, syrk_workspace_size(T, n, k, default_gemm(T)))
    return rank_k!(kernel, herm, uplo, fa, a, A, b, C, ws, fast_widened_gemm(alg, A, C))
end
function rank_2k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, a::Number,
                  A::AbstractMatrix, B::AbstractMatrix, b::Number, C::AbstractMatrix,
                  ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    keeps_storage(alg, A, B, C) &&
        return rank_2k!(kernel, herm, uplo, fa, a, A, B, b, C, ws, alg.inner)
    n, k, T = rank_2k_entry(kernel, herm, fa, a, A, B, b, C, fast_reference(alg))
    ws === nothing ||
        check_workspace(kernel, ws, gemmt_workspace_size(T, n, k, default_gemm(T)))
    return rank_2k!(kernel, herm, uplo, fa, a, A, B, b, C, ws,
                    fast_widened_gemm(alg, A, B, C))
end
function gemmt_checked!(uplo::UpLo, fa::OpFlag, fb::OpFlag, a::Number,
                        A::AbstractMatrix, B::AbstractMatrix, b::Number, C::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Widened{F,<:Fast}) where {F}
    keeps_storage(alg, A, B, C) &&
        return gemmt_checked!(uplo, fa, fb, a, A, B, b, C, ws, alg.inner)
    n, k, T = gemmt_entry(fa, fb, a, A, B, b, C, fast_reference(alg))
    ws === nothing ||
        check_workspace(:gemmt!, ws, gemmt_workspace_size(T, n, k, default_gemm(T)))
    return gemmt_checked!(uplo, fa, fb, a, A, B, b, C, ws, fast_widened_gemm(alg, A, B, C))
end
for f in (:syrk_workspace_size, :gemmt_workspace_size)
    @eval begin
        function $f(::Type{T}, n::Integer, k::Integer,
                    alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
            S = widened(alg, T)
            bytes = $f(S, n, k, default_gemm(S))
            S === T && return max(bytes, $f(T, n, k, alg.inner))
            return bytes
        end
        function $f(::Type{T}, alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat}
            S = widened(alg, T)
            bytes = $f(S, default_gemm(S))
            S === T && return max(bytes, $f(T, alg.inner))
            return bytes
        end
    end
end
# Bound all compute-type defaults because this query has no element-type input.
storage_blocks(::Fast, k::Integer) =
    max(1, map(T -> storage_blocks(default_gemm(T), k),
               (Float32, Float64, ComplexF32, ComplexF64))...)
rounding_depth(f::Rank2kKernel, alg::Widened{F,<:Fast}, ::Type{T},
               n::Integer, k::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), n, k)
underflow_weight(f::Rank2kKernel, alg::Widened{F,<:Fast}, ::Type{T}, a::Number,
                 n::Integer, k::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), a, n, k)

reference_precision(alg::Widened{F,<:Fast}) where {F} = fast_reference(alg)

# The product pullbacks take the widened tiled algorithm of the compute type
# for arrays of one storage type and the widened reference otherwise; their
# queries take the tiled algorithm, whose workspace bounds the reference's.
function fast_widened_pullback(alg::Widened{F,<:Fast}, arrays::AbstractArray...) where {F}
    S = compute_type(alg, arrays...)
    return Widened{F}(vectorized_supported(S, arrays...) ? default_gemm(S) : Reference())
end
fast_pullback_bound(alg::Widened{F,<:Fast}, ::Type{T}) where {F,T} =
    Widened{F}(default_gemm(widened(alg, T)))
gemm_pullback!(kernel::Symbol, cot_a::Bool, ta::Char, tb::Char, a::Number,
               M::AbstractMatrix, Cbar::AbstractMatrix, b::Number, out::AbstractMatrix,
               m::Int, n::Int, k::Int, ws::Workspace, alg::Widened{F,<:Fast}) where {F} =
    gemm_pullback!(kernel, cot_a, ta, tb, a, M, Cbar, b, out, m, n, k, ws,
                   fast_widened_pullback(alg, M, Cbar, out))
for f in (:symm_pullback_a_checked!, :symm_pullback_b_checked!)
    @eval $f(kernel::Symbol, herm::Bool, side::AbstractChar, uplo::AbstractChar, a::Number,
             M::AbstractMatrix, Cbar::AbstractMatrix, b::Number, out::AbstractMatrix,
             ws::Workspace, alg::Widened{F,<:Fast}) where {F} =
        $f(kernel, herm, side, uplo, a, M, Cbar, b, out, ws,
           fast_widened_pullback(alg, M, Cbar, out))
end
rank_k_pullback!(kernel::Symbol, herm::Val, uplo::AbstractChar, trans::AbstractChar,
                 a::Number, A::AbstractMatrix, Cbar::AbstractMatrix, b::Number,
                 Abar::AbstractMatrix, ws::Workspace, alg::Widened{F,<:Fast}) where {F} =
    rank_k_pullback!(kernel, herm, uplo, trans, a, A, Cbar, b, Abar, ws,
                     fast_widened_pullback(alg, A, Cbar, Abar))
for f in (:trsm_pullback!, :trmm_pullback!)
    @eval $f(side::AbstractChar, uplo::AbstractChar, trans::AbstractChar,
             diag::AbstractChar, a::Number, A::AbstractMatrix, B::AbstractMatrix,
             Xbar::AbstractMatrix, b::Number, Abar::AbstractMatrix, ws::Workspace,
             alg::Widened{F,<:Fast}) where {F} =
        $f(side, uplo, trans, diag, a, A, B, Xbar, b, Abar, ws,
           fast_widened_pullback(alg, A, B, Xbar, Abar))
end
trsm_cotangent_b!(side::AbstractChar, uplo::AbstractChar, trans::AbstractChar,
                  diag::AbstractChar, a::Number, A::AbstractMatrix, Xbar::AbstractMatrix,
                  ws::Workspace, alg::Widened{F,<:Fast}) where {F} =
    trsm_cotangent_b!(side, uplo, trans, diag, a, A, Xbar, ws,
                      fast_widened_pullback(alg, A, Xbar))

# The workspace queries of widened Fast compositions and pullbacks: those of
# the algorithm that the call selects, in the compute type, with the flags and
# dimensions of each query. The product pullbacks bound their tiled algorithm,
# the others take the widened reference.
fast_reference(alg::Widened{F,<:Fast}, ::Type) where {F} = fast_reference(alg)
for (query, args, resolve) in (
        (:gemmw_workspace_size, (:m, :n, :k), :fast_reference),
        (:syrkw_workspace_size, (:n, :k), :fast_reference),
        (:gemm3_workspace_size, (:order, :m, :p, :q, :n), :fast_reference),
        (:sycong_workspace_size, (:trans, :m, :n), :fast_reference),
        (:sy2cong_workspace_size, (:trans, :m, :n), :fast_reference),
        (:pocong_workspace_size, (:m, :n), :fast_reference),
        (:hegst_workspace_size, (:itype, :n), :fast_reference),
        (:gemm_pullback_workspace_size, (:m, :n, :k), :fast_pullback_bound),
        (:symm_pullback_workspace_size, (:side, :m, :n), :fast_pullback_bound),
        (:syrk_pullback_workspace_size, (:n, :k), :fast_pullback_bound),
        (:trmm_pullback_workspace_size, (:side, :m, :n), :fast_pullback_bound),
        (:trsm_pullback_workspace_size, (:side, :m, :n), :fast_pullback_bound),
        (:potrf_pullback_workspace_size, (:n,), :fast_reference),
        (:getrf_pullback_workspace_size, (:m, :n), :fast_reference),
        (:trtri_pullback_workspace_size, (:n,), :fast_reference),
        (:potri_pullback_workspace_size, (:n,), :fast_reference),
    )
    params = map(a -> a in (:order, :trans, :side) ? :($a::AbstractChar) :
                      :($a::Integer), args)
    @eval $query(::Type{T}, $(params...), alg::Widened{F,<:Fast}) where {T,F<:AbstractFloat} =
        $query(widened(alg, T), $(args...), $resolve(alg, T))
end

sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                       alg::Split{<:Widened{<:AbstractFloat,<:Fast}}) where {T} =
    sycong_workspace_size(widened(alg, T), trans, m, n, reference_precision(alg))
side_algorithm(::Widened{<:AbstractFloat,<:Fast}) = true

for f in (:sycong!, :hecong!, :sy2cong!, :he2cong!, :pocong!)
    @eval rounding_depth(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T}, m::Integer,
                         n::Integer) where {F<:AbstractFloat,T<:Number} =
        rounding_depth(f, fast_reference(alg), widened(alg, T), m, n)
end
rounding_depth(f::CongruenceKernel, alg::Split{<:Widened{<:AbstractFloat,<:Fast}},
               ::Type{T}, m::Integer, n::Integer) where {T<:Number} =
    rounding_depth(f, reference_precision(alg), widened(alg, T), m, n)
rounding_depth(f::GeneralizedKernel, alg::Widened{F,<:Fast}, ::Type{T},
               itype::Integer, n::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, fast_reference(alg), widened(alg, T), itype, n)

rounding_depth(f::SymvKernel, alg::Widened{F,<:Fast}, ::Type{T},
               n::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, widened_fast_bound(alg, T), widened(alg, T), n)
underflow_weight(f::SymvKernel, alg::Widened{F,<:Fast}, ::Type{T}, a::Number,
                 n::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, fast_reference(alg), widened(alg, T), a, n)
for f in (:syrk!, :herk!, :gemmt!)
    @eval underflow_weight(f::typeof($f), alg::Widened{F,<:Fast}, ::Type{T}, a::Number,
                           n::Integer, k::Integer) where {F<:AbstractFloat,T<:Number} =
        underflow_weight(f, alg.inner, widened(alg, T), a, n, k)
end
