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
    inner = fast_tiles(alg, default_algorithm(f, A, U, C), T)
    inner isa BySize &&
        return fast_congruence!(kernel, herm, uploC, uploA, alpha, A, U, beta, C, ws, inner,
                                congruence_fast_route(T, left, m, n, fast_profiled(alg)),
                                left, m, n, fast_triangular(alg, default_triangular(T), T))
    return congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C, ws,
                              inner)
end

# `Fast(Tuned())` resolves behind the barrier of `with_tuned`, where the split
# form takes the profile's `BySize` for its `trmm!`.
for (P, wrap) in ((Fast{Tuned}, identity), (Split{Fast{Tuned}}, Split))
    @eval begin
        function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo,
                                    trans::AbstractChar, uploA::UpLo, alpha::Number,
                                    A::AbstractMatrix, U::AbstractMatrix, beta::Number,
                                    C::AbstractMatrix, ws::Workspace, alg::$P)
            check_arrays(kernel, A, U, C)
            return with_tuned($wrap === Split ? alg.inner : alg, compute_type(A, U, C)) do a
                congruence_update!(kernel, herm, uploC, trans, uploA, alpha, A, U, beta, C,
                                   ws, $wrap(a))
            end
        end
        sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                              alg::$P) where {T} =
            with_tuned(a -> sycong_workspace_size(T, trans, m, n, $wrap(a)),
                       $wrap === Split ? alg.inner : alg, T)
    end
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

# The largest orders of the scalar loops of the small routes. On a Xeon
# W-2145, the loops took 0.6 times the time of `gemm3!` at order 2 and up to
# 1.1 times at order 3, where the tiles take less.
const CONGRUENCE_DIRECT_ORDER = 2

# The largest order of C and the least order of A of the column form of a
# real type (`src/level3/congruence_tiles.jl`). On a Xeon W-2145, for C of
# order 1 to 3, it took 0.48 to 1.03 times the time of the tiles for A of
# order 16 to 64 and up to 2.7 times for A of order 4 to 15
# (`bench/congruence_small_routes.jl`): its vectors hold rows of A, of
# which a small A has few.
const CONGRUENCE_COLUMN_ORDER = 3
const CONGRUENCE_COLUMN_LEAST_ORDER = 16

# The orders from which a complex type takes the composition in place of the
# tiles: `(a, b, c, d)` for C of order `n >= a` and A of order `m >= b`, or
# `n >= c` and `m >= d`. The packed products of the composition split the
# complex operands into their parts once, where the tiles split them at each
# step, and C of odd order leaves a part of a vector in each column of the
# tiles. On a Xeon W-2145, over orders m of A from 8 to 64 and n of C from 16
# to 64 (`bench/congruence_small_routes.jl`), the route of these rules took at
# most 1.05 times the time of the faster of the two at all but 14 of 864
# shapes and at most 1.10 times at all of them.
congruence_complex_orders(::Type{ComplexF32}, left::Bool) =
    left ? (36, 40, 47, 31) : (31, 44, 47, 24)
congruence_complex_orders(::Type{ComplexF64}, left::Bool) =
    left ? (31, 52, 47, 31) : (47, 44, 64, 24)
function congruence_complex_composition(::Type{T}, left::Bool, m::Int, n::Int) where {T}
    a, b, c, d = congruence_complex_orders(T, left)
    return (n >= a && m >= b) || (n >= c && m >= d)
end

# The orders from which `Fast` with a profile takes the composition with the
# profile's tile in place of the tiles of the small routes, whose bits it then
# gives instead of those of `Fast()`. A measured profile runs the packed
# products of the composition faster than the default tile does, most for
# complex types, where the tiles also leave a part of a vector in each column
# for C of an order that is not a multiple of 8. On a Xeon W-2145
# (`bench/congruence_small_routes.jl` with `profile`), over orders m of A
# from 8 to 64 and n of C from 4 to 64, with the profile measured there, the
# composition took 0.45 to 1.07 times the time of the tiles at the selected
# complex shapes, and 1.14 at one, and the tiles at most 1.15 times that of
# the composition at the others; for Float64 the composition took 0.77 to
# 0.99 times at the selected shapes and the tiles at most 1.06 times at the
# others, and for Float32 the tiles took less at every shape.
congruence_profile_composition(::Type{Float32}, left::Bool, m::Int, n::Int) = false
congruence_profile_composition(::Type{Float64}, left::Bool, m::Int, n::Int) =
    left ? (m >= 48 && n >= 48 && m + n >= 112) : (n >= 48 && m >= 40)
function congruence_profile_composition(::Type{ComplexF32}, left::Bool, m::Int, n::Int)
    left && return (m >= 16 && (9 <= n <= 15 || n >= 32)) ||
                   (m >= 32 && (n >= 17 || 5 <= n <= 7))
    return (m >= 16 && n >= 9) || (m >= 8 && n >= 36)
end
congruence_profile_composition(::Type{ComplexF64}, left::Bool, m::Int, n::Int) =
    (m >= 16 && n >= 9) || (m >= 8 && n >= 24) || (5 <= n <= 7 && m >= (left ? 16 : 24))

# Whether `Fast` carries a profile, which selects the routes of
# `congruence_fast_route` with `profiled`.
fast_profiled(::Fast{Nothing}) = false
fast_profiled(::Fast) = true

# The route of a Fast congruence of a BLAS type `T` with `A` of order `m` and
# `C` of order `n`, `left` for `trans = 'T'` or `'C'`. Up to
# `CONGRUENCE_FAST_ORDER`, the routes skip the entry checks of the composed
# kernels:
# - `:direct`, both orders at most `CONGRUENCE_DIRECT_ORDER`: the loops of
#   the reference kernels of the composition, one element at a time, on the
#   triangle of A.
# - `:columns`, for a real type with C of order at most
#   `CONGRUENCE_COLUMN_ORDER` and A of order at least
#   `CONGRUENCE_COLUMN_LEAST_ORDER`: the column form of the tiles, with their
#   bits.
# - `:tiled`, the other orders, except those of a complex type that
#   `congruence_complex_composition` selects: the tiles of
#   `src/level3/congruence_tiles.jl`, with the operations of `gemm3!` with
#   the order `'L'`, `(op(U)*A)*U` or `(U*A)*op(U)`, on the dense matrix of
#   A, which they read from its triangle, and only the triangle of C.
# With `profiled`, for `Fast` with a profile, the orders that
# `congruence_profile_composition` selects also take `:composition`.
# Larger orders take `:composition`, in panels of `FAST_CONGRUENCE_PANEL`, or
# for a tall basis `:split`, the split form of `Split` with the default of
# `gemm!`, whose bits it has. The split form costs `m²n + 2mn²` flops against
# `2m²n + mn²`, but its `trmm!` takes longer per flop than `symm!`, more so
# for `U` on the left and a real type. The thresholds come from Float32,
# Float64, ComplexF32 and ComplexF64 on a Xeon W-2145 with AVX-512 code
# (`bench/congruence_routes.jl`) and are the same on every machine.
function congruence_fast_route(::Type{T}, left::Bool, m::Int, n::Int,
                               profiled::Bool=false) where {T}
    if max(m, n) <= CONGRUENCE_FAST_ORDER
        max(m, n) <= CONGRUENCE_DIRECT_ORDER && return :direct
        T <: Real && n <= CONGRUENCE_COLUMN_ORDER && m >= CONGRUENCE_COLUMN_LEAST_ORDER &&
            return :columns
        profiled && congruence_profile_composition(T, left, m, n) && return :composition
        T <: Complex && congruence_complex_composition(T, left, m, n) || return :tiled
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

# The route for arrays of one BLAS type `T` with the inner algorithm `inner`
# and the algorithm `trmm` of the `trmm!` of the split form; the scalar and
# quick-return rules are those of `congruence_update!`.
function fast_congruence!(kernel::Symbol, herm::Val, uploC::UpLo, uploA::UpLo, alpha::Number,
                          A::AbstractMatrix{T}, U::AbstractMatrix{T}, beta::Number,
                          C::AbstractMatrix{T}, ws::Workspace, inner::Algorithm,
                          route::Symbol, left::Bool, m::Int, n::Int,
                          trmm::Algorithm=triangular_product_algorithm(inner, T)) where {T}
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
        split_congruence!(T, h, left, uploC, uploA, αT, A, U, βT, C, ws, inner, m, n, trmm)
    else
        small_congruence!(route, h, left, uploC, uploA, αT, A, U, βT, C, ws, m, n)
    end
    h === Val(true) && real_diagonal!(C, n)
    return C
end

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

# The tiles of `src/level3/congruence_tiles.jl`: `V = U` for U on the right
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
            # At most half a vector of rows: tiles of half the width. On a
            # Xeon W-2145, ComplexF32 products Y of 4 × 32 and 4 × 64 took 0.7
            # times as long and ComplexF64 of 2 × 32 0.64 times; real types
            # gained less than 0.1 or lost.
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

# The column form of `src/level3/congruence_tiles.jl` for a real type: `B`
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

function paired_congruence!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            V::AbstractMatrix, beta::Number, C::AbstractMatrix, ws::Workspace,
                            alg::Fast)
    # The rules of `congruence_update!` with `Fast`.
    f = herm === Val(true) ? he2cong! : sy2cong!
    # A default `BySize` implies arrays of one type, that of C.
    d = fast_tiles(alg, default_algorithm(f, A, U, V, C), eltype(C))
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
    d = fast_tiles(alg, default_algorithm(pocong!, F, U, C), eltype(C))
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
                               alg::Fast) where {T}
    inner = fast_tiles(alg, default_gemm(T), T)
    is_blas_type(T) || return sycong_workspace_size(T, trans, m, n, inner)
    (m >= 0 && n >= 0 && m <= typemax(Int) && n <= typemax(Int)) ||
        throw_workspace_dims(:sycong_workspace_size, m, n)
    left = !(op_flag(trans, T) isa NoTrans)
    route = congruence_fast_route(T, left, Int(m), Int(n), fast_profiled(alg))
    route === :composition &&
        return panel_workspace_size(T, trans, m, n, inner, FAST_CONGRUENCE_PANEL)
    route === :split && return max(sycong_workspace_size(T, trans, m, n, inner),
                                   split_workspace_size(T, trans, m, n, Split(inner),
                                       fast_triangular(alg, default_triangular(T), T)))
    return small_congruence_bytes(T, route, Int(m), Int(n))
end

# The composition with the default and the reference fallback, the small
# routes, and the split form wherever a route of either side selects it.
function rounding_depth(f::CongruenceKernel, alg::Fast, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return 0
    d = rounding_depth(symm!, alg, T, m, n, m) + rounding_depth(gemmt!, alg, T, n, m)
    is_blas_type(T) || return d
    # The small routes: two products with the inner dimension m, each from
    # zero over all m steps, as the reference kernel of `gemm!`.
    max(m, n) <= CONGRUENCE_FAST_ORDER &&
        return max(d, rounding_depth(gemm!, Reference(), T, n, m, m) +
                      rounding_depth(gemm!, Reference(), T, n, n, m))
    split = any(left -> congruence_fast_route(T, left, Int(m), Int(n)) === :split,
                (true, false))
    return split ? max(d, rounding_depth(f, Split(default_gemm(T)), T, m, n)) : d
end

sy2cong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                        alg::Fast) where {T} =
    sy2cong_workspace_size(T, trans, m, n, fast_tiles(alg, default_gemm(T), T))
pocong_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast) where {T} =
    pocong_workspace_size(T, m, n, fast_tiles(alg, default_gemm(T), T))

"""
    HEGST_FAST_ORDER = 96
    HEGST_FAST_BLOCK = 64

The orders from which `hegst!` and `sygst!` with `Fast`, of arrays of one
BLAS element type, take the blocked reduction of LAPACK,
`Blocked(HEGST_FAST_BLOCK, d, d)` with `d` the tiles of the policy
(`fast_tiles`), in place of the composition of two solves or products on
the full matrix, which does twice its multiplications. On a Xeon W-2145 the
blocked reduction took, at order 96, 0.79 to 0.91 times as long as the
composition for Float64 (0.68 to 0.84 with the tiles of the `:avx512`
profile), 0.84 to 0.86 for ComplexF64, 0.72 to 0.81 for Float32 and 0.87 to
0.94 for ComplexF32, at order 128 0.68 to 0.91, and 0.29 to 0.55 times at
order 1024 (`hegst!`); at order 80 it took 0.82 to 1.04 times as long, and
from order 64 the blocks are the composition itself. The bits are those of
the blocked reduction, whose depth the Fast queries include.
"""
const HEGST_FAST_ORDER = 96
const HEGST_FAST_BLOCK = 64
@inline hegst_fast_blocked(::Type{T}, n::Integer) where {T} =
    is_blas_type(T) && n >= HEGST_FAST_ORDER
@inline hegst_fast_algorithm(d::Algorithm) = Blocked(HEGST_FAST_BLOCK, d, d)

function reduce_generalized!(kernel::Symbol, herm::Val, itype::Integer, uplo::UpLo,
                             A::AbstractMatrix, B::AbstractMatrix, ws::Workspace, alg::Fast)
    # The rules of `congruence_update!` with `Fast`.
    f = herm === Val(true) ? hegst! : sygst!
    d = fast_tiles(alg, default_algorithm(f, A, B), eltype(A))
    check_itype(kernel, itype)
    check_arrays(kernel, A, B)
    n = check_generalized_dims(kernel, A, B)
    T = compute_type(A, B)
    check_workspace(kernel, ws, hegst_workspace_size(T, itype, n, alg))
    !(d isa Reference) && hegst_fast_blocked(T, n) &&
        return reduce_generalized!(kernel, herm, itype, uplo, A, B, ws,
                                   hegst_fast_algorithm(d))
    return reduce_generalized!(kernel, herm, itype, uplo, A, B, ws, d)
end

# The composition with the tiles of the policy, which also bounds the
# reference composition of mixed operands, and from `HEGST_FAST_ORDER` the
# blocked reduction.
function hegst_workspace_size(::Type{T}, itype::Integer, n::Integer, alg::Fast) where {T}
    d = fast_tiles(alg, default_gemm(T), T)
    bytes = hegst_workspace_size(T, itype, n, d)
    hegst_fast_blocked(T, n) || return bytes
    return max(bytes, hegst_workspace_size(T, itype, n, hegst_fast_algorithm(d)))
end
function rounding_depth(f::GeneralizedKernel, ::Fast, ::Type{T}, itype::Integer,
                        n::Integer) where {T<:Number}
    d = max(rounding_depth(f, default_gemm(T), T, itype, n),
            rounding_depth(f, Reference(), T, itype, n))
    hegst_fast_blocked(T, n) || return d
    return max(d, rounding_depth(f, hegst_fast_algorithm(default_gemm(T)), T, itype, n))
end

function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, alpha::Number, A::AbstractMatrix, U::AbstractMatrix,
                            beta::Number, C::AbstractMatrix, ws::Workspace,
                            alg::Split{<:Fast})
    # The rules of `congruence_update!` with `Fast`.
    f = herm === Val(true) ? hecong! : sycong!
    d = Split(fast_tiles(alg.inner, default_algorithm(f, A, U, C), eltype(C)))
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
                       alg::Split{<:Fast}) where {T} =
    sycong_workspace_size(T, trans, m, n, Split(fast_tiles(alg.inner, default_gemm(T), T)))
function rounding_depth(f::CongruenceKernel, ::Split{<:Fast}, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, Split(default_gemm(T)), T, m, n),
               rounding_depth(f, Split(Reference()), T, m, n))
end
