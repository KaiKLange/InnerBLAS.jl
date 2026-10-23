# The Blocked kernel of `geqrf!`: the compact representation of the
# reflectors of each block of `nb` columns and its application to the
# columns to the right, the `larft` and `larfb` of LAPACK with the
# reflectors stored by columns and applied from the left, composed of the
# kernels of the package on views of `A` and on the workspace.
#
# Evaluation of a block of columns j0:j1 with k = j1 - j0 + 1 reflectors,
# V the unit lower trapezoidal matrix of the reflectors in A[j0:m, j0:j1],
# V1 its first k rows and V2 the rest, C = A[j0:m, j1+1:n] the columns to the
# right with C1 its first k rows and C2 the rest:
#
# 1. The panel, `geqrf!` with the algorithm `panel` on A[j0:m, j0:j1] and
#    tau[j0:j1], unblocked.
# 2. The triangular factor T, upper triangular of order k in the workspace,
#    column by column: for a reflector with `tau = 0`, zeros; otherwise
#    `T[i, i] = tau_i`, `T[q, i] = scale(-tau_i, conj(V[i, q]))` for q < i,
#    the term of the leading one of the reflector, then `gemv!('C', -tau_i,
#    V[i+1:end, 1:i-1], V[i+1:end, i], 1, T[1:i-1, i])` with the algorithm
#    `product` of the panel, and `trmv!('U', 'N', 'N', T[1:i-1, 1:i-1],
#    T[1:i-1, i])` with the algorithm `solve`.
# 3. The application of H^H = I - V T^H V^H to C, with W of n - j1 rows and
#    k columns in the workspace: `W = conj(C1)^T`, element by element;
#    `trmm!('R', 'L', 'N', 'U', 1, V1, W)` with `solve`; `gemm!('C', 'N', 1,
#    C2, V2, 1, W)` with `update`; `trmm!('R', 'U', 'C', 'N', 1, T, W)`;
#    `gemm!('N', 'C', -1, V2, W, 1, C2)`; `trmm!('R', 'L', 'C', 'U', 1, V1,
#    W)`; and `C1[q, j] = C1[q, j] - conj(W[j, q])`, element by element. A
#    real element type takes the transposes.
#
# The bits are those of this composition with the stated inner algorithms;
# with reference inner kernels, those of the reference kernels composed in
# this order. The columns beyond min(m, n) take steps 2 and 3 of the last
# block only. Without a workspace the reference runs.

function geqrf_kernel!(alg::Blocked, A::AbstractMatrix, tau::AbstractVector, m::Int, n::Int,
                       ws::Union{Workspace,Nothing})
    ws === nothing && return geqrf_reference!(A, tau, m, n)
    T = eltype(A)
    nb = alg.nb
    k = min(m, n)
    GC.@preserve ws begin
        j0 = 1
        while j0 <= k && k - j0 + 1 > alg.crossover
            j1 = min(j0 + nb - 1, k)
            kb = j1 - j0 + 1
            right = n - j1
            buffers = geqrf_buffers(T, ws, m - j0 + 1, kb, right, alg)
            panel_ws, Tm, W, gemm_ws = buffers
            geqrf_kernel!(alg.panel, view(A, j0:m, j0:j1), view(tau, j0:j1), m - j0 + 1, kb,
                          panel_ws)
            if right > 0
                V = view(A, j0:m, j0:j1)
                reflector_factor!(Tm, V, view(tau, j0:j1), kb, m - j0 + 1, alg)
                apply_block!(A, j0, j1, m, n, Tm, W, gemm_ws, alg)
            end
            j0 = j1 + 1
        end
        # The trailing matrix of at most `crossover` reflectors by the panel.
        # The whole matrix, at most `crossover` reflectors, takes the panel on A
        # itself, which a view would make slower.
        if j0 == 1
            geqrf_kernel!(alg.panel, A, tau, m, n, ws)
        elseif j0 <= k
            rows, cols = m - j0 + 1, n - j0 + 1
            panel_ws = view(ws, 1:geqrf_workspace_size(T, rows, cols, alg.panel))
            geqrf_kernel!(alg.panel, view(A, j0:m, j0:n), view(tau, j0:k), rows, cols,
                          panel_ws)
        end
    end
    return nothing
end

# The buffers of a block in the workspace, each at a 64-byte boundary: the
# panel's workspace, T of order kb, W of `right` rows and kb columns, and
# the workspace of the products.
@inline function geqrf_buffers(::Type{T}, ws::Workspace, rows::Int, kb::Int, right::Int,
                               alg::Blocked) where {T}
    p = UInt(pointer(ws))
    offset = Int((64 - p % 64) % 64)
    panel_bytes = geqrf_workspace_size(T, rows, kb, alg.panel)
    t_bytes = kb * kb * sizeof(T)
    w_bytes = right * kb * sizeof(T)
    panel_ws = view(ws, (offset + 1):(offset + panel_bytes))
    offset += aligned(panel_bytes)
    Tm = workspace_matrix(T, ws, offset, kb, kb)
    offset += aligned(t_bytes)
    W = workspace_matrix(T, ws, offset, right, kb)
    offset += aligned(w_bytes)
    gemm_ws = view(ws, (offset + 1):length(ws))
    return (panel_ws, Tm, W, gemm_ws)
end
aligned(bytes::Int) = bytes + (64 - bytes % 64) % 64

# The `m × n` matrix of `T` on the bytes of the workspace from `offset`, as
# a strided matrix.
@inline function workspace_matrix(::Type{T}, ws::Workspace, offset::Int, m::Int,
                                  n::Int) where {T}
    # The byte workspace holds bits types only; another type, such as
    # BigFloat, whose arithmetic allocates on every operation, takes an
    # array of its own.
    isbitstype(T) || return zeros(T, m, n)
    bytes = view(ws, (offset + 1):(offset + m * n * sizeof(T)))
    return reshape(reinterpret(T, bytes), m, n)
end

# Step 2: the triangular factor of the kb reflectors of V (rows × kb).
function reflector_factor!(Tm::AbstractMatrix, V::AbstractMatrix, tau::AbstractVector, kb::Int,
                           rows::Int, alg::Blocked)
    T = eltype(V)
    R = real(T)
    product = alg.panel isa Unblocked ? alg.panel.product : Reference()
    @inbounds for i in 1:kb
        t = tau[i]
        if iszero(t)
            for q in 1:i
                Tm[q, i] = zero(T)
            end
            continue
        end
        Tm[i, i] = t
        for q in 1:(i - 1)
            Tm[q, i] = scale(-t, conj(V[i, q]))
        end
        if i > 1
            if rows > i
                gemv_checked!(adjoint_flag(T), -t, view(V, (i + 1):rows, 1:(i - 1)),
                              view(V, (i + 1):rows, i), one(R), view(Tm, 1:(i - 1), i),
                              nothing, product)
            end
            triangular_checked!(trmv!, true, NoTrans(), false, view(Tm, 1:(i - 1), 1:(i - 1)),
                                view(Tm, 1:(i - 1), i), nothing, alg.solve)
        end
    end
    return nothing
end

# Step 3: H^H applied to the columns j1+1:n of the rows j0:m.
function apply_block!(A::AbstractMatrix, j0::Int, j1::Int, m::Int, n::Int,
                      Tm::AbstractMatrix, W::AbstractMatrix, gemm_ws::Workspace, alg::Blocked)
    T = eltype(A)
    R = real(T)
    kb = j1 - j0 + 1
    block, right = j0:j1, (j1 + 1):n
    V1 = view(A, block, block)
    C1 = view(A, block, right)
    fc = adjoint_flag(T)
    one_r = one(R)
    @inbounds for j in 1:(n - j1), q in 1:kb
        W[j, q] = conj(C1[q, j])
    end
    # The internal entries with flag objects, so that each call compiles the
    # one pair of flags it uses (`trmm!` and `gemm!` with characters would
    # compile every pair the characters can name).
    trmm_checked!(Val(false), false, NoTrans(), true, one_r, V1, W, nothing, alg.solve)
    if m > j1
        V2 = view(A, (j1 + 1):m, block)
        C2 = view(A, (j1 + 1):m, right)
        block_gemm!(fc, NoTrans(), one_r, C2, V2, one_r, W, gemm_ws, alg.update)
        trmm_checked!(Val(false), true, NoTrans(), false, one_r, Tm, W, nothing, alg.solve)
        block_gemm!(NoTrans(), fc, -one_r, V2, W, one_r, C2, gemm_ws, alg.update)
    else
        trmm_checked!(Val(false), true, NoTrans(), false, one_r, Tm, W, nothing, alg.solve)
    end
    trmm_checked!(Val(false), false, fc, true, one_r, V1, W, nothing, alg.solve)
    @inbounds for j in 1:(n - j1), q in 1:kb
        C1[q, j] = C1[q, j] - conj(W[j, q])
    end
    return nothing
end

# The product of the block, without a workspace when the query of the
# product is empty; two calls, so that the workspace view is not boxed in a
# union with `nothing`.
@inline function block_gemm!(fa::OpFlag, fb::OpFlag, α, A::AbstractMatrix, B::AbstractMatrix,
                             β, C::AbstractMatrix, ws::Workspace, alg::Algorithm)
    if length(ws) == 0
        gemm_checked!(fa, fb, α, A, B, β, C, nothing, alg)
    else
        gemm_checked!(fa, fb, α, A, B, β, C, ws, alg)
    end
    return nothing
end

# The flag of the conjugate transpose of the element type: the transpose
# for a real type.
adjoint_flag(::Type{T}) where {T} = T <: Complex ? ConjTrans() : Trans()
