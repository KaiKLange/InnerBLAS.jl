# Retain the structured composition and its panel workspace.
function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    check_arrays(kernel, A, U, C)
    m, n = size(A, 1), size(C, 1)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    (size(A) == (m, m) && size(C) == (n, n) && size(U) == (left ? (m, n) : (n, m))) ||
        throw_congruence_dims(kernel, size(A), size(U), size(C), left)
    T = compute_type(A, U, C)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    f = herm === Val(true) ? hecong! : sycong!
    return congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C, ws,
                              default_algorithm(f, A, U, C))
end

function paired_congruence!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            V::AbstractMatrix, beta::Number, C::AbstractMatrix, ws::Workspace,
                            alg::Fast)
    check_arrays(kernel, A, U, V, C)
    m, n = size(A, 1), size(C, 1)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    (size(A) == (m, m) && size(C) == (n, n) && size(U) == (left ? (m, n) : (n, m)) &&
     size(V) == size(U)) || throw_congruence_dims(kernel, size(A), size(U), size(C), left)
    T = compute_type(A, U, V, C)
    check_workspace(kernel, ws, sy2cong_workspace_size(T, trans, m, n, alg))
    f = herm === Val(true) ? he2cong! : sy2cong!
    return paired_congruence!(kernel, herm, uploC, trans, uploA, alpha, A, U, V, beta, C, ws,
                              default_algorithm(f, A, U, V, C))
end

function pocong!(uploC::AbstractChar, uploF::AbstractChar, alpha::Number, F::AbstractMatrix,
                 U::AbstractMatrix, beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    uplo_flag(uploC)
    uplo_flag(uploF)
    check_arrays(:pocong!, F, U, C)
    m, n = size(U)
    (size(F) == (m, m) && size(C) == (n, n)) ||
        throw_congruence_dims(:pocong!, size(F), size(U), size(C), true)
    T = compute_type(F, U, C)
    check_workspace(:pocong!, ws, pocong_workspace_size(T, m, n, alg))
    return pocong!(uploC, uploF, alpha, F, U, beta, C, ws,
                   default_algorithm(pocong!, F, U, C))
end

sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                       ::Fast) where {T} = sycong_workspace_size(T, trans, m, n, default_gemm(T))
sy2cong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                        ::Fast) where {T} = sy2cong_workspace_size(T, trans, m, n, default_gemm(T))
pocong_workspace_size(::Type{T}, m::Integer, n::Integer, ::Fast) where {T} =
    pocong_workspace_size(T, m, n, default_gemm(T))
