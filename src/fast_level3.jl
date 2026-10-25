# Keep the default driver's packing and fallback decisions intact.
function gemm_checked!(fa::OpFlag, fb::OpFlag, alpha::Number, A::AbstractMatrix,
                       B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    m, n, k, T = gemm_entry(fa, fb, alpha, A, B, beta, C, nothing)
    ws === nothing || check_workspace(:gemm!, ws, gemm_workspace_size(T, m, n, k, alg))
    return gemm_checked!(fa, fb, alpha, A, B, beta, C, ws,
                         default_algorithm(gemm!, A, B, C))
end

gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer, ::Fast) where {T} =
    gemm_workspace_size(T, m, n, k, default_gemm(T))
gemm_workspace_size(::Type{T}, ::Fast) where {T} =
    gemm_workspace_size(T, default_gemm(T))

# Mixed operands can select Reference even when their promotion is a BLAS type.
function rounding_depth(f::typeof(gemm!), ::Fast, ::Type{T}, m::Integer,
                        n::Integer, k::Integer) where {T<:Number}
    return max(rounding_depth(f, default_gemm(T), T, m, n, k),
               rounding_depth(f, Reference(), T, m, n, k))
end
function underflow_weight(f::typeof(gemm!), ::Fast, ::Type{T}, alpha::Number,
                          m::Integer, n::Integer, k::Integer) where {T<:Number}
    return max(underflow_weight(f, default_gemm(T), T, alpha, m, n, k),
               underflow_weight(f, Reference(), T, alpha, m, n, k))
end

function symm_checked!(kernel::Symbol, herm::Val, left::Bool, uplo::UpLo, alpha::Number,
                       A::AbstractMatrix, B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(kernel, A, B, C)
    m, n = size(C)
    k = left ? m : n
    (size(A) == (k, k) && size(B) == (m, n)) ||
        throw_symm_dims(kernel, left, size(A), size(B), size(C))
    T = compute_type(A, B, C)
    ws === nothing ||
        check_workspace(kernel, ws, symm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    f = herm === Val(true) ? hemm! : symm!
    return symm_checked!(kernel, herm, left, uplo, alpha, A, B, beta, C, ws,
                         default_algorithm(f, A, B, C))
end

# Structured products pack at every size with workspace; keep their own query.
symm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                     ::Fast) where {T} = symm_workspace_size(T, side, m, n, default_gemm(T))
symm_workspace_size(::Type{T}, ::Fast) where {T} =
    symm_workspace_size(T, default_gemm(T))

function rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, alpha::Number,
                 A::AbstractMatrix, beta::Number, C::AbstractMatrix,
                 ws::Union{Workspace,Nothing}, alg::Fast)
    n, k, T = rank_k_entry(kernel, herm, fa, alpha, A, beta, C, nothing)
    ws === nothing || check_workspace(kernel, ws, syrk_workspace_size(T, n, k, alg))
    f = herm === Val(true) ? herk! : syrk!
    return rank_k!(kernel, herm, uplo, fa, alpha, A, beta, C, ws,
                   default_algorithm(f, A, C))
end

syrk_workspace_size(::Type{T}, n::Integer, k::Integer, ::Fast) where {T} =
    syrk_workspace_size(T, n, k, default_gemm(T))
syrk_workspace_size(::Type{T}, ::Fast) where {T} =
    syrk_workspace_size(T, default_gemm(T))

function rank_2k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, alpha::Number,
                  A::AbstractMatrix, B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                  ws::Union{Workspace,Nothing}, alg::Fast)
    n, k, T = rank_2k_entry(kernel, herm, fa, alpha, A, B, beta, C, nothing)
    ws === nothing || check_workspace(kernel, ws, gemmt_workspace_size(T, n, k, alg))
    f = herm === Val(true) ? her2k! : syr2k!
    return rank_2k!(kernel, herm, uplo, fa, alpha, A, B, beta, C, ws,
                    default_algorithm(f, A, B, C))
end

gemmt_workspace_size(::Type{T}, n::Integer, k::Integer, ::Fast) where {T} =
    gemmt_workspace_size(T, n, k, default_gemm(T))
gemmt_workspace_size(::Type{T}, ::Fast) where {T} =
    gemmt_workspace_size(T, default_gemm(T))

# Bound the entire two-product composition, including stores after each block.
function rounding_depth(f::Rank2kKernel, ::Fast, ::Type{T}, n::Integer,
                        k::Integer) where {T<:Number}
    return max(rounding_depth(f, default_gemm(T), T, n, k),
               rounding_depth(f, Reference(), T, n, k))
end
function underflow_weight(f::Rank2kKernel, ::Fast, ::Type{T}, alpha::Number,
                          n::Integer, k::Integer) where {T<:Number}
    return max(underflow_weight(f, default_gemm(T), T, alpha, n, k),
               underflow_weight(f, Reference(), T, alpha, n, k))
end

function gemmt_checked!(uplo::UpLo, fa::OpFlag, fb::OpFlag, alpha::Number,
                        A::AbstractMatrix, B::AbstractMatrix, beta::Number,
                        C::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Fast)
    n, k, T = gemmt_entry(fa, fb, alpha, A, B, beta, C, nothing)
    ws === nothing || check_workspace(:gemmt!, ws, gemmt_workspace_size(T, n, k, alg))
    return gemmt_checked!(uplo, fa, fb, alpha, A, B, beta, C, ws,
                          default_algorithm(gemmt!, A, B, C))
end

function trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    left = side isa Bool ? side : side === Val(true)
    m, n, T = trsm_entry(left, alpha, A, B, nothing)
    ws === nothing ||
        check_workspace(:trsm!, ws, trsm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    return trsm_checked!(side, upper, fa, unit, alpha, A, B, ws,
                         default_algorithm(trsm!, A, B))
end

trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                     ::Fast) where {T} = trsm_workspace_size(T, side, m, n, default_trsm(T))
trsm_workspace_size(::Type{T}, ::Fast) where {T} = trsm_workspace_size(T, default_trsm(T))

# Every selected solve retains the reference substitution order and bound.
rounding_depth(f::typeof(trsm!), ::Fast, ::Type{T}, k::Integer) where {T<:Number} =
    rounding_depth(f, Reference(), T, k)
underflow_weight(f::typeof(trsm!), ::Fast, ::Type{T}, alpha::Number,
                  k::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, alpha, k)

function gemmw!(transA::AbstractChar, transB::AbstractChar, alpha::Number, A::AbstractMatrix,
                d::AbstractVector, B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                ws::Workspace, alg::Fast)
    check_arrays(:gemmw!, A, d, B, C)
    m, k = op_size(op_flag(transA, eltype(A)), A)
    kb, n = op_size(op_flag(transB, eltype(B)), B)
    (kb == k && vector_length(d) == k && size(C) == (m, n)) ||
        throw_weighted_dims(:gemmw!, (m, k), vector_length(d), (kb, n), size(C))
    T = compute_type(A, d, B, C)
    check_workspace(:gemmw!, ws, gemmw_workspace_size(T, m, n, k, alg))
    return gemmw!(transA, transB, alpha, A, d, B, beta, C, ws,
                   default_algorithm(gemmw!, A, d, B, C))
end

function weighted_rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, trans::AbstractChar,
                          alpha::Number, A::AbstractMatrix, d::AbstractVector, beta::Number,
                          C::AbstractMatrix, ws::Workspace, alg::Fast)
    check_arrays(kernel, A, d, C)
    n, k = op_size(rank_k_flag(kernel, herm, trans, eltype(A)), A)
    (vector_length(d) == k && size(C) == (n, n)) ||
        throw_weighted_dims(kernel, (n, k), vector_length(d), (k, n), size(C))
    T = compute_type(A, d, C)
    check_workspace(kernel, ws, syrkw_workspace_size(T, n, k, alg))
    f = herm === Val(true) ? herkw! : syrkw!
    return weighted_rank_k!(kernel, herm, uplo, trans, alpha, A, d, beta, C, ws,
                            default_algorithm(f, A, d, C))
end

gemmw_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer, ::Fast) where {T} =
    gemmw_workspace_size(T, m, n, k, default_gemm(T))
syrkw_workspace_size(::Type{T}, n::Integer, k::Integer, ::Fast) where {T} =
    syrkw_workspace_size(T, n, k, default_gemm(T))

function gemm3!(order::AbstractChar, transV::AbstractChar, transU::AbstractChar,
                alpha::Number, V::AbstractMatrix, A::AbstractMatrix, U::AbstractMatrix,
                beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    order_flag(order)
    check_arrays(:gemm3!, V, A, U, C)
    m, p = op_size(op_flag(transV, eltype(V)), V)
    q, n = op_size(op_flag(transU, eltype(U)), U)
    (size(A) == (p, q) && size(C) == (m, n)) ||
        throw_gemm3_dims((m, p), size(A), (q, n), size(C))
    T = compute_type(V, A, U, C)
    check_workspace(:gemm3!, ws, gemm3_workspace_size(T, order, m, p, q, n, alg))
    return gemm3!(order, transV, transU, alpha, V, A, U, beta, C, ws,
                  default_algorithm(gemm3!, V, A, U, C))
end

gemm3_workspace_size(::Type{T}, order::AbstractChar, m::Integer, p::Integer,
                       q::Integer, n::Integer, ::Fast) where {T} =
    gemm3_workspace_size(T, order, m, p, q, n, default_gemm(T))

function potrs_checked!(uplo::UpLo, A::AbstractMatrix, B::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:potrs!, A, B)
    n = check_square(:potrs!, A)
    size(B, 1) == n || throw_solve_dims(:potrs!, size(A), size(B))
    T = check_solve_types(:potrs!, A, B)
    ws === nothing || check_workspace(:potrs!, ws, potrs_workspace_size(T, n, size(B, 2), alg))
    return potrs_checked!(uplo, A, B, ws, default_algorithm(potrs!, A, B))
end

function getrs_checked!(trans::AbstractChar, A::AbstractMatrix, ipiv::AbstractVector,
                        B::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:getrs!, A, ipiv, B)
    n = check_square(:getrs!, A)
    size(B, 1) == n || throw_solve_dims(:getrs!, size(A), size(B))
    T = check_solve_types(:getrs!, A, B)
    ws === nothing || check_workspace(:getrs!, ws, getrs_workspace_size(T, n, size(B, 2), alg))
    return getrs_checked!(trans, A, ipiv, B, ws, default_algorithm(getrs!, A, ipiv, B))
end

potrs_workspace_size(::Type{T}, n::Integer, m::Integer, ::Fast) where {T} =
    potrs_workspace_size(T, n, m, default_trsm(T))
getrs_workspace_size(::Type{T}, n::Integer, m::Integer, ::Fast) where {T} =
    getrs_workspace_size(T, n, m, default_trsm(T))

potrf_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing}, ::Fast) =
    potrf_checked!(uplo, A, ws, default_algorithm(potrf!, A))
getrf_checked!(A::AbstractMatrix, ipiv::AbstractVector, ws::Union{Workspace,Nothing}, ::Fast) =
    getrf_checked!(A, ipiv, ws, default_algorithm(getrf!, A, ipiv))
potrf_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    potrf_workspace_size(T, n, default_potrf(T))
getrf_workspace_size(::Type{T}, m::Integer, n::Integer, ::Fast) where {T} =
    getrf_workspace_size(T, m, n, default_getrf(T))
rounding_depth(::typeof(potrf!), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(potrf!, default_potrf(T), T, n)
underflow_weight(::typeof(potrf!), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(potrf!, default_potrf(T), T, n)
rounding_depth(::typeof(getrf!), ::Fast, ::Type{T}, m::Integer, n::Integer) where {T<:Number} =
    rounding_depth(getrf!, default_getrf(T), T, m, n)
underflow_weight(::typeof(getrf!), ::Fast, ::Type{T}, m::Integer, n::Integer) where {T<:Number} =
    underflow_weight(getrf!, default_getrf(T), T, m, n)

trtri_checked!(uplo::UpLo, unit::Bool, A::AbstractMatrix,
                ws::Union{Workspace,Nothing}, ::Fast) =
    trtri_checked!(uplo, unit, A, ws, default_algorithm(trtri!, A))
potri_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing}, ::Fast) =
    potri_checked!(uplo, A, ws, default_algorithm(potri!, A))
trtri_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    trtri_workspace_size(T, n, default_trtri(T))
potri_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    potri_workspace_size(T, n, default_trtri(T))
rounding_depth(f::Union{typeof(trtri!),typeof(potri!)}, ::Fast, ::Type{T},
                n::Integer) where {T<:Number} = rounding_depth(f, default_trtri(T), T, n)
underflow_weight(f::Union{typeof(trtri!),typeof(potri!)}, ::Fast, ::Type{T},
                  n::Integer) where {T<:Number} = underflow_weight(f, default_trtri(T), T, n)

# Resolve the selected side before querying its dimension-independent bound.
side_algorithm(::Fast) = true
trsm_side_bound(::Type{T}, side::Char, ::Fast) where {T} =
    trsm_side_bound(T, side, default_trsm(T))
