# Selection fixes the summation schedule and panel width before this call.
# Only the split route needs a triangular product algorithm.
function congruence_kernel!(::Type{T}, herm::Val, uploC::UpLo, uploA::UpLo, αT,
                            A, U, βT, C, ws, inner, route::Union{Symbol,Val{:split}}, left::Bool,
                            m::Int, n::Int, panel::Int, trmm=nothing) where {T}
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(inner, h, uploC, C, βT, n)
        return C
    end
    split = route isa Val{:split} || route === :split
    if split || route === :composition
        # Canonical views let different layouts share compiled product kernels.
        GC.@preserve A U C ws begin
            a, u, c = canonical_matrix(A), canonical_matrix(U), canonical_matrix(C)
            if split
                p = trmm === nothing ? triangular_product_algorithm(inner, T) : trmm
                split_congruence!(T, h, left, uploC, uploA, αT, a, u, βT, c, ws, inner, m, n, p)
            else
                panel_congruence!(T, h, left, uploC, uploA, αT, a, u, βT, c, ws, inner,
                                  m, n, panel)
            end
        end
    else
        # Small tiles access the original arrays directly.
        GC.@preserve ws small_congruence!(route, h, left, uploC, uploA, αT, A, U, βT, C, ws,
                                          m, n)
    end
    h === Val(true) && real_diagonal!(C, n)
    return C
end

# The small route of `congruence_fast_route` that a call with the algorithm
# `alg` takes, or `:composition`. For `trans = 'N'` the small routes compute
# `(U*A)*op(U)`, the association of the composition, and each element of Y
# and of C from zero over all `m` steps of the inner dimension, as the
# reference kernel of `gemm!`. So does the composition when `alg` sums the
# inner dimension in one block: `Unpacked` always, and `Packed` and `BySize`
# for `m <= kc`. The route then gives the bits of the composition without
# the entry checks, workspace queries and packing of the composed kernels.
# `alg` accepts only arrays of one BLAS type `T`.
function congruence_small_route(alg::Union{Unpacked,Packed,BySize}, ::Type{T}, left::Bool,
                                m::Int, n::Int) where {T}
    (left || max(m, n) > CONGRUENCE_FAST_ORDER || m > congruence_inner_block(alg)) &&
        return :composition
    return congruence_fast_route(T, false, m, n)
end
congruence_small_route(::Algorithm, ::Type, ::Bool, ::Int, ::Int) = :composition

# The steps of the inner dimension that `alg` sums in one block.
congruence_inner_block(::Unpacked) = typemax(Int)
congruence_inner_block(alg::Packed) = alg.kc
congruence_inner_block(alg::BySize) = alg.packed.kc

# The composition in panels of `panel` columns of C (rows for U on the
# right), with the part of Y of one panel at the start of the workspace.
function panel_congruence!(::Type{T}, h::Val, left::Bool, uploC::UpLo, uploA::UpLo, αT,
                           A::AbstractMatrix, U::AbstractMatrix, βT, C::AbstractMatrix,
                           ws::Workspace, alg::Algorithm, m::Int, n::Int,
                           panel::Int) where {T}
    b = min(n, panel)
    Y, rest = congruence_buffers(T, ws, m, b, left)
    ua = uploA isa Upper ? 'U' : 'L'
    uc = uploC isa Upper ? 'U' : 'L'
    product = h === Val(true) ? hemm! : symm!
    t = h === Val(true) ? 'C' : 'T'
    # One panel takes views of the same types as several panels, so that a
    # call compiles the composed kernels for one set of array types.
    if b == n
        congruence_panel!(product, t, left, uc, ua, αT, A, U, βT, C, Y, rest, alg, 1, n, n)
        return nothing
    end
    for j in 1:b:n
        l = min(j + b - 1, n)
        # A shorter last panel takes the first elements of the workspace of Y
        # as a matrix of its own size.
        Yp = l - j + 1 == b ? Y : first(congruence_buffers(T, ws, m, l - j + 1, left))
        congruence_panel!(product, t, left, uc, ua, αT, A, U, βT, C, Yp, rest, alg, j, l, n)
    end
    return nothing
end

# The split congruence: H, the triangle `uploA` of A with its diagonal halved
# in the compute type, the real part for a Hermitian A, at the first 64-byte
# boundary of the workspace; Y = H*U (U on the left) or X = U*H by `trmm!` on
# a copy of U in the compute type after it; and the triangle of
# α*(op(U)*Y + op(Y)*U) + β*C or α*(X*op(U) + U*op(X)) + β*C by `her2k!` or
# `syr2k!`, which pass the bits of `trmm!` and the rank-2k product. `p` is the
# algorithm of `trmm!`; a Fast policy with a profile passes the profile's
# `BySize`, which gives the bits of the default. The product from the left
# has op(A) = A: one that does not pack with this flag runs without the
# workspace, for which the query holds no bytes (`split_workspace_size`).
function split_congruence!(::Type{T}, h::Val, left::Bool, uploC::UpLo, uploA::UpLo, αT,
                           A::AbstractMatrix, U::AbstractMatrix, βT, C::AbstractMatrix,
                           ws::Workspace, inner::Algorithm, m::Int, n::Int,
                           p::Algorithm=triangular_product_algorithm(inner, T)) where {T}
    H, Y, rest = split_buffers(T, ws, m, n, left)
    lower = uploA isa Lower
    for j in 1:m
        copy_column!(H, A, j, lower ? ((j + 1):m) : (1:(j - 1)))
        a = convert(T, @inbounds A[j, j])
        @inbounds H[j, j] = (h === Val(true) ? real(a) : a) / 2
    end
    for j in axes(U, 2)
        copy_column!(Y, U, j, axes(U, 1))
    end
    ua = lower ? 'L' : 'U'
    uc = uploC isa Upper ? 'U' : 'L'
    o = one(real(T))
    rank_2k = h === Val(true) ? her2k! : syr2k!
    if left
        if trmm_takes_workspace(T, m, n, p, NoTrans())
            trmm!('L', ua, 'N', 'N', o, H, Y, rest, p)
        else
            trmm!('L', ua, 'N', 'N', o, H, Y, p)
        end
        rank_2k(uc, h === Val(true) ? 'C' : 'T', αT, U, Y, βT, C, rest, inner)
    else
        trmm!('R', ua, 'N', 'N', o, H, Y, rest, p)
        rank_2k(uc, 'N', αT, Y, U, βT, C, rest, inner)
    end
    return nothing
end

# Copy a column range of S into W, converting to W's compute type.
# For bits types, pointer stores expose that W and S do not alias, allowing
# vectorization. The caller must keep the backing workspace alive.
@inline function copy_column!(W::AbstractMatrix{T}, S::AbstractMatrix, j::Int,
                              rows::AbstractUnitRange) where {T}
    if W isa Matrix
        @inbounds for i in rows
            W[i, j] = convert(T, S[i, j])
        end
    else
        p = pointer(W) + (j - 1) * size(W, 1) * sizeof(T) - sizeof(T)
        @inbounds @simd ivdep for i in rows
            unsafe_store!(p + i * sizeof(T), convert(T, S[i, j]))
        end
    end
    return nothing
end

# H of m × m and Y of the size of U in the compute type, each at a 64-byte
# boundary, and the rest of the workspace.
@inline function split_buffers(::Type{T}, ws::Workspace, m::Int, n::Int,
                               left::Bool) where {T}
    H, remaining = workspace_buffer(T, ws, m, m)
    Y, rest = congruence_buffers(T, remaining, m, n, left)
    return (H, Y, rest)
end

# The columns `j:l` of C for U on the left, or its rows for U on the right:
# their part `Y` of the intermediate, `A*U[:, j:l]` or `U[j:l, :]*A`, and
# then the triangle of the diagonal block by `gemmt!` and the rest of the
# columns or rows in the triangle by `gemm!`. Each element of C receives the
# operations of `gemmt!` on the whole of Y, the bits of `gemm!` with the
# same flags and inner dimension. Every view takes two ranges, so that the
# parts of U and of C have one type.
function congruence_panel!(product::F, t::Char, left::Bool, uc::Char, ua::Char, αT, A, U,
                           βT, C, Y, rest, alg::Algorithm, j::Int, l::Int,
                           n::Int) where {F}
    J = j:l
    upper = uc == 'U'
    # The other columns (left) or rows (right) of the panel in the triangle.
    K = upper == left ? (1:(j - 1)) : ((l + 1):n)
    M = 1:size(A, 1)
    # The ranges lie within the checked dimensions of U and C.
    CJ = @inbounds view(C, J, J)
    if left
        congruence_block!(product, t, true, uc, ua, αT, A, (@inbounds view(U, M, J)), βT, CJ,
                          Y, rest, alg)
        isempty(K) ||
            gemm!(t, 'N', αT, (@inbounds view(U, M, K)), Y, βT, (@inbounds view(C, K, J)),
                  rest, alg)
    else
        congruence_block!(product, t, false, uc, ua, αT, A, (@inbounds view(U, J, M)), βT, CJ,
                          Y, rest, alg)
        isempty(K) ||
            gemm!('N', t, αT, Y, (@inbounds view(U, K, M)), βT, (@inbounds view(C, J, K)),
                  rest, alg)
    end
    return nothing
end

# The part `Y = A*U` (left) or `Y = U*A` of the intermediate of the basis
# `U` of a diagonal block of C, and the triangle `uc` of that block by
# `gemmt!`.
function congruence_block!(product::F, t::Char, left::Bool, uc::Char, ua::Char, αT, A, U,
                           βT, C, Y, rest, alg::Algorithm) where {F}
    o, z = one(real(eltype(Y))), zero(real(eltype(Y)))
    if left
        product('L', ua, o, A, U, z, Y, rest, alg)
        gemmt!(uc, t, 'N', αT, U, Y, βT, C, rest, alg)
    else
        product('R', ua, o, A, U, z, Y, rest, alg)
        gemmt!(uc, 'N', t, αT, Y, U, βT, C, rest, alg)
    end
    return nothing
end
