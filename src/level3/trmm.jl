"""
    InnerBLAS.trmm!(side, uplo, transA, diag, α, A, B[, ws][, alg]) -> B

Overwrite `B` with `α*op(A)*B` for `side == 'L'` or `α*B*op(A)` for
`side == 'R'`, the triangular matrix product of the BLAS `trmm`, where
`op(A)` is `A`, its transpose or its conjugate transpose for `transA` in
`'N'`, `'T'` and `'C'`, `A` is triangular of the order of the rows (`'L'`)
or the columns (`'R'`) of `B` with its stored triangle given by `uplo`,
`'U'` or `'L'`, and `diag == 'U'` gives it an implicit unit diagonal, which
is not read. The other triangle is not read. `A` must not alias `B`.

The kernel computes in `T`, the promotion of the element types of `A` and
`B`, with `α` converted as in [`gemv!`](@ref). Each column of `B` for
`side == 'L'` takes the product of [`trmv!`](@ref)`(uplo, transA, diag, A,
column, alg)`: the bits of the reference order for `transA == 'N'`, the
inner products from the diagonal outward, and for the transposed flags
those of the algorithm's inner products in lanes, as `trmv!` states them,
for a real type; a complex type takes the reference order for every flag,
by the register tiles of the default `gemm!`, which read `op(A)`
transposed from `A`.
For `side == 'R'`, each element `B[i, j]` is the inner product of row `i`
of `B` with column `j` of `op(A)` from the diagonal outward, the element of
`op(A)` first, accumulated from zero with `fma_dot` in the order of the
reference `trmv!` on the row with the transposed flag, for every
algorithm: the vectorized algorithms take the elements of `B` in an order
that keeps the inputs of each element unread, so the product runs in place.
For `'C'` the element of `op(A)` is conjugated after
its conversion, in every algorithm. Each sum is then scaled by `α` with
`scale` in `T` and stored once into `B`, so that `α` is not converted again
and an output narrower than `T` takes one rounding. An explicit
[`Reference`](@ref) gives the reference order for every side and flag.

With a workspace `ws` of [`trmm_workspace_size`](@ref) bytes, the
vectorized algorithm multiplies large products with packed blocks of `A`
and `B` (the blocks and the register tile of the default `gemm!`) where
packing keeps its bits: on the left with `op(A) = A`, or every flag for a
complex type, and on the right. The
explicit algorithm [`Packed`](@ref)`{W,R,NR,KU}(mc, kc, nc)` runs the
packed driver for every side and flag with the bits of `Reference`, for
every block size and tile, and requires the workspace; arrays without
unit-stride columns take the reference loops. A [`BySize`](@ref) algorithm
of `gemm!` gives the bits of the default `Vectorized`: its inner products
and orders, with the register tile of its unpacked algorithm on the left
with `op(A) = A` and its packed algorithm for the products that pack with a
workspace, and [`Tuned`](@ref)`()` stands for the `BySize` of
[`tuned_profile`](@ref), whose tile and blocks change the speed only.

[`Widened{F}`](@ref Widened)`(Reference())` computes the reference order
in `promote_type(F, T)` and stores each element once.
`Widened{F}(Vectorized{W,U}())`, for arrays of one element type among the
BLAS types, `Float16` and `ComplexF16` and a BLAS compute type
`promote_type(F, T)`, requires a workspace `ws` of
[`trmm_workspace_size`](@ref) bytes: it copies the triangle of `A` and all
of `B` into it in the compute type, runs `Vectorized{W,U}` on the copies,
whose columns have unit stride, and stores each element of the copy of `B`
into `B` once, so that `W` counts lanes of the compute type. Its bits are
those of `Vectorized{W,U}` on unit-stride arrays of the converted values,
rounded to the element type of `B`. A workspace given with another
algorithm is not used. A workspace must not alias `A` or `B` and must be
exclusive to the call.

The explicit [`Fast`](@ref) policy can select packing for
large real transposed left products, and the register tiles with the bits of
the reference for smaller ones, changing their accumulation order, and
skip packing for smaller complex transposed left products. Its thresholds are
stated inputs and its bounds cover both workspace and no-workspace paths.

With `α == 0` after conversion, `B` is overwritten with zeros without
reading `A` or `B`. An empty `B` returns `B`. Raises a `DimensionMismatch`
if `A` is not square of the order of the rows or columns of `B`, and an
`ArgumentError` for an invalid flag, for arrays with offset axes or with
element types that are not concrete, for a complex `α` with a nonzero
imaginary part when `T` is real, for a `B` that cannot hold values of `T`,
for an algorithm that `trmv!` does not accept other than the widened
vectorized one, `Packed`, `BySize`, `Tuned` and `Fast`, and for a missing or short
workspace of the first two, or a short one of the others, before `B` is
written. `alg` defaults to
[`default_algorithm(trmm!, A, B)`](@ref default_algorithm), that of
`trmv!`.
"""
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               alg::Algorithm=default_algorithm(trmm!, A, B))
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, nothing, alg)
end
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace, alg::Algorithm=default_algorithm(trmm!, A, B))
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, ws, alg)
end

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trmm!, A, B)
    m, n = check_trmm_dims(left, A, B)
    check_triangular_algorithm(:trmm!, alg, A, B)
    T = compute_type(alg, A, B)
    check_result_type(:trmm!, T, B, :B)
    αT = convert_scalar(:trmm!, :α, T, α)
    alg isa Union{WidenedTriangular,Packed} && ws === nothing &&
        throw_triangular_workspace(:trmm!, :trmm_workspace_size, alg)
    ws === nothing ||
        check_workspace(:trmm!, ws, trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    (m == 0 || n == 0) && return B
    if exact_zero(αT)
        scale_columns!(alg, B, αT, m, n)
        return B
    end
    if alg isa WidenedTriangular
        trmm_widened!(alg, left, upper, fa, unit, αT, A, B, m, n, ws)
    elseif alg isa Packed
        if layout(A, B) isa UnitStride
            trmm_packed!(alg, default_triangular(T), left, upper, fa, unit, αT, A, B, m, n,
                         ws)
        elseif left
            trmm_left!(Reference(), upper, fa, unit, αT, A, B, m, n)
        else
            trmm_right!(Reference(), upper, fa, unit, αT, A, B, m, n)
        end
    elseif ws !== nothing && alg isa Union{Vectorized,BySize} && layout(A, B) isa UnitStride &&
           trmm_packs(eltype(B), left, fa, m, n)
        trmm_packed!(trmm_gemm(alg, eltype(B)).packed, trmm_lanes(alg, eltype(B)), left, upper,
                     fa, unit, αT, A, B, m, n, ws)
    elseif left
        trmm_left!(alg, upper, fa, unit, αT, A, B, m, n)
    else
        trmm_right!(alg, upper, fa, unit, αT, A, B, m, n)
    end
    return B
end

"""
    trmm_workspace_size(T, side, m, n[, alg]) -> Int

The number of bytes of workspace that `trmm!` with the algorithm `alg`
needs for `B` of size `m × n` and element type `T`, with `A` of order `m`
for `side = 'L'` and `n` for `side = 'R'`: for
[`Widened{F}`](@ref Widened)`(Vectorized{W,U}())`, the copies of `A` and of
`B` in the compute type `promote_type(F, T)`, each at a 64-byte boundary;
for [`Packed`](@ref), its packed blocks of `op(A)` and `B` and for
`side = 'L'` a copy of a diagonal block of 64 columns; for `Vectorized`,
those of the default `gemm!` for the products that it packs, and 0 for the
others. For [`Fast`](@ref), the query covers every path that its thresholds
can select at these dimensions, including paths for other transpose flags
or layouts. Other algorithms need no workspace. `alg` defaults to the
default algorithm for arrays of element type `T`. Negative dimensions, an
invalid side, or a byte count that does not fit `Int` raise an
`ArgumentError`, and an algorithm that `trmm!` rejects for arrays of
element type `T` raises the `ArgumentError` of `trmm!`.
"""
function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm=default_triangular(T)) where {T}
    k = side_flag(side) ? m : n
    (m >= 0 && n >= 0) || throw_trmm_workspace_dims(side, m, n)
    check_triangular_algorithm(:trmm!, alg, NoElements{T}())
    left = side_flag(side)
    if alg isa Packed || (alg isa Union{Vectorized,BySize} && trmm_packs_some(T, left, m, n))
        total = trmm_packed_bytes(T, alg isa Packed ? alg : trmm_gemm(alg, T).packed, left, m, n)
        total <= typemax(Int) || throw_trmm_workspace_dims(side, m, n)
        return Int(total)
    end
    alg isa WidenedTriangular || return 0
    S = widened(alg, T)
    total = 63 + cld(bytes_product(k, k, sizeof(S)), 64) * 64 + bytes_product(m, n, sizeof(S))
    total <= typemax(Int) || throw_trmm_workspace_dims(side, m, n)
    return Int(total)
end

@noinline throw_trmm_workspace_dims(side, m, n) =
    throw(ArgumentError("trmm_workspace_size: dimensions must be nonnegative and the byte " *
                        "count must fit Int; got side=$side, m=$m, n=$n"))

# The size of B, with A square of the order of its rows (left) or columns.
function check_trmm_dims(left::Bool, A::AbstractMatrix, B::AbstractMatrix)
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trmm_dims(left, size(A), size(B))
    return m, n
end
@noinline throw_trmm_dims(left::Bool, sa, sb) =
    throw(DimensionMismatch("trmm!: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); A must be square with the " *
                            (left ? "rows" : "columns") * " of B"))

# Side 'L' with a vectorized algorithm. For op(A) = A and arrays of unit
# stride, the blocks and register tiles of the packed driver read A and B in
# place (`trmm_left_tiles!`), with the tile of the unpacked default `gemm!`:
# each element receives the terms of the reference order, as the column form
# of trmv! gives them; for a complex type with op(A) transposed the same
# tiles read op(A) from A (`TransposedA`), with the bits of the reference,
# and other layouts run the reference loops. Otherwise the vectorized trmv!
# on each column of B,
# for a real type with op(A) transposed by groups of `trmm_columns(T)` columns
# (`trmm_column_groups!`), which give each element the operations of trmv!
# on its column; then the scaling by α with the kernel of scal!. The arrays
# have the compute type, so the stores before the scaling are exact. The
# reference kernels of both sides are in src/reference/trmm.jl.
@noinline function trmm_left!(alg::Vectorized{W,U}, upper::Bool, fa::OpFlag, unit::Bool,
                              α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                              n::Int,
                              u::Unpacked=default_gemm(eltype(B)).unpacked) where {W,U}
    lower = op_lower(upper, fa)
    j = 1
    if layout(A, B) isa UnitStride && fa isa NoTrans
        GC.@preserve A B trmm_left_tiles!(register_tile(u), lower, unit, ColumnAddress(A),
                                          ColumnAddress(B), 1, m, n, trmm_tile_steps(A))
        exact_one(α) || scale_columns!(alg, B, α, m, n)
        return nothing
    elseif trmm_transposed_tiles(eltype(B))
        if layout(A, B) isa UnitStride
            trmm_transposed_tiles!(default_gemm(eltype(B)).unpacked, alg, lower, unit, fa, α,
                                   A, B, m, n)
        else
            # Other layouts: the reference loops, with the bits of the tiles.
            trmm_left!(Reference(), upper, fa, unit, α, A, B, m, n)
        end
        return nothing
    elseif layout(A, B) isa UnitStride && eltype(B) <: Real
        j = trmm_column_groups!(Val(W), trmm_columns(eltype(B)), lower, unit, fa, A, B, m, n)
        if !exact_one(α)
            for q in 1:(j - 1)
                x = view(B, :, q)
                scal_kernel!(alg, layout(x), α, x, m)
            end
        end
    end
    @inbounds for q in j:n
        x = view(B, :, q)
        trmv_kernel!(alg, layout(A, x), lower, unit, fa, A, x, m)
        exact_one(α) || scal_kernel!(alg, layout(x), α, x, m)
    end
    return nothing
end

# Side 'L' with op(A) transposed and arrays of unit stride by the tiles of
# the unpacked `u` reading op(A) from A (`TransposedA`), with the bits of the
# reference, then the scaling by α with the kernel of scal! of `alg`.
function trmm_transposed_tiles!(u::Unpacked, alg::Vectorized, lower::Bool, unit::Bool,
                                fa::OpFlag, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                                m::Int, n::Int)
    GC.@preserve A B trmm_left_tiles!(register_tile(u), lower, unit,
                                      TransposedA(ColumnAddress(A), fa), ColumnAddress(B), 1,
                                      m, n, trmm_tile_steps(A))
    exact_one(α) || scale_columns!(alg, B, α, m, n)
    return nothing
end

# `BySize`: the products of the default `Vectorized`, with the tile of its
# unpacked algorithm for op(A) = A and its packed algorithm for the products
# that pack. The complex products with op(A) transposed keep the tile of the
# default `gemm!`: on a Xeon W-2145 the tile of the AVX-512 profile took 0.81
# to 0.91 times as long from order 512 and up to 1.39 times at order 128.
trmm_left!(alg::BySize, upper::Bool, fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
           B::AbstractMatrix, m::Int, n::Int) =
    trmm_left!(trmm_lanes(alg, eltype(B)), upper, fa, unit, α, A, B, m, n, alg.unpacked)
trmm_right!(alg::BySize, upper::Bool, fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
            B::AbstractMatrix, m::Int, n::Int) =
    trmm_right!(trmm_lanes(alg, eltype(B)), upper, fa, unit, α, A, B, m, n)
# The lanes of the inner products and the algorithm of `gemm!` whose tile and
# packed blocks a vectorized product takes.
trmm_lanes(alg::Vectorized, ::Type) = alg
trmm_lanes(::BySize, ::Type{T}) where {T} = default_triangular(T)
trmm_gemm(::Vectorized, ::Type{T}) where {T} = default_gemm(T)
trmm_gemm(alg::BySize, ::Type) = alg

# Whether op(A) transposed on the left takes the tiles of the packed driver
# in place (`TransposedA`), with the bits of the reference: for a complex
# type. On a Xeon W-2145 they took 0.5 times the time of the inner products
# of trmv! at orders 32 to 1024 for ComplexF64, where for Float64 and Float32
# they took 0.4 to 0.6 times at orders up to 128 and up to 1.7 times from
# order 512, whose transposes of op(A) in registers cost as much as the
# products.
trmm_transposed_tiles(::Type{T}) where {T} = T <: Complex

"""
    trmm_columns(T) -> Val(4)

The columns of `B` that the vectorized `trmm!` multiplies at once by the
inner products of `trmv!` on the left with `op(A)` transposed, for a real
type, and by the blocks of rows of the right side, 4: their number changes
the speed and not the bits.
"""
trmm_columns(::Type{T}) where {T} = Val(4)

# The groups of NR columns of B by the inner products of trmv! with op(A)
# transposed, in blocks of elements of the columns, each for all the groups,
# so that the columns of A of a block stay in cache across the groups; returns
# the first column after them.
function trmm_column_groups!(::Val{W}, ::Val{NR}, lower::Bool, unit::Bool, fa::OpFlag,
                             A::AbstractMatrix, B::AbstractMatrix{S}, m::Int,
                             n::Int) where {W,NR,S}
    groups = (n ÷ NR) * NR
    rows = trmm_dot_rows(S, m)
    GC.@preserve A B for s0 in 1:rows:m
        s1 = min(s0 + rows - 1, m)
        for j in 1:NR:groups
            trmm_dots!(Val(W), Val(2), S, lower, unit, fa, ColumnAddress(A),
                       column_addresses(Val(NR), B, j), m, s0, s1)
        end
    end
    return groups + 1
end

# The elements of a block of the inner products: columns of A of at most
# `TRMM_DOT_BYTES` together, at least 8.
trmm_dot_rows(::Type{S}, m::Int) where {S} = max(8, TRMM_DOT_BYTES ÷ (max(m, 1) * sizeof(S)))
const TRMM_DOT_BYTES = 512 * 1024

# The inner products of trmv! with op(A) transposed on the columns `xs` of
# B at once, for a real type: groups of C elements, as `trmv_dots!`, one per
# group, whose number does not change the bits; the vectors that all parts
# of a group hold load each vector of A once for all the columns, and the
# rest of each part, its lane sums and its elements left are those of
# `dot_finish` for each column, so every element receives the operations of
# trmv! on its column. At order 1024 a Float64 product took 30 ms against
# 168 ms; a complex one took longer than one column at a time.
@inline function trmm_dots!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                            fa::OpFlag, a::ColumnAddress, xs::Tuple, n::Int, s0::Int,
                            s1::Int) where {W,C,S}
    s = s0
    while s + C - 1 <= s1
        trmm_dot_group!(Val(W), Val(C), S, lower, unit, fa, a, xs, n, s)
        s += C
    end
    while s <= s1
        trmm_dot_group!(Val(W), Val(1), S, lower, unit, fa, a, xs, n, s)
        s += 1
    end
    return nothing
end
@inline function trmm_dot_group!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                                 fa::OpFlag, a::ColumnAddress,
                                 xs::Tuple{Contiguous,Vararg{Contiguous}}, n::Int,
                                 s::Int) where {W,C,S}
    cols = ntuple(@inline(q -> lower ? n - s - q + 2 : s + q - 1), Val(C))
    firsts = map(c -> lower ? 1 : c + 1, cols)
    lengths = map(c -> lower ? c - 1 : n - c, cols)
    sums = trmm_dot_sums(Val(W), fa, a, xs, cols, firsts, lengths, S)
    for r in 1:length(xs)
        trmv_dot_store!(fa, unit, a, xs[r], cols, sums[r])
    end
    return nothing
end
@inline function trmm_dot_sums(::Val{W}, fa::OpFlag, a::ColumnAddress,
                               xs::Tuple{Contiguous,Vararg{Contiguous}}, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{T}) where {W,T<:Real}
    V = Vec{W,T}
    vectors = map(m -> m ÷ W, lengths)
    accs = map(_ -> map(_ -> zero(V), cols), xs)
    k = 0
    kmax = minimum(vectors)
    # Parts that start at one row, those of a lower op(A), share the vectors
    # of each column of B.
    if all(==(first(firsts)), firsts)
        @inbounds while k < kmax
            accs = trmm_dot_step(Val(W), Val(true), a, xs, cols, firsts, k, accs)
            k += 1
        end
    else
        @inbounds while k < kmax
            accs = trmm_dot_step(Val(W), Val(false), a, xs, cols, firsts, k, accs)
            k += 1
        end
    end
    return trmm_dot_finish(Val(W), a, xs, cols, firsts, lengths, vectors, k, accs)
end
# Step k of the accumulators of the columns `cols` of A and the columns `xs`
# of B, as straight-line code: each vector of A loaded once for all the
# columns of B, and with `shared` each vector of B once for all the columns
# of A.
@generated function trmm_dot_step(::Val{W}, ::Val{shared}, a::ColumnAddress{T},
                                  xs::NTuple{R,Any}, cols::NTuple{C,Int},
                                  firsts::NTuple{C,Int}, k::Int,
                                  accs::NTuple{R,NTuple{C,Vec{W,T}}}) where {W,shared,T<:Real,
                                                                           R,C}
    body = Expr[]
    av = [Symbol(:a, c) for c in 1:C]
    for c in 1:C
        push!(body, :($(av[c]) = aget(UnitStride(), Vec{W,T}, a, firsts[$c] + k * W,
                                      cols[$c])))
    end
    rows = Expr[]
    for r in 1:R
        if shared
            xv = Symbol(:x, r)
            push!(body, :($xv = vget(UnitStride(), Vec{W,T}, xs[$r], firsts[1] + k * W)))
            push!(rows, :(($([:(fma($(av[c]), $xv, accs[$r][$c])) for c in 1:C]...),)))
        else
            push!(rows, :(($([:(fma($(av[c]),
                                    vget(UnitStride(), Vec{W,T}, xs[$r], firsts[$c] + k * W),
                                    accs[$r][$c])) for c in 1:C]...),)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(rows...),)
    end
end
# The rest of each element as `dot_finish`: the vectors from k on and the
# lane sums of each, and the elements after the last full vector, of all the
# elements in the lanes of one chain (`trmm_dot_tails`). One `hsums` over
# all the elements took up to 1.07 times as long.
@inline function trmm_dot_finish(::Val{W}, a::ColumnAddress, xs::Tuple, cols::Tuple,
                                 firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                                 accs::Tuple) where {W}
    if tail_lanes(Val(length(xs) * length(cols))) > W
        return map((x, acc) -> dot_finish(Val(W), UnitStride(), a, x, cols, firsts, lengths,
                                          vectors, k, acc), xs, accs)
    end
    sums = map((x, acc) -> dot_lane_sums(Val(W), UnitStride(), a, x, cols, firsts, vectors,
                                         k, acc), xs, accs)
    tails = trmm_dot_tails(Val(W), a, xs, cols, firsts, lengths, vectors)
    return map((s, t) -> map(+, s, t), sums, tails)
end
# The sums from zero of the elements after the last full vector of each part
# of each column of B, in increasing order, as the scalar loop of
# `dot_finish`: the parts of the E elements loaded by masked vectors, those
# of A padded with -0.0, and transposed in registers, so that step s of
# every element is one lane of one `fma`. A padded step adds the product
# -0.0, which leaves every sum unchanged, -0.0 included. At order 128 the
# scalar loops, whose lengths change from element to element, took half the
# time of the product.
@inline function trmm_dot_tails(::Val{W}, a::ColumnAddress{T}, xs::NTuple{R,Contiguous},
                                cols::NTuple{C,Int}, firsts::NTuple{C,Int},
                                lengths::NTuple{C,Int},
                                vectors::NTuple{C,Int}) where {W,T,R,C}
    E = tail_lanes(Val(R * C))
    V = Vec{W,T}
    lanes = Vec{W,Int}(ntuple(identity, Val(W)))
    parts = ntuple(Val(E)) do e
        @inline
        e > R * C && return (V(-zero(T)), zero(V))
        r, q = (e - 1) ÷ C + 1, (e - 1) % C + 1
        i = firsts[q] + vectors[q] * W
        mask = lanes <= lengths[q] - vectors[q] * W
        av = vload(V, pointer(a, i, cols[q]), mask)
        return (vifelse(mask, av, V(-zero(T))), vload(V, pointer(xs[r], i), mask))
    end
    t = tail_chain(Val(W), transpose_square(Val(E), map(first, parts)),
                   transpose_square(Val(E), map(last, parts)))
    return ntuple(@inline(r -> ntuple(@inline(q -> t[(r - 1) * C + q]), Val(C))), Val(R))
end
@inline tail_lanes(::Val{E}) where {E} = nextpow(2, E)
# The W - 1 steps of the transposed parts: step s = j + E b in lanes
# E b, ..., E b + E - 1 of vector j + 1.
@generated function tail_chain(::Val{W}, as::Tuple{Vec{W,T},Vararg{Vec{W,T}}},
                               xs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T}
    E = fieldcount(as)
    body = Expr[:(t = zero(Vec{$E,$T}))]
    for s in 0:(W - 2)
        j, b = s % E, s ÷ E
        lanes = Tuple((b * E):(b * E + E - 1))
        push!(body, :(t = fma(shufflevector(as[$(j + 1)], Val($lanes)),
                              shufflevector(xs[$(j + 1)], Val($lanes)), t)))
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end
@inline function trmm_dot_sums(::Val{W}, fa::OpFlag, a::ColumnAddress,
                               xs::Tuple{Contiguous,Vararg{Contiguous}}, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{Complex{F}}) where {W,F}
    V = Vec{W,F}
    conj_a = Val(fa isa ConjTrans)
    vectors = map(m -> m ÷ W, lengths)
    parts = map(_ -> (map(_ -> zero(V), cols), map(_ -> zero(V), cols)), xs)
    k = 0
    @inbounds while k < minimum(vectors)
        parts = trmm_dot_step(Val(W), conj_a, a, xs, cols, firsts, k, parts)
        k += 1
    end
    return trmm_dot_finish(Val(W), fa, a, xs, cols, firsts, lengths, vectors, k, parts)
end
# A function of its own: a closure over the loop's k would box it.
@inline trmm_dot_finish(::Val{W}, fa::OpFlag, a::ColumnAddress, xs::Tuple, cols::Tuple,
                        firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                        parts::Tuple) where {W} =
    map((x, p) -> dot_finish(Val(W), UnitStride(), fa, a, x, cols, firsts, lengths, vectors,
                             k, p[1], p[2]), xs, parts)
@inline function trmm_dot_step(::Val{W}, conj_a::Val, a::ColumnAddress{Complex{F}},
                               xs::Tuple, cols::Tuple, firsts::Tuple, k::Int,
                               parts::Tuple) where {W,F}
    V = Vec{W,F}
    as = map((c, f) -> asget(UnitStride(), V, a, f + k * W, c), cols, firsts)
    return map((x, p) -> trmm_dot_parts(conj_a, V, x, as, firsts, k, p[1], p[2]), xs, parts)
end
@inline function trmm_dot_parts(conj_a::Val, ::Type{Vec{W,F}}, x::Contiguous, as::Tuple,
                                firsts::Tuple, k::Int, res::Tuple, ims::Tuple) where {W,F}
    new = map((ap, f, sr, si) -> trmm_dot_part(conj_a, Vec{W,F}, x, ap[1], ap[2],
                                               f + k * W, sr, si), as, firsts, res, ims)
    return (map(first, new), map(last, new))
end
@inline function trmm_dot_part(conj_a::Val, ::Type{V}, x::Contiguous, ar::V, ai::V, i::Int,
                               sr::V, si::V) where {V<:Vec}
    xr, xi = sget(UnitStride(), V, x, i)
    return split_fma(conj_a, sr, si, ar, ai, xr, xi)
end
# The addresses of the NR columns of B from column j; a function of its own,
# since a closure over the loop's j would box it.
@inline column_addresses(::Val{NR}, B::AbstractMatrix, j::Int) where {NR} =
    ntuple(@inline(r -> Contiguous(view(B, :, j + r - 1))), Val(NR))

# Rows first, ..., last of each column of `xs` plus the columns cols of A
# times its values `vals`, as `columns_update!` for one column: each vector
# of A loads once for all the columns of `xs`.
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Real},
                                 vals::Tuple{Tuple{S,Vararg{S}},Vararg{Tuple{S,Vararg{S}}}},
                                 cols::NTuple{C,Int}, xs::Tuple{Contiguous,Vararg{Contiguous}},
                                 first::Int, last::Int) where {W,C,S<:Real}
    NR = length(xs)
    V = Vec{W,S}
    lay = UnitStride()
    bs = map(v -> map(V, v), vals)
    i = first
    @inbounds while i + W - 1 <= last
        accs = columns_step(lay, a, i, cols, bs, column_vectors(V, xs, i))
        for r in 1:NR
            yput!(lay, xs[r], i, accs[r])
        end
        i += W
    end
    @inbounds while i <= last
        for r in 1:NR
            t = widen_to(S, xs[r][i])
            for q in 1:C
                t = fma_dot(t, widen_to(S, a[i, cols[q]]), vals[r][q])
            end
            xs[r][i] = t
        end
        i += 1
    end
    return nothing
end
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Complex},
                                 vals::Tuple{Tuple{Complex{F},Vararg{Complex{F}}},
                                             Vararg{Tuple{Complex{F},Vararg{Complex{F}}}}},
                                 cols::NTuple{C,Int}, xs::Tuple{Contiguous,Vararg{Contiguous}},
                                 first::Int, last::Int) where {W,C,F}
    NR = length(xs)
    V = Vec{W,F}
    lay = UnitStride()
    brs = map(v -> map(z -> V(real(z)), v), vals)
    bis = map(v -> map(z -> V(imag(z)), v), vals)
    i = first
    @inbounds while i + W - 1 <= last
        parts = columns_step(lay, a, i, cols, brs, bis, column_parts(V, xs, i))
        for r in 1:NR
            ysput!(lay, xs[r], i, parts[r]...)
        end
        i += W
    end
    @inbounds while i <= last
        for r in 1:NR
            t = widen_to(F, xs[r][i])
            for q in 1:C
                t = fma_dot(t, widen_to(F, a[i, cols[q]]), vals[r][q])
            end
            xs[r][i] = t
        end
        i += 1
    end
    return nothing
end

# The vectors, or the vectors of parts, of the columns `xs` at row i;
# functions of their own, since a closure over the loop's i would box it.
@inline column_vectors(::Type{V}, xs::NTuple{NR,Contiguous}, i::Int) where {V,NR} =
    ntuple(@inline(r -> vget(UnitStride(), V, xs[r], i)), Val(NR))
@inline column_parts(::Type{V}, xs::NTuple{NR,Contiguous}, i::Int) where {V,NR} =
    ntuple(@inline(r -> sget(UnitStride(), V, xs[r], i)), Val(NR))

# A vector of each column of `xs` at row i plus the columns cols of A at row
# i times the broadcasts of that column, by the columns in their order, each
# vector of A loaded once, as straight-line code.
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, bs::Tuple,
                                 accs::Tuple{V,Vararg{V,M}}) where {C,M,V<:Vec}
    NR = M + 1
    acc(r) = Symbol(:acc_, r)
    body = Expr[:($(acc(r)) = accs[$r]) for r in 1:NR]
    for q in 1:C
        push!(body, :(av = aget(lay, V, a, i, cols[$q])))
        append!(body, [:($(acc(r)) = fma(av, bs[$r][$q], $(acc(r)))) for r in 1:NR])
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($((acc(r) for r in 1:NR)...),)
    end
end
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, brs::Tuple, bis::Tuple,
                                 parts::Tuple{Tuple{V,V},Vararg{Tuple{V,V},M}}) where {C,M,
                                                                                    V<:Vec}
    NR = M + 1
    re(r) = Symbol(:re_, r)
    im(r) = Symbol(:im_, r)
    body = Expr[:(($(re(r)), $(im(r))) = parts[$r]) for r in 1:NR]
    for q in 1:C
        push!(body, :((ar, ai) = asget(lay, V, a, i, cols[$q])))
        append!(body, [:(($(re(r)), $(im(r))) = split_fma(Val(false), $(re(r)), $(im(r)), ar,
                                                         ai, brs[$r][$q], bis[$r][$q]))
                       for r in 1:NR])
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(((:(($(re(r)), $(im(r))))) for r in 1:NR)...),)
    end
end

# Side 'R' with a vectorized algorithm: the column form of the same order.
# Column j of the product accumulates `op(A)[p, j]` times column p of B for
# p from the diagonal outward, each element from positive zero with
# `fma_dot`, the operations of the reference trmv! on the rows; the
# columns run from the last for an upper op(A) and from the first for a
# lower one, so that every input column is still unread, and the diagonal
# term is accumulated first, in place. A real type takes the kernel of
# axpy! for the off-diagonal terms, whose element is the same `fma`; the
# kernel, unlike the entry point, has no quick return for a zero element of
# A, so that a zero times an infinity of B gives NaN, as in the reference.
# For B of unit stride, groups of `trmm_columns(T)` output columns in this order
# run first (`trmm_right_group!`): blocks of rows of the group accumulate all
# their terms in registers, in the order of the column form, and are stored
# after them, so that the columns of the group that are inputs of the others
# are read before they are written, and each column of B is read once per
# block of rows of a group instead of once per output column.
@noinline function trmm_right!(alg::Vectorized{W}, upper::Bool, fa::OpFlag, unit::Bool,
                               α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int) where {W}
    T = eltype(B)
    R = real(T)
    opupper = !op_lower(upper, fa)
    g = 0
    if layout(B) isa UnitStride
        g = trmm_right_groups!(Val(W), trmm_columns(T), opupper, fa, unit, A, B, m, n)
        if !exact_one(α)
            for q in 1:g
                y = view(B, :, opupper ? n - q + 1 : q)
                scal_kernel!(alg, layout(y), α, y, m)
            end
        end
    end
    @inbounds for j in (opupper ? ((n - g):-1:1) : ((g + 1):n))
        d = unit ? one(R) : op_widened(fa, R, A, j, j)
        y = view(B, :, j)
        @simd for i in 1:m
            y[i] = fma_dot(zero(T), d, y[i])
        end
        for p in (opupper ? ((j - 1):-1:1) : ((j + 1):n))
            a = op_widened(fa, R, A, p, j)
            x = view(B, :, p)
            if T <: Real
                axpy_kernel!(alg, layout(x, y), a, x, y, m)
            else
                @simd for i in 1:m
                    y[i] = fma_dot(y[i], a, x[i])
                end
            end
        end
        exact_one(α) || scal_kernel!(alg, layout(y), α, y, m)
    end
    return nothing
end

# The groups of NR output columns of the right product, in the order of the
# columns; returns the number of columns they cover.
function trmm_right_groups!(::Val{W}, ::Val{NR}, opupper::Bool, fa::OpFlag, unit::Bool,
                            A::AbstractMatrix, B::AbstractMatrix{T}, m::Int,
                            n::Int) where {W,NR,T}
    groups = (n ÷ NR) * NR
    GC.@preserve B for i0 in 1:TRMM_RIGHT_ROWS:m
        i1 = min(i0 + TRMM_RIGHT_ROWS - 1, m)
        for g in 0:NR:(groups - 1)
            js = group_columns(Val(NR), opupper, n, g)
            b = ColumnAddress(B)
            if unit
                trmm_right_group!(Val(W), Val(true), opupper, fa, A, b, i0, i1, js)
            else
                trmm_right_group!(Val(W), Val(false), opupper, fa, A, b, i0, i1, js)
            end
        end
    end
    return groups
end
# The rows of B that the groups take before the next rows: blocks of rows
# stay in cache across the groups of columns.
const TRMM_RIGHT_ROWS = 256
@inline group_columns(::Val{NR}, opupper::Bool, n::Int, g::Int) where {NR} =
    ntuple(@inline(r -> opupper ? n - g - r + 1 : g + r), Val(NR))

# The output columns js of the right product, in the order of the columns:
# for each block of R W rows, then each row left, the diagonal term of each
# column, then the terms of the columns p from the diagonal outward, those
# of column js[r] for p before it in the order (`trmm_term`), with the
# operations of the column form, then the stores. A block of R vectors of
# rows shares each element of op(A) among R vectors.
@noinline function trmm_right_group!(::Val{W}, unit::Val, opupper::Bool, fa::OpFlag,
                                     A::AbstractMatrix, b::ColumnAddress{T}, i0::Int,
                                     i1::Int, js::NTuple{NR,Int}) where {W,NR,T}
    R = real(T)
    VR = trmm_right_vectors(T)
    ds = ntuple(@inline(r -> trmm_diagonal(unit, fa, R, A, js[r])), Val(NR))
    ps = opupper ? ((js[1] - 1):-1:1) : ((js[1] + 1):(size(A, 1)))
    i = i0
    while i + VR * W - 1 <= i1
        trmm_right_block!(Val(W), Val(VR), opupper, fa, A, b, i, ps, js, ds)
        i += VR * W
    end
    while i + W - 1 <= i1
        trmm_right_block!(Val(W), Val(1), opupper, fa, A, b, i, ps, js, ds)
        i += W
    end
    while i <= i1
        trmm_right_row!(opupper, fa, A, b, i, ps, js, ds)
        i += 1
    end
    return nothing
end
# Row i of the columns js, one element at a time; a function of its own,
# since a closure over the loop's i would box it.
@inline function trmm_right_row!(opupper::Bool, fa::OpFlag, A::AbstractMatrix,
                                 b::ColumnAddress{T}, i::Int, ps::AbstractRange,
                                 js::NTuple{NR,Int}, ds::Tuple) where {NR,T}
    accs = ntuple(@inline(r -> fma_dot(zero(T), ds[r], @inbounds(b[i, js[r]]))), Val(NR))
    for p in ps
        accs = trmm_row_step(opupper, fa, A, b, i, p, js, accs)
    end
    for r in 1:NR
        unsafe_store!(pointer(b, i, js[r]), accs[r])
    end
    return nothing
end
# The vectors of rows per block: 4 for a real and 2 for a complex type, so
# that the accumulators of 4 columns and the loads of a step fit 32 vector
# registers. Their number changes the speed and not the bits.
trmm_right_vectors(::Type{T}) where {T} = T <: Complex ? 2 : 4

@inline function trmm_right_block!(::Val{W}, ::Val{VR}, opupper::Bool, fa::OpFlag,
                                   A::AbstractMatrix, b::ColumnAddress, i::Int,
                                   ps::AbstractRange, js::NTuple{NR,Int},
                                   ds::Tuple) where {W,VR,NR}
    accs = ntuple(@inline(s -> trmm_block_start(Val(W), b, i + (s - 1) * W, js, ds)), Val(VR))
    # The first NR - 1 steps lack the terms of some columns of the group; the
    # later ones have the terms of all. The columns p advance by the step of
    # `ps`: indexing the range checked its bounds in every step, and on a Xeon
    # W-2145 the real products took 0.6 to 0.9 times as long without it.
    head = min(NR - 1, length(ps))
    p, δ = first(ps), step(ps)
    for _ in 1:head
        accs = trmm_block_steps(Val(W), opupper, fa, A, b, i, p, js, accs)
        p += δ
    end
    for _ in (head + 1):length(ps)
        accs = trmm_block_steps(Val(W), nothing, fa, A, b, i, p, js, accs)
        p += δ
    end
    for s in 1:VR
        trmm_block_store!(b, i + (s - 1) * W, js, accs[s])
    end
    return nothing
end
@inline trmm_diagonal(::Val{true}, fa::OpFlag, ::Type{R}, A::AbstractMatrix, j::Int) where {R} =
    one(R)
@inline trmm_diagonal(::Val{false}, fa::OpFlag, ::Type{R}, A::AbstractMatrix, j::Int) where {R} =
    op_widened(fa, R, A, j, j)
# Whether column j has the term of column p: p before j in the order, for
# every column with `nothing`.
@inline trmm_term(opupper::Bool, p::Int, j::Int) = opupper ? p < j : p > j
@inline trmm_term(::Nothing, p::Int, j::Int) = true

# The vectors of rows i, ..., i + W - 1 of the columns js: the diagonal
# terms from zero, the terms of a step, and the stores. A step loads each
# element of op(A) once for the R vectors of a block.
@inline function trmm_block_start(::Val{W}, b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                  ds::Tuple) where {W,NR,T<:Real}
    V = Vec{W,T}
    return ntuple(@inline(r -> fma(V(ds[r]), aget(UnitStride(), V, b, i, js[r]), zero(V))),
                  Val(NR))
end
@inline function trmm_block_start(::Val{W}, b::ColumnAddress{Complex{F}}, i::Int,
                                  js::NTuple{NR,Int}, ds::Tuple) where {W,NR,F}
    V = Vec{W,F}
    return ntuple(Val(NR)) do r
        @inline
        xr, xi = asget(UnitStride(), V, b, i, js[r])
        d = ds[r]
        d isa Real && return (fma(V(d), xr, zero(V)), fma(V(d), xi, zero(V)))
        return split_fma(Val(false), zero(V), zero(V), V(real(d)), V(imag(d)), xr, xi)
    end
end
@inline function trmm_block_steps(::Val{W}, opupper::Union{Bool,Nothing}, fa::OpFlag,
                                  A::AbstractMatrix, b::ColumnAddress{T}, i::Int, p::Int,
                                  js::NTuple{NR,Int},
                                  accs::NTuple{VR,Tuple}) where {W,NR,VR,T<:Real}
    V = Vec{W,T}
    xs = ntuple(@inline(s -> aget(UnitStride(), V, b, i + (s - 1) * W, p)), Val(VR))
    as = ntuple(@inline(r -> trmm_term(opupper, p, js[r]) ?
                             V(@inbounds(op_widened(fa, T, A, p, js[r]))) : zero(V)), Val(NR))
    return ntuple(@inline(s -> ntuple(@inline(r -> trmm_term(opupper, p, js[r]) ?
                                                   fma(as[r], xs[s], accs[s][r]) :
                                                   accs[s][r]), Val(NR))), Val(VR))
end
@inline function trmm_block_steps(::Val{W}, opupper::Union{Bool,Nothing}, fa::OpFlag,
                                  A::AbstractMatrix, b::ColumnAddress{Complex{F}}, i::Int,
                                  p::Int, js::NTuple{NR,Int},
                                  accs::NTuple{VR,Tuple}) where {W,NR,VR,F}
    V = Vec{W,F}
    xs = ntuple(@inline(s -> asget(UnitStride(), V, b, i + (s - 1) * W, p)), Val(VR))
    as = ntuple(Val(NR)) do r
        @inline
        trmm_term(opupper, p, js[r]) || return (zero(V), zero(V))
        a = @inbounds op_widened(fa, F, A, p, js[r])
        return (V(real(a)), V(imag(a)))
    end
    return ntuple(Val(VR)) do s
        @inline
        ntuple(Val(NR)) do r
            @inline
            trmm_term(opupper, p, js[r]) || return accs[s][r]
            return split_fma(Val(false), accs[s][r][1], accs[s][r][2], as[r][1], as[r][2],
                             xs[s][1], xs[s][2])
        end
    end
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple) where {NR,T<:Real}
    for r in 1:NR
        yput!(UnitStride(), Contiguous{T}(pointer(b, 1, js[r])), i, accs[r])
    end
    return nothing
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple) where {NR,T<:Complex}
    for r in 1:NR
        ysput!(UnitStride(), Contiguous{T}(pointer(b, 1, js[r])), i, accs[r]...)
    end
    return nothing
end
@inline function trmm_row_step(opupper::Bool, fa::OpFlag, A::AbstractMatrix,
                               b::ColumnAddress{T}, i::Int, p::Int, js::NTuple{NR,Int},
                               accs::Tuple) where {NR,T}
    x = @inbounds b[i, p]
    return ntuple(@inline(r -> trmm_term(opupper, p, js[r]) ?
                               fma_dot(accs[r], op_widened(fa, real(T), A, p, js[r]), x) :
                               accs[r]), Val(NR))
end

# The widened vectorized product: the vectorized product in the compute type
# `S` on copies of the triangle of `A` and of `B` in the workspace, converted
# exactly, with unit-stride columns for every layout of `A` and `B`; the
# copy of `B` is then stored into `B`, each element rounded once. The bits
# are those of `Vectorized` in `S` on unit-stride arrays of the converted
# values, rounded to the element type of `B`.
@noinline function trmm_widened!(alg::Widened{F,<:Vectorized}, left::Bool, upper::Bool,
                                 fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
                                 B::AbstractMatrix, m::Int, n::Int, ws::Workspace) where {F}
    S = compute_type(alg, A, B)
    k = left ? m : n
    GC.@preserve ws begin
        base = UInt(pointer(ws, firstindex(ws)))
        offset_a = aligned_offset(base, 64)
        offset_b = offset_a + cld(k * k * sizeof(S), 64) * 64
        Ac = workspace_matrix(S, ws, offset_a, k, k)
        Bc = workspace_matrix(S, ws, offset_b, m, n)
        copy_triangle_converted!(Ac, A, !upper, unit, k)
        copy_converted!(Bc, B, m, n)
        if left
            trmm_left!(alg.inner, upper, fa, unit, α, Ac, Bc, m, n)
        else
            trmm_right!(alg.inner, upper, fa, unit, α, Ac, Bc, m, n)
        end
        copy_converted!(B, Bc, m, n)
    end
    return nothing
end

default_algorithm(::typeof(trmm!), ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(trmm!), A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_triangular(T)

# The depth and the underflow weight: those of trmv! for the order of A,
# plus the scaling by α, one rounding, which multiplies the earlier ones;
# `Packed` has the bits, and so the bounds, of `Reference`.
rounding_depth(::typeof(trmm!), ::Packed, ::Type{T}, k::Integer) where {T<:Number} =
    rounding_depth(trmm!, Reference(), T, k)
underflow_weight(::typeof(trmm!), ::Packed, ::Type{T}, α::Number, k::Integer) where {T<:Number} =
    underflow_weight(trmm!, Reference(), T, α, k)
rounding_depth(::typeof(trmm!), ::BySize, ::Type{T}, k::Integer) where {T<:Number} =
    rounding_depth(trmm!, default_triangular(T), T, k)
underflow_weight(::typeof(trmm!), ::BySize, ::Type{T}, α::Number,
                 k::Integer) where {T<:Number} =
    underflow_weight(trmm!, default_triangular(T), T, α, k)
function rounding_depth(::typeof(trmm!), alg::Union{Reference,Vectorized}, ::Type{T},
                        k::Integer) where {T<:Number}
    check_dims(k)
    k == 0 && return 0
    return rounding_depth(trmv!, alg, T, k) + 1
end
function underflow_weight(::typeof(trmm!), alg::Union{Reference,Vectorized}, ::Type{T},
                          α::Number, k::Integer) where {T<:Number}
    check_dims(k)
    αT = convert_scalar(:trmm!, :α, T, α)
    k == 0 && return 0
    w = Float64(underflow_weight(trmv!, alg, T, k))
    if T <: Complex
        a = αT isa Real ? up(abs(αT)) : add_up(up(abs(real(αT))), up(abs(imag(αT))))
        return add_up(mul_up(mul_up(SQRT2_UP, a), w), mul_up(2.0, SQRT2_UP))
    end
    return add_up(mul_up(up(abs(αT)), w), 1.0)
end
