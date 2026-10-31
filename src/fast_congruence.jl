# Retain the structured composition and its panel workspace. Arrays of one
# BLAS type take the default of `gemm!` for that type, whose workspace query
# is that of `Fast`, so the default path checks everything. Other arrays take
# `Reference()`, whose query can be smaller than that of `Fast` for a BLAS
# compute type, so the workspace is checked against the query of `Fast`
# first.
function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    f = herm === Val(true) ? hecong! : sycong!
    d = default_algorithm(f, A, U, C)
    d isa Reference ||
        return congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C,
                                  ws, d)
    check_arrays(kernel, A, U, C)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C)
    T = compute_type(A, U, C)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    return congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C, ws, d)
end

function paired_congruence!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            V::AbstractMatrix, beta::Number, C::AbstractMatrix, ws::Workspace,
                            alg::Fast)
    # The rules of `congruence_update!` with `Fast`.
    f = herm === Val(true) ? he2cong! : sy2cong!
    d = default_algorithm(f, A, U, V, C)
    d isa Reference ||
        return paired_congruence!(kernel, herm, uploC, trans, uploA, alpha, A, U, V, beta, C,
                                  ws, d)
    check_arrays(kernel, A, U, V, C)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C, V)
    T = compute_type(A, U, V, C)
    check_workspace(kernel, ws, sy2cong_workspace_size(T, trans, m, n, alg))
    return paired_congruence!(kernel, herm, uploC, trans, uploA, alpha, A, U, V, beta, C, ws,
                              d)
end

function pocong!(uploC::AbstractChar, uploF::AbstractChar, alpha::Number, F::AbstractMatrix,
                 U::AbstractMatrix, beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    # The rules of `congruence_update!` with `Fast`.
    d = default_algorithm(pocong!, F, U, C)
    d isa Reference || return pocong!(uploC, uploF, alpha, F, U, beta, C, ws, d)
    uplo_flag(uploC)
    uplo_flag(uploF)
    check_arrays(:pocong!, F, U, C)
    m, n = check_congruence_dims(:pocong!, true, F, U, C)
    T = compute_type(F, U, C)
    check_workspace(:pocong!, ws, pocong_workspace_size(T, m, n, alg))
    return pocong!(uploC, uploF, alpha, F, U, beta, C, ws, d)
end

sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                       ::Fast) where {T} = sycong_workspace_size(T, trans, m, n, default_gemm(T))
sy2cong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                        ::Fast) where {T} = sy2cong_workspace_size(T, trans, m, n, default_gemm(T))
pocong_workspace_size(::Type{T}, m::Integer, n::Integer, ::Fast) where {T} =
    pocong_workspace_size(T, m, n, default_gemm(T))

function reduce_generalized!(kernel::Symbol, herm::Val, itype::Integer, uplo::UpLo,
                             A::AbstractMatrix, B::AbstractMatrix, ws::Workspace, alg::Fast)
    # The rules of `congruence_update!` with `Fast`.
    f = herm === Val(true) ? hegst! : sygst!
    d = default_algorithm(f, A, B)
    d isa Reference || return reduce_generalized!(kernel, herm, itype, uplo, A, B, ws, d)
    check_itype(kernel, itype)
    check_arrays(kernel, A, B)
    n = check_generalized_dims(kernel, A, B)
    T = compute_type(A, B)
    check_workspace(kernel, ws, hegst_workspace_size(T, itype, n, alg))
    return reduce_generalized!(kernel, herm, itype, uplo, A, B, ws, d)
end

hegst_workspace_size(::Type{T}, itype::Integer, n::Integer, ::Fast) where {T} =
    hegst_workspace_size(T, itype, n, default_gemm(T))
function rounding_depth(f::GeneralizedKernel, ::Fast, ::Type{T}, itype::Integer,
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, default_gemm(T), T, itype, n),
               rounding_depth(f, Reference(), T, itype, n))
end

function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            beta::Number, C::AbstractMatrix, ws::Workspace, alg::Split{Fast})
    # The rules of `congruence_update!` with `Fast`.
    f = herm === Val(true) ? hecong! : sycong!
    d = Split(default_algorithm(f, A, U, C))
    d.inner isa Reference ||
        return congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C,
                                  ws, d)
    check_arrays(kernel, A, U, C)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C)
    T = compute_type(A, U, C)
    check_split_type(kernel, T)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    return congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C, ws, d)
end

sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                       ::Split{Fast}) where {T} =
    sycong_workspace_size(T, trans, m, n, Split(default_gemm(T)))
function rounding_depth(f::CongruenceKernel, ::Split{Fast}, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, Split(default_gemm(T)), T, m, n),
               rounding_depth(f, Split(Reference()), T, m, n))
end
