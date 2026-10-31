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

# The largest order of A and of C for which `sycong!` and `hecong!` with
# Fast take a small route of `congruence_fast_route`.
const CONGRUENCE_FAST_ORDER = 64

# The route of a Fast congruence of a BLAS type `T` with `A` of order `m` and
# `C` of order `n`, `left` for `trans = 'T'` or `'C'`. Up to
# `CONGRUENCE_FAST_ORDER`, the routes give the bits of the default
# composition, the operations of the reference kernels at these orders,
# without the entry checks of the composed kernels:
# - `:direct`, both orders at most 3: the reference loops on the dense matrix
#   of A, the intermediate Y and the triangle of C, one element at a time.
# - `:full`, C of order at most 16 and A of order at most 32, or any order of
#   A for a real type with U on the right (`'N'`): Y by the unpacked driver
#   of `gemm!` on the dense matrix of A, then the whole product of op(U) and
#   Y with α = 1 and β = 0 in the workspace, and the triangle of C from it
#   with the store of `gemm!`. The triangle driver of `gemmt!` takes its
#   diagonal blocks by tiles of one vector, which cost more than the elements
#   of the other triangle at these orders. For the other orders of A, the
#   packed `symm!` of the composition takes as long or less.
# - `:triangle`, the other orders: the drivers of the composition with its
#   workspace, Y by `gemm!` on the dense matrix of A (`symm_dense!`) or by
#   the packed driver on the triangle of A, as `symm!` chooses, then the
#   triangle by `gemmt!`, which packs where `BySize` does.
# Larger orders take `:composition`, in panels of `FAST_CONGRUENCE_PANEL`, or
# for a tall basis `:split`, the split form of `Split` with the default of
# `gemm!`, whose bits it has. The split form costs `m²n + 2mn²` flops against
# `2m²n + mn²`, but its `trmm!` takes longer per flop than `symm!`, more so
# for `U` on the left and a real type. The thresholds come from Float32,
# Float64, ComplexF32 and ComplexF64 on a Xeon W-2145 with AVX-512 code
# (`bench/congruence_routes.jl`) and are the same on every machine.
function congruence_fast_route(::Type{T}, left::Bool, m::Int, n::Int) where {T}
    if max(m, n) <= CONGRUENCE_FAST_ORDER
        max(m, n) <= 3 && return :direct
        n <= 16 && (m <= 32 || (T <: Real && !left)) && return :full
        return :triangle
    end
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
    elseif route === :split
        split_congruence!(T, h, left, uploC, uploA, αT, A, U, βT, C, ws, inner, m, n)
    else
        small_congruence!(route, h, left, uploC, uploA, αT, A, U, βT, C, ws, m, n)
    end
    h === Val(true) && real_diagonal!(C, n)
    return C
end

# The bytes of a route: the dense matrix of A (m²), Y (m n), the product of
# the full route (n²) and a copy of a U without unit-stride columns (m n),
# each at a 64-byte boundary, and for the triangle route the workspace of
# its products.
function small_congruence_bytes(::Type{T}, route::Symbol, left::Bool, m::Int,
                                n::Int) where {T}
    bytes = (m * m + 2 * m * n + n * n) * sizeof(T) + 5 * 63
    route === :triangle || return bytes
    alg = default_gemm(T)
    p = small_product_algorithm(alg, T, m)
    return bytes + max(gemm_workspace_size(T, left ? m : n, left ? n : m, m, p),
                       gemmt_workspace_size(T, n, m, alg))
end

# The algorithm of Y on the triangle route, that of `symm!` with a
# workspace: `BySize` on the dense matrix up to the order of `symm_dense`,
# and the packed algorithm on the triangle of A beyond it.
small_product_algorithm(alg::BySize, ::Type{T}, m::Int) where {T} =
    m <= symm_dense_max_order(T, alg) ? alg : alg.packed

# The matrices of `small_congruence_bytes` on the workspace, and the rest of
# it for the products of the triangle route.
@inline function small_congruence_buffers(::Type{T}, ws::Workspace, m::Int, n::Int,
                                          left::Bool) where {T}
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
    D = workspace_matrix(T, ws, offset, m, m)
    offset += cld(m * m * sizeof(T), 64) * 64
    Y = workspace_matrix(T, ws, offset, left ? m : n, left ? n : m)
    offset += cld(m * n * sizeof(T), 64) * 64
    Z = workspace_matrix(T, ws, offset, n, n)
    offset += cld(n * n * sizeof(T), 64) * 64
    V = workspace_matrix(T, ws, offset, left ? m : n, left ? n : m)
    offset += cld(m * n * sizeof(T), 64) * 64
    return (D, Y, Z, V, view(ws, (offset + 1):lastindex(ws)))
end

# The dense matrix of A: the stored triangle, the transposed elements of the
# other one, conjugated for a Hermitian A, and the real part of the diagonal
# of a Hermitian A, as `symm_dense!` takes it.
function small_dense!(h::Val{H}, upper::Bool, D::AbstractMatrix{T}, A::AbstractMatrix{T},
                      m::Int) where {H,T}
    if layout(A) isa UnitStride
        GC.@preserve A symm_mirror!(h, upper, ColumnAddress(D), ColumnAddress(A), m)
        return nothing
    end
    @inbounds for q in 1:m, p in 1:m
        a = (upper ? p <= q : p >= q) ? A[p, q] : (H ? conj(A[q, p]) : A[q, p])
        D[p, q] = H && p == q ? real(a) : a
    end
    return nothing
end

function small_congruence!(route::Symbol, h::Val{H}, left::Bool, uploC::UpLo, uploA::UpLo,
                           αT, A::AbstractMatrix{T}, U::AbstractMatrix{T}, βT,
                           C::AbstractMatrix{T}, ws::Workspace, m::Int, n::Int) where {H,T}
    D, Y, Z, V, rest = small_congruence_buffers(T, ws, m, n, left)
    # Beyond the order of `symm_dense`, the packed product reads the triangle
    # of A itself, as `symm!` does.
    dense = route !== :triangle || m <= symm_dense_max_order(T, default_gemm(T))
    dense && small_dense!(h, uploA isa Upper, D, A, m)
    if route === :direct
        direct_congruence!(h, left, uploC isa Upper, αT, D, U, βT, C, Y, m, n)
    elseif layout(U) isa UnitStride
        tiled_congruence!(route === :full, dense, h, left, uploC, uploA, αT, A, D, U, βT, C, Y,
                          Z, rest, m, n)
    else
        # The tiles read unit-stride columns; a copy gives them to any U.
        @inbounds for j in axes(U, 2), i in axes(U, 1)
            V[i, j] = U[i, j]
        end
        tiled_congruence!(route === :full, dense, h, left, uploC, uploA, αT, A, D, V, βT, C, Y,
                          Z, rest, m, n)
    end
    return nothing
end

# The reference loops of `symm!` (or `hemm!`) and `gemmt!` on the dense
# matrix D of A: Y = D*U (left) or U*D, then the triangle of
# α*op(U)*Y + β*C or α*Y*op(U) + β*C, each element from zero in increasing
# order of the inner index by `fma_dot` and stored by `fma_axpy`.
function direct_congruence!(::Val{H}, left::Bool, upper::Bool, αT, D::AbstractMatrix{T},
                            U::AbstractMatrix{T}, βT, C::AbstractMatrix{T},
                            Y::AbstractMatrix{T}, m::Int, n::Int) where {H,T}
    negzero = beta_zero_term(αT, T, T)
    @inbounds if left
        for j in 1:n, p in 1:m
            s = zero(T)
            for q in 1:m
                s = fma_dot(s, D[p, q], U[q, j])
            end
            Y[p, j] = s
        end
        for j in 1:n, i in (upper ? (1:j) : (j:n))
            s = zero(T)
            for p in 1:m
                s = fma_dot(s, H ? conj(U[p, i]) : U[p, i], Y[p, j])
            end
            C[i, j] = fma_axpy(αT, s, exact_zero(βT) ? negzero : scale(βT, C[i, j]))
        end
    else
        for q in 1:m, i in 1:n
            s = zero(T)
            for p in 1:m
                s = fma_dot(s, U[i, p], D[p, q])
            end
            Y[i, q] = s
        end
        for j in 1:n, i in (upper ? (1:j) : (j:n))
            s = zero(T)
            for q in 1:m
                s = fma_dot(s, Y[i, q], H ? conj(U[j, q]) : U[j, q])
            end
            C[i, j] = fma_axpy(αT, s, exact_zero(βT) ? negzero : scale(βT, C[i, j]))
        end
    end
    return nothing
end

# The drivers of the default algorithm on the dense matrix D of A and a U
# with unit-stride columns. With `full`, without a workspace: Y by `gemm!`,
# then the whole product Z = op(U)*Y or Y*op(U), each element the sum s of
# `gemm!` (stored as `fma(1, s, -0.0)`, which is s), and the triangle of C
# from Z with the store of `gemm!`; without a workspace `BySize` runs the
# unpacked driver on blocks of `kc` steps, with the bits of its packed
# driver. Otherwise, with the workspace `rest`, Y by the algorithm of
# `symm!`, on D with `dense` and on the view of the triangle of A otherwise,
# and the triangle by `gemmt!`, as the composition calls them.
function tiled_congruence!(full::Bool, dense::Bool, ::Val{H}, left::Bool, uploC::UpLo,
                           uploA::UpLo, αT, A::AbstractMatrix{T}, D::AbstractMatrix{T},
                           U::AbstractMatrix{T}, βT, C::AbstractMatrix{T},
                           Y::AbstractMatrix{T}, Z::AbstractMatrix{T}, rest::Workspace, m::Int,
                           n::Int) where {H,T}
    alg = default_gemm(T)
    o = driver_scalar(alg, T, one(real(T)))
    z = driver_scalar(alg, T, zero(real(T)))
    t = H ? ConjTrans() : Trans()
    N = NoTrans()
    if full
        small_product!(alg, left, o, D, U, z, Y, m, n, nothing)
        if left
            gemm_kernel!(alg, layout(U, Y, Z), t, N, o, U, Y, z, Z, n, n, m, nothing)
        else
            gemm_kernel!(alg, layout(Y, U, Z), N, t, o, Y, U, z, Z, n, n, m, nothing)
        end
        store_triangle!(uploC isa Upper, αT, Z, βT, C, n)
        return nothing
    end
    if dense
        small_product!(alg, left, o, D, U, z, Y, m, n, rest)
    else
        M = SymmetricView{T,H}(A, uploA isa Upper)
        small_product!(alg.packed, left, o, M, U, z, Y, m, n, rest)
    end
    a = driver_scalar(alg, T, αT)
    b = driver_scalar(alg, T, βT)
    if left
        rank_k_kernel!(alg, layout(U, Y, C), Val(false), uploC, t, N, a, U, Y, b, C, n, m, rest)
    else
        rank_k_kernel!(alg, layout(Y, U, C), Val(false), uploC, N, t, a, Y, U, b, C, n, m, rest)
    end
    return nothing
end

# Y = D*U (left) or U*D by `gemm!` with the algorithm `p` and the workspace
# `ws` or `nothing`.
function small_product!(p::Algorithm, left::Bool, o, D::AbstractMatrix{T},
                        U::AbstractMatrix{T}, z, Y::AbstractMatrix{T}, m::Int, n::Int,
                        ws::Union{Workspace,Nothing}) where {T}
    N = NoTrans()
    if left
        gemm_kernel!(p, layout(D, U, Y), N, N, o, D, U, z, Y, m, n, m, ws)
    else
        gemm_kernel!(p, layout(U, D, Y), N, N, o, U, D, z, Y, n, m, m, ws)
    end
    return nothing
end

# The triangle of C from the sums Z: the store of `gemm!`,
# `fma_axpy(α, s, β*C[i, j])`, with -0.0 in place of `β*C[i, j]` for
# `β == 0`, which does not read C. Z is contiguous; its elements are loaded
# from its address, which takes less time than the indexing of the
# reinterpreted bytes.
function store_triangle!(upper::Bool, αT, Z::AbstractMatrix{T}, βT, C::AbstractMatrix{T},
                         n::Int) where {T}
    negzero = beta_zero_term(αT, T, T)
    z = pointer(Z)
    if exact_zero(βT)
        @inbounds for j in 1:n, i in (upper ? (1:j) : (j:n))
            C[i, j] = fma_axpy(αT, unsafe_load(z, i + (j - 1) * n), negzero)
        end
    else
        @inbounds for j in 1:n, i in (upper ? (1:j) : (j:n))
            C[i, j] = fma_axpy(αT, unsafe_load(z, i + (j - 1) * n), scale(βT, C[i, j]))
        end
    end
    return nothing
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

# The bytes of the route of the call. Those of the composition and of the
# split form also bound the reference composition of mixed operands, and so
# do those of the small routes, which hold Y.
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               ::Fast) where {T}
    inner = default_gemm(T)
    is_blas_type(T) || return sycong_workspace_size(T, trans, m, n, inner)
    (m >= 0 && n >= 0 && m <= typemax(Int) && n <= typemax(Int)) ||
        throw_workspace_dims(:sycong_workspace_size, m, n)
    left = !(op_flag(trans, T) isa NoTrans)
    route = congruence_fast_route(T, left, Int(m), Int(n))
    route === :composition &&
        return panel_workspace_size(T, trans, m, n, inner, FAST_CONGRUENCE_PANEL)
    route === :split && return max(sycong_workspace_size(T, trans, m, n, inner),
                                   sycong_workspace_size(T, trans, m, n, Split(inner)))
    return small_congruence_bytes(T, route, left, Int(m), Int(n))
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
