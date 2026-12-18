"""
    InnerBLAS.geqrf_pullback!(F, tau, F̄, τ̄, ws[, alg]) -> F̄
    InnerBLAS.geqrf_pullback!(F, tau, F̄, τ̄, ws, alg::Fast; primal_workspace) -> F̄

The pullback of [`geqrf!`](@ref)`(A, tau)` for reverse-mode
differentiation, with the convention of the cotangents of
[`gemm_pullback_a!`](@ref): `F` and `tau` hold the factors of a call, `R`
on and above the diagonal of `F` and the reflectors below it, `F̄` is the
cotangent of `F` in the same layout and `τ̄` that of `tau`, and `F̄` is
overwritten with the cotangent of `A`, so that `F̄` can be the cotangent of
the array that the factors overwrote. `F` and `F̄` are `m × n`, and `tau`
and `τ̄` have `k = min(m, n)` elements. `τ̄` is not written; the cotangent
of the `tau` of before the call is zero, since `geqrf!` does not read it.

The pullback reverses the column steps of `geqrf!`, `j = k, ..., 1`, as
dual numbers would differentiate them, with the reflector `H_j = I - τ_j
u uᴴ`, `u = [1; v]` and `v` the stored tail of column `j`. It keeps two
matrices of the compute type in the workspace: `G`, which starts as `F̄`
and holds the cotangent of the state of `A` after step `j`, and `S`, which
starts as the upper trapezoid of `F` and holds that state, reconstructed
by applying `H_j`, since `A = H_1 ⋯ H_k R`. For a nonzero `τ_j`, with `β =
real(F[j, j])` and the columns `j+1:n` of rows `j:m` of `S` and `G`:

1. `z = Sᴴ u` and `y = Gᴴ u` by `gemv!('C')`, and `S = S - τ_j u zᴴ` by
   `gerc!`, the state before step `j`; `w = conj(1 - τ_j uᴴu) z`, the
   product with that state, and `τ̄_j = τ̄[j] - dotc(w, y)`.
2. The rows `j+1:m` of column `j` of `G`, the cotangent of `v`, take
   `-τ_j G w - conj(τ_j) S y` on those rows by two `gemv!('N')` calls,
   and `G = G - τ_j u yᴴ` by `gerc!`.
3. The reflector of the column, `α = β (1 - τ_j)`, `x = -β τ_j v`, with
   `γ = -β τ_j` and `v̄` the cotangent of `v`: `c = -dotc(v̄, v) / γ`,
   `β̄ = real(G[j, j]) - real(c) + real(conj(τ̄_j) (1 - τ_j)) / β`,
   `G[j, j] = conj(c) - τ̄_j / β + β̄ (1 - τ_j)` and
   `G[i, j] = v̄_i / conj(γ) - (β̄ τ_j) v_i` below it; `α` and `x` replace
   column `j` of `S`.

A zero `τ_j`, the branch of `geqrf!` that leaves the column unchanged,
keeps column `j` of `G` and takes no step. The imaginary part of the
cotangent of a diagonal element of `R` is not read for a nonzero `τ_j`,
since `geqrf!` stores a real diagonal there. Finally `F̄ = G`. The
products run with the algorithms of `alg`, the dot products with the
reference `dotc`, and the scalar steps in the compute type, so the bits
are those of this composition.

With a [`Blocked`](@ref) algorithm of `geqrf!`, the steps run first on the
trailing matrix that the panel factors below the crossover, its columns to
the right ending at `n`, and then by blocks of `nb` columns from the last,
`J = j0:j1`, the block that `geqrf!` with `Blocked(nb, ...)` factors: the block's reflectors act on the columns
`K = j1+1:n` as `Q = I - V T Vᴴ`, with `V` the unit lower trapezoidal
matrix of the reflectors of rows `j0:m` and `T` their triangular factor,
and the steps above run on the panel `J` alone, its columns to the right
ending at `j1`. Before the panel, for nonempty `K`, with the rows `j0:m` of
`S` and `G` in the columns `K`, `V` copied in the compute type and `T`
formed as by `geqrf!`, by `gemm!` with `update`, `trmm!` and `trmv!` with
`solve`, `gemv!` with the `product` and `gerc!` with the `update` of `panel`
(the reference algorithms for a `Reference` panel):

1. `X = Sᴴ V`, `X = X Tᴴ`, `S = S - V Xᴴ`, the state before the block;
   then `X = Sᴴ V` and `Y = Gᴴ V`.
2. `T̄ = -Xᴴ Y`, the cotangent of `T` on its upper triangle; `X = X T`,
   `Y = Y Tᴴ`; `V̄ = -G X - S Y`, the cotangent of `V`, added to `G` below
   the diagonal of the block; and `G = G - V Yᴴ`, the cotangent of the
   state before the block.
3. The cotangents of `V` and `τ` through `T`, for `i = kb, ..., 1` with
   nonzero `τ_i`: `τ̄_i` takes `T̄[i, i]`, and with `c` the product of
   `geqrf!` for column `i` of `T` (`T[1:i-1, i] = -τ_i T₁₁ c`) and `q =
   T₁₁ c`, `τ̄_i` takes `-dotc(q, T̄[1:i-1, i])`, `q̄ = -conj(τ_i) T̄[1:i-1,
   i]` adds `q̄ cᴴ` to the upper triangle of `T̄₁₁`, `c̄ = T₁₁ᴴ q̄`, and `V
   c̄` and `u_i c̄ᴴ` add to the cotangents of `v_i` and of the reflectors
   before it.

The bits are those of this composition; with `nb` at least `min(m, n)` and
`m >= n` there is one block without columns to its right, and they are
those of `panel`.

The workspace `ws`, of at least [`geqrf_pullback_workspace_size`](@ref)`(T,
m, n, alg)` bytes, holds `S`, `G`, `u`, `z`, `y` and the buffers of a
block; it is required, must be exclusive to the call and must not alias
the arrays. `alg` is `Reference()`, for the reference `gemv!` and `gerc!`,
an [`Unblocked`](@ref) algorithm of `geqrf!`, whose `product` runs `gemv!`
and whose `update` runs `gerc!`, or a `Blocked` algorithm of `geqrf!`; it
defaults to `default_algorithm(geqrf_pullback!, F, tau, F̄, τ̄)`, the default
of `geqrf!` for four arrays of one BLAS type and `Reference()` otherwise. `F̄` must not alias `F`,
`tau` or `τ̄`. With [`Fast`](@ref), specify `primal_workspace=true` if
the caller passed workspace to `geqrf!`, or `false` otherwise. The latter
includes calls that borrow task-local workspace automatically. The same
keyword is required for `geqrf_pullback_workspace_size`. Use the same Fast
policy as the primal, including its crossover; all factors and cotangents
must have the same element type. The pullback workspace itself is always
required and does not reveal the primal schedule.

Raises a `DimensionMismatch` unless `F̄` has the size of `F` and `tau` and
`τ̄` have `min(m, n)` elements, and an `ArgumentError` for a compute type
that `geqrf!` does not take, an algorithm other than these and a workspace
of fewer bytes than the query, all before any write.
"""
function geqrf_pullback!(F::AbstractMatrix, tau::AbstractVector, F̄::AbstractMatrix,
                         τ̄::AbstractVector, ws::Workspace,
                         alg::Algorithm=default_algorithm(geqrf_pullback!, F, tau, F̄, τ̄))
    kernel = :geqrf_pullback!
    check_arrays(kernel, F, tau, F̄, τ̄)
    m, n = size(F)
    k = min(m, n)
    (size(F̄) == (m, n) && vector_length(tau) == k && vector_length(τ̄) == k) ||
        throw_geqrf_pullback_dims(size(F), vector_length(tau), size(F̄), vector_length(τ̄))
    T = compute_type(F, tau, F̄, τ̄)
    (factorization_supported(T) && norm_supported(T)) || throw_factorization_type(kernel, T)
    alg = resolve_factorization(geqrf!, alg, T)
    check_geqrf_pullback_algorithm(alg, NoElements{T}())
    check_result_type(kernel, T, F̄, :F̄)
    check_workspace(kernel, ws, geqrf_pullback_workspace_size(T, m, n, alg))
    k == 0 && return F̄
    # The composed kernels take the canonical operands, so that every array
    # type of a BLAS element type shares their compiled instances.
    GC.@preserve F ws let F = canonical_matrix(F)
        S, rest1 = pullback_buffer(T, ws, m, n)
        G, rest2 = pullback_buffer(T, rest1, m, n)
        u, rest3 = pullback_vector(T, rest2, m)
        z, rest4 = pullback_vector(T, rest3, n)
        y, rest5 = pullback_vector(T, rest4, n)
        @inbounds for c in 1:n
            for i in 1:min(c, m)
                S[i, c] = convert(T, F[i, c])
            end
            for i in 1:m
                G[i, c] = convert(T, F̄[i, c])
            end
        end
        if alg isa Blocked
            qr_reverse_blocks!(F, tau, τ̄, S, G, u, z, y, rest5, m, n, alg)
        else
            qr_reverse_columns!(F, tau, τ̄, 0, S, G, u, z, y, k, 1, n, m, alg)
        end
        @inbounds for c in 1:n, i in 1:m
            F̄[i, c] = G[i, c]
        end
    end
    return F̄
end

# The steps of the unblocked pullback for the columns `last:-1:first`, with
# the columns `j+1:right` as those to the right of column `j`; the
# cotangent of `tau[j]` is `τs[j - offset]`. `alg` is that of the panel.
function qr_reverse_columns!(F::AbstractMatrix, tau::AbstractVector, τs::AbstractVector,
                             offset::Int, S::AbstractMatrix{T}, G::AbstractMatrix{T},
                             u::AbstractVector{T}, z::AbstractVector{T}, y::AbstractVector{T},
                             last::Int, first::Int, right::Int, m::Int,
                             alg::Algorithm) where {T}
    product = alg isa Unblocked ? alg.product : Reference()
    update = alg isa Unblocked ? alg.update : Reference()
    one_ = one(real(T))
    # S reconstructs earlier primal states while G carries their cotangents.
    # Reverse reflector order is essential: each step needs the state directly
    # after that reflector, not the original input or the final factors.
    @inbounds for j in last:-1:first
        t = convert(T, tau[j])
        if iszero(t)
            for i in j:m
                S[i, j] = convert(T, F[i, j])
            end
            continue
        end
        rows = m - j + 1
        uv = view(u, 1:rows)
        u[1] = one(T)
        for i in 2:rows
            u[i] = convert(T, F[j + i - 1, j])
        end
        tbar = convert(T, τs[j - offset])
        tail = view(G, (j + 1):m, j)
        if j < right
            Sv = view(S, j:m, (j + 1):right)
            Gv = view(G, j:m, (j + 1):right)
            zv = view(z, 1:(right - j))
            yv = view(y, 1:(right - j))
            # 1. The state before step j and the cotangent of tau.
            gemv!('C', one_, Sv, uv, zero(one_), zv, product)
            gemv!('C', one_, Gv, uv, zero(one_), yv, product)
            gerc!(-t, uv, zv, Sv, update)
            s = conj(one(T) - t * real(dotc(uv, uv, Reference())))
            for c in 1:(right - j)
                z[c] = s * z[c]
            end
            tbar -= dotc(zv, yv, Reference())
            # 2. The cotangent of v from the columns to the right, and the
            # cotangent of the state before step j.
            if m > j
                gemv!('N', -t, view(G, (j + 1):m, (j + 1):right), zv, one_, tail, product)
                gemv!('N', -conj(t), view(S, (j + 1):m, (j + 1):right), yv, one_, tail,
                      product)
            end
            gerc!(-t, uv, yv, Gv, update)
        end
        # 3. The reflector of column j.
        β = real(convert(T, F[j, j]))
        γ = -β * t
        c = m > j ? -dotc(tail, view(u, 2:rows), Reference()) / γ : zero(T)
        βbar = real(G[j, j]) - real(c) + real(conj(tbar) * (one(T) - t)) / β
        G[j, j] = conj(c) - tbar / β + βbar * (one(T) - t)
        S[j, j] = β * (one(T) - t)
        bt = βbar * t
        # The tail of the reflector can bring an overflowing product back in range.
        regroup = !isfinite(bt) && isfinite(βbar) && isfinite(t)
        for i in (j + 1):m
            v = u[i - j + 1]
            G[i, j] = G[i, j] / conj(γ) - (regroup ? βbar * (t * v) : bt * v)
            S[i, j] = -(β * t) * u[i - j + 1]
        end
    end
    return nothing
end

# The blocked pullback: the blocks of `alg.nb` reflector columns from the
# last, each with the columns to its right by the compact representation
# and then its panel by `qr_reverse_columns!` (see the docstring).
function qr_reverse_blocks!(F::AbstractMatrix, tau::AbstractVector, τ̄::AbstractVector,
                            S::AbstractMatrix{T}, G::AbstractMatrix{T}, u::AbstractVector{T},
                            z::AbstractVector{T}, y::AbstractVector{T}, ws::Workspace, m::Int,
                            n::Int, alg::Blocked) where {T}
    k = min(m, n)
    nb = alg.nb
    panel = alg.panel
    product = panel isa Unblocked ? panel.product : Reference()
    update = panel isa Unblocked ? panel.update : Reference()
    fc = adjoint_flag(T)
    one_ = one(real(T))
    # The trailing matrix that the panel factors below the crossover, from
    # column jc, and then the blocks before it from the last, at jl.
    jl, jc = 0, 1
    while jc <= k && k - jc + 1 > alg.crossover
        jl, jc = jc, min(jc + nb - 1, k) + 1
    end
    jc <= k && qr_reverse_columns!(F, tau, τ̄, 0, S, G, u, z, y, k, jc, n, m, panel)
    j0 = jl
    @inbounds while j0 >= 1
        j1 = min(j0 + nb - 1, k)
        kb, rows, right = j1 - j0 + 1, m - j0 + 1, n - j1
        V, Tm, T̄, X, Y, V̄, tb, cb, qb, gemm_ws =
            qr_pullback_buffers(T, ws, rows, kb, right)
        for i in 1:kb
            tb[i] = convert(T, τ̄[j0 + i - 1])
        end
        if right > 0
            # The reflectors of the block with their unit diagonal, and
            # their scalars, in the compute type.
            for q in 1:kb
                for r in 1:(q - 1)
                    V[r, q] = zero(T)
                end
                V[q, q] = one(T)
                for r in (q + 1):rows
                    V[r, q] = convert(T, F[j0 + r - 1, j0 + q - 1])
                end
                cb[q] = convert(T, tau[j0 + q - 1])
            end
            reflector_factor!(Tm, V, cb, kb, rows, alg)
            SK = view(S, j0:m, (j1 + 1):n)
            GK = view(G, j0:m, (j1 + 1):n)
            # a. The state before the block, Q S with Q = I - V T Vᴴ.
            block_gemm!(fc, NoTrans(), one_, SK, V, zero(one_), X, gemm_ws, alg.update)
            trmm_checked!(Val(false), true, fc, false, one_, Tm, X, nothing, alg.solve)
            block_gemm!(NoTrans(), fc, -one_, V, X, one_, SK, gemm_ws, alg.update)
            # b. X = Sᴴ V before the block and Y = Gᴴ V after it.
            block_gemm!(fc, NoTrans(), one_, SK, V, zero(one_), X, gemm_ws, alg.update)
            block_gemm!(fc, NoTrans(), one_, GK, V, zero(one_), Y, gemm_ws, alg.update)
            # c. The cotangent of T, -Xᴴ Y on its upper triangle.
            block_gemm!(fc, NoTrans(), -one_, X, Y, zero(one_), T̄, gemm_ws, alg.update)
            # d. X T and Y Tᴴ.
            trmm_checked!(Val(false), true, NoTrans(), false, one_, Tm, X, nothing, alg.solve)
            trmm_checked!(Val(false), true, fc, false, one_, Tm, Y, nothing, alg.solve)
            # e. The cotangent of V from the columns to the right,
            # -G X T - S Y Tᴴ, and f. that of the state before the block,
            # G - V T Vᴴ G.
            block_gemm!(NoTrans(), NoTrans(), -one_, GK, X, zero(one_), V̄, gemm_ws,
                        alg.update)
            block_gemm!(NoTrans(), NoTrans(), -one_, SK, Y, one_, V̄, gemm_ws, alg.update)
            block_gemm!(NoTrans(), fc, -one_, V, Y, one_, GK, gemm_ws, alg.update)
            for q in 1:kb, r in (q + 1):rows
                G[j0 + r - 1, j0 + q - 1] += V̄[r, q]
            end
            # g. The cotangents of V and tau through T, column i of T being
            # tau_i on the diagonal and -tau_i T₁₁ c above it, with
            # c = V[:, 1:i-1]ᴴ v_i and T₁₁ its leading block.
            for i in kb:-1:1
                t = cb[i]
                iszero(t) && continue
                tb[i] += T̄[i, i]
                i == 1 && continue
                h = i - 1
                c = view(cb, (kb + 1):(kb + h))
                q = view(qb, 1:h)
                T11 = view(Tm, 1:h, 1:h)
                for p in 1:h
                    c[p] = conj(V[i, p])
                end
                if rows > i
                    gemv_checked!(fc, one_, view(V, (i + 1):rows, 1:h),
                                  view(V, (i + 1):rows, i), one_, c, nothing, product)
                end
                for p in 1:h
                    q[p] = c[p]
                end
                triangular_checked!(trmv!, true, NoTrans(), false, T11, q, nothing, alg.solve)
                t̄ = view(T̄, 1:h, i)
                tb[i] -= dotc(q, t̄, Reference())
                for p in 1:h
                    q[p] = -conj(t) * t̄[p]
                end
                for col in 1:h, r in 1:col
                    T̄[r, col] += q[r] * conj(c[col])
                end
                triangular_checked!(trmv!, true, fc, false, T11, q, nothing, alg.solve)
                if rows > i
                    gemv_checked!(NoTrans(), one_, view(V, (i + 1):rows, 1:h), q, one_,
                                  view(G, (j0 + i):m, j0 + i - 1), nothing, product)
                end
                ger_checked!(:gerc!, Val(true), one_, view(V, i:rows, i), q,
                             view(G, (j0 + i - 1):m, j0:(j0 + h - 1)), update)
            end
        end
        # h. The panel, its columns to the right ending at j1.
        qr_reverse_columns!(F, tau, tb, j0 - 1, S, G, u, z, y, j1, j0, j1, m, panel)
        j0 -= nb
    end
    return nothing
end

# The buffers of a block of the blocked pullback, each at a 64-byte
# boundary: V (rows × kb), T and its cotangent (kb × kb), X and Y (right ×
# kb), the cotangent of V (rows × kb), the vectors of the cotangents of tau
# (kb), of the scalars of tau and c (2 kb) and of q (kb), and the workspace
# of the products.
@inline function qr_pullback_buffers(::Type{T}, ws::Workspace, rows::Int, kb::Int,
                                     right::Int) where {T}
    V, r1 = pullback_buffer(T, ws, rows, kb)
    Tm, r2 = pullback_buffer(T, r1, kb, kb)
    T̄, r3 = pullback_buffer(T, r2, kb, kb)
    X, r4 = pullback_buffer(T, r3, right, kb)
    Y, r5 = pullback_buffer(T, r4, right, kb)
    V̄, r6 = pullback_buffer(T, r5, rows, kb)
    tb, r7 = pullback_vector(T, r6, kb)
    cb, r8 = pullback_vector(T, r7, 2kb)
    qb, r9 = pullback_vector(T, r8, kb)
    return (V, Tm, T̄, X, Y, V̄, tb, cb, qb, r9)
end

# A vector of `len` elements of T at the first 64-byte boundary of the
# workspace, and the rest of the workspace after it.
@inline function pullback_vector(::Type{T}, ws::Workspace, len::Int) where {T}
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
    bytes = view(ws, (offset + 1):(offset + len * sizeof(T)))
    return (view(reinterpret(T, bytes), 1:len),
            view(ws, (offset + len * sizeof(T) + 1):lastindex(ws)))
end

check_geqrf_pullback_algorithm(alg::Union{Reference,Unblocked,Blocked}, A::AbstractMatrix) =
    check_geqrf_algorithm(alg, A)
check_geqrf_pullback_algorithm(alg::Algorithm, ::AbstractMatrix) =
    throw_algorithm(:geqrf_pullback!, alg)

"""
    geqrf_pullback_workspace_size(T, m, n[, alg]) -> Int
    geqrf_pullback_workspace_size(T, m, n, alg::Fast; primal_workspace) -> Int

With [`Fast`](@ref), pass the same `primal_workspace` keyword to this
query and [`geqrf_pullback!`](@ref). Use `true` if you supplied a workspace
to `geqrf!` and `false` if you omitted it, even when QR borrowed task-local
scratch. The pullback always requires its own workspace.

The bytes of workspace of `geqrf_pullback!` for `m × n` factors and the
compute type `T`: the matrices `S` and `G` of `m n` elements of `T` and the
vectors `u` of `m` and `z` and `y` of `n` elements, each at a 64-byte
boundary, and for a [`Blocked`](@ref) algorithm the largest buffers of a
block, `V` and `V̄` of `rows × kb`, `T` and `T̄` of `kb × kb`, `X` and `Y`
of `right × kb` and vectors of `4 kb` elements, with the workspace of
its `gemm!` calls. The rules of [`gemm_pullback_workspace_size`](@ref)
apply, with the algorithms of `geqrf_pullback!`.
"""
function geqrf_pullback_workspace_size(::Type{T}, m::Integer, n::Integer,
                                       alg::Algorithm=default_geqrf(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:geqrf_pullback_workspace_size, m, n)
    alg = resolve_factorization(geqrf!, alg, T)
    check_geqrf_pullback_algorithm(alg, NoElements{T}())
    (m <= typemax(Int) && n <= typemax(Int)) ||
        throw_workspace_dims(:geqrf_pullback_workspace_size, m, n)
    total = 2 * (bytes_product(m, n, sizeof(T)) + 63) + (Int128(m) * sizeof(T) + 63) +
            2 * (Int128(n) * sizeof(T) + 63)
    total <= typemax(Int) || throw_workspace_dims(:geqrf_pullback_workspace_size, m, n)
    alg isa Blocked && (total += qr_block_bytes(T, Int(m), Int(n), alg))
    total <= typemax(Int) || throw_workspace_dims(:geqrf_pullback_workspace_size, m, n)
    return Int(total)
end

# The largest workspace of a block of the blocked pullback: its buffers
# (`qr_pullback_buffers`) and the workspace of its products.
function qr_block_bytes(::Type{T}, m::Int, n::Int, alg::Blocked) where {T}
    k = min(m, n)
    bytes = Int128(0)
    j0 = 1
    while j0 <= k && k - j0 + 1 > alg.crossover
        j1 = min(j0 + alg.nb - 1, k)
        kb, rows, right = j1 - j0 + 1, m - j0 + 1, n - j1
        elements = 2 * Int128(rows) * kb + 2 * Int128(kb) * kb + 2 * Int128(right) * kb + 4kb
        total = elements * sizeof(T) + 9 * 63
        if right > 0
            u = alg.update
            total += max(gemm_workspace_size(T, right, kb, rows, u),
                         gemm_workspace_size(T, rows, right, kb, u),
                         gemm_workspace_size(T, kb, kb, right, u),
                         gemm_workspace_size(T, rows, kb, right, u))
        end
        bytes = max(bytes, total)
        j0 = j1 + 1
    end
    return bytes
end

@noinline throw_geqrf_pullback_dims(sf, nt, sfb, ntb) =
    throw(DimensionMismatch("geqrf_pullback!: F has size $(sf[1]) × $(sf[2]), tau has " *
                            "length $nt, F̄ has size $(sfb[1]) × $(sfb[2]) and τ̄ has length " *
                            "$ntb; F̄ must have the size of F and tau and τ̄ min(m, n) " *
                            "elements"))

default_algorithm(::typeof(geqrf_pullback!), ::AbstractMatrix, ::AbstractVector,
                  ::AbstractMatrix, ::AbstractVector) = Reference()
default_algorithm(::typeof(geqrf_pullback!), ::AbstractMatrix{T}, ::AbstractVector{T},
                  ::AbstractMatrix{T}, ::AbstractVector{T}) where {T<:BlasFloat} =
    default_geqrf(T)
array_kinds(::typeof(geqrf_pullback!)) = (:matrix, :vector, :matrix, :vector)
