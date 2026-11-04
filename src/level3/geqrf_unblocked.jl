# The Unblocked kernel of `geqrf!`: the composition of nrm2, the kernel of
# scal!, gemv!('C') and gerc! with the inner algorithms, column by column. For each
# reflector, each column c to its right takes its product with the
# reflector, `w = conj(A[j, c])` plus the inner product of the rows below j
# with the reflector by the `product` algorithm, as an element of
# gemv!('C') with α = β = 1 computes it (`reflector_products`), and then
# its update, `A[j, c]` and the rows below by the elements of gerc! with
# `-conj(tau)` (`reflect_columns!`): every element receives the operations
# of the composition, so the bits are those of the composition, and with
# reference inner algorithms those of `geqrf_reference!`. A column is read
# for its product and updated while it is in cache, and no workspace is
# used. A unit-stride matrix takes the products of groups of twice
# `ger_group(T)` columns, whose independent chains overlap, and updates them
# in groups of `ger_group(T)`.

function geqrf_kernel!(alg::Unblocked, A::AbstractMatrix, tau::AbstractVector, m::Int, n::Int,
                       ::Union{Workspace,Nothing})
    T = eltype(A)
    R = real(T)
    @inbounds for j in 1:min(m, n)
        tail = view(A, (j + 1):m, j)
        xnorm = m > j ? nrm2(tail, alg.norm) : zero(R)
        beta, t, s = householder(A[j, j], xnorm)
        tau[j] = t
        iszero(t) && continue
        # The kernel of scal!, without its quick paths, multiplies every
        # element as the reference does, also for s == 0 or s == 1.
        m > j && scal_kernel!(alg.update, layout(tail), s, tail, m - j)
        A[j, j] = beta
        j < n && reflect_columns!(reflect_product(alg.product), alg.update, layout(A), A, j,
                                  m, n, -conj(t))
    end
    return nothing
end

# The algorithm of the reflector products: the loops of `product`, and for
# `Peeled` (src/fast_peel.jl) the loops with a head of rows.
reflect_product(alg::Algorithm) = loop_algorithm(alg)

# The columns j + 1, ..., n under the reflector of column j, with α =
# -conj(tau): groups of `2 ger_group(T)` columns of a unit-stride matrix,
# then single columns.
@noinline function reflect_columns!(product::Algorithm, update::Algorithm, lay::Layout,
                                    A::AbstractMatrix{T}, j::Int, m::Int, n::Int,
                                    α::T) where {T}
    G = lay isa UnitStride ? 2 * ger_group(T) : 1
    GC.@preserve A begin
        rows = @inbounds view(A, (j + 1):m, :)
        a = GemvMatrix(lay, below_address(lay, rows))
        x = address(lay, @inbounds(view(A, (j + 1):m, j)))
        c = j + 1
        while c + G - 1 <= n
            reflect_group!(Val(G), product, update, lay, A, a, x, j, m, c, α)
            c += G
        end
        while c <= n
            reflect_group!(Val(1), product, update, lay, A, a, x, j, m, c, α)
            c += 1
        end
    end
    return nothing
end

# The address of the rows below the reflector: for unit stride, with the
# row stride 1 as a constant, which the stride of a view is not.
@inline below_address(::UnitStride, A::AbstractMatrix{T}) where {T} =
    ColumnAddress{T}(first_address(A), 1, stride(A, 2))
@inline below_address(lay::Layout, A::AbstractMatrix) = matrix_address(lay, A)

# Columns c, ..., c + G - 1: their products with the reflector, then their
# updates.
@inline function reflect_group!(::Val{G}, product::Algorithm, update::Algorithm,
                                lay::Layout, A::AbstractMatrix{T}, a, x, j::Int, m::Int,
                                c::Int, α::T) where {G,T}
    R = real(T)
    rows = m - j
    sums = reflector_products(product, Val(G), lay, A, a, x, j, rows, c)
    cws = ntuple(Val(G)) do g
        @inline
        w = conj(@inbounds(A[j, c + g - 1]))
        conj(rows > 0 ? fma_axpy(one(R), sums[g], w) : w)
    end
    @inbounds for g in 1:G
        A[j, c + g - 1] = fma_axpy(α, cws[g], A[j, c + g - 1])
    end
    rows > 0 && reflect_updates!(update, lay, A, x, j, rows, c, α, cws)
    return nothing
end

# The updates of the columns of `cws` in groups of at most `ger_group(T)`,
# the group of the vectorized ger!, whose broadcasts and column vectors fit
# the registers.
@inline function reflect_updates!(update::Algorithm, lay::Layout, A::AbstractMatrix{T}, x,
                                  j::Int, rows::Int, c::Int, α::T,
                                  cws::NTuple{G,T}) where {G,T}
    H = ger_group(T)
    if G > H
        reflect_update!(update, Val(H), lay, A, x, j, rows, c, α, cws[1:H])
        reflect_updates!(update, lay, A, x, j, rows, c + H, α, cws[(H + 1):G])
    else
        reflect_update!(update, Val(G), lay, A, x, j, rows, c, α, cws)
    end
    return nothing
end

# The inner products of the `rows` rows below j of the columns c, ... with
# the reflector `x`, conjugating the columns: by the lanes of the 'C' form of
# the vectorized gemv! (`gemv_t_sums`), or from zero one row at a time by
# `fma_dot` as the reference gemv! sums.
@inline reflector_products(::Vectorized{W}, ::Val{G}, lay::Layout, A::AbstractMatrix{T}, a,
                           x, j::Int, rows::Int, c::Int) where {W,G,T} =
    rows > 0 ? gemv_t_sums(Val(W), Val(G), lay, T, adjoint_flag(T), a, x, rows, c) :
    ntuple(_ -> zero(T), Val(G))
@inline function reflector_products(::Algorithm, ::Val{G}, lay::Layout, A::AbstractMatrix{T},
                                    a, x, j::Int, rows::Int, c::Int) where {G,T}
    return ntuple(Val(G)) do g
        @inline
        acc = zero(T)
        @inbounds for i in (j + 1):(j + rows)
            acc = fma_dot(acc, conj(A[i, c + g - 1]), A[i, j])
        end
        acc
    end
end

# The rows below j of the columns c, ...: `A[i, c] = fma_axpy(α, scale(cw,
# v_i), A[i, c])`, the element of gerc! with the conjugated product `cw` of
# the column, by the group kernels of the vectorized ger! on a unit-stride
# matrix and one element at a time otherwise; the bits are the same.
@inline function reflect_update!(update::Vectorized{W}, ::Val{G}, ::UnitStride,
                                 A::AbstractMatrix{T}, x, j::Int, rows::Int, c::Int, α::T,
                                 cws::NTuple{G,T}) where {W,G,T}
    p = ColumnAddress(A)
    cols = ntuple(g -> Contiguous{T}(pointer(p, j + 1, c + g - 1)), Val(G))
    if rows < W
        foreach_tail(@inline((v, i) -> ger_group_step!(UnitStride(), v, T, α, cws, x, cols,
                                                       i)), Val(W), 1, rows)
    else
        ger_group_rows!(update, UnitStride(), T, α, cws, x, cols, rows)
    end
    return nothing
end
@inline function reflect_update!(::Algorithm, ::Val{G}, ::Layout, A::AbstractMatrix{T}, x,
                                 j::Int, rows::Int, c::Int, α::T,
                                 cws::NTuple{G,T}) where {G,T}
    @inbounds for g in 1:G, i in (j + 1):(j + rows)
        A[i, c + g - 1] = fma_axpy(α, scale(cws[g], A[i, j]), A[i, c + g - 1])
    end
    return nothing
end

# The default algorithm: the vectorized composition, which uses no
# workspace, so that a default call gives the same bits with or without one;
# the reference for other element types. The blocked form needs a workspace
# for its triangular factor and products and runs the reference without
# one, so it is an explicit choice (`blocked_geqrf`).
default_algorithm(::typeof(geqrf!), A::AbstractMatrix{T},
                  ::AbstractVector{T}) where {T<:BlasFloat} = default_geqrf(T)
default_geqrf(::Type{T}) where {T} = vectorized_geqrf(T)

"""
    vectorized_geqrf(T) -> Unblocked

The [`Unblocked`](@ref) algorithm of `geqrf!` for the BLAS element type `T`
with the default vectorized algorithms of `nrm2`, `gemv!` and `gerc!`, the
default of `geqrf!`: the norms and the products accumulate in lanes, so its
bits differ from the reference. It uses no workspace. The reference for
other element types.
"""
function vectorized_geqrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Unblocked(default_nrm2(T), default_gemv(T), default_ger(T))
end

"""
    blocked_geqrf(T) -> Blocked

The [`Blocked`](@ref) algorithm of `geqrf!` for the BLAS element type `T`:
blocks of [`DEFAULT_QR_NB`](@ref) columns, the default algorithms of `gemm!`
and `trmv!` for the compact representation of each block and its
application, the panel of [`vectorized_geqrf`](@ref)`(T)`, and the
crossover [`DEFAULT_QR_CROSSOVER`](@ref), below which the panel factors the
trailing matrix. Its bits are
those of that composition, which differ from the reference and from the
default; a call with it needs a workspace of `geqrf_workspace_size(T, m, n,
blocked_geqrf(T))` bytes, without which the reference runs. The reference
for other element types.
"""
function blocked_geqrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_QR_NB, default_gemm(T), default_triangular(T),
                   vectorized_geqrf(T); crossover=DEFAULT_QR_CROSSOVER)
end
