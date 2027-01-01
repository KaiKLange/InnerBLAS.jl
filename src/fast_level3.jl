# The x86 measurements cover the default packed tile, including its exact
# edge stores. The workspace query has no flags or layout information.
@inline function thin_complex(alg::Fast, ::Type{T}, m, n, k, arch=Sys.ARCH) where {T}
    return arch === :x86_64 && alg isa Fast{Nothing} && T <: Union{ComplexF32,ComplexF64} &&
           4096 <= m <= 16384 && 4 <= n <= 10 && 32 <= k <= 64
end

@inline function thin_workspace(::Type{T}, m, n, k, tiles, thin) where {T}
    bytes = gemm_workspace_size(T, m, n, k, tiles)
    return thin ? max(bytes, gemm_workspace_size(T, m, n, k, tiles.packed)) : bytes
end

# A short row of A can leave the ordinary transpose loads mostly scalar.
# Limit both output width and inner dimension, since packing wins back
# the copy cost as either grows.
@inline function gemm_short_rows(alg, tiles, ::Type{T}, m, n, k, arch) where {T}
    (T === Float32 || T === ComplexF32) && tiles isa BySize &&
        1024 <= m <= 4096 && k >= 4 && k % 4 == 0 && k <= tiles.packed.kc || return false
    if arch === :aarch64
        return T === Float32 && alg isa Fast{Nothing} && m >= 2048 && n == 8 && k <= 32
    end
    return arch === :x86_64 && 8 <= n <= 16 && k <= 12 &&
           first_avx512_tile(tiles.unpacked, T) && first_avx512_tile(tiles.packed, T)
end

@inline short_row_tile(u::Unpacked, ::Type{ComplexF32}) = u
@inline function short_row_tile(u::Unpacked{W,R,NR,KU}, ::Type{Float32}) where {W,R,NR,KU}
    return Unpacked{W,R,NR,KU,4}(; row_span=u.row_span, column_span=u.column_span)
end

# A tall, narrow product can cross the packing work threshold without
# enough reuse across columns to repay the copy. Keep the measured rules
# local to Fast and leave explicit tiles and workspace minima unchanged.
# The routes that need no scratch are settled before the workspace of the
# task is borrowed.
function gemm_checked!(fa::OpFlag, fb::OpFlag, alpha::Number, A::AbstractMatrix,
                       B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast,
                       ::Val{Arch}=Val(Sys.ARCH)) where {Arch}
    m, n, k, T, αT, βT = gemm_entry(fa, fb, alpha, A, B, beta, C, nothing)
    tiles = fast_tiles(alg, default_gemm(T), T)
    uniform = eltype(A) === T && eltype(B) === T && eltype(C) === T
    stored = uniform && fa isa NoTrans
    thin = stored && !(fb isa NoTrans) && thin_complex(alg, T, m, n, k, Arch) &&
           layout(A, B, C) isa UnitStride
    tall_complex = stored && T === ComplexF64 && fb isa ConjTrans && (k == 1 || k == 2) &&
                   gemm_tall_update(alg, fb, m, n, αT, βT) && layout(A, B, C) isa UnitStride
    # One inner step: the product is a rank-one update of C.
    tall_one = stored && T === Float64 && k == 1 &&
               gemm_tall_update(alg, fb, m, n, αT, βT) &&
               layout(A, B, C) isa UnitStride
    streams = stored && k == 1 && !tall_complex && !tall_one && n > 0 && gemm_streams(T, m) &&
              !exact_zero(αT) && layout(A, B, C) isa UnitStride
    direct = stored && gemm_tall_direct(alg, T, fb, m, n, k) && tiles === default_gemm(T) &&
             layout(A, B, C) isa UnitStride && stride(A, 2) == m && stride(C, 2) == m
    short = uniform && fa isa Trans && fb isa NoTrans &&
            gemm_short_rows(alg, tiles, T, m, n, k, Arch) && layout(A, B, C) isa UnitStride &&
            stride(A, 2) == k && stride(B, 2) == k && stride(C, 2) == m
    if ws === nothing
        # Without a workspace a large product takes the workspace of the task.
        uniform && !(tall_complex || tall_one || streams || direct || short) &&
            takes_task_workspace(gemm!, alg, T, (m, n, k)) &&
            (ws = task_workspace(thin_workspace(T, m, n, k, tiles, thin)))
    else
        check_workspace(:gemm!, ws, gemm_minimum_workspace(T, m, n, k, tiles))
    end
    if short
        u = short_row_tile(tiles.unpacked, T)
        return gemm_run!(fa, fb, αT, A, B, βT, C, nothing, u, m, n, k, T)
    end
    if thin && ws !== nothing && length(ws) >= gemm_minimum_workspace(T, m, n, k, tiles.packed)
        return gemm_run!(fa, fb, αT, A, B, βT, C, ws, tiles.packed, m, n, k, T)
    end
    if tall_complex
        GC.@preserve A B C begin
            a, b, c = ColumnAddress(A), ColumnAddress(B), ColumnAddress(C)
            if k == 2
                gemm_tall_rank_two!(αT, a, b, βT, c, m, n)
            else
                gemm_outer!(Val(2), Val(3), αT, a, b, βT, c, m, n, false, true)
            end
        end
        return C
    end
    if tall_one
        GC.@preserve A B C begin
            gemm_tall_rank_one!(ColumnPanel{Float64}(first_address(A), stride(A, 2)),
                                RowPanel{Float64}(first_address(B), stride(B, 2)),
                                ColumnPanel{Float64}(first_address(C), stride(C, 2)), m, n)
        end
        return C
    end
    if streams
        gemm_stream!(fb, αT, A, B, βT, C, m, n)
        return C
    end
    # A stored-by-transposed update can pack A during its first use.
    # Keep the profile, workspace and zero-scalar contracts of the entry point.
    if stored && T === Float64 && 24 <= k <= 48 && n <= 52 &&
       gemm_tall_update(alg, fb, m, n, αT, βT) &&
       ws !== nothing && length(ws) >= tall_panel_rows(n) * k * sizeof(Float64) + 63 &&
       layout(A, B, C) isa UnitStride
        GC.@preserve A B C ws begin
            a = ColumnPanel{Float64}(first_address(A), stride(A, 2))
            b = RowPanel{Float64}(first_address(B), stride(B, 2))
            c = ColumnPanel{Float64}(first_address(C), stride(C, 2))
            scratch = ColumnPanel{Float64}(Ptr{Float64}(first(workspace_buffers(ws))), 10)
            gemm_tall_update!(a, b, c, m, n, k, scratch)
        end
        return C
    end
    if uniform
        direct && (ws = nothing)
        if gemm_dots(alg, fa, fb, T, m, n, k)
            fa isa NoTrans || return gemm_checked!(fa, fb, alpha, A, B, beta, C, ws,
                                                   default_gemv(T))
            unit_row(A) && return gemm_row_checked!(alpha, A, B, beta, C, default_gemv(T))
        end
        # Arrays of one BLAS type take `tiles`, whose checks have run: the
        # entry checks of `gemm_entry` without an algorithm and the workspace.
        is_blas_type(T) && return gemm_run!(fa, fb, αT, A, B, βT, C, ws, tiles, m, n, k, T)
    end
    return gemm_checked!(fa, fb, alpha, A, B, beta, C, ws,
                         fast_tiles(alg, default_algorithm(gemm!, A, B, C), T))
end

# Shared shape and scalar limits for the tall projection updates. Each
# caller checks the element type, inner dimension and storage layout.
@inline function gemm_tall_update(alg::Fast, fb::OpFlag, m::Int, n::Int, α, β)
    return Sys.ARCH === :aarch64 && alg isa Fast{Nothing} && !(fb isa NoTrans) &&
           8 <= n <= 64 && 8192 <= m <= 24576 && α == -1 && β == 1
end

# The rows from which a product with one inner step streams the columns of
# C, and the shape of the stream: lanes per component and columns per pass.
# On x86-64 every BLAS type streams from two 64-byte vectors per component,
# and Float32 from four; four columns of a real output share each load of
# A. The M1 measurements cover complex types from 1,024 rows, with 32-byte
# vectors and one column per pass.
@inline function gemm_streams(::Type{T}, m::Int) where {T}
    Sys.ARCH === :x86_64 &&
        return is_blas_type(T) && m >= (T === Float32 ? 64 : 128 ÷ sizeof(real(T)))
    return Sys.ARCH === :aarch64 && T <: Union{ComplexF32,ComplexF64} && m >= 1024
end
@inline function gemm_stream_shape(::Type{T}) where {T}
    Sys.ARCH === :x86_64 || return (Val(32 ÷ sizeof(real(T))), Val(1))
    return (Val(64 ÷ sizeof(real(T))), T <: Real ? Val(4) : Val(1))
end

# The real products that run the default tiles without packing although a
# workspace is at hand, by architecture. A and C have no padding between
# columns (checked by the caller).
@inline function gemm_tall_direct(alg::Fast, ::Type{T}, fb::OpFlag, m::Int,
                                  n::Int, k::Int) where {T}
    Sys.ARCH === :aarch64 || return false
    T <: Union{Float32,Float64} && n == 16 && 2048 <= m <= 4096 && 24 <= k <= 32 &&
        return true
    # With a small transposed right operand, both panels already supply
    # contiguous loads. Packing A and rounding up the width cost more.
    return alg isa Fast{Nothing} && T === Float64 && fb isa Trans &&
           512 <= m <= 2048 && 48 <= n <= 64 && 48 <= k <= 64
end

# The stream of a product with one inner step, out of line: the entry point
# keeps the frame of its other routes.
@noinline function gemm_stream!(fb::OpFlag, α, A::AbstractMatrix{T}, B::AbstractMatrix{T}, β,
                                C::AbstractMatrix{T}, m::Int, n::Int) where {T}
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    GC.@preserve A B C begin
        gemm_outer!(gemm_stream_shape(T)..., α, ColumnAddress(A), ColumnAddress(B), β,
                    ColumnAddress(C), m, n, fb isa NoTrans, fb isa ConjTrans)
    end
    return nothing
end

# One inner step. GER multiplies the imaginary terms in the opposite
# order and omits β, which can change overflow and NaN propagation.
# `G` columns per pass share each load of A, and the last columns take one
# pass. The rows after the last vector of `W` lanes take one vector of each
# half width that fits. The product is rounded from zero before the output
# finish, including for signed zeros.
@inline function gemm_outer!(::Val{W}, ::Val{G}, α, a::ColumnAddress{T},
                             b::ColumnAddress{T}, β, c::ColumnAddress{T}, m::Int, n::Int,
                             stored::Bool, conjugate::Bool) where {W,G,T}
    j = 1
    while j <= n - G + 1
        gemm_outer_columns!(Val(W), Val(G), α, a, b, β, c, m, j, stored, conjugate)
        j += G
    end
    gemm_outer_last!(Val(W), Val(G - 1), α, a, b, β, c, m, n, j, stored, conjugate)
    return nothing
end
# The last `n - j + 1 <= g` columns in one pass of that width.
@inline gemm_outer_last!(::Val{W}, ::Val{0}, α, a, b, β, c, m::Int, n::Int, j::Int,
                         stored::Bool, conjugate::Bool) where {W} = nothing
@inline function gemm_outer_last!(::Val{W}, ::Val{g}, α, a, b, β, c, m::Int, n::Int, j::Int,
                                  stored::Bool, conjugate::Bool) where {W,g}
    if n - j + 1 == g
        gemm_outer_columns!(Val(W), Val(g), α, a, b, β, c, m, j, stored, conjugate)
    else
        gemm_outer_last!(Val(W), Val(g - 1), α, a, b, β, c, m, n, j, stored, conjugate)
    end
    return nothing
end
@inline function gemm_outer_columns!(::Val{W}, ::Val{G}, α, a::ColumnAddress{T},
                                     b::ColumnAddress{T}, β, c::ColumnAddress{T}, m::Int,
                                     j::Int, stored::Bool, conjugate::Bool) where {W,G,T}
    zs = ntuple(Val(G)) do g
        bj = stored ? b[1, j + g - 1] : b[j + g - 1, 1]
        conjugate ? conj(bj) : bj
    end
    ys = ntuple(g -> tile_column(c, j + g - 1), Val(G))
    i = 1
    while i <= m - W + 1
        gemm_outer_rows!(Val(W), α, a, zs, β, ys, i)
        i += W
    end
    gemm_outer_tail!(Val(W ÷ 2), α, a, zs, β, ys, i, m)
    return nothing
end
# Rows `i:m`, fewer than twice `w`.
@inline function gemm_outer_tail!(::Val{w}, α, a, zs, β, ys, i::Int, m::Int) where {w}
    if i + w - 1 <= m
        gemm_outer_rows!(Val(w), α, a, zs, β, ys, i)
        i += w
    end
    return gemm_outer_tail!(Val(w ÷ 2), α, a, zs, β, ys, i, m)
end
@inline function gemm_outer_tail!(::Val{1}, α, a::ColumnAddress{T}, zs::NTuple{G,T}, β, ys,
                                  i::Int, m::Int) where {G,T}
    i <= m || return nothing
    for g in 1:G
        y = ys[g]
        y[i] = finish(α, β, gemm_outer_product(a[i, 1], zs[g]), ElementLoad(y, i))
    end
    return nothing
end
@inline gemm_outer_product(x::T, z::T) where {T<:Real} = fma(x, z, zero(T))
@inline gemm_outer_product(x::T, z::T) where {T<:Complex} = fma_dot(zero(T), x, z)
# One vector of `w` lanes of the rows from `i`, for each column of the pass.
@inline function gemm_outer_rows!(::Val{w}, α, a::ColumnAddress{T}, zs::NTuple{G,T}, β, ys,
                                  i::Int) where {w,G,T<:Complex}
    V = Vec{w,real(T)}
    lay = UnitStride()
    ar, ai = asget(lay, V, a, i, 1)
    for g in 1:G
        z = zs[g]
        sr, si = split_fma(Val(false), zero(V), zero(V), ar, ai, V(real(z)), V(imag(z)))
        store_block!(lay, Val(w), α, β, ys[g], i, sr, si)
    end
    return nothing
end
@inline function gemm_outer_rows!(::Val{w}, α, a::ColumnAddress{T}, zs::NTuple{G,T}, β, ys,
                                  i::Int) where {w,G,T<:Real}
    V = Vec{w,T}
    lay = UnitStride()
    x = aget(lay, V, a, i, 1)
    for g in 1:G
        store_block!(lay, Val(w), α, β, ys[g], i, fma(x, V(zs[g]), zero(V)))
    end
    return nothing
end

"""
    GEMM_DOTS_INNER = 128
    GEMM_DOTS_NARROW = (rows=4, inner=64, columns=4, small=32)
    GEMM_DOTS_ROW = (inner=16, bytes=2097152)
    GEMM_DOTS_OUTPUT = 32
    GEMM_DOTS_BYTES = 524288

Shape limits for the Fast GEMM route that computes output elements as SIMD
inner products. For one BLAS element type, transposed or adjoint `A`, and
untransposed `B`, both output dimensions must be at most
`alg.gemm_dots_max`, `A` at most `GEMM_DOTS_BYTES` bytes, and the inner
dimension at least `GEMM_DOTS_INNER`; at least `GEMM_DOTS_NARROW.inner` for
up to `GEMM_DOTS_NARROW.rows` output rows, and `GEMM_DOTS_NARROW.small` when
the output also has at most `GEMM_DOTS_NARROW.columns` columns
(`gemm_dots_inner`). Contiguous rows of `op(A)` and columns of `B` let each
output use independent vector accumulation chains.

The same route accepts untransposed `A` for a single output row when that
row of `A` has unit stride, as in a `1 × k` matrix, from an inner dimension
of `GEMM_DOTS_ROW.inner`, for at most `alg.gemm_dots_max` output columns or
a `B` of at most `GEMM_DOTS_ROW.bytes` bytes. Other layouts keep the
matrix driver. SIMD inner products and register tiles use different
accumulation orders; Fast accuracy queries cover both. `GEMM_DOTS_OUTPUT`,
defined beside `Fast`, is the default of `alg.gemm_dots_max`.
"""
const GEMM_DOTS_INNER = 128
const GEMM_DOTS_NARROW = (rows=4, inner=64, columns=4, small=32)
const GEMM_DOTS_ROW = (inner=16, bytes=2097152)
const GEMM_DOTS_BYTES = 524288
@inline function gemm_dots_inner(m::Int, n::Int)
    m <= GEMM_DOTS_NARROW.rows || return GEMM_DOTS_INNER
    return n <= GEMM_DOTS_NARROW.columns ? GEMM_DOTS_NARROW.small : GEMM_DOTS_NARROW.inner
end
@inline function gemm_dots(alg::Fast, fa::OpFlag, fb::OpFlag, ::Type{T},
                           m::Int, n::Int, k::Int) where {T}
    (is_blas_type(T) && fb isa NoTrans && k >= GEMM_DOTS_ROW.inner &&
     m <= alg.gemm_dots_max && m <= GEMM_DOTS_BYTES ÷ sizeof(T) ÷ k) || return false
    if fa isa NoTrans
        return m == 1 &&
               (n <= alg.gemm_dots_max || n <= GEMM_DOTS_ROW.bytes ÷ sizeof(T) ÷ k)
    end
    return n <= alg.gemm_dots_max && k >= gemm_dots_inner(m, n)
end
@inline gemm_dots(fa::OpFlag, fb::OpFlag, ::Type{T}, m::Int, n::Int, k::Int) where {T} =
    gemm_dots(Fast(), fa, fb, T, m, n, k)

function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer, alg::Fast) where {T}
    bytes = fast_gemm_bytes(tiles -> gemm_workspace_size(T, m, n, k, tiles), alg, T)
    thin_complex(alg, T, m, n, k) || return bytes
    return max(bytes, gemm_workspace_size(T, m, n, k, default_gemm(T).packed))
end
gemm_workspace_size(::Type{T}, alg::Fast) where {T} =
    fast_gemm_bytes(tiles -> gemm_workspace_size(T, tiles), alg, T)

# Mixed operands can select Reference even when their promotion is a BLAS type.
function rounding_depth(f::typeof(gemm!), ::Fast, ::Type{T}, m::Integer,
                        n::Integer, k::Integer) where {T<:Number}
    return max(rounding_depth(f, default_gemm(T), T, m, n, k),
               rounding_depth(f, Reference(), T, m, n, k))
end
function underflow_weight(f::typeof(gemm!), ::Fast, ::Type{T}, alpha::Number,
                          m::Integer, n::Integer, k::Integer) where {T<:Number}
    return max(underflow_weight(f, default_gemm(T), T, alpha, m, n, k),
               underflow_weight(f, Reference(), T, alpha, m, n, k))
end

function symm_checked!(kernel::Symbol, herm::Val, left::Bool, uplo::UpLo, alpha::Number,
                       A::AbstractMatrix, B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(kernel, A, B, C)
    m, n = check_symm_dims(kernel, left, A, B, C)
    T = compute_type(A, B, C)
    ws === nothing ||
        check_workspace(kernel, ws, symm_minimum_workspace(kernel, T, left ? 'L' : 'R', m, n,
                                                          fast_tiles(alg, default_gemm(T), T)))
    f = herm === Val(true) ? hemm! : symm!
    d = fast_tiles(alg, default_algorithm(f, A, B, C), T)
    # Arrays of one BLAS type resolve to the tiles whose query the check
    # above used, so the entry checks and the query run once; others take
    # the checks of the reference algorithm.
    d isa ReferenceAlgorithm &&
        return symm_checked!(kernel, herm, left, uplo, alpha, A, B, beta, C, ws, d)
    check_symm_algorithm(kernel, d, A, B, C)
    check_result_type(kernel, T, C, :C)
    αT = convert_scalar(kernel, :α, T, alpha)
    βT = convert_scalar(kernel, :β, T, beta)
    requires_workspace(d) && ws === nothing && throw_symm_workspace(kernel, d)
    return symm_run!(herm, left, uplo, αT, A, B, βT, C, ws, d, T, m, n)
end

# Structured products pack at every size with workspace; keep their own query.
symm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                     alg::Fast) where {T} =
    symm_workspace_size(T, side, m, n, fast_tiles(alg, default_gemm(T), T))
symm_workspace_size(::Type{T}, alg::Fast) where {T} =
    symm_workspace_size(T, fast_tiles(alg, default_gemm(T), T))

function rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, alpha::Number,
                 A::AbstractMatrix, beta::Number, C::AbstractMatrix,
                 ws::Union{Workspace,Nothing}, alg::Fast)
    n, k, T, αT, βT = rank_k_entry(kernel, herm, fa, alpha, A, beta, C, nothing)
    ws === nothing || check_workspace(kernel, ws, syrk_workspace_size(T, n, k, alg))
    if n > 0 && !exact_zero(αT) && rank_k_dots(alg, fa, second_flag(herm, fa), T, n, k, A, C)
        h = T <: Real ? Val(false) : herm
        rank_k_dots!(default_gemv(T), h, uplo isa Lower, fa, second_flag(h, fa), αT, A, A, βT,
                     C, n, k)
        return C
    end
    f = herm === Val(true) ? herk! : syrk!
    d = fast_tiles(alg, default_algorithm(f, A, C), T)
    # Arrays of one BLAS type resolve to the tiles whose query the check
    # above used, so the entry checks and the query run once; others take
    # the checks of the reference algorithm.
    d isa ReferenceAlgorithm && return rank_k!(kernel, herm, uplo, fa, alpha, A, beta, C, ws, d)
    check_rank_k_algorithm(kernel, d, A, C)
    requires_workspace(d) && ws === nothing && throw_rank_k_workspace(kernel, d)
    return rank_k_run!(herm, uplo, fa, αT, A, βT, C, ws, d, T, n, k)
end

syrk_workspace_size(::Type{T}, n::Integer, k::Integer, alg::Fast) where {T} =
    syrk_workspace_size(T, n, k, fast_tiles(alg, default_gemm(T), T))
syrk_workspace_size(::Type{T}, alg::Fast) where {T} =
    syrk_workspace_size(T, fast_tiles(alg, default_gemm(T), T))

include("level3/syr2k_short.jl")

function rank_2k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, alpha::Number,
                  A::AbstractMatrix, B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                  ws::Union{Workspace,Nothing}, alg::Fast)
    n, k, T, αT, βT = rank_2k_entry(kernel, herm, fa, alpha, A, B, beta, C, nothing)
    ws === nothing || check_workspace(kernel, ws, gemmt_workspace_size(T, n, k, alg))
    f = herm === Val(true) ? her2k! : syr2k!
    d = fast_tiles(alg, default_algorithm(f, A, B, C), T)
    # One entry check and one query, as for `rank_k!`.
    d isa ReferenceAlgorithm &&
        return rank_2k!(kernel, herm, uplo, fa, alpha, A, B, beta, C, ws, d)
    check_rank_k_algorithm(kernel, d, A, B, C)
    requires_workspace(d) && ws === nothing && throw_rank_2k_workspace(kernel, d)
    if Sys.ARCH === :aarch64 && alg isa Fast{Nothing} && herm === Val(true) &&
       T === ComplexF64 && eltype(A) === eltype(B) === eltype(C) === T &&
       fa isa NoTrans && k == 1 && 32 <= n <= 1024 &&
       βT == 1 && !exact_zero(αT) && layout(A, B, C) isa UnitStride
        GC.@preserve A B C begin
            x, y = tile_column(ColumnAddress(A), 1), tile_column(ColumnAddress(B), 1)
            hermitian_pair!(uplo, αT, x, y, ColumnAddress(C), n, Val(true))
        end
        hermitian_diagonal!(C, n)
        return C
    end
    if Sys.ARCH === :aarch64 && alg isa Fast{Nothing} && T <: Union{Float64,ComplexF64} &&
       eltype(A) === eltype(B) === eltype(C) === T && fa isa NoTrans &&
       short_rank_2k(T, n, k) && !exact_zero(αT) && layout(A, B, C) isa UnitStride
        inner = k == 2 ? Val(2) : k == 3 ? Val(3) : Val(4)
        return fused_rank_2k!(inner, herm, uplo, αT, A, B, βT, C, n)
    end
    return rank_2k_run!(herm, uplo, fa, αT, A, B, βT, C, ws, d, T, n, k)
end

gemmt_workspace_size(::Type{T}, n::Integer, k::Integer, alg::Fast) where {T} =
    gemmt_workspace_size(T, n, k, fast_tiles(alg, default_gemm(T), T))
gemmt_workspace_size(::Type{T}, alg::Fast) where {T} =
    gemmt_workspace_size(T, fast_tiles(alg, default_gemm(T), T))

# Bound the entire two-product composition, including stores after each block.
function rounding_depth(f::Rank2kKernel, ::Fast, ::Type{T}, n::Integer,
                        k::Integer) where {T<:Number}
    return max(rounding_depth(f, default_gemm(T), T, n, k),
               rounding_depth(f, Reference(), T, n, k))
end
function underflow_weight(f::Rank2kKernel, ::Fast, ::Type{T}, alpha::Number,
                          n::Integer, k::Integer) where {T<:Number}
    return max(underflow_weight(f, default_gemm(T), T, alpha, n, k),
               underflow_weight(f, Reference(), T, alpha, n, k))
end

function gemmt_checked!(uplo::UpLo, fa::OpFlag, fb::OpFlag, alpha::Number,
                        A::AbstractMatrix, B::AbstractMatrix, beta::Number,
                        C::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Fast)
    n, k, T, αT, βT = gemmt_entry(fa, fb, alpha, A, B, beta, C, nothing)
    ws === nothing || check_workspace(:gemmt!, ws, gemmt_workspace_size(T, n, k, alg))
    if n > 0 && !exact_zero(αT) && rank_k_dots(alg, fa, fb, T, n, k, A, B, C)
        rank_k_dots!(default_gemv(T), Val(false), uplo isa Lower, fa, fb, αT, A, B, βT, C, n,
                     k)
        return C
    end
    d = fast_tiles(alg, default_algorithm(gemmt!, A, B, C), T)
    # One entry check and one query, as for `rank_k!`.
    d isa ReferenceAlgorithm &&
        return gemmt_checked!(uplo, fa, fb, alpha, A, B, beta, C, ws, d)
    check_rank_k_algorithm(:gemmt!, d, A, B, C)
    requires_workspace(d) && ws === nothing && throw_gemmt_workspace(d)
    return gemmt_run!(uplo, fa, fb, αT, A, B, βT, C, ws, d, T, n, k)
end

# Inline the flag conversion so a caller with literal flags compiles just
# the requested side and operation of the profile. Branch on the side before
# dispatch so a run-time operation has at most three alternatives per call.
@inline function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
                       diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Workspace, alg::Fast{<:GemmProfile})
    upper = uplo_flag(uplo) isa Upper
    left = side_flag(side)
    fa = op_flag(transA, eltype(A))
    unit = diag_flag(diag)
    return left ? trsm_checked!(Val(true), upper, fa, unit, α, A, B, ws, alg) :
                  trsm_checked!(Val(false), upper, fa, unit, α, A, B, ws, alg)
end

# The last argument is the architecture of the rules that are fitted to one
# (`TRSM_FAST_DIAGONAL`, `trsm_blocks`).
function trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast,
                       ::Val{Arch}=Val(Sys.ARCH)) where {Arch}
    left = side isa Bool ? side : side === Val(true)
    m, n, T, αT = trsm_entry(left, alpha, A, B, nothing)
    # A left solve with `op(A) = A` of a shape that takes the blocks with
    # `op(A)` transposed only runs without them and requires the workspace
    # of that solve.
    plain = left && fa isa NoTrans && trsm_thin_blocks(T, m, n, Arch)
    # Without the blocks, for arrays of the compute type, the workspace of
    # the solve is that of `resolved`, which the call below checks: one
    # check per call.
    ws === nothing ||
        (eltype(A) === T && eltype(B) === T &&
         (plain || !trsm_blocks(T, left, left ? m : n, left ? n : m, Arch))) ||
        check_workspace(:trsm!, ws,
                        trsm_fast_workspace(T, left ? 'L' : 'R', m, n, alg, Arch, !plain;
                                            optional=false))
    resolved = fast_tiles(alg, default_algorithm(trsm!, A, B), T)
    if ws !== nothing && !exact_zero(αT) && eltype(A) === T && eltype(B) === T &&
       layout(A, B) isa UnitStride
        # The solves of every tile give the bits of the reference, and the
        # products of a profile those of the default, so that a profile
        # gives the bits of `Fast()`.
        g = fast_tiles(alg, default_gemm(T), T)
        if left && !plain && trsm_blocks(T, true, m, n, Arch)
            trsm_blocks!(upper, fa, unit, αT, A, B, ws, resolved, g, m)
            return B
        elseif !left && !(fa isa NoTrans) && trsm_blocks(T, false, n, m, Arch)
            trsm_right_blocks!(upper, fa, unit, αT, A, B, ws, resolved, g, n)
            return B
        end
        is_blas_type(T) && fast_side_call(alg, resolved, T, Val(Arch)) &&
            return trsm_fast_side!(side, upper, fa, unit, alpha, A, B, ws, resolved, Val(Arch))
        # The row form of a left solve by an algorithm that takes no
        # out-of-line solve, as the default of `Fast()`.
        left && is_blas_type(T) && fast_rows_call(alg, resolved, T, fa, m, n, Val(Arch)) &&
            return trsm_fast_rows!(upper, fa, unit, alpha, A, B, ws,
                                   trsm_side_algorithm(resolved, Val(true)))
    end
    return trsm_checked!(side, upper, fa, unit, alpha, A, B, ws, resolved)
end

"""
    TRSM_FAST_DIAGONAL = (right=128, rows=448, transposed=448:896, plain=448:640,
                          real=512:640, thin=64, columns=32, orders=448:1536)

The diagonal blocks of the packed solves of `trsm!` with `Fast` and a
workspace on x86-64, for a profile whose packed tile is the first `:avx512`
tile of the element type (`first_avx512_tile`) and an `A` whose order is
above the `kc` of the packed algorithm. From the right, for a `B` of at
least `rows` rows, the algorithm runs with the smaller of its `kc` and
`right` where the order lies in `transposed` for a complex type with
`op(A)` transposed or conjugated, and, for a `B` of at most as many rows as
the order, in `plain` for a complex type with `op(A) = A` and in `real` for
a real type with `op(A) = A`. From the left, for a complex `B` of fewer
than `columns` columns and an order in `orders`, it runs with the smaller
of its `kc` and `thin`. Some thin left solves that would run unpacked
also use these blocks when the workspace holds them (`trsm_thin_pack`).
The packed solve gives the bits of the reference for every `kc`. The
smaller blocks keep the workspace minimum, and the query includes the
optional packing buffers. The solve of a diagonal block reads
`A` in place; on the Xeon W-2145 a block of 256 unknowns takes longer where
the columns of `A` are a multiple of 4 KiB apart (order 512) and with
several callers (`bench/results/2026-12-24_xeon_caller_remedies`); outside
the ranges the times of the two blocks did not separate in two processes,
and with `op(A) = A` a Float64 or complex `B` of 2.3 and 4 times as many
rows as the order took 0.96 to 1.06 of its time with the smaller block and
8 callers.
An explicit `Packed`, `BySize` or `Sided` algorithm runs the `kc` that it
states.
"""
const TRSM_FAST_DIAGONAL = (right=128, rows=448, transposed=448:896, plain=448:640,
                            real=512:640, thin=64, columns=32, orders=448:1536)

# The unknowns per diagonal block of the packed solve by `packed` under
# `Fast`: `packed.kc` where no rule applies.
@inline function trsm_fast_kc(arch::Symbol, packed::Packed, ::Type{T}, left::Bool,
                              fa::OpFlag, m::Int, n::Int) where {T}
    k = left ? m : n
    (arch === :x86_64 && first_avx512_tile(packed, T) && k > packed.kc) || return packed.kc
    D = TRSM_FAST_DIAGONAL
    if left
        return T <: Complex && n < D.columns && k in D.orders ? min(packed.kc, D.thin) :
               packed.kc
    end
    m >= D.rows || return packed.kc
    # With `op(A) = A`, a `B` of at most as many rows as the order.
    fa isa NoTrans && m > k && return packed.kc
    orders = fa isa NoTrans ? (T <: Complex ? D.plain : D.real) :
             (T <: Complex ? D.transposed : 1:0)
    return k in orders ? min(packed.kc, D.right) : packed.kc
end

# Whether a rule of `TRSM_FAST_DIAGONAL` can apply to the algorithm that
# `Fast` resolves to: decided by the types, so that `Fast()` with the
# default tiles, a profile with another packed tile and another architecture
# make no out-of-line call and compile none. An algorithm read from the
# cache of `Tuned` has no static type and takes the out-of-line solve.
@inline fast_side_call(::Fast{Tuned}, resolved, ::Type, ::Val{Arch}) where {Arch} =
    Arch === :x86_64
@inline fast_side_call(::Fast, resolved, ::Type{T}, ::Val{Arch}) where {T,Arch} =
    Arch === :x86_64 && (fast_side_tile(trsm_side_algorithm(resolved, Val(true)), T) ||
                         fast_side_tile(trsm_side_algorithm(resolved, Val(false)), T))
@inline fast_side_tile(s::BySize, ::Type{T}) where {T} = first_avx512_tile(s.packed, T)
@inline fast_side_tile(::Algorithm, ::Type) = false

# The algorithm of one side with the diagonal blocks of `trsm_fast_kc`: `s`
# itself where no rule applies, and otherwise an algorithm of the type of
# `s`, which the drivers compiled for `s` run.
@inline fast_diagonal(s::Algorithm, ::Type, left::Bool, fa::OpFlag, m::Int, n::Int,
                      arch::Symbol) = s
@inline function fast_diagonal(s::BySize, ::Type{T}, left::Bool, fa::OpFlag, m::Int, n::Int,
                               arch::Symbol) where {T}
    kc = trsm_fast_kc(arch, s.packed, T, left, fa, m, n)
    kc == s.packed.kc && return s
    return with_drivers(s, s.unpacked, reblocked(s.packed, s.packed.mc, kc, s.packed.nc))
end

# Thin complex left solves where the explicit packed algorithm with 64
# unknowns per diagonal block beats the unpacked solve on the Xeon W-2145.
# The workspace query lacks the flags and covers every measured case.
@inline function trsm_thin_pack(::Type{T}, m::Integer, n::Integer,
                                fa::Union{OpFlag,Nothing}=nothing, upper::Bool=false,
                                unit::Bool=false) where {T}
    unit && return false
    if fa === nothing || fa isa NoTrans
        T === ComplexF32 && return 448 <= m <= 500 && 24 <= n <= 31
        T === ComplexF64 && n == 8 && return 448 <= m <= 512
    end
    return T === ComplexF64 && !upper && (fa === nothing || fa isa ConjTrans) &&
           480 <= m <= 512 && n == 31
end

# The solve by the resolved algorithm of `Fast` for arrays of one BLAS type
# with a workspace, where a rule can apply (`fast_side_call`). It is out of
# line and takes the architecture as a type and no dimension, so that an
# algorithm read from the cache of `Tuned` costs one dynamic call, as the
# call of `trsm_checked!` with it does.
@noinline function trsm_fast_side!(side::Union{Bool,Val{true},Val{false}}, upper::Bool,
                                   fa::OpFlag, unit::Bool, α::Number,
                                   A::AbstractMatrix{T}, B::AbstractMatrix{T},
                                   ws::Workspace, resolved::Algorithm,
                                   ::Val{Arch}) where {T,Arch}
    m, n = size(B)
    if side isa Bool ? side : side === Val(true)
        s = trsm_side_algorithm(resolved, Val(true))
        fast_left_rows(s, T, fa, m, n, Arch) &&
            return trsm_fast_rows!(upper, fa, unit, α, A, B, ws, s)
        d = fast_diagonal(s, T, true, fa, m, n, Arch)
        d === s || return trsm_diagonal_solve!(Val(true), upper, fa, unit, α, A, B, ws, s, d)
    else
        s = trsm_side_algorithm(resolved, Val(false))
        d = fast_diagonal(s, T, false, fa, m, n, Arch)
        d === s || return trsm_diagonal_solve!(Val(false), upper, fa, unit, α, A, B, ws, s, d)
    end
    return trsm_checked!(side, upper, fa, unit, α, A, B, ws, resolved)
end

# The solve by `d`, which is `s` with smaller diagonal blocks. The checks
# are those of the solve by `s` in its order: the algorithm, then the
# workspace against the query of `s`, which covers `d`. Optional packing
# requires a separate length check when the profile would run unpacked.
@inline function trsm_diagonal_solve!(side::Union{Val{true},Val{false}}, upper::Bool,
                                      fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix{T},
                                      B::AbstractMatrix{T}, ws::Workspace, s::BySize,
                                      d::BySize) where {T}
    check_trsm_algorithm(s, A, B)
    m, n = size(B)
    check_workspace(:trsm!, ws, trsm_workspace_size(T, side === Val(true) ? 'L' : 'R', m, n, s))
    if side === Val(true) && trsm_thin_pack(T, m, n, fa, upper, unit) &&
       length(ws) >= trsm_workspace_size(T, 'L', m, n, d.packed) &&
       !trsm_packs(d, T, true, !(fa isa NoTrans), m, n, column_bytes(layout(B), B),
                   columns_aligned(layout(B), B))
        return trsm_checked!(side, upper, fa, unit, α, A, B, ws, d.packed, true)
    end
    return trsm_checked!(side, upper, fa, unit, α, A, B, ws, d, true)
end

"""
    TRSM_FAST_ROWS

Orders of `A` and least count of right-hand sides, `columns`, with which a
left solve of ComplexF32 or ComplexF64 arrays with unit stride runs on the
rows of `B` with `Fast` and a workspace on x86-64, per element type and for
`op(A) = A` (`plain`) and `op(A)` transposed or conjugated (`transposed`).
The workspace is one that the caller passes or one that a call without a
workspace borrows from the task (`task_workspace`).
The form is that of [`TRSM_LEFT_ROWS`](@ref): a right tile solves the
transpose of chunks of the columns of `B` in a buffer on the stack. The
orders of `profile` hold for an algorithm whose packed tile is the first
`:avx512` tile of the element type (`first_avx512_tile`), which is the
right tile of the form, 2 vectors by 6 columns, with chunks of whole
tiles. The orders of `default` hold for an algorithm whose left `BySize`
has the type of the default one, with the default right tile: the default
algorithm, as `Fast()` resolves to, and a profile that states the tiles of
the default, as `:avx2` and `:neon` do. An empty range is a flag whose
solves keep the tiles on the columns of `B`.

The right tile takes the element of `op(A)` as the first factor of each
product, as the reference left solve does, and the conjugate of `A` for
`op(A) = A'`, so each element receives the operations of the reference in
its order: the bits do not change, for every flag of `op(A)`. The solve
uses no workspace and requires the one of the algorithm that `Fast`
resolves to; the workspace query does not change. An explicit algorithm,
`potrs!`, `getrs!`, a call without a workspace that borrows none from the
task and every other architecture keep the tiles on the columns of `B` and
the packed solve. On
the Xeon W-2145 the solves of these shapes took less time on the rows of
`B` with one and with 8 callers; the other orders and flags did not in
every measured case (`bench/results/2026-12-24_xeon_caller_remedies`,
section "trsm! row form").
"""
const TRSM_FAST_ROWS = (columns=32,
                        profile=(ComplexF32=(plain=8:320, transposed=8:448),
                                 ComplexF64=(plain=96:192, transposed=48:448)),
                        default=(ComplexF32=(plain=16:320, transposed=16:320),
                                 ComplexF64=(plain=1:0, transposed=96:320)))
@inline fast_row_orders(::Type{ComplexF32}, profile::Bool) =
    profile ? TRSM_FAST_ROWS.profile.ComplexF32 : TRSM_FAST_ROWS.default.ComplexF32
@inline fast_row_orders(::Type{ComplexF64}, profile::Bool) =
    profile ? TRSM_FAST_ROWS.profile.ComplexF64 : TRSM_FAST_ROWS.default.ComplexF64

# Whether a left solve of `B` of m × n elements of `T` by the algorithm `s`
# of the left side takes the row form under `Fast` (`TRSM_FAST_ROWS`). The
# types decide all but the shape: the first `:avx512` tile takes the orders
# of the profile, an algorithm of the type of the default those of the
# default, and every other algorithm, real type and architecture none.
@inline fast_left_rows(::Algorithm, ::Type, ::OpFlag, m::Int, n::Int, arch::Symbol) = false
@inline function fast_left_rows(s::BySize, ::Type{T}, fa::OpFlag, m::Int, n::Int,
                                arch::Symbol) where {T<:Union{ComplexF32,ComplexF64}}
    profile = first_avx512_tile(s.packed, T)
    (arch === :x86_64 && (profile || default_left_type(s, T))) || return false
    orders = fast_row_orders(T, profile)
    return n >= TRSM_FAST_ROWS.columns && m in (fa isa NoTrans ? orders.plain : orders.transposed)
end
@inline default_left_type(s::BySize, ::Type{T}) where {T} =
    s isa typeof(trsm_side_algorithm(default_trsm(T), Val(true)))
# The right tile of the row form under `Fast` with the algorithm `s`.
@inline fast_row_tile(s::BySize, ::Type{T}) where {T} =
    first_avx512_tile(s.packed, T) ? register_tile(s.packed) : default_row_tile(T)

# Whether the entry of `Fast` runs the row form of a left solve itself:
# for an algorithm with a static type that `fast_side_call` leaves out, as
# the default of `Fast()`. The entry then makes no out-of-line call for
# the other solves and compiles none for a new type of arrays. An
# algorithm of a profile and one read from the cache of `Tuned` reach the
# row form in the out-of-line solve.
@inline fast_rows_call(::Fast{Tuned}, resolved, ::Type, ::OpFlag, m::Int, n::Int, ::Val) =
    false
@inline fast_rows_call(::Fast, resolved, ::Type{T}, fa::OpFlag, m::Int, n::Int,
                       ::Val{Arch}) where {T,Arch} =
    fast_left_rows(trsm_side_algorithm(resolved, Val(true)), T, fa, m, n, Arch)

# The left solve on the rows of `B` (`TRSM_FAST_ROWS`) for arrays of one
# BLAS type with unit stride and a nonzero `α`. The checks are those of
# the solve by `s` in its order: the algorithm, then the workspace against
# the query of `s`, which is the query of `Fast` here.
@inline function trsm_fast_rows!(upper::Bool, fa::OpFlag, unit::Bool, α::Number,
                                 A::AbstractMatrix{T}, B::AbstractMatrix{T}, ws::Workspace,
                                 s::BySize) where {T}
    check_trsm_algorithm(s, A, B)
    m, n = size(B)
    check_workspace(:trsm!, ws, trsm_workspace_size(T, 'L', m, n, s))
    flags = TrsmFlags(Val(true), op_lower(upper, fa), unit)
    trsm_rows!(fast_row_tile(s, T), flags, fa, convert_scalar(:trsm!, :α, T, α), A, B, m, n)
    return B
end

"""
    TRSM_FAST_BLOCK = 64
    TRSM_FAST_ORDER = 512
    TRSM_FAST_REAL_ORDER = 384

The rows of a block of `trsm!` from the left with `Fast` and a workspace,
and the orders from which it takes the blocks. From order `TRSM_FAST_ORDER`,
`B` of at least 32 and at most a quarter of the order columns takes them;
from `TRSM_FAST_REAL_ORDER` up to that order, a Float64 `B` of 32 columns
up to the order. Each block is solved by the
selected `trsm!` and subtracted from the rows after it (or before it, for an
upper `op(A)`) by one `gemm!`, which sums the block's terms of each element
before it subtracts them: the order of the sums depends on the block size.
From the right with `op(A)` transposed or conjugated, `B` takes blocks of as
many columns, each subtracted from the columns after it (before it, for a
lower `op(A)`): a complex `B` of 32 rows up to a quarter of the order, a
real one of 32 rows up to the order, and from `TRSM_FAST_REAL_ORDER` up to
`TRSM_FAST_ORDER` a real one of half the order up to the order rows. On the
Xeon W-2145 the added shapes took 0.68 to 0.91 of the time of the solve
without blocks. On x86-64 two more kinds of left solves take the blocks:
the Float32 shapes of `TRSM_FAST_SINGLE` and, with `op(A)` transposed, the
Float64 shapes of `TRSM_FAST_THIN`.
A profile takes the same blocks with its tiles: the solves give the bits of
the reference with every tile and the products the bits of the default, so
the bits are those of `Fast()`.
"""
const TRSM_FAST_BLOCK = 64
const TRSM_FAST_ORDER = 512
const TRSM_FAST_REAL_ORDER = 384
@inline trsm_block_order(::Type{T}) where {T} =
    T <: Real ? TRSM_FAST_REAL_ORDER : TRSM_FAST_ORDER
"""
    TRSM_FAST_SINGLE = (least=449, most=896)

The orders of `A` at which a left solve of a Float32 `B` of 32 columns up
to the order takes the blocks of `TRSM_FAST_BLOCK` rows with `Fast` and a
workspace on x86-64: from `least`, the first order above the row form of
`TRSM_LEFT_ROWS`, to `most`. The solves of the blocks of 64 rows run in the
row form. On the Xeon W-2145 the solves of these orders took less time with
the blocks with one and with 8 callers, with `Fast()` and with the
`:avx512` profile, and those of orders 960 to 1024 did not
(`bench/results/2026-12-24_xeon_caller_remedies`).
"""
const TRSM_FAST_SINGLE = (least=449, most=896)
"""
    TRSM_FAST_THIN = (orders=448:1024, columns=24)

The left solves of a thin Float64 `B` that take the blocks of
`TRSM_FAST_BLOCK` rows with `Fast` and a workspace on x86-64: those with
`op(A)` transposed, an order of `A` in `orders` and `columns` to 31
columns of `B`. With `op(A) = A` these shapes keep the solve without
blocks. The workspace query, which does not take the flag, covers the
blocks and is sufficient for either flag; a call with `op(A) = A` requires
only the workspace of the solve without blocks, the query of the algorithm
that `Fast` resolves to (`default_algorithm(trsm!, A, B)` for `Fast()`, the
`trsm` of a profile). On the Xeon W-2145 the transposed solves took less time
with the blocks with one and with 8 callers, with `Fast()` and with the
`:avx512` profile; those of 16 columns, of order 1536 and with
`op(A) = A` did not in every case
(`bench/results/2026-12-24_xeon_caller_remedies`).
"""
const TRSM_FAST_THIN = (orders=448:1024, columns=24)
# Whether a left solve of the shape takes the blocks with `op(A)` transposed
# and not with `op(A) = A`.
@inline trsm_thin_blocks(::Type{T}, k::Integer, r::Integer, arch::Symbol) where {T} =
    arch === :x86_64 && T === Float64 && k in TRSM_FAST_THIN.orders &&
    TRSM_FAST_THIN.columns <= r < 32

# For the side, the order `k` of A, the `r` right-hand sides and the
# architecture of the rules that are fitted to one: whether the solve takes
# the blocks with some flag of `op(A)`. A right solve takes them with
# `op(A)` transposed only, and so do the left shapes of `trsm_thin_blocks`.
@inline function trsm_blocks(::Type{T}, left::Bool, k::Integer, r::Integer,
                             arch::Symbol=Sys.ARCH) where {T}
    is_blas_type(T) || return false
    if arch === :x86_64 && left
        T === Float32 && TRSM_FAST_SINGLE.least <= k <= TRSM_FAST_SINGLE.most &&
            32 <= r <= k && return true
        trsm_thin_blocks(T, k, r, arch) && return true
    end
    if k >= TRSM_FAST_ORDER
        return 32 <= r <= (T <: Real && !left ? k : k ÷ 4)
    elseif k >= TRSM_FAST_REAL_ORDER && T <: Real
        return left ? (T === Float64 && 32 <= r <= k) : k ÷ 2 <= r <= k
    end
    return false
end

# op(A) X = α B by blocks of TRSM_FAST_BLOCK rows of X: forward from the
# first row for a lower op(A), backward from the last for an upper one. The first block takes α in its solve and
# the first update scales the other rows by α (β = α), later updates add with
# β = 1, as the blocked solves of LAPACK do.
@noinline function trsm_blocks!(upper::Bool, fa::OpFlag, unit::Bool, α::Number,
                                A::AbstractMatrix{T}, B::AbstractMatrix{T}, ws::Workspace,
                                ts::Algorithm, g::Algorithm, m::Int) where {T}
    nb = TRSM_FAST_BLOCK
    forward = upper == !(fa isa NoTrans)
    op(r, c) = fa isa NoTrans ? view(A, r, c) : view(A, c, r)
    scale = α
    if forward
        i0 = 1
        while i0 <= m
            i1 = min(i0 + nb - 1, m)
            r = i0:i1
            trsm_checked!(Val(true), upper, fa, unit, i0 == 1 ? α : one(real(T)),
                          view(A, r, r), view(B, r, :), ws, ts)
            if i1 < m
                rest = (i1 + 1):m
                gemm_checked!(fa, NoTrans(), -one(real(T)), op(rest, r), view(B, r, :),
                              i0 == 1 ? α : one(real(T)), view(B, rest, :), ws, g)
            end
            i0 = i1 + 1
        end
    else
        i1 = m
        while i1 >= 1
            i0 = max(i1 - nb + 1, 1)
            r = i0:i1
            trsm_checked!(Val(true), upper, fa, unit, i1 == m ? α : one(real(T)),
                          view(A, r, r), view(B, r, :), ws, ts)
            if i0 > 1
                rest = 1:(i0 - 1)
                gemm_checked!(fa, NoTrans(), -one(real(T)), op(rest, r), view(B, r, :),
                              i1 == m ? α : one(real(T)), view(B, rest, :), ws, g)
            end
            i1 = i0 - 1
        end
    end
    return nothing
end

# X op(A) = α B by blocks of TRSM_FAST_BLOCK columns of X: forward from the
# first column for an upper op(A), backward from the last for a lower one,
# with α in the first block as `trsm_blocks!` takes it.
@noinline function trsm_right_blocks!(upper::Bool, fa::OpFlag, unit::Bool, α::Number,
                                      A::AbstractMatrix{T}, B::AbstractMatrix{T},
                                      ws::Workspace, ts::Algorithm, g::Algorithm,
                                      n::Int) where {T}
    nb = TRSM_FAST_BLOCK
    forward = upper == (fa isa NoTrans)
    # The rows c and columns r of op(A), with the flag of op(A).
    op(c, r) = fa isa NoTrans ? view(A, c, r) : view(A, r, c)
    blocks = forward ? (1:nb:n) : (n:-nb:1)
    for (q, e) in enumerate(blocks)
        c = forward ? (e:min(e + nb - 1, n)) : (max(e - nb + 1, 1):e)
        a = q == 1 ? α : one(real(T))
        trsm_checked!(Val(false), upper, fa, unit, a, view(A, c, c), view(B, :, c), ws, ts)
        rest = forward ? ((last(c) + 1):n) : (1:(first(c) - 1))
        isempty(rest) || gemm_checked!(NoTrans(), fa, -one(real(T)), view(B, :, c),
                                       op(c, rest), a, view(B, :, rest), ws, g)
    end
    return nothing
end

trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                    alg::Fast) where {T} = trsm_fast_workspace(T, side, m, n, alg, Sys.ARCH)
# The query of `trsm!` with `Fast` for the rules of one architecture, which
# the entry passes as it passes it to `trsm_blocks`: sufficient for every
# flag of `op(A)`. Without `blocks` it is the query of the solve without
# blocks, which the entry requires of a call that does not take them
# (`trsm_thin_blocks` with `op(A) = A`). Only the size query includes the
# optional packing of thin left solves. Its minimum is that of the profile.
function trsm_fast_workspace(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Fast, arch::Symbol, blocks::Bool=true;
                             optional::Bool=true) where {T}
    ts = fast_tiles(alg, default_trsm(T), T)
    bytes = trsm_workspace_size(T, side, m, n, ts)
    left = uppercase(side) == 'L'
    if optional && left && arch === :x86_64 && bytes == 0 && trsm_thin_pack(T, m, n)
        s = trsm_side_algorithm(ts, Val(true))
        d = fast_diagonal(s, T, true, NoTrans(), Int(m), Int(n), arch)
        d === s || return trsm_workspace_size(T, side, m, n, d.packed)
    end
    (blocks && trsm_blocks(T, left, left ? m : n, left ? n : m, arch)) || return bytes
    nb = TRSM_FAST_BLOCK
    g = fast_tiles(alg, default_gemm(T), T)
    left && return max(bytes, trsm_workspace_size(T, side, nb, n, ts),
                       gemm_workspace_size(T, m - nb, n, nb, g))
    return max(bytes, trsm_workspace_size(T, side, m, nb, ts),
               gemm_workspace_size(T, m, n - nb, nb, g))
end
# A profile can give the GEMM updates larger packed blocks than the solves.
# Both the whole policy and either side of a Sided policy need this bound.
trsm_update_bound(::Type{T}, alg::Fast) where {T} =
    is_blas_type(T) ? gemm_workspace_size(T, fast_tiles(alg, default_gemm(T), T)) : 0
trsm_workspace_size(::Type{T}, alg::Fast) where {T} =
    max(trsm_workspace_size(T, fast_tiles(alg, default_trsm(T), T)), trsm_update_bound(T, alg))

# The blocks (`TRSM_FAST_BLOCK`) add, per block before an element's own, the
# store of the sum of `gemm!`; every other solve keeps the reference order.
function rounding_depth(f::typeof(trsm!), ::Fast, ::Type{T}, k::Integer) where {T<:Number}
    d = rounding_depth(f, Reference(), T, k)
    (is_blas_type(T) && k >= trsm_block_order(T)) || return d
    return d + (T <: Complex ? 2 : 1) * cld(Int(k), TRSM_FAST_BLOCK)
end
underflow_weight(f::typeof(trsm!), ::Fast, ::Type{T}, alpha::Number,
                  k::Integer) where {T<:Number} = underflow_weight(f, Reference(), T, alpha, k)

function weighted_rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, trans::AbstractChar,
                          alpha::Number, A::AbstractMatrix, d::AbstractVector, beta::Number,
                          C::AbstractMatrix, ws::Workspace, alg::Fast)
    check_arrays(kernel, A, d, C)
    fa = rank_k_flag(kernel, herm, trans, eltype(A))
    n, k = check_weighted_rank_k_dims(kernel, fa, A, d, C)
    T = compute_type(A, d, C)
    check_workspace(kernel, ws, syrkw_workspace_size(T, n, k, alg))
    f = herm === Val(true) ? herkw! : syrkw!
    return weighted_rank_k!(kernel, herm, uplo, trans, alpha, A, d, beta, C, ws,
                            fast_tiles(alg, default_algorithm(f, A, d, C), T))
end

gemmw_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer, alg::Fast) where {T} =
    gemmw_workspace_size(T, m, n, k, fast_tiles(alg, default_gemm(T), T))
syrkw_workspace_size(::Type{T}, n::Integer, k::Integer, alg::Fast) where {T} =
    syrkw_workspace_size(T, n, k, fast_tiles(alg, default_gemm(T), T))

function gemm3!(order::AbstractChar, transV::AbstractChar, transU::AbstractChar,
                alpha::Number, V::AbstractMatrix, A::AbstractMatrix, U::AbstractMatrix,
                beta::Number, C::AbstractMatrix, ws::Workspace, alg::Fast)
    order_flag(order)
    check_arrays(:gemm3!, V, A, U, C)
    m, p, q, n = check_gemm3_dims(op_flag(transV, eltype(V)), op_flag(transU, eltype(U)), V,
                                  A, U, C)
    T = compute_type(V, A, U, C)
    check_workspace(:gemm3!, ws, gemm3_workspace_size(T, order, m, p, q, n, alg))
    return gemm3!(order, transV, transU, alpha, V, A, U, beta, C, ws,
                  fast_tiles(alg, default_algorithm(gemm3!, V, A, U, C), T))
end

gemm3_workspace_size(::Type{T}, order::AbstractChar, m::Integer, p::Integer,
                       q::Integer, n::Integer, alg::Fast) where {T} =
    gemm3_workspace_size(T, order, m, p, q, n, fast_tiles(alg, default_gemm(T), T))

# The last argument is the architecture of the rules that are fitted to one
# (`TRSM_FAST_DIAGONAL`).
function potrs_checked!(uplo::UpLo, A::AbstractMatrix, B::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Fast,
                        ::Val{Arch}=Val(Sys.ARCH)) where {Arch}
    check_arrays(:potrs!, A, B)
    n = check_square(:potrs!, A)
    size(B, 1) == n || throw_solve_dims(:potrs!, size(A), size(B))
    T = check_solve_types(:potrs!, A, B)
    # For a BLAS type the query of `Fast` is that of the resolved algorithm,
    # which the call below checks: one check per call.
    ws === nothing || T <: BlasFloat ||
        check_workspace(:potrs!, ws, potrs_workspace_size(T, n, size(B, 2), alg))
    resolved = fast_tiles(alg, default_algorithm(potrs!, A, B), T)
    ws !== nothing && T <: BlasFloat && fast_side_call(alg, resolved, T, Val(Arch)) &&
        return potrs_fast_solve!(uplo, A, B, ws, resolved, Val(Arch))
    return potrs_checked!(uplo, A, B, ws, resolved)
end

# The algorithm of the factor solves of `Fast` with a workspace: `resolved`
# with the diagonal blocks that `trsm!` with `Fast` gives a left solve of
# `r` right-hand sides with op(A) = A (`TRSM_FAST_DIAGONAL`), where the
# left algorithm of `resolved` is a `BySize`. The result has the type of
# `resolved` and gives its bits; the blocks of `TRSM_FAST_BLOCK` do not
# enter, so both solves keep the reproducible drivers.
@inline fast_factor_solve(resolved::Algorithm, ::Type, n::Int, r::Int, arch::Symbol) = resolved
@inline function fast_factor_solve(resolved::Sided{<:BySize}, ::Type{T}, n::Int, r::Int,
                                   arch::Symbol) where {T}
    d = fast_diagonal(resolved.left, T, true, NoTrans(), n, r, arch)
    return d === resolved.left ? resolved : Sided(d, resolved.right)
end

# Out of line, as `trsm_fast_side!`, where a rule can apply
# (`fast_side_call`): one dynamic call for an algorithm read from the cache
# of `Tuned`. The workspace is checked against the query of `resolved`,
# which is the query of `Fast`.
@noinline potrs_fast_solve!(uplo::UpLo, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                            ws::Workspace, resolved::Algorithm, ::Val{Arch}) where {T,Arch} =
    potrs_checked!(uplo, A, B, ws,
                   fast_factor_solve(resolved, T, size(B, 1), size(B, 2), Arch), resolved)

function getrs_checked!(trans::AbstractChar, A::AbstractMatrix, ipiv::AbstractVector,
                        B::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Fast,
                        ::Val{Arch}=Val(Sys.ARCH)) where {Arch}
    check_arrays(:getrs!, A, ipiv, B)
    n = check_square(:getrs!, A)
    size(B, 1) == n || throw_solve_dims(:getrs!, size(A), size(B))
    T = check_solve_types(:getrs!, A, B)
    # As for `potrs!`.
    ws === nothing || T <: BlasFloat ||
        check_workspace(:getrs!, ws, getrs_workspace_size(T, n, size(B, 2), alg))
    resolved = fast_tiles(alg, default_algorithm(getrs!, A, ipiv, B), T)
    ws !== nothing && T <: BlasFloat && fast_side_call(alg, resolved, T, Val(Arch)) &&
        return getrs_fast_solve!(trans, A, ipiv, B, ws, resolved, Val(Arch))
    return getrs_checked!(trans, A, ipiv, B, ws, resolved)
end

# As `potrs_fast_solve!`.
@noinline getrs_fast_solve!(trans::AbstractChar, A::AbstractMatrix{T}, ipiv::AbstractVector,
                            B::AbstractMatrix{T}, ws::Workspace, resolved::Algorithm,
                            ::Val{Arch}) where {T,Arch} =
    getrs_checked!(trans, A, ipiv, B, ws,
                   fast_factor_solve(resolved, T, size(B, 1), size(B, 2), Arch), resolved)

potrs_workspace_size(::Type{T}, n::Integer, m::Integer, alg::Fast) where {T} =
    potrs_workspace_size(T, n, m, fast_tiles(alg, default_trsm(T), T))
getrs_workspace_size(::Type{T}, n::Integer, m::Integer, alg::Fast) where {T} =
    getrs_workspace_size(T, n, m, fast_tiles(alg, default_trsm(T), T))

potrf_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Fast) =
    potrf_checked!(uplo, A, ws, fast_tiles(alg, default_algorithm(potrf!, A), eltype(A)))
getrf_checked!(A::AbstractMatrix, ipiv::AbstractVector, ws::Union{Workspace,Nothing},
               alg::Fast) =
    getrf_checked!(A, ipiv, ws, fast_tiles(alg, default_algorithm(getrf!, A, ipiv), eltype(A)))
potrf_workspace_size(::Type{T}, n::Integer, alg::Fast) where {T} =
    potrf_workspace_size(T, n, fast_tiles(alg, default_potrf(T), T))
getrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast) where {T} =
    getrf_workspace_size(T, m, n, fast_tiles(alg, default_getrf(T), T))
# The default `Blocked` with profile roles is built behind the barrier.
potrf_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing},
               alg::Fast{Tuned}) =
    with_tuned(a -> potrf_checked!(uplo, A, ws, a), alg, eltype(A))
getrf_checked!(A::AbstractMatrix, ipiv::AbstractVector, ws::Union{Workspace,Nothing},
               alg::Fast{Tuned}) =
    with_tuned(a -> getrf_checked!(A, ipiv, ws, a), alg, eltype(A))
potrf_workspace_size(::Type{T}, n::Integer, alg::Fast{Tuned}) where {T} =
    with_tuned(a -> potrf_workspace_size(T, n, a), alg, T)
getrf_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast{Tuned}) where {T} =
    with_tuned(a -> getrf_workspace_size(T, m, n, a), alg, T)
rounding_depth(::typeof(potrf!), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(potrf!, default_potrf(T), T, n)
underflow_weight(::typeof(potrf!), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(potrf!, default_potrf(T), T, n)
rounding_depth(::typeof(getrf!), ::Fast, ::Type{T}, m::Integer, n::Integer) where {T<:Number} =
    rounding_depth(getrf!, default_getrf(T), T, m, n)
underflow_weight(::typeof(getrf!), ::Fast, ::Type{T}, m::Integer, n::Integer) where {T<:Number} =
    underflow_weight(getrf!, default_getrf(T), T, m, n)

# The inverses with a profile take its `BySize` also as the panel, which
# serves the products of `trmm!` with the profile's tile and the bits of the
# default `Vectorized`.
# Without a profile it is the default itself, which is not built again.
fast_inversion(::Fast{Nothing}, d::Algorithm, ::Type) = d
function fast_inversion(alg::Fast, d::Algorithm, ::Type{T}) where {T}
    blk = fast_tiles(alg, d, T)
    blk isa Blocked || return blk
    return Blocked(blk.nb, blk.update, blk.solve, fast_triangular(alg, blk.panel, T);
                   crossover=blk.crossover)
end

"""
    TRTRI_FAST_UNBLOCKED_ORDER

The largest order, by element type, at which [`Fast`](@ref) inverts a
triangular matrix of a BLAS type unblocked, with the inversion kernel of the
diagonal blocks of the blocked default: in `trtri!`, and in the inversion
step of `potri!`, whose product keeps the algorithm of `Fast`. Up to this
order the matrix stays in the caches, where the unblocked kernel avoids the
overhead of the block products. On the Xeon W-2145 it took 0.74-1.0 of the
time of the blocked default in `trtri!` of a real type at orders 192-384,
0.84-1.0 for ComplexF64 at orders 96-224 and 0.95-1.01 for ComplexF32 at
orders 96-160; from order 256 (ComplexF64) and 192 (ComplexF32) it took
more time. It changes the association of the products beside the diagonal
blocks, and so the bits, not the rounding of each step.
"""
const TRTRI_FAST_UNBLOCKED_ORDER = (Float32=384, Float64=384, ComplexF32=160, ComplexF64=224)

# Whether `Fast` inverts the triangle of order `n` unblocked, for the
# `Blocked` algorithm `blk` that it selects otherwise. The callers branch on
# it, so that each call has one algorithm type.
fast_unblocked_inverse(blk::Algorithm, ::Type{T}, n::Integer) where {T} =
    blk isa Blocked && is_blas_type(T) && n <= type_entry(TRTRI_FAST_UNBLOCKED_ORDER, T)
function trtri_checked!(uplo::UpLo, unit::Bool, A::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Fast)
    T = eltype(A)
    blk = fast_inversion(alg, default_algorithm(trtri!, A), T)
    fast_unblocked_inverse(blk, T, size(A, 1)) &&
        return trtri_checked!(uplo, unit, A, ws, inversion_panel(blk.panel, T))
    return trtri_checked!(uplo, unit, A, ws, blk)
end
# The lower product of a real type with a workspace runs its block rows on
# copies at every block size (`TransposedLauum`).
function potri_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing},
                        alg::Fast)
    T = eltype(A)
    blk = fast_inversion(alg, default_algorithm(potri!, A), T)
    unblocked = fast_unblocked_inverse(blk, T, size(A, 1))
    if uplo isa Lower && T <: Union{Float32,Float64} && blk isa Blocked && ws !== nothing
        inner = TransposedLauum(blk)
        unblocked && return potri_checked!(uplo, A, ws, UnblockedInverse(inner))
        return potri_checked!(uplo, A, ws, inner)
    end
    unblocked && return potri_checked!(uplo, A, ws, UnblockedInverse(blk))
    return potri_checked!(uplo, A, ws, blk)
end
function trtri_workspace_size(::Type{T}, n::Integer, alg::Fast) where {T}
    n >= 0 || throw_named_workspace_dims(:trtri_workspace_size, :n => n)
    blk = fast_inversion(alg, default_trtri(T), T)
    fast_unblocked_inverse(blk, T, n) && return 0
    return trtri_workspace_size(T, n, blk)
end
# The lower product of a real type with a workspace has the largest
# requirement; the unblocked inverse keeps that of the product.
function potri_workspace_size(::Type{T}, n::Integer, alg::Fast) where {T}
    blk = fast_inversion(alg, default_trtri(T), T)
    T <: Union{Float32,Float64} && blk isa Blocked &&
        return potri_workspace_size(T, n, TransposedLauum(blk))
    return potri_workspace_size(T, n, blk)
end
trtri_checked!(uplo::UpLo, unit::Bool, A::AbstractMatrix, ws::Union{Workspace,Nothing},
               alg::Fast{Tuned}) =
    with_tuned(a -> trtri_checked!(uplo, unit, A, ws, a), alg, eltype(A))
potri_checked!(uplo::UpLo, A::AbstractMatrix, ws::Union{Workspace,Nothing},
               alg::Fast{Tuned}) =
    with_tuned(a -> potri_checked!(uplo, A, ws, a), alg, eltype(A))
trtri_workspace_size(::Type{T}, n::Integer, alg::Fast{Tuned}) where {T} =
    with_tuned(a -> trtri_workspace_size(T, n, a), alg, T)
potri_workspace_size(::Type{T}, n::Integer, alg::Fast{Tuned}) where {T} =
    with_tuned(a -> potri_workspace_size(T, n, a), alg, T)
# The inverse of `Fast` has the bounds of the algorithm that it selects for
# the order; the product of `potri!` keeps those of the default.
function rounding_depth(::typeof(trtri!), ::Fast, ::Type{T}, n::Integer) where {T<:Number}
    d = default_trtri(T)
    fast_unblocked_inverse(d, T, n) && return rounding_depth(trtri!, d.panel, T, n)
    return rounding_depth(trtri!, d, T, n)
end
function underflow_weight(::typeof(trtri!), ::Fast, ::Type{T}, n::Integer) where {T<:Number}
    d = default_trtri(T)
    fast_unblocked_inverse(d, T, n) && return underflow_weight(trtri!, d.panel, T, n)
    return underflow_weight(trtri!, d, T, n)
end
rounding_depth(::typeof(potri!), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(potri!, default_trtri(T), T, n)
underflow_weight(::typeof(potri!), ::Fast, ::Type{T}, n::Integer) where {T<:Number} =
    underflow_weight(potri!, default_trtri(T), T, n)

# Resolve the selected side before querying its dimension-independent bound.
side_algorithm(::Fast) = true
trsm_side_bound(::Type{T}, side::Char, alg::Fast) where {T} =
    max(trsm_side_bound(T, side, fast_tiles(alg, default_trsm(T), T)), trsm_update_bound(T, alg))
