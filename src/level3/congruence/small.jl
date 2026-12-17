# The rows `W` of a vector, the columns `NR` and the unrolling `KU` of the
# unpacked tiles of the default `gemm!` of a BLAS type, which the tiles of the
# small routes take.
congruence_tile(::Type{T}) where {T} = congruence_tile(default_gemm(T).unpacked)
congruence_tile(::Unpacked{W,R,NR,KU}) where {W,R,NR,KU} = (W, NR, KU)

# The bytes of a small route, each matrix at a 64-byte boundary: for
# `:direct` the intermediate, `m n` elements; for `:tiled` (`tiled_congruence!`)
# Y of `n × max(m, NR)`, the copy V of `n × m`, the dense matrix of A of
# `m × max(m, NR)` and the triangle of a C without strided storage, `n × n`,
# which also hold the `m n`, `n m` and `m²` elements of `:columns`.
function small_congruence_bytes(::Type{T}, route::Symbol, m::Int, n::Int) where {T}
    route === :direct && return m * n * sizeof(T) + 63
    _, NR, _ = congruence_tile(T)
    elements = n * max(m, NR) + n * m + m * max(m, NR) + n * n
    return elements * sizeof(T) + 4 * 63
end

# The address of `elements` elements of `T` in the workspace at the first
# 64-byte boundary from `offset` bytes on, and the offset after them.
@inline function congruence_pointer(::Type{T}, ws::Workspace, offset::Int,
                                    elements::Int) where {T}
    base = UInt(pointer(ws, firstindex(ws)))
    offset += aligned_offset(base + offset, 64)
    return Ptr{T}(base + offset), offset + elements * sizeof(T)
end

# The element (p, q) of the dense symmetric or Hermitian matrix of the
# triangle `upper` of A: the real part of the diagonal of a Hermitian matrix.
@inline function congruence_element(::Val{H}, upper::Bool, A::AbstractMatrix{T}, p::Int,
                                    q::Int) where {H,T}
    stored = upper ? p <= q : p >= q
    a = @inbounds stored ? A[p, q] : A[q, p]
    H || return a
    p == q && return T(real(a))
    return stored ? a : conj(a)
end

function small_congruence!(route::Symbol, h::Val, left::Bool, uploC::UpLo, uploA::UpLo, αT,
                           A::AbstractMatrix{T}, U::AbstractMatrix{T}, βT,
                           C::AbstractMatrix{T}, ws::Workspace, m::Int, n::Int) where {T}
    if route === :direct
        Y, _ = congruence_pointer(T, ws, 0, m * n)
        direct_congruence!(h, left, uploC isa Upper, uploA isa Upper, αT, A, U, βT, C,
                           ColumnPanel{T}(Y, left ? m : n), m, n)
    elseif route === :columns
        column_congruence!(h, left, uploC isa Upper, uploA isa Upper, αT, A, U, βT, C, ws, m,
                           n)
    else
        tiled_congruence!(default_gemm(T).unpacked, h, left, uploC isa Upper,
                          uploA isa Upper, αT, A, U, βT, C, ws, m, n)
    end
    return nothing
end

# The loops of the reference kernels on the triangle of A: Y = A*U (left) or
# U*A, then the triangle of α*op(U)*Y + β*C or α*Y*op(U) + β*C, each element
# from zero in increasing order of the inner index by `fma_dot` and stored by
# `fma_axpy`, with -0.0 in place of β*C[i, j] for β == 0, which does not read
# C.
function direct_congruence!(h::Val{H}, left::Bool, upper::Bool, upperA::Bool, αT,
                            A::AbstractMatrix{T}, U::AbstractMatrix{T}, βT,
                            C::AbstractMatrix{T}, Y::ColumnPanel{T}, m::Int,
                            n::Int) where {H,T}
    negzero = beta_zero_term(αT, T, T)
    @inbounds if left
        for j in 1:n, p in 1:m
            s = zero(T)
            for q in 1:m
                s = fma_dot(s, congruence_element(h, upperA, A, p, q), U[q, j])
            end
            unsafe_store!(pointer(Y, p, j), s)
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
                s = fma_dot(s, U[i, p], congruence_element(h, upperA, A, p, q))
            end
            unsafe_store!(pointer(Y, i, q), s)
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

# The tiles of `src/level3/congruence/tiles.jl`: `V = U` for U on the right
# (`'N'`) or a copy of `op(U)`, `S` read from the triangle of A, or from a
# dense copy of it for an A without unit-stride columns, and the triangle of
# C from Y and `op(V)`, `op(U)` for `'N'` and `U` otherwise, read from the
# rows of V, so that both flags take the same tiles. A copy of U on the right
# takes a U without unit-stride columns, and a C without strided storage
# takes the triangle computed with α = 1 and β = 0 in the workspace and
# stored with α and β as `gemm!` stores. Copies exchange values only, and a
# conjugated operand gives the products of its conjugate (`TileProduct`), so
# the bits do not depend on the layouts.
function tiled_congruence!(::Unpacked{W,R,NR,KU}, ::Val{H}, left::Bool, upper::Bool,
                           upperA::Bool, αT, A::AbstractMatrix{T}, U::AbstractMatrix{T}, βT,
                           C::AbstractMatrix{T}, ws::Workspace, m::Int,
                           n::Int) where {W,R,NR,KU,H,T}
    cols = max(m, NR)
    yp, offset = congruence_pointer(T, ws, 0, n * cols)
    vp, offset = congruence_pointer(T, ws, offset, n * m)
    dp, offset = congruence_pointer(T, ws, offset, m * cols)
    zp, _ = congruence_pointer(T, ws, offset, n * n)
    y = ColumnPanel{T}(yp, n)
    GC.@preserve A U C begin
        v = congruence_basis!(Val(H), left, U, vp, m, n)
        dense = !(layout(A) isa UnitStride)
        s = dense ? congruence_dense!(Val(H), upperA, A, dp, cols, m) :
            ColumnPanel{T}(first_address(A), stride(A, 2))
        if T <: Complex && 2n <= W
            # Use half-width tiles when a complex output has at most half a vector of
            # rows, so unused lanes do not consume a full register tile.
            congruence_product!(Val(W ÷ 2), Val(NR), Val(H), upperA, dense, y, v, s, n, m)
        else
            congruence_product!(Val(W), Val(NR), Val(H), upperA, dense, y, v, s, n, m)
        end
        form = tile_product(T, NoTrans(), H ? ConjTrans() : Trans(), Val(false))
        congruence_store!(Val(W), Val(NR), Val(KU), form, upper, αT, βT, C, y, transposed(v),
                          zp, n, m)
    end
    return nothing
end

# The column form of `src/level3/congruence/tiles.jl` for a real type: `B`
# is U for U on the left with unit-stride columns and otherwise the
# transpose of the V of the tiles, and `S` is read from the triangle of A, or
# from its dense matrix for an A without unit-stride columns. The sums of
# the triangle are stored into C one element at a time, as `gemm!` stores.
function column_congruence!(h::Val, left::Bool, upper::Bool, upperA::Bool, αT,
                            A::AbstractMatrix{T}, U::AbstractMatrix{T}, βT,
                            C::AbstractMatrix{T}, ws::Workspace, m::Int, n::Int) where {T}
    yp, offset = congruence_pointer(T, ws, 0, m * n)
    vp, offset = congruence_pointer(T, ws, offset, n * m)
    dp, _ = congruence_pointer(T, ws, offset, m * m)
    GC.@preserve A U C begin
        b = left && layout(U) isa UnitStride ?
            ColumnPanel{T}(first_address(U), stride(U, 2)) :
            transposed(congruence_basis!(h, left, U, vp, m, n))
        dense = !(layout(A) isa UnitStride)
        dense && congruence_dense!(h, upperA, A, dp, m, m)
        s = dense ? ColumnAddress{T}(dp, 1, m) : ColumnAddress(A)
        column_congruence!(Val(CONGRUENCE_COLUMN_ORDER), upper, upperA, dense, αT, βT, C,
                           ColumnPanel{T}(yp, m), s, b, m, n)
    end
    return nothing
end
function column_congruence!(::Val{w}, upper::Bool, upperA::Bool, dense::Bool, αT, βT,
                            C::AbstractMatrix{T}, yt::ColumnPanel{T}, s::ColumnAddress{T}, b,
                            m::Int, n::Int) where {w,T}
    if n == w || w == 1
        P = DEFAULT_VECTOR_BYTES ÷ sizeof(T)
        congruence_columns!(Val(P), Val(w), upperA, dense, yt, s, b, m)
        if upper
            congruence_column_triangle!(Val(w), Val(true), αT, βT, C, yt, b, m)
        else
            congruence_column_triangle!(Val(w), Val(false), αT, βT, C, yt, b, m)
        end
    else
        column_congruence!(Val(w - 1), upper, upperA, dense, αT, βT, C, yt, s, b, m, n)
    end
    return nothing
end

# The triangle of C by `congruence_triangle!`: into C for strided storage,
# one element at a time for a C whose rows are not contiguous, and otherwise
# into the workspace at `zp`, from which `store_triangle!` stores it.
function congruence_store!(::Val{W}, ::Val{NR}, ::Val{KU}, form::TileProduct, upper::Bool,
                           αT, βT, C::AbstractMatrix{T}, y::ColumnPanel{T}, b, zp::Ptr{T},
                           n::Int, m::Int) where {W,NR,KU,T}
    alg = default_gemm(T)
    if layout(C) isa UnitStride
        congruence_triangle!(Val(W), Val(NR), Val(KU), form, upper,
                             tile_scalar(T, driver_scalar(alg, T, αT)),
                             tile_scalar(T, driver_scalar(alg, T, βT)),
                             ColumnPanel{T}(first_address(C), stride(C, 2)), y, b, n, m)
    elseif layout(C) isa NonUnitStride
        congruence_triangle!(Val(W), Val(NR), Val(KU), form, upper,
                             tile_scalar(T, driver_scalar(alg, T, αT)),
                             tile_scalar(T, driver_scalar(alg, T, βT)), ColumnAddress(C), y,
                             b, n, m)
    else
        z = ColumnPanel{T}(zp, n)
        congruence_triangle!(Val(W), Val(NR), Val(KU), form, upper,
                             tile_scalar(T, one(real(T))), tile_scalar(T, zero(real(T))), z, y,
                             b, n, m)
        store_triangle!(upper, αT, z, βT, C, n)
    end
    return nothing
end

# V of the tiles, n × m: U on the right with unit-stride columns, and
# otherwise a copy at `vp` of U, or of `op(U)` for U on the left, by blocks
# transposed in registers from unit-stride columns.
function congruence_basis!(::Val{H}, left::Bool, U::AbstractMatrix{T}, vp::Ptr{T}, m::Int,
                           n::Int) where {H,T}
    !left && layout(U) isa UnitStride && return ColumnPanel{T}(first_address(U), stride(U, 2))
    v = ColumnPanel{T}(vp, n)
    if left && layout(U) isa UnitStride
        copy_transposed!(Val(H), ColumnAddress{T}(vp, 1, n), ColumnAddress(U), n, m)
    elseif left
        @inbounds for p in 1:m, i in 1:n
            unsafe_store!(pointer(v, i, p), H ? conj(U[p, i]) : U[p, i])
        end
    else
        @inbounds for p in 1:m, i in 1:n
            unsafe_store!(pointer(v, i, p), U[i, p])
        end
    end
    return v
end

# The dense matrix of the triangle `upper` of an A without unit-stride
# columns at `dp`, m × cols, one element at a time, with zero columns after m.
function congruence_dense!(h::Val{H}, upper::Bool, A::AbstractMatrix{T}, dp::Ptr{T},
                           cols::Int, m::Int) where {H,T}
    d = ColumnPanel{T}(dp, m)
    @inbounds for q in 1:m, p in 1:m
        unsafe_store!(pointer(d, p, q), congruence_element(h, upper, A, p, q))
    end
    for q in (m + 1):cols, p in 1:m
        unsafe_store!(pointer(d, p, q), zero(T))
    end
    return d
end

# The triangle of C from the sums at `z`: the store of `gemm!`,
# `fma_axpy(α, s, β*C[i, j])`, with -0.0 in place of `β*C[i, j]` for
# `β == 0`, which does not read C.
function store_triangle!(upper::Bool, αT, z::ColumnPanel{T}, βT, C::AbstractMatrix{T},
                         n::Int) where {T}
    negzero = beta_zero_term(αT, T, T)
    if exact_zero(βT)
        @inbounds for j in 1:n, i in (upper ? (1:j) : (j:n))
            C[i, j] = fma_axpy(αT, z[i, j], negzero)
        end
    else
        @inbounds for j in 1:n, i in (upper ? (1:j) : (j:n))
            C[i, j] = fma_axpy(αT, z[i, j], scale(βT, C[i, j]))
        end
    end
    return nothing
end
