# Arrays of one BLAS type take the route of `congruence_fast_route`, checked
# once here. Others take the reference composition, after the check of the
# workspace against the query of `Fast`, which can exceed that of
# `Reference()`.
function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    check_arrays(kernel, A, U, C)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C)
    T = compute_type(A, U, C)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    f = herm === Val(true) ? hecong! : sycong!
    inner = default_algorithm(f, A, U, C)
    inner isa BySize &&
        return fast_congruence!(kernel, herm, uploC, uploA, alpha, A, U, beta, C, ws, inner,
                                congruence_fast_route(T, left, m, n), left, m, n)
    return congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C, ws,
                              inner)
end

# The columns of C, or its rows for `trans = 'N'`, per panel of the Fast
# composition, in place of `CONGRUENCE_PANEL`. `symm!` and `hemm!` pack A
# once per panel: on a Xeon W-2145, panels of 1024 took 0.82 to 1.03 of the
# time of panels of 256 for real types and 0.92 to 1.06 for complex types from
# n = 1024 to 2048, the larger ratios for m below n/4.
const FAST_CONGRUENCE_PANEL = 1024

# The route of a Fast congruence of a BLAS type `T` with `A` of order `m` and
# `C` of order `n`, `left` for `trans = 'T'` or `'C'`: `:composition`, in
# panels of `FAST_CONGRUENCE_PANEL`, or for a tall basis `:split`, the split
# form of `Split` with the default of `gemm!`, whose bits it has. The split
# form costs `m²n + 2mn²` flops against `2m²n + mn²`, but its `trmm!` takes
# longer per flop than `symm!`, more so for `U` on the left and a real type.
# The thresholds come from measurements on a Xeon W-2145 with AVX-512 code
# (`bench/congruence_routes.jl`) and are the same on every machine.
function congruence_fast_route(::Type{T}, left::Bool, m::Int, n::Int) where {T}
    split = if !left
        m >= 2n && m >= 128
    elseif T <: Complex
        (m >= 4n && m >= 128) || (m >= 2n && m >= 256)
    else
        (m >= 8n && m >= 256) || (m >= 4n && m >= 512) || (m >= 2n && m >= 1024)
    end
    return split ? :split : :composition
end

# The route for arrays of one BLAS type `T` with the inner algorithm `inner`;
# the scalar and quick-return rules are those of `congruence_update!`.
function fast_congruence!(kernel::Symbol, herm::Val, uploC::UpLo, uploA::UpLo, alpha::Number,
                          A::AbstractMatrix{T}, U::AbstractMatrix{T}, beta::Number,
                          C::AbstractMatrix{T}, ws::Workspace, inner::Algorithm,
                          route::Symbol, left::Bool, m::Int, n::Int) where {T}
    S = herm === Val(true) ? real(T) : T
    αT = convert_scalar(kernel, :α, S, alpha)
    βT = convert_scalar(kernel, :β, S, beta)
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(inner, h, uploC, C, βT, n)
        return C
    end
    GC.@preserve ws if route === :composition
        panel_congruence!(T, h, left, uploC, uploA, αT, A, U, βT, C, ws, inner, m, n,
                          FAST_CONGRUENCE_PANEL)
    else
        split_congruence!(T, h, left, uploC, uploA, αT, A, U, βT, C, ws, inner, m, n)
    end
    h === Val(true) && real_diagonal!(C, n)
    return C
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

# The route of the call, whose composition also bounds the reference
# composition of mixed operands.
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               ::Fast) where {T}
    inner = default_gemm(T)
    is_blas_type(T) || return sycong_workspace_size(T, trans, m, n, inner)
    (m >= 0 && n >= 0) || throw_workspace_dims(:sycong_workspace_size, m, n)
    route = congruence_fast_route(T, !(op_flag(trans, T) isa NoTrans), Int(m), Int(n))
    route === :composition &&
        return panel_workspace_size(T, trans, m, n, inner, FAST_CONGRUENCE_PANEL)
    return max(sycong_workspace_size(T, trans, m, n, inner),
               sycong_workspace_size(T, trans, m, n, Split(inner)))
end

# The composition with the default and the reference fallback, and the split
# form wherever a route of either side selects it.
function rounding_depth(f::CongruenceKernel, alg::Fast, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return 0
    d = rounding_depth(symm!, alg, T, m, n, m) + rounding_depth(gemmt!, alg, T, n, m)
    is_blas_type(T) || return d
    split = any(left -> congruence_fast_route(T, left, Int(m), Int(n)) === :split,
                (true, false))
    return split ? max(d, rounding_depth(f, Split(default_gemm(T)), T, m, n)) : d
end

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
