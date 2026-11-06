"""
    InnerBLAS.symm!(side, uplo, α, A, B, β, C[, ws][, alg]) -> C
    InnerBLAS.hemm!(side, uplo, α, A, B, β, C[, ws][, alg]) -> C

Overwrite `C` with `α*A*B + β*C` for `side == 'L'` or `α*B*A + β*C` for
`side == 'R'`, where `A` is symmetric (`symm!`, the `symm` of the BLAS) or
Hermitian (`hemm!`, the `hemm`) and given by its triangle `uplo`, `'U'` for
the upper triangle and `'L'` for the lower one. `A` has the order of the
rows (`'L'`) or the columns (`'R'`) of `B` and `C`, which are `m × n`. The
other triangle is not read, and `hemm!` reads only the real part of the
diagonal. `hemm!` for a real element type is `symm!`. `C` must not alias
`A` or `B`, which may alias each other.

The product is [`gemm!`](@ref)`('N', 'N', α, M, B, β, C)` or
`gemm!('N', 'N', α, B, M, β, C)` on the dense matrix `M` of the stored
triangle in the compute type, whose other triangle is the transpose, or
the conjugate transpose with a real diagonal for `hemm!`, each element
converted to the compute type before it is conjugated, with the same
algorithm, the
same workspace and the same bits: `M` is a view of `A` that mirrors the
stored triangle in its element access, which the drivers of `gemm!` read
by indexing when they pack it, and the reference kernel of `gemm!` reads
directly. The contract of `gemm!` holds in every other respect: the
compute type, the scalars, `β == 0` without reading `C`, the empty and the
zero quick paths, the tiles of the packed driver for a strided `C` whose
rows are not contiguous, and the algorithms except
[`Vectorized`](@ref), with [`Packed`](@ref) and the
packed driver of [`BySize`](@ref) needing a workspace of
[`symm_workspace_size`](@ref) bytes. The unpacked driver reads `M` through
a panel that loads the stored triangle of `A` by vectors and the other
triangle by elements, for an `A` with unit-stride columns, of the compute
type or, for a widened algorithm, of its storage type with each element
converted exactly, and runs the reference loops otherwise; the packed driver is the
faster one at every size, so `BySize` with a workspace runs its packed
algorithm at every size, with the same bits. For a small order, a `BySize`
call with a workspace that also holds the dense matrix of `M`, as the
query gives it, copies the stored triangle and its transpose into it and
runs `gemm!` with the `BySize` on it, again with the same bits; this
holds for an `A` of a BLAS type equal to the compute type with unit-stride
columns.

Raises a `DimensionMismatch` if `A` is not square of the order of the
side or `B` and `C` differ in size, and an `ArgumentError` for an invalid
`side` or `uplo`, for arrays with offset axes or with element types that
are not concrete, for a complex scalar with a nonzero imaginary part when
`T` is real, for a `C` that cannot hold values of `T`, for an algorithm
that `gemm!` does not accept and for `Vectorized`, and for a workspace of
fewer bytes than the query. `alg` defaults to [`default_algorithm(symm!, A, B, C)`](@ref
default_algorithm), that of `gemm!`.
"""
function symm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix,
               alg::Algorithm=default_algorithm(symm!, A, B, C))
    return symm_checked!(:symm!, Val(false), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         nothing, alg)
end
function symm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm=default_algorithm(symm!, A, B, C))
    return symm_checked!(:symm!, Val(false), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         ws, alg)
end
function hemm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix,
               alg::Algorithm=default_algorithm(hemm!, A, B, C))
    return symm_checked!(:hemm!, Val(true), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         nothing, alg)
end
function hemm!(side::AbstractChar, uplo::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm=default_algorithm(hemm!, A, B, C))
    return symm_checked!(:hemm!, Val(true), side_flag(side), uplo_flag(uplo), α, A, B, β, C,
                         ws, alg)
end

@doc (@doc symm!) hemm!

const SymmKernel = Union{typeof(symm!),typeof(hemm!)}

"""
    SymmetricView{T,H}(A, upper) <: AbstractMatrix{T}

The dense symmetric (`H == false`) or Hermitian (`H == true`) matrix of the
stored triangle of `A`, `upper` or lower, in the compute type `T`, as a
read-only view: an element of the stored triangle is the element of `A`
converted to `T`, an element of the other triangle the stored element at
the transposed position converted to `T` and then conjugated for a
Hermitian view, and the diagonal of a Hermitian view is the real part of
the converted diagonal of `A`. The conversion precedes the conjugation, so
that a component that the storage type cannot negate, such as the smallest
value of a narrow signed integer, takes its value in `T`. The view has the
generic layout, so the drivers of `gemm!` read it by indexing, and the
other triangle of `A` is never read.
"""
struct SymmetricView{T,H,M<:AbstractMatrix} <: AbstractMatrix{T}
    data::M
    upper::Bool
    SymmetricView{T,H}(A::M, upper::Bool) where {T,H,M<:AbstractMatrix} = new{T,H,M}(A, upper)
end
Base.size(S::SymmetricView) = size(S.data)
Base.IndexStyle(::Type{<:SymmetricView}) = IndexCartesian()
Base.@propagate_inbounds function Base.getindex(S::SymmetricView{T,H}, i::Int,
                                                j::Int) where {T,H}
    @boundscheck checkbounds(S, i, j)
    stored = S.upper ? i <= j : i >= j
    a = convert(T, @inbounds stored ? S.data[i, j] : S.data[j, i])
    H || return a
    i == j && return T(real(a))
    return stored ? a : conj(a)
end

# The unpacked driver of gemm! on the view of a stored matrix of the compute
# type with unit-stride columns, as the vector operand (`A`, side 'L') or
# the broadcast operand (`B`, side 'R'): the tiles read the view through a
# `SymmetricPanel`, which gives its values, on the blocks of `kc` steps of
# the dense matrix, so the bits are those of the unpacked gemm! on it. Other
# layouts run the reference loops on the same blocks.
@noinline function gemm_unpacked_blocks!(alg::Unpacked, kc::Int, lay::Layout, fa::OpFlag,
                                         fb::OpFlag, α::DriverScalar, A::SymmetricView{T},
                                         B::AbstractMatrix, β::DriverScalar,
                                         C::AbstractMatrix, m::Int, n::Int,
                                         k::Int) where {T}
    return symmetric_unpacked!(alg, kc, true, fa, fb, α, A, B, β, C, m, n, k)
end
@noinline function gemm_unpacked_blocks!(alg::Unpacked, kc::Int, lay::Layout, fa::OpFlag,
                                         fb::OpFlag, α::DriverScalar, A::StridedMatrix{T},
                                         B::SymmetricView{T}, β::DriverScalar,
                                         C::AbstractMatrix, m::Int, n::Int,
                                         k::Int) where {T}
    return symmetric_unpacked!(alg, kc, false, fa, fb, α, A, B, β, C, m, n, k)
end

function symmetric_unpacked!(::Unpacked{W,R,NR,KU,KB}, kc::Int, left::Bool, fa::OpFlag,
                             fb::OpFlag, α::DriverScalar, A::AbstractMatrix{T},
                             B::AbstractMatrix{T}, β::DriverScalar, C::AbstractMatrix,
                             m::Int, n::Int, k::Int) where {W,R,NR,KU,KB,T}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    S, D = left ? (A, B) : (B, A)
    lc = layout(C)
    if !(layout(S.data, D) isa UnitStride && eltype(S.data) === T) ||
       !(lc isa UnitStride || (lc isa NonUnitStride && !rows_contiguous_by_type(C)))
        reference_blocks!(kc, layout(A, B, C), fa, fb, α, A, B, β, C, m, n, k)
        return nothing
    end
    P = S.data
    GC.@preserve P D C begin
        s = SymmetricPanel{T}(first_address(P), stride(P, 2), S.upper,
                              symmetric_hermitian(S), 1, 1)
        d = ColumnPanel{T}(first_address(D), stride(D, 2))
        a, b = left ? (s, d) : (d, s)
        if lc isa UnitStride
            gemm_unpacked_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), T, kc, fa, fb, α,
                                 a, b, β, ColumnPanel{T}(first_address(C), stride(C, 2)), m,
                                 n, k)
        else
            gemm_unpacked_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), T, kc, fa, fb, α,
                                 a, b, β, ColumnAddress(C), m, n, k)
        end
    end
    return nothing
end
symmetric_hermitian(::SymmetricView{T,H}) where {T,H} = H

# The steps of a tile on a symmetric panel in three ranges, in their order:
# the steps whose elements all lie in the stored triangle, read as a column
# panel of the stored matrix; those whose elements all lie in the other
# triangle, read as a row panel of the stored matrix, the stored rows in
# blocks transposed in registers, conjugated for a Hermitian panel; and the
# steps that cross the diagonal, read through the panel itself. Each range
# continues the accumulators of the one before it, so every element receives
# its steps in order with the values of the panel: the bits of the tile on the
# panel. Side 'L' reads the panel as the vector operand `a`, whose rows are
# the rows of the tile; side 'R' as the broadcast operand `b`, whose columns
# are the columns of the tile.
@inline function gemm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                      form::TileProduct, kc::Int, a::SymmetricPanel{T}, b,
                                      rows::Union{Nothing,Int}) where {W,R,NR,KU,T}
    # The steps p <= lo lie before the first row of the tile, p >= hi after
    # its last one.
    lo = clamp(a.i0 - a.j0, 0, kc)
    hi = clamp(a.i0 + (rows === nothing ? R * W : rows) - a.j0 + 1, lo + 1, kc + 1)
    stored = ColumnPanel{T}(stored_pointer(a, a.i0, a.j0), a.cs)
    other = RowPanel{T,W}(stored_pointer(a, a.j0, a.i0), a.cs)
    oform = T <: Complex && a.herm ? conj_vector(form) : form
    accs = tile_zeros(Val(W), Val(R), Val(NR), T)
    if a.upper
        accs = symmetric_range(Val(W), Val(R), Val(NR), Val(KU), oform, form, accs, other, b,
                               1, lo, rows)
    else
        accs = range_steps(Val(W), Val(R), Val(NR), Val(KU), form, accs, stored, b, 1, lo,
                           rows)
    end
    accs = range_steps(Val(W), Val(R), Val(NR), Val(KU), form, accs, a, b, lo + 1, hi - 1, rows)
    if a.upper
        return range_steps(Val(W), Val(R), Val(NR), Val(KU), form, accs, stored, b, hi, kc,
                           rows)
    end
    return symmetric_range(Val(W), Val(R), Val(NR), Val(KU), oform, form, accs, other, b, hi,
                           kc, rows)
end
@inline function gemm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                      form::TileProduct, kc::Int, a::ColumnPanel{T},
                                      b::SymmetricPanel{T},
                                      rows::Union{Nothing,Int}) where {W,R,NR,KU,T}
    # The steps p <= lo lie before the first column of the tile, p >= hi
    # after its last one.
    lo = clamp(b.j0 - b.i0, 0, kc)
    hi = clamp(b.j0 + NR - b.i0 + 1, lo + 1, kc + 1)
    stored = ColumnPanel{T}(stored_pointer(b, b.i0, b.j0), b.cs)
    other = RowPanel{T,1}(stored_pointer(b, b.j0, b.i0), b.cs)
    accs = tile_zeros(Val(W), Val(R), Val(NR), T)
    herm = T <: Complex && b.herm
    if b.upper
        accs = range_steps(Val(W), Val(R), Val(NR), Val(KU), form, accs, a, stored, 1, lo,
                           rows)
    else
        accs = mirrored_range(Val(W), Val(R), Val(NR), Val(KU), herm, form, accs, a, other, 1,
                              lo, rows)
    end
    accs = range_steps(Val(W), Val(R), Val(NR), Val(KU), form, accs, a, b, lo + 1, hi - 1, rows)
    if b.upper
        return mirrored_range(Val(W), Val(R), Val(NR), Val(KU), herm, form, accs, a, other, hi,
                              kc, rows)
    end
    return range_steps(Val(W), Val(R), Val(NR), Val(KU), form, accs, a, stored, hi, kc, rows)
end
# The range of the other triangle, with the form of its conjugation: for the
# vector operand `oform`, for the broadcast operand the form that conjugates
# it for a Hermitian panel. Functions of their own so that each form compiles
# its range once.
@inline symmetric_range(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, oform::TileProduct,
                        form::TileProduct, accs::Tuple, other::RowPanel, b, p0::Int, p1::Int,
                        rows) where {W,R,NR,KU} =
    range_steps(Val(W), Val(R), Val(NR), Val(KU), oform, accs, other, b, p0, p1, rows)
@inline function mirrored_range(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, herm::Bool,
                                form::TileProduct, accs::Tuple, a, other::RowPanel, p0::Int,
                                p1::Int, rows) where {W,R,NR,KU}
    herm && return range_steps(Val(W), Val(R), Val(NR), Val(KU), conj_broadcast(form), accs,
                               a, other, p0, p1, rows)
    return range_steps(Val(W), Val(R), Val(NR), Val(KU), form, accs, a, other, p0, p1, rows)
end
@inline conj_vector(::TileProduct{CV,CU,SWAP}) where {CV,CU,SWAP} = TileProduct{!CV,CU,SWAP}()
@inline conj_broadcast(::TileProduct{CV,CU,SWAP}) where {CV,CU,SWAP} =
    TileProduct{CV,!CU,SWAP}()

# Steps p0, ..., p1 of the tile from the accumulators `accs`: `KU` steps per
# iteration, and for a row panel of `KB` steps per block, its blocks
# transposed in registers, as `gemm_tile_accumulate` takes them. Not inlined,
# so that each range compiles once per panel and form instead of once per
# triangle in every tile: inlined, the ranges added 43 MB to the image.
@noinline function range_steps(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form::TileProduct,
                             accs::Tuple, a, b, p0::Int, p1::Int, rows) where {W,R,NR,KU}
    p = p0
    while p + KU - 1 <= p1
        for q in 0:(KU - 1)
            accs = gemm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p + q, rows)
        end
        p += KU
    end
    while p <= p1
        accs = gemm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p, rows)
        p += 1
    end
    return accs
end
@noinline function range_steps(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form::TileProduct,
                               accs::Tuple, a::RowPanel{T,KB}, b, p0::Int, p1::Int,
                             rows) where {W,R,NR,KU,T,KB}
    H = min(KB, W)
    p = p0
    if !(H == 1 || (T <: Complex && (R > 1 || W * sizeof(T) > 64 || sizeof(T) >= 16)))
        while p + H - 1 <= p1
            accs = gemm_tile_block(Val(W), Val(H), Val(R), Val(NR), form, accs, a, b, p, rows)
            p += H
        end
    end
    while p <= p1
        accs = gemm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p, rows)
        p += 1
    end
    return accs
end

# The view in the storage type as an operand of the widened unpacked gemm!:
# its stored matrix, read through a converted `SymmetricPanel`.
@inline stored_operand(A::SymmetricView) = A.data
@inline function widened_operand(::Type{S}, A::SymmetricView) where {S}
    P = A.data
    return ConvertedPanel{S}(SymmetricPanel{eltype(P)}(first_address(P), stride(P, 2),
                                                       A.upper, symmetric_hermitian(A), 1,
                                                       1))
end

# The structured packers of the view: the
# micro-panels of a block of the dense matrix from the stored triangle by
# vectors. For a micro-panel of rows (A) or columns (B) in a range, the
# steps of the block fall into three regions: the steps whose elements all
# lie in the stored triangle, packed as the stored matrix with the packer
# of `'N'`; the steps whose elements all lie in the other triangle, packed
# from the transposed positions with the packer of `'T'`, or of `'C'` for a
# Hermitian view, which conjugates; and the steps that cross the diagonal,
# at most one fewer than the rows or columns of the micro-panel, packed one
# element at a time through the view. A partial last micro-panel and a
# stored matrix without unit-stride columns take the element-wise packer
# of the view. Packing copies values, so the bits are those of the dense
# matrix.
mirror_flag(::SymmetricView{T,H}) where {T,H} = H ? ConjTrans() : Trans()
hermitian_diagonal(::SymmetricView{T,H}) where {T,H} = H ? 1 : 0

# One method per real and complex element type, as the packers of a matrix
# are defined, so that the view's method is the more specific one.
pack_a!(::Val{MR}, ::NoTrans, S::SymmetricView{T}, a::Ptr{T}, ic::Int, pc::Int, mb::Int,
        kb::Int) where {MR,T<:Real} = pack_a_view!(Val(MR), S, a, ic, pc, mb, kb)
pack_a!(::Val{MR}, ::NoTrans, S::SymmetricView{T}, a::Ptr{T}, ic::Int, pc::Int, mb::Int,
        kb::Int) where {MR,T<:Complex} = pack_a_view!(Val(MR), S, a, ic, pc, mb, kb)
function pack_a_view!(::Val{MR}, S::SymmetricView{T}, a::Ptr{T}, ic::Int, pc::Int, mb::Int,
                      kb::Int) where {MR,T}
    A = S.data
    vectors = T <: BlasFloat && eltype(A) === T && layout(A) isa UnitStride
    ir = 0
    while ir + MR <= mb && vectors
        base = a + ir * kb * sizeof(T)
        first, last = ic + ir, ic + ir + MR - 1
        # The step ranges, as 0-based offsets from pc: stored, mixed and
        # mirrored, in the order of the steps. The stored region of a
        # Hermitian view stops before the diagonal element of the panel,
        # whose real part the view takes.
        d = hermitian_diagonal(S)
        if S.upper
            stored = (clamp(last - pc + d, 0, kb), kb)
            mirrored = (0, clamp(first - pc, 0, kb))
        else
            stored = (0, clamp(first - pc + 1 - d, 0, kb))
            mirrored = (clamp(last - pc + 1, 0, kb), kb)
        end
        pack_a_steps!(Val(MR), NoTrans(), A, base, first, pc, stored)
        pack_a_steps!(Val(MR), mirror_flag(S), A, base, first, pc, mirrored)
        lo = S.upper ? mirrored[2] : stored[2]
        hi = S.upper ? stored[1] : mirrored[1]
        lo < hi && pack_a_elements!(Val(MR), S, base, first, pc, MR, lo, hi - 1)
        ir += MR
    end
    while ir < mb
        mr = min(MR, mb - ir)
        base = a + ir * kb * sizeof(T)
        pack_a_elements!(Val(MR), S, base, ic + ir, pc, mr, 0, kb - 1)
        pad_a_panel!(Val(MR), T, base, mr, kb)
        ir += MR
    end
    return nothing
end

# The steps q0, ..., q1 - 1 (0-based) of one full micro-panel of MR rows
# from `first` of op(A) with the flag, by vectors.
@inline function pack_a_steps!(::Val{MR}, fa::OpFlag, A::AbstractMatrix{T}, base::Ptr{T},
                               first::Int, pc::Int, (q0, q1)::Tuple{Int,Int}) where {MR,T}
    q1 > q0 || return nothing
    p = base + q0 * MR * sizeof(T)
    if T <: Complex
        pack_a_split_vectors!(Val(MR), fa, A, Ptr{real(T)}(p), first, pc + q0, MR, q1 - q0)
    else
        pack_a_vectors!(Val(MR), fa, A, p, first, pc + q0, MR, q1 - q0)
    end
    return nothing
end
@inline function pack_a_elements!(::Val{MR}, S::SymmetricView{T}, base::Ptr{T}, first::Int,
                                  pc::Int, mr::Int, q0::Int, q1::Int) where {MR,T}
    if T <: Complex
        pack_a_split!(Val(MR), NoTrans(), S, Ptr{real(T)}(base), first, pc, mr, q0, q1)
    else
        pack_a_scalar!(Val(MR), NoTrans(), S, base, first, pc, mr, q0, q1)
    end
    return nothing
end
@inline function pad_a_panel!(::Val{MR}, ::Type{T}, base::Ptr{T}, mr::Int, kb::Int) where {MR,T}
    if T <: Complex
        p = Ptr{real(T)}(base)
        pad_a!(Val(MR), p, 2MR, mr, kb)
        pad_a!(Val(MR), p + MR * sizeof(real(T)), 2MR, mr, kb)
    else
        pad_a!(Val(MR), base, MR, mr, kb)
    end
    return nothing
end

function pack_b!(::Val{NR}, ::NoTrans, S::SymmetricView{T}, b::Ptr{T}, pc::Int, jc::Int,
                 kb::Int, nb::Int) where {NR,T}
    B = S.data
    vectors = T <: BlasFloat && eltype(B) === T && layout(B) isa UnitStride
    jr = 0
    while jr + NR <= nb && vectors
        base = b + jr * kb * sizeof(T)
        first, last = jc + jr, jc + jr + NR - 1
        # op(B)[p, j] = M[p, j]: stored for p <= j (upper) or p >= j (lower),
        # the diagonal element of a Hermitian view through the view.
        d = hermitian_diagonal(S)
        if S.upper
            stored = (0, clamp(first - pc + 1 - d, 0, kb))
            mirrored = (clamp(last - pc + 1, 0, kb), kb)
        else
            stored = (clamp(last - pc + d, 0, kb), kb)
            mirrored = (0, clamp(first - pc, 0, kb))
        end
        pack_b_steps!(Val(NR), NoTrans(), B, base, pc, first, stored)
        pack_b_steps!(Val(NR), mirror_flag(S), B, base, pc, first, mirrored)
        lo = S.upper ? stored[2] : mirrored[2]
        hi = S.upper ? mirrored[1] : stored[1]
        lo < hi && pack_b_scalar!(Val(NR), NoTrans(), S, base, pc, first, NR, lo, hi - 1)
        jr += NR
    end
    while jr < nb
        nr = min(NR, nb - jr)
        base = b + jr * kb * sizeof(T)
        pack_b_scalar!(Val(NR), NoTrans(), S, base, pc, jc + jr, nr, 0, kb - 1)
        pad_b!(Val(NR), base, nr, kb)
        jr += NR
    end
    return nothing
end

@inline function pack_b_steps!(::Val{NR}, fb::OpFlag, B::AbstractMatrix{T}, base::Ptr{T},
                               pc::Int, first::Int, (q0, q1)::Tuple{Int,Int}) where {NR,T}
    q1 > q0 || return nothing
    pack_b_vectors!(Val(NR), fb, B, base + q0 * NR * sizeof(T), pc + q0, first, q1 - q0, NR)
    return nothing
end

function symm_checked!(kernel::Symbol, herm::Val, left::Bool, uplo::UpLo, α::Number,
                       A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    check_arrays(kernel, A, B, C)
    m, n = check_symm_dims(kernel, left, A, B, C)
    k = left ? m : n
    check_symm_algorithm(kernel, alg, A, B, C)
    T = compute_type(alg, A, B, C)
    check_result_type(kernel, T, C, :C)
    αT = convert_scalar(kernel, :α, T, α)
    convert_scalar(kernel, :β, T, β)
    requires_workspace(alg) && ws === nothing && throw_symm_workspace(kernel, alg)
    ws === nothing ||
        check_workspace(kernel, ws,
                        symm_minimum_workspace(kernel, T, left ? 'L' : 'R', m, n, alg))
    # The view converts each element to the compute type before it
    # conjugates it; a real A is symmetric for both kernels. A widened tiled
    # algorithm takes the view in the storage type, whose floating-point
    # conjugation is exact, and converts its elements while it packs them.
    h = eltype(A) <: Real ? Val(false) : herm
    # With a workspace that holds it and the least workspace of `gemm!`, a
    # small order takes the dense matrix of the view; otherwise BySize runs
    # its packed algorithm at every size.
    if ws !== nothing && m > 0 && n > 0 && !exact_zero(αT)
        d = symm_dense_algorithm(alg, A, B, C)
        if d !== nothing && symm_dense(T, A, k, d) &&
           length(ws) >= symm_dense_bytes(T, k) + gemm_minimum_workspace(T, m, n, k, d)
            symm_dense!(h, left, uplo isa Upper, α, A, B, β, C, ws, d, k)
            return C
        end
    end
    p = ws === nothing ? alg : symm_packed(alg, A, B, C)
    V = p isa WidenedTiled ? eltype(A) : T
    M = SymmetricView{V,h === Val(true)}(A, uplo isa Upper)
    if left
        gemm_checked!(NoTrans(), NoTrans(), α, M, B, β, C, ws, p)
    else
        gemm_checked!(NoTrans(), NoTrans(), α, B, M, β, C, ws, p)
    end
    return C
end

# The algorithm of a call with a workspace: the packed algorithm of a
# `BySize`, plain or widened, and of the `BySize` of `Tuned`. The unpacked
# driver reads the other triangle of the view one element at a time, while
# the structured packers read both triangles by vectors; the two drivers of
# `BySize` run the same blocks of `kc` steps, so the bits are those of
# `BySize` without a workspace. At order 32 a Float64 product took 1.8 μs
# packed, 4.4 μs unpacked and 48 μs in the reference loops.
symm_packed(alg::Algorithm, arrays...) = alg
symm_packed(alg::BySize, arrays...) = alg.packed
symm_packed(alg::Widened{F,<:BySize}, arrays...) where {F} = Widened{F}(alg.inner.packed)
symm_packed(::Tuned, ::Type{T}) where {T} = symm_packed(tuned_algorithm(T), T)
symm_packed(::Tuned, A::AbstractMatrix, B::AbstractMatrix, C::AbstractMatrix) =
    symm_packed(tuned_algorithm(A, B, C), A, B, C)

# The dense matrix of the view: for a plain `BySize`, or the `BySize` of
# `Tuned`, a BLAS type, an `A` of the compute type with unit-stride columns
# and an order of at most `SYMM_DENSE_PANELS` times the rows of the
# micro-panel of the packed tile, 4 for a real type and 2 for a complex one,
# whose dense matrix takes at most `SYMM_DENSE_BYTES`, the product is that
# of `gemm!` with `BySize` on the dense matrix in the workspace, which gives
# the bits of the packed driver: packing copies values. The packers of the
# view take the steps of each micro-panel that cross the diagonal one
# element at a time, all of them for an order of at most the rows of the
# micro-panel, while the dense matrix takes blocks by vectors, and `BySize`
# then chooses its driver by its thresholds. On a Xeon W-2145, with 64
# columns of `B`, these orders took 0.34 to 0.95 times as long, the least
# for the tiles of 32 and 64 rows of the AVX-512 profile; beyond them the
# copy cost more than the steps across the diagonal, by up to a fifth, and
# the default complex tiles of 4 and 8 rows gained nothing.
const SYMM_DENSE_BYTES = 256 * 1024
const SYMM_DENSE_PANELS = (real=4, complex=2)
symm_dense_algorithm(alg::BySize, arrays...) = alg
symm_dense_algorithm(::Tuned, A::AbstractMatrix, B::AbstractMatrix, C::AbstractMatrix) =
    symm_dense_algorithm(tuned_algorithm(A, B, C), A, B, C)
symm_dense_algorithm(::Tuned, ::Type{T}) where {T} = symm_dense_algorithm(tuned_algorithm(T), T)
symm_dense_algorithm(::Algorithm, arrays...) = nothing
@inline symm_dense(::Type{T}, A::AbstractMatrix, k::Int, alg::BySize) where {T} =
    T <: BlasFloat && eltype(A) === T && layout(A) isa UnitStride && symm_dense_order(T, k, alg)
@inline symm_dense_order(::Type{T}, k::Integer, alg::BySize) where {T} =
    is_blas_type(T) && 0 < k <= symm_dense_max_order(T, alg)
symm_dense_max_order(::Type{T}, alg::BySize) where {T} =
    min((T <: Complex ? SYMM_DENSE_PANELS.complex : SYMM_DENSE_PANELS.real) *
        panel_rows(alg.packed), isqrt(SYMM_DENSE_BYTES ÷ sizeof(T)))
panel_rows(::Packed{W,R}) where {W,R} = W * R
# The dense matrix at a 64-byte boundary.
symm_dense_bytes(::Type{T}, k::Integer) where {T} = Int(k) * Int(k) * sizeof(T) + 63

@noinline function symm_dense!(::Val{H}, left::Bool, upper::Bool, α::Number,
                               A::AbstractMatrix{T}, B::AbstractMatrix, β::Number,
                               C::AbstractMatrix, ws::Workspace, alg::BySize,
                               k::Int) where {H,T}
    D, rest = workspace_buffer(T, ws, k, k)
    GC.@preserve ws A begin
        symm_mirror!(Val(H), upper, ColumnAddress(D), ColumnAddress(A), k)
    end
    if left
        gemm_checked!(NoTrans(), NoTrans(), α, D, B, β, C, rest, alg)
    else
        gemm_checked!(NoTrans(), NoTrans(), α, B, D, β, C, rest, alg)
    end
    return nothing
end

# D = the matrix of `SymmetricView{T,H}` of the triangle of `a` of order k,
# by the blocks of `copy_transposed!`: each block of the stored triangle is
# copied and its transpose, conjugated for a Hermitian view, stored at the
# transposed position; a diagonal block takes
# the stored lanes of its columns and the others from its transpose, with
# the real part of the diagonal for a Hermitian view. The loads are masked
# to the stored triangle and the order, so the other triangle is not read.
function symm_mirror!(::Val{H}, upper::Bool, d::ColumnAddress{T}, a::ColumnAddress{T},
                      k::Int) where {H,T}
    P = DEFAULT_VECTOR_BYTES ÷ sizeof(T)
    symm_mirror!(Val(P), Val(H), upper, d, a, k)
    return nothing
end
function symm_mirror!(::Val{P}, ::Val{H}, upper::Bool, d::ColumnAddress{T},
                      a::ColumnAddress{T}, k::Int) where {P,H,T}
    jb = 1
    while jb <= k
        nj = min(P, k - jb + 1)
        symm_mirror_diagonal!(Val(P), Val(H), upper, d, a, jb, nj)
        ib = upper ? 1 : jb + P
        while upper ? ib < jb : ib <= k
            ni = min(P, k - ib + 1)
            symm_mirror_block!(Val(P), Val(H), d, a, ib, jb, ni, nj)
            ib += P
        end
        jb += P
    end
    return nothing
end
# The block of rows ib, ... and columns jb, ... of the stored triangle, ni ×
# nj, and its transpose at the transposed position.
@inline function symm_mirror_block!(::Val{P}, ::Val{H}, d::ColumnAddress{T},
                                    a::ColumnAddress{T}, ib::Int, jb::Int, ni::Int,
                                    nj::Int) where {P,H,T}
    cols = block_columns(Val(P), a, ib, jb, ni, nj)
    rows = block_lanes(Val(P), T) < ni
    for c in 1:nj
        block_store!(Val(P), d, cols[c], ib, jb + c - 1, rows)
    end
    ts = block_transpose(Val(P), cols)
    lanes = block_lanes(Val(P), T) < nj
    for r in 1:ni
        block_store!(Val(P), d, block_conj(Val(H), ts[r]), jb, ib + r - 1, lanes)
    end
    return nothing
end
# The diagonal block from row and column jb, nj × nj.
@inline function symm_mirror_diagonal!(::Val{P}, ::Val{H}, upper::Bool, d::ColumnAddress{T},
                                       a::ColumnAddress{T}, jb::Int, nj::Int) where {P,H,T}
    ls = block_lanes(Val(P), T)
    rows = ls < nj
    cols = ntuple(Val(P)) do c
        @inline
        stored = upper ? ls <= c - 1 : ls >= c - 1
        block_load(Val(P), a, jb, jb + c - 1, block_mask(c <= nj, rows & stored))
    end
    ts = block_transpose(Val(P), cols)
    for c in 1:nj
        stored = upper ? ls <= c - 1 : ls >= c - 1
        v = vifelse(stored, cols[c], block_conj(Val(H), ts[c]))
        block_store!(Val(P), d, mirror_real_diagonal(Val(H), v, ls == c - 1), jb, jb + c - 1,
                     rows)
    end
    return nothing
end
# The real part of the diagonal element of a Hermitian view, in the lanes
# of `m`: a zero imaginary lane.
@inline mirror_real_diagonal(::Val{false}, v::Vec, m) = v
@inline mirror_real_diagonal(::Val{true}, v::Vec{N,F}, m) where {N,F} =
    vifelse(m & Vec{N,Bool}(ntuple(iseven, Val(N))), zero(v), v)

# The size of C, with B of that size and A square of the order of the side.
function check_symm_dims(kernel::Symbol, left::Bool, A::AbstractMatrix, B::AbstractMatrix,
                         C::AbstractMatrix)
    m, n = size(C)
    k = left ? m : n
    (size(A) == (k, k) && size(B) == (m, n)) ||
        throw_symm_dims(kernel, left, size(A), size(B), size(C))
    return m, n
end
@noinline throw_symm_dims(kernel::Symbol, left::Bool, sa, sb, sc) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]), C has size $(sc[1]) × $(sc[2]); A must be " *
                            "square with the " * (left ? "rows" : "columns") *
                            " of B and C, and B and C must have the same size"))
@noinline throw_symm_workspace(kernel::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel: $(nameof(typeof(alg))) needs a workspace of symm_workspace_size bytes"))

# The algorithms of gemm! except `Vectorized`, checked under the kernel's
# name; `Tuned` resolves in gemm!.
check_symm_algorithm(::Symbol, alg::ReferenceAlgorithm, arrays::AbstractArray...) =
    check_reference_elements(alg, arrays...)
check_symm_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize},
                     arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
check_symm_algorithm(kernel::Symbol, alg::WidenedTiled, arrays::AbstractArray...) =
    check_tiled(kernel, compute_type(alg, arrays...), arrays...)
check_symm_algorithm(::Symbol, ::Tuned, arrays::AbstractArray...) = nothing
check_symm_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

# The dimensions of the workspace query of symm! and hemm!, checked under its
# name before the query of gemm! sees them.
function check_symm_query_dims(m::Integer, n::Integer)
    (m >= 0 && n >= 0) || throw_named_workspace_dims(:symm_workspace_size, :m => m, :n => n)
    return nothing
end

# The workspace of the packed driver that a call with a workspace runs, the
# least it accepts; a byte count that does not fit Int raises the error of
# `kernel`, the kernel or the query.
symm_minimum_workspace(kernel::Symbol, ::Type{T}, side::AbstractChar, m::Integer,
                       n::Integer, alg::Algorithm) where {T} =
    symm_packed_bytes(kernel, T, m, n, side_flag(side) ? m : n, symm_packed(alg, T))
symm_packed_bytes(kernel::Symbol, ::Type{T}, m::Integer, n::Integer, k::Integer,
                  alg::Algorithm) where {T} = product_workspace_size(kernel, T, m, n, k, alg)
symm_packed_bytes(kernel::Symbol, ::Type{T}, m::Integer, n::Integer, k::Integer,
                  alg::Widened) where {T} =
    symm_packed_bytes(kernel, widened(alg, T), m, n, k, alg.inner)

"""
    symm_workspace_size(T, side, m, n[, alg]) -> Int

The number of bytes of workspace that `symm!` and `hemm!` with the
algorithm `alg` can use for `B` and `C` of size `m × n` and `A` of the
order of the side `'L'` or `'R'` in the compute type `T`:
[`gemm_workspace_size`](@ref)`(T, m, n, k, alg)` with `k` the order of `A`,
whose rules apply with the checks of `symm!`, except that for a
[`BySize`](@ref) it is that of its packed algorithm at every size, which
the kernels run when they have a workspace, and for a small order also
covers the dense matrix of `A` with the workspace of `gemm!` on it, which
the kernels use when the workspace holds them. The packed algorithm's
size is the least a call accepts, including with `Fast()`. Widened calls
do not reserve the dense copy. A widened `BySize`, including the one that
`Widened{F}(Fast())` selects, and a widened `Packed` run the widened packed
driver with a workspace. A widened `BySize` without a workspace and a
widened `Unpacked` run the widened unpacked tiles, or the widened reference
loops for a stored matrix without unit-stride columns, and
`Widened{F}(Reference())` runs the widened reference loops; the query
gives 0 bytes for a widened `Unpacked` and for `Widened{F}(Reference())`.
"""
function symm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm=default_gemm(T)) where {T}
    left = side_flag(side)
    check_symm_query_dims(m, n)
    check_symm_algorithm(:symm!, alg, NoElements{T}())
    k = left ? m : n
    bytes = symm_minimum_workspace(:symm_workspace_size, T, side, m, n, alg)
    d = symm_dense_algorithm(alg, T)
    (d === nothing || m == 0 || n == 0 || !symm_dense_order(T, k, d)) && return bytes
    return max(bytes, symm_dense_bytes(T, k) + gemm_workspace_size(T, m, n, k, d))
end

default_algorithm(::SymmKernel, ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) =
    Reference()
default_algorithm(::SymmKernel, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

# The depth and the underflow weight of gemm! with the order of A as the
# inner dimension.
rounding_depth(::SymmKernel, alg::Algorithm, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(gemm!, alg, T, m, n, k)
underflow_weight(::SymmKernel, alg::Algorithm, ::Type{T}, α::Number, m::Integer, n::Integer,
                 k::Integer) where {T<:Number} = underflow_weight(gemm!, alg, T, α, m, n, k)
storage_roundings(::SymmKernel, alg::Widened, m::Integer, n::Integer, k::Integer) =
    storage_roundings(gemm!, alg, m, n, k)
