# A packed triangle of `trsm!` that outlives a call: the operands that the
# packed driver copies from `A` (`trsm_packed_left!`, `trsm_packed_right!`),
# copied once into caller-owned bytes, for the solves of many calls with the
# same `A`, from one task or from several.
#
# Layout: for each block of `kc` unknowns in the order of the substitution,
# first the triangle of `op(A)` of the diagonal block, `trsm_diagonal_ld(kb)`
# elements apart, as `copy_triangle!` writes it, and then the operand of the
# update of the later unknowns: on the left the rows of `op(A)` after the
# block in its columns, in blocks of `mc` rows packed as `pack_a!` packs them;
# on the right the columns of `op(A)` after the block in its rows, in blocks
# of `nc` columns packed as `pack_b!` packs them. Each region starts at a
# multiple of 64 bytes from the first one, which starts at the first 64-byte
# boundary of the bytes when they are packed; the operand stores that offset,
# as `PackedB` does (src/level3/gemm/packed_b.jl). Both sides hold `op(A)`,
# conjugated for `'C'`, which the solves then read with the plain form of the
# tiles, as the left side of the packed driver reads its copy of the diagonal
# block; the values and so the bits are those of the packed driver, which are
# those of the reference.

"""
    PackedTriangle

Read-only packed snapshot of a triangular operand for repeated
[`trsm!`](@ref) calls. Create it with [`pack_triangle`](@ref), then call
`trsm!(α, PA, B, ws)`. The snapshot fixes the side, stored triangle,
operation, diagonal convention and Packed algorithm used at packing time.

The object owns a reference to the caller's byte buffer, not to the source
matrix. Later changes to the source do not affect it. Keep the buffer
unchanged while it is used. Multiple calling threads may share the snapshot
when each call has its own output and workspace.
"""
struct PackedTriangle{T,P<:Packed,S<:Workspace}
    alg::P
    buffer::S
    offset::Int
    left::Bool
    forward::Bool
    unit::Bool
    k::Int
    PackedTriangle{T}(alg::P, buffer::S, offset::Int, left::Bool, forward::Bool,
                      unit::Bool, k::Int) where {T,P<:Packed,S<:Workspace} =
        new{T,P,S}(alg, buffer, offset, left, forward, unit, k)
end

Base.eltype(::Type{<:PackedTriangle{T}}) where {T} = T
Base.size(A::PackedTriangle) = (A.k, A.k)

# Elements rounded up to a multiple of 64 bytes.
@inline aligned_elements(::Type{T}, e::Integer) where {T} = cld(e * sizeof(T), 64) * (64 ÷ sizeof(T))

# The elements rounded up to a multiple of 64 bytes, as `Int128` saturated at
# `typemax(Int128)` (`sat_mul`).
@inline aligned_elements_sat(::Type{T}, e::Integer) where {T} =
    sat_mul(cld(sat_mul(e, sizeof(T)), 64), 64 ÷ sizeof(T))

# The elements of the regions of block t: the diagonal copy, and the update
# operand of `rest` later rows (left) or columns (right), as `Int128`
# saturated at `typemax(Int128)`.
function triangle_block_elements(::Type{T}, alg::Packed{W,R,NR}, left::Bool, kb::Integer,
                                 rest::Integer) where {T,W,R,NR}
    kb = Int128(kb)
    e = aligned_elements_sat(T, sat_mul(trsm_diagonal_ld(kb), kb))
    width = Int128(left ? alg.mc : alg.nc)
    full, last = fldmod(Int128(rest), width)
    rows = left ? R * W : NR
    one_block(count) = sat_mul(cld(count, rows) * rows, kb)
    e = sat_add(e, sat_mul(full, aligned_elements_sat(T, one_block(width))))
    last > 0 && (e = sat_add(e, aligned_elements_sat(T, one_block(last))))
    return e
end

# The later unknowns of the block of indices ps, ..., pe of k.
@inline later_count(forward::Bool, ps::Integer, pe::Integer, k::Integer) =
    forward ? k - pe : ps - 1

# The elements of the whole packed triangle for a direction, and the offset of
# the regions of the block of unknowns from `ps`.
function triangle_elements(::Type{T}, alg::Packed, left::Bool, forward::Bool,
                           k::Integer) where {T}
    total = Int128(0)
    # The blocks with the most later unknowns first, so that a size above
    # typemax(Int) ends the loop at its first block.
    starts = 1:alg.kc:k
    for ps in (forward ? starts : reverse(starts))
        pe = min(ps + alg.kc - 1, k)
        total = sat_add(total, triangle_block_elements(T, alg, left, pe - ps + 1,
                                                       later_count(forward, ps, pe, k)))
        # A size above typemax(Int) is rejected; the later blocks only add.
        total > typemax(Int) && return total
    end
    return total
end
function triangle_offset(::Type{T}, alg::Packed, left::Bool, forward::Bool, k::Int,
                         ps::Int) where {T}
    offset = 0
    for qs in (forward ? (1:alg.kc:(ps - 1)) : (k - rem(k - 1, alg.kc)):(-alg.kc):(ps + 1))
        qe = min(qs + alg.kc - 1, k)
        offset += Int(triangle_block_elements(T, alg, left, qe - qs + 1,
                                              later_count(forward, qs, qe, k)))
    end
    return offset
end

"""
    packed_triangle_size(T, side, k[, alg]) -> Int

The number of bytes that [`pack_triangle`](@ref) needs for a triangle of
order `k` and element type `T` on the side `side` with the algorithm
[`Packed`](@ref) `alg`, for every triangle and operation: for each block
of `kc` unknowns, the triangle of its diagonal block, `8 cld(kb, 8) + 8`
elements apart, and the packed blocks of the rest of its columns (side `'L'`)
or rows (side `'R'`) of `op(A)`, each region rounded up to a multiple of 64
bytes, with 63 bytes of slack. `alg` defaults to the packed algorithm of the
default of `trsm!` for `T` and `side`. A negative order, an invalid side, a
size that exceeds `typemax(Int)`, and an element type for which `trsm!`
rejects `alg` raise an `ArgumentError`.
"""
function packed_triangle_size(::Type{T}, side::AbstractChar, k::Integer,
                              alg::Packed=default_trsm_packed(:packed_triangle_size, T,
                                                              side)) where {T}
    left = side_flag(side)
    k >= 0 || throw(ArgumentError("packed_triangle_size: the order must be nonnegative, " *
                                  "got $k"))
    check_trsm_algorithm(alg, NoElements{T}())
    k <= typemax(Int) || throw_product_workspace_overflow(:packed_triangle_size)
    e = max(triangle_elements(T, alg, left, true, k), triangle_elements(T, alg, left, false, k))
    total = sat_add(sat_mul(e, sizeof(T)), 63)
    total <= typemax(Int) || throw_product_workspace_overflow(:packed_triangle_size)
    return Int(total)
end

# The packed algorithm of the default of `trsm!` for a side, which a BLAS
# type has.
function default_trsm_packed(kernel::Symbol, ::Type{T}, side::AbstractChar) where {T}
    d = default_trsm(T)
    s = side_flag(side) ? trsm_side_algorithm(d, Val(true)) : trsm_side_algorithm(d, Val(false))
    s isa BySize && return s.packed
    s isa Packed && return s
    throw(ArgumentError("$kernel: the packed algorithm needs a BLAS element type, got $T"))
end

"""
    InnerBLAS.pack_triangle(side, uplo, transA, diag, A, buffer[, alg]) -> PackedTriangle

Copy the triangle `op(A)` of a solve of [`trsm!`](@ref)`(side, uplo,
transA, diag, α, A, B)` into `buffer`, in the blocks that `trsm!` with the
algorithm [`Packed`](@ref) `alg` reads, and return the
[`PackedTriangle`](@ref) that [`trsm!`](@ref)`(α, PA, B, ws)` takes in place
of `A` and the flags. The flags are those of `trsm!`; only the triangle
`uplo` of `A` is read, without its diagonal for `diag = 'U'`. The packing
conjugates the elements for `'C'`, which is exact. `buffer` is a
`Vector{UInt8}`, a `Memory{UInt8}` or a range view of either with at least
[`packed_triangle_size`](@ref)`(T, side, k, alg)` bytes for the order `k`
of `A`, which an `ArgumentError` requires before anything is written. `alg`
defaults to the packed algorithm of the default of `trsm!` for the element
type `T` of `A`, which must be one of the four BLAS types.

The packed triangle holds `buffer`, not `A`: later changes of `A` do not
reach it, and it is valid while `buffer` is not written, by the caller or
as the workspace or output of another call. Solves only read it, so any
number of them, on any threads, can share it. It records the offset of the
blocks in `buffer`, so a copy, such as one by `deepcopy`, is valid at any
address.

With [`Fast`](@ref), pass `Val('L')` or `Val('R')` for `side`. It selects
the existing packed default for that side and stores the concrete algorithm
in the packed operand. The typed side keeps the return type concrete. A
character side with Fast raises an `ArgumentError`; an explicit `Packed`
algorithm retains the character-side interface. The size query with Fast
accepts either a character side or the corresponding `Val`.
"""
function pack_triangle(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
                       diag::AbstractChar, A::AbstractMatrix, buffer::Workspace,
                       alg::Packed=default_trsm_packed(:pack_triangle, eltype(A), side))
    left = side_flag(side)
    upper = uplo_flag(uplo) isa Upper
    unit = diag_flag(diag)
    check_arrays(:pack_triangle, A)
    T = eltype(A)
    fa = op_flag(transA, T)
    check_trsm_algorithm(alg, A)
    k = LinearAlgebra.checksquare(A)
    check_vectorized_length(:pack_triangle, k)
    check_workspace(:pack_triangle, buffer, packed_triangle_size(T, side, k, alg))
    forward = op_lower(upper, fa) == left
    offset = packed_offset(buffer)
    GC.@preserve A buffer pack_triangle_blocks!(alg, left, forward, unit, fa, A,
                                                packed_pointer(T, buffer, offset), k)
    return PackedTriangle{T}(alg, buffer, offset, left, forward, unit, k)
end

function pack_triangle_blocks!(alg::Packed{W,R,NR}, left::Bool, forward::Bool, unit::Bool,
                               fa::OpFlag, A::AbstractMatrix{T}, p::Ptr{T},
                               k::Int) where {W,R,NR,T}
    MR = R * W
    # `copy_triangle!` copies the triangle of a lower op(A) for `forward`,
    # the substitution of the left side; on the right the forward
    # substitution is that of an upper op(A).
    copy = TrsmFlags(true, left ? forward : !forward, unit)
    offset = 0
    for t in 1:cld(k, alg.kc)
        ps, pe, steps = trsm_block(t, alg.kc, k, forward)
        kb = pe - ps + 1
        ldd = trsm_diagonal_ld(kb)
        copy_triangle!(p + offset * sizeof(T), ldd, fa, copy, A, ps, kb)
        offset += aligned_elements(T, ldd * kb)
        qs, qe = forward ? (pe + 1, k) : (1, ps - 1)
        qs > qe && continue
        if left
            opA = fa isa NoTrans ? kernel_view(A, :, steps) : kernel_view(A, steps, :)
            ic = qs
            while ic <= qe
                mb = min(alg.mc, qe - ic + 1)
                pack_a!(Val(MR), fa, opA, p + offset * sizeof(T), ic, 1, mb, kb)
                offset += aligned_elements(T, block_elements(AColumns(), mb, MR, kb))
                ic += mb
            end
        else
            opA = fa isa NoTrans ? kernel_view(A, steps, :) : kernel_view(A, :, steps)
            jc = qs
            while jc <= qe
                nb = min(alg.nc, qe - jc + 1)
                pack_b!(Val(NR), fa, opA, p + offset * sizeof(T), 1, jc, kb, nb)
                offset += aligned_elements(T, block_elements(BRows(), nb, NR, kb))
                jc += nb
            end
        end
    end
    return nothing
end

"""
    trsm_workspace_size(PA::PackedTriangle, n) -> Int

The number of bytes of workspace that [`trsm!`](@ref)`(α, PA, B, ws)`
needs for `B` with `n` columns (side `'L'`) or `n` rows (side `'R'`): on
the left the packed block of `kc` rows of `X`, rounded up to `NR` columns;
on the right the packed block of `mc` rows of `X` and the copy of a block of
`B`, each with 63 bytes of slack for its alignment.
"""
function trsm_workspace_size(A::PackedTriangle{T}, n::Integer) where {T}
    n >= 0 || throw(ArgumentError("trsm_workspace_size: the dimension must be " *
                                  "nonnegative, got $n"))
    total = Int128(packed_triangle_workspace(A, n)[1]) + 63
    A.left || (total += Int128(packed_triangle_workspace(A, n)[2]) + 63)
    total <= typemax(Int) || throw_product_workspace_overflow(:trsm_workspace_size)
    return Int(total)
end

# The bytes of the buffers of a solve: on the left the rows of X, on the right
# the rows of X and the copy of the block of B.
function packed_triangle_workspace(A::PackedTriangle{T,<:Packed{W,R,NR}},
                                   n::Integer) where {T,W,R,NR}
    alg = A.alg
    kb = Int128(min(alg.kc, A.k))
    A.left && return (block_elements(BRows(), Int128(min(alg.nc, n)), NR, kb) * sizeof(T), 0)
    rows = Int128(min(alg.mc, n))
    return (block_elements(AColumns(), rows, R * W, kb) * sizeof(T),
            trsm_diagonal_ld(rows) * kb * sizeof(T))
end

"""
    InnerBLAS.trsm!(α, PA::PackedTriangle, B, ws) -> B

Overwrite `B` with the solution `X` of `op(A)*X = α*B` or `X*op(A) = α*B`
for the triangle, the side and the flags that [`pack_triangle`](@ref)
packed into `PA`. The result has the bits of the flag form with
`Reference()` for the original triangle and flags. `α == 0` sets `B` to
zero without reading it or `PA`. `B` must have the element type `T` of `PA`;
`α` is converted as in `trsm!`. The workspace holds the blocks of `X` and
`B` of the solve, [`trsm_workspace_size`](@ref)`(PA, n)` bytes, and must be
exclusive to the call; `PA` is only read. A `B` without unit stride down columns
takes the loops of the reference kernel, reading `PA` element by element.

Raises a `DimensionMismatch` unless `B` has `k` rows (side `'L'`) or
columns (side `'R'`) for the order `k` of `PA`, and an `ArgumentError` for
`B` with offset axes or another element type than that of `PA`, for a
complex `α` with a nonzero imaginary part when `T` is real, for a
workspace of fewer bytes than the query, and for a buffer of `PA` of fewer
bytes than [`packed_triangle_size`](@ref).
"""
function trsm!(α::Number, A::PackedTriangle{T}, B::AbstractMatrix, ws::Workspace) where {T}
    check_arrays(:trsm!, B)
    check_written(:trsm!, B)
    m, n = size(B)
    (A.left ? m : n) == A.k ||
        throw(DimensionMismatch("trsm!: the packed triangle has order $(A.k), B has size " *
                                "$m × $n; B must have $(A.k) " * (A.left ? "rows" : "columns")))
    eltype(B) === T ||
        throw(ArgumentError("trsm!: B has element type $(eltype(B)); it must have the " *
                            "element type $T of the packed triangle"))
    αT = convert_scalar(:trsm!, :α, T, α)
    check_workspace(:trsm!, ws, trsm_workspace_size(A, A.left ? n : m))
    check_packed_buffer(:trsm!, A.buffer, A.offset,
                        packed_triangle_size(T, A.left ? 'L' : 'R', A.k, A.alg))
    (m == 0 || n == 0) && return B
    if exact_zero(αT)
        scale_columns!(A.alg, B, αT, m, n)
        return B
    end
    flags = TrsmFlags(A.left, A.forward, A.unit)
    GC.@preserve A B ws begin
        p = packed_pointer(T, A.buffer, A.offset)
        if layout(B) isa UnitStride
            la, _ = packed_triangle_workspace(A, A.left ? n : m)
            w, d = map(Ptr{T}, workspace_buffers(ws, Int(la)))
            if A.left
                trsm_triangle_left!(A.alg, flags, αT, p, B, w, m, n)
            else
                trsm_triangle_right!(A.alg, flags, αT, p, B, w, d, m, n)
            end
        else
            V = PackedTriangleMatrix{T,typeof(A.alg)}(A.alg, p, A.left, A.forward, A.k)
            trsm_triangle_elements!(V, A.unit, αT, B, m, n)
        end
    end
    return B
end

# The loops of `trsm_packed_left!` with the diagonal blocks and the columns
# of op(A) read in place.
function trsm_triangle_left!(alg::Packed{W,R,NR,KU}, flags::TrsmFlags, α, p::Ptr{T},
                             B::AbstractMatrix{T}, b::Ptr{T}, m::Int,
                             n::Int) where {W,R,NR,KU,T}
    MR = R * W
    pb, ldb = first_address(B), stride(B, 2)
    form = tile_product(T, NoTrans(), NoTrans(), Val(false))
    αfirst, αlater = tile_scalar(T, α), tile_scalar(T, one(real(T)))
    jc = 1
    while jc <= n
        nb = min(alg.nc, n - jc + 1)
        offset = 0
        for t in 1:cld(m, alg.kc)
            ps, pe, steps = trsm_block(t, alg.kc, m, flags.forward)
            kb = pe - ps + 1
            αt = t == 1 ? αfirst : αlater
            ldd = trsm_diagonal_ld(kb)
            trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward, form, flags.unit,
                       NoTrans(), αt, p + offset * sizeof(T), ldd,
                       pb + ((ps - 1) + (jc - 1) * ldb) * sizeof(T), ldb, kb, nb)
            offset += aligned_elements(T, ldd * kb)
            qs, qe = flags.forward ? (pe + 1, m) : (1, ps - 1)
            qs > qe && continue
            pack_b!(Val(NR), NoTrans(), kernel_view(B, steps, jc:(jc + nb - 1)), b, 1, 1, kb, nb)
            ic = qs
            while ic <= qe
                mb = min(alg.mc, qe - ic + 1)
                trsm_update_macro!(Val(W), Val(R), Val(NR), Val(KU), kb, αt,
                                   p + offset * sizeof(T), b,
                                   ColumnPanel{T}(pb + ((ic - 1) + (jc - 1) * ldb) *
                                                       sizeof(T), ldb), mb, nb)
                offset += aligned_elements(T, block_elements(AColumns(), mb, MR, kb))
                ic += mb
            end
        end
        jc += nb
    end
    return nothing
end

# The loops of `trsm_packed_right!` with the diagonal blocks and the rows of
# op(A) read in place.
function trsm_triangle_right!(alg::Packed{W,R,NR,KU}, flags::TrsmFlags, α, p::Ptr{T},
                              B::AbstractMatrix{T}, a::Ptr{T}, d::Ptr{T}, m::Int,
                              n::Int) where {W,R,NR,KU,T}
    MR = R * W
    pb, ldb = first_address(B), stride(B, 2)
    form = tile_product(T, NoTrans(), NoTrans(), Val(false))
    αfirst, αlater = tile_scalar(T, α), tile_scalar(T, one(real(T)))
    offset = 0
    for t in 1:cld(n, alg.kc)
        ps, pe, steps = trsm_block(t, alg.kc, n, flags.forward)
        kb = pe - ps + 1
        αt = t == 1 ? αfirst : αlater
        lda = trsm_diagonal_ld(kb)
        pa = p + offset * sizeof(T)
        offset += aligned_elements(T, lda * kb)
        ic = 1
        while ic <= m
            mb = min(alg.mc, m - ic + 1)
            ldd = trsm_diagonal_ld(mb)
            copy_block!(d, ldd, pb + ((ic - 1) + (ps - 1) * ldb) * sizeof(T), ldb, mb, kb)
            trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward, form, flags.unit,
                        NoTrans(), αt, pa, lda, d, ldd, mb, kb)
            copy_block!(pb + ((ic - 1) + (ps - 1) * ldb) * sizeof(T), ldb, d, ldd, mb, kb)
            ic += mb
        end
        qs, qe = flags.forward ? (pe + 1, n) : (1, ps - 1)
        qs > qe && continue
        X = kernel_view(B, :, steps)
        jc = qs
        while jc <= qe
            nb = min(alg.nc, qe - jc + 1)
            b = p + offset * sizeof(T)
            ic = 1
            while ic <= m
                mb = min(alg.mc, m - ic + 1)
                pack_a!(Val(MR), NoTrans(), X, a, ic, 1, mb, kb)
                trsm_update_macro!(Val(W), Val(R), Val(NR), Val(KU), kb, αt, a, b,
                                   ColumnPanel{T}(pb + ((ic - 1) + (jc - 1) * ldb) *
                                                       sizeof(T), ldb), mb, nb)
                ic += mb
            end
            offset += aligned_elements(T, block_elements(BRows(), nb, NR, kb))
            jc += nb
        end
    end
    return nothing
end

# The packed triangle as the matrix op(A), element by element, for the solve
# of a B of another layout, which reads only its triangle: element (i, j) lies
# in the diagonal copy of its block or in the update operand of the block of
# its column (left) or row (right).
struct PackedTriangleMatrix{T,P<:Packed} <: AbstractMatrix{T}
    alg::P
    p::Ptr{T}
    left::Bool
    forward::Bool
    k::Int
end
Base.size(A::PackedTriangleMatrix) = (A.k, A.k)
@inline function Base.getindex(A::PackedTriangleMatrix{T}, i::Int, j::Int) where {T}
    @boundscheck checkbounds(A, i, j)
    ps = fld((A.left ? j : i) - 1, A.alg.kc) * A.alg.kc + 1
    return triangle_element(A, triangle_offset(T, A.alg, A.left, A.forward, A.k, ps), ps,
                            i, j)
end

# Element (i, j) of op(A) of the block of unknowns from `ps`, whose regions
# start `base` elements into the packed triangle.
@inline function triangle_element(A::PackedTriangleMatrix{T,<:Packed{W,R,NR}}, base::Int,
                                  ps::Int, i::Int, j::Int) where {T,W,R,NR}
    alg, k = A.alg, A.k
    # The index of the unknowns of the block, the other index of the element.
    u, v = A.left ? (j, i) : (i, j)
    pe = min(ps + alg.kc - 1, k)
    kb = pe - ps + 1
    ldd = trsm_diagonal_ld(kb)
    ps <= v <= pe && return unsafe_load(A.p, base + (i - ps) + (j - ps) * ldd + 1)
    base += aligned_elements(T, ldd * kb)
    # The update operand: the later indices from qs, in blocks of `width`, and
    # the step of the unknown in the order of the substitution.
    qs = A.forward ? pe + 1 : 1
    s = A.forward ? u - ps : pe - u
    width, R0 = A.left ? (alg.mc, R * W) : (alg.nc, NR)
    blk, r = fldmod(v - qs, width)
    count = min(width, (A.forward ? k : ps - 1) - qs + 1)
    full = A.left ? block_elements(AColumns(), count, R0, kb) :
           block_elements(BRows(), count, R0, kb)
    base += blk * aligned_elements(T, full)
    panel, lane = fldmod(r, R0)
    base += panel * R0 * kb
    if A.left && T <: Complex
        q = Ptr{real(T)}(A.p) + 2 * base * sizeof(real(T))
        return complex(unsafe_load(q, 2 * s * R0 + lane + 1),
                       unsafe_load(q, 2 * s * R0 + R0 + lane + 1))
    end
    return unsafe_load(A.p, base + s * R0 + lane + 1)
end

# The solve of a `B` without unit stride down columns with the
# packed triangle: the operations of the reference kernel for every element
# in the order of its terms, by blocks of unknowns in the order of the
# substitution, whose regions start at offsets that follow each other. `B`
# is first scaled by `α` unless `α == 1`, the start `α*B[i, j]` of every
# element. In each block, the elements of its unknowns subtract the terms of
# the earlier unknowns of the block, the terms of the earlier blocks having
# been subtracted already, and are divided by their diagonal element; then
# the later elements subtract the terms of the block's unknowns in the order
# of the substitution. Every element therefore subtracts its terms in the
# order of the reference kernel, from the value it holds in `B`, which has
# the compute type, so the bits are those of the reference kernel.
function trsm_triangle_elements!(A::PackedTriangleMatrix{T}, unit::Bool, α::Number,
                                 B::AbstractMatrix, m::Int, n::Int) where {T}
    alg, k, left, forward = A.alg, A.k, A.left, A.forward
    R = real(T)
    if !exact_one(α)
        @inbounds for j in 1:n, i in 1:m
            B[i, j] = scale(α, B[i, j])
        end
    end
    starts = 1:alg.kc:k
    base = 0
    @inbounds for ps in (forward ? starts : reverse(starts))
        pe = min(ps + alg.kc - 1, k)
        order = forward ? (ps:1:pe) : (pe:-1:ps)
        later = forward ? ((pe + 1):1:k) : ((ps - 1):-1:1)
        if left
            for j in 1:n
                for (s, i) in enumerate(order)
                    t = B[i, j]
                    for q in 1:(s - 1)
                        p = order[q]
                        t = fma_dot(t, -widen_to(R, triangle_element(A, base, ps, i, p)),
                                    widen_to(R, B[p, j]))
                    end
                    B[i, j] = unit ? t :
                              divide(t, widen_to(R, triangle_element(A, base, ps, i, i)))
                end
                for i in later
                    t = B[i, j]
                    for p in order
                        t = fma_dot(t, -widen_to(R, triangle_element(A, base, ps, i, p)),
                                    widen_to(R, B[p, j]))
                    end
                    B[i, j] = t
                end
            end
        else
            for i in 1:m
                for (s, j) in enumerate(order)
                    t = B[i, j]
                    for q in 1:(s - 1)
                        p = order[q]
                        t = fma_dot(t, -widen_to(R, B[i, p]),
                                    widen_to(R, triangle_element(A, base, ps, p, j)))
                    end
                    B[i, j] = unit ? t :
                              divide(t, widen_to(R, triangle_element(A, base, ps, j, j)))
                end
                for j in later
                    t = B[i, j]
                    for p in order
                        t = fma_dot(t, -widen_to(R, B[i, p]),
                                    widen_to(R, triangle_element(A, base, ps, p, j)))
                    end
                    B[i, j] = t
                end
            end
        end
        base += Int(triangle_block_elements(T, alg, left, pe - ps + 1, length(later)))
    end
    return B
end
