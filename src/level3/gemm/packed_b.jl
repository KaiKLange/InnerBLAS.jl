# A packed operand of `gemm!` that outlives a call: `op(B)` copied once into
# caller-owned bytes in the micro-panels of a `Packed` algorithm, for the
# products of many calls with the same `B`, from one task or from several.
#
# Layout: the blocks of the packed driver, `nc` columns by `kc` steps, in the
# order in which the driver reads them, the blocks of `kc` steps of each
# block of columns one after the other. A block of `nb` columns and `kb`
# steps holds `kb` rows of `cld(nb, NR) NR` elements, the micro-panels of `NR`
# columns stored by rows with zeros in the missing columns, exactly as
# `pack_b!` writes them into the workspace of a call. The first block starts
# at the first 64-byte boundary of the bytes when they are packed; the
# operand stores that offset, so a copy of the bytes at another address, such
# as one by `deepcopy`, reads the blocks at the same offset. The tiles load
# the blocks without alignment requirements.

"""
    PackedB

Read-only packed snapshot of the `k × n` operand `op(B)` for repeated
[`gemm!`](@ref) calls. Create it with [`pack_b`](@ref), then pass it to
`gemm!(transA, α, A, PB, β, C, ws)` in place of `B` and its flag.

The object retains its Packed algorithm, dimensions and caller-owned byte
buffer; it does not retain the source matrix. Changes to B do not affect
it. Keep the buffer unchanged while the snapshot is used. Multiple calling
threads may share the snapshot when their outputs and workspaces are
separate. Its element type is the storage type of B.
"""
struct PackedB{T,P<:Packed,S<:Workspace}
    alg::P
    buffer::S
    offset::Int
    k::Int
    n::Int
    PackedB{T}(alg::P, buffer::S, offset::Int, k::Int,
               n::Int) where {T,P<:Packed,S<:Workspace} =
        new{T,P,S}(alg, buffer, offset, k, n)
end

Base.eltype(::Type{<:PackedB{T}}) where {T} = T
Base.size(B::PackedB) = (B.k, B.n)

"""
    packed_b_size(T, k, n[, alg]) -> Int

The number of bytes that [`pack_b`](@ref) needs for `op(B)` of size `k × n`
and element type `T` with the algorithm [`Packed`](@ref) `alg`: `k` rows of
the `n` columns, each block of `nc` columns rounded up to a multiple of `NR`,
with 63 bytes of slack for the alignment of the first block. `alg` defaults
to the packed algorithm of the default of `gemm!` for `T`. Negative
dimensions, a size that exceeds `typemax(Int)`, and an element type for
which `gemm!` rejects `alg` raise an `ArgumentError`.
"""
function packed_b_size(::Type{T}, k::Integer, n::Integer,
                       alg::Packed=default_packed(:packed_b_size, T)) where {T}
    (k >= 0 && n >= 0) || throw_packed_b_dims(k, n)
    check_gemm_algorithm(alg, NoElements{T}())
    (iszero(k) || iszero(n)) && return 63
    max(k, n) <= typemax(Int) || throw_product_workspace_overflow(:packed_b_size)
    total = sat_add(sat_mul(packed_b_elements(alg, Int128(k), Int128(n)), sizeof(T)), 63)
    total <= typemax(Int) || throw_product_workspace_overflow(:packed_b_size)
    return Int(total)
end

@noinline throw_packed_b_dims(k, n) =
    throw(ArgumentError("packed_b_size: k and n must be nonnegative and the size must " *
                        "fit Int; got k = $k, n = $n"))

# The packed algorithm of the default of `gemm!`, which a BLAS type has.
function default_packed(kernel::Symbol, ::Type{T}) where {T}
    d = default_gemm(T)
    d isa BySize && return d.packed
    throw(ArgumentError("$kernel: the packed algorithm needs a BLAS element type, got $T"))
end

# The elements of the packed blocks: k rows of each block of columns rounded
# up to NR, as `Int128`, saturated at `typemax(Int128)` (`sat_mul`).
function packed_b_elements(alg::Packed{W,R,NR}, k::Integer, n::Integer) where {W,R,NR}
    nc = Int128(alg.nc)
    columns = sat_add(sat_mul(Int128(fld(n, nc)), cld(nc, NR) * NR), cld(rem(n, nc), NR) * NR)
    return sat_mul(Int128(k), columns)
end

# The offset in elements of the block of columns from `jc` and steps from `pc`.
@inline function packed_b_offset(alg::Packed{W,R,NR}, k::Int, jc::Int, pc::Int,
                                 nb::Int) where {W,R,NR}
    return fld(jc - 1, alg.nc) * k * (cld(alg.nc, NR) * NR) + (pc - 1) * (cld(nb, NR) * NR)
end

# The byte offset of the first block of a packed operand in `buffer`, the
# first 64-byte boundary, and the address of the block at a stored offset.
@inline packed_offset(buffer::Workspace) = aligned_offset(UInt(pointer(buffer)), 64)
@inline packed_pointer(::Type{T}, buffer::Workspace, offset::Int) where {T} =
    Ptr{T}(pointer(buffer) + offset)

# The bytes of a packed operand must still hold its blocks: a buffer that
# shrank after the packing raises an `ArgumentError`.
function check_packed_buffer(kernel::Symbol, buffer::Workspace, offset::Int, required::Int)
    0 <= offset < 64 || throw(ArgumentError("$kernel: packed offset must be in 0:63"))
    Base.has_offset_axes(buffer) && throw_workspace_axes(kernel)
    stride(buffer, 1) == 1 || throw_workspace_stride(kernel)
    length(buffer) >= required && return nothing
    throw_packed_buffer(kernel, length(buffer), required)
end
@noinline throw_packed_buffer(kernel::Symbol, available::Int, required::Int) =
    throw(ArgumentError("$kernel: the buffer of the packed operand has $available bytes, " *
                        "$required are required"))

"""
    InnerBLAS.pack_b(transB, B, buffer[, alg]) -> PackedB

Copy `op(B)`, `k × n`, into `buffer` in the micro-panels that `gemm!` with
the algorithm [`Packed`](@ref) `alg` reads, and return the
[`PackedB`](@ref) that [`gemm!`](@ref)`(transA, α, A, PB, β, C, ws)` takes in
place of `B` and `transB`. `transB` is `'N'`, `'T'` or `'C'`; the packing
conjugates the elements for `'C'`, which is exact. `buffer` is a
`Vector{UInt8}`, a `Memory{UInt8}` or a range view of either with at least
[`packed_b_size`](@ref)`(T, k, n, alg)` bytes, which an `ArgumentError`
requires before anything is written. `alg` defaults to the packed algorithm
of the default of `gemm!` for the element type `T` of `B`, which must be
one of the four BLAS types. [`Fast`](@ref) selects the same packed default
once, including in `packed_b_size`, and the returned operand retains it
for every execution.

The packed operand holds `buffer`, not `B`: later changes of `B` do not
reach it, and it is valid while `buffer` is not written, by the caller or
as the workspace or output of another call. Calls of `gemm!` only read it,
so any number of them, on any threads, can share it. It records the offset
of the blocks in `buffer`, so a copy, such as one by `deepcopy`, is valid
at any address.
"""
function pack_b(transB::AbstractChar, B::AbstractMatrix, buffer::Workspace,
                alg::Packed=default_packed(:pack_b, eltype(B)))
    check_arrays(:pack_b, B)
    T = eltype(B)
    fb = op_flag(transB, T)
    check_gemm_algorithm(alg, B)
    k, n = op_size(fb, B)
    check_vectorized_length(:pack_b, k)
    check_vectorized_length(:pack_b, n)
    check_workspace(:pack_b, buffer, packed_b_size(T, k, n, alg))
    offset = packed_offset(buffer)
    GC.@preserve B buffer pack_b_blocks!(alg, fb, B, packed_pointer(T, buffer, offset), k, n)
    return PackedB{T}(alg, buffer, offset, k, n)
end

function pack_b_blocks!(alg::Packed{W,R,NR}, fb::OpFlag, B::AbstractMatrix{T}, b::Ptr{T},
                        k::Int, n::Int) where {W,R,NR,T}
    jc = 1
    while jc <= n
        nb = min(alg.nc, n - jc + 1)
        pc = 1
        while pc <= k
            kb = min(alg.kc, k - pc + 1)
            pack_b!(Val(NR), fb, B, b + packed_b_offset(alg, k, jc, pc, nb) * sizeof(T), pc,
                    jc, kb, nb)
            pc += kb
        end
        jc += nb
    end
    return nothing
end

"""
    gemm_workspace_size(PB::PackedB, m) -> Int

The number of bytes of workspace that [`gemm!`](@ref)`(transA, α, A, PB, β,
C, ws)` needs for `op(A)` with `m` rows: the packed block of `op(A)` of the
algorithm of `PB`, `min(mc, m)` rows rounded up to a multiple of `R W` by
`min(kc, k)` steps, with 63 bytes of slack for its alignment.
"""
function gemm_workspace_size(B::PackedB{T}, m::Integer) where {T}
    m >= 0 || throw_gemm_workspace_dims(m, B.n, B.k)
    la, _ = packed_lengths(B.alg, m, B.n, B.k)
    total = la * sizeof(T) + 63
    total <= typemax(Int) || throw_product_workspace_overflow(:gemm_workspace_size)
    return Int(total)
end

"""
    InnerBLAS.gemm!(transA, α, A, PB::PackedB, β, C, ws) -> C

Overwrite `C` with `α*op(A)*op(B) + β*C` for the operand `op(B)` that
[`pack_b`](@ref) packed into `PB`, with the algorithm of `PB`. The result
is that of `gemm!(transA, transB, α, A, B, β, C, ws, alg)` with the `B`,
`transB` and `alg` of the packing, bit for bit, with its quick paths:
`β == 0` writes `C` without reading it, and `α == 0` or `k == 0` gives
`β*C` without reading `A` or `PB`. `A`, `C` and `PB` must have one element
type, `T`; `α` and `β` are converted as in `gemm!`. The workspace holds the
packed blocks of `op(A)` only, [`gemm_workspace_size`](@ref)`(PB, m)`
bytes, and must be exclusive to the call; `PB` is only read. A strided `C`
whose rows are not contiguous takes the register tiles, which load and store
its elements one at a time; a `C` of another layout takes the loops of the
reference kernel on the same blocks of `kc` steps, reading `PB` element by
element; both give the same bits.

Raises a `DimensionMismatch` unless `op(A)` is `m × k` and `C` is `m × n`
for the `k × n` operand of `PB`, and an `ArgumentError` for an invalid
flag, for arrays with offset axes, for an element type of `A` or `C` other
than that of `PB`, for a complex scalar with a nonzero imaginary part when
`T` is real, for a workspace of fewer bytes than the query, and for a
buffer of `PB` of fewer bytes than [`packed_b_size`](@ref).
"""
function gemm!(transA::AbstractChar, α::Number, A::AbstractMatrix, B::PackedB, β::Number,
               C::AbstractMatrix, ws::Workspace)
    return gemm_packed_b_checked!(op_flag(transA, eltype(A)), α, A, B, β, C, ws)
end

function gemm_packed_b_checked!(fa::OpFlag, α::Number, A::AbstractMatrix, B::PackedB{T},
                                β::Number, C::AbstractMatrix, ws::Workspace) where {T}
    check_arrays(:gemm!, A, C)
    check_written(:gemm!, C)
    m, k = op_size(fa, A)
    n = B.n
    (k == B.k && size(C) == (m, n)) || throw_gemm_dims((m, k), (B.k, n), size(C))
    (eltype(A) === T && eltype(C) === T) || throw_packed_b_type(T, eltype(A), eltype(C))
    αT = convert_scalar(:gemm!, :α, T, α)
    βT = convert_scalar(:gemm!, :β, T, β)
    alg = B.alg
    check_workspace(:gemm!, ws, gemm_workspace_size(B, m))
    check_packed_buffer(:gemm!, B.buffer, B.offset, packed_b_size(T, B.k, n, alg))
    (m == 0 || n == 0) && return C
    if k == 0 || exact_zero(αT)
        scale_columns!(alg, C, βT, m, n)
        return C
    end
    αd, βd = driver_scalar(alg, T, αT), driver_scalar(alg, T, βT)
    GC.@preserve A B C ws begin
        b = packed_pointer(T, B.buffer, B.offset)
        lc = layout(C)
        if lc isa UnitStride
            a = Ptr{T}(first(workspace_buffers(ws)))
            c = ColumnPanel{T}(first_address(C), stride(C, 2))
            gemm_packed_b!(alg, fa, tile_scalar(T, αd), A, b, tile_scalar(T, βd), c, a, m, n,
                           k)
        elseif lc isa NonUnitStride && !rows_contiguous_by_type(C)
            a = Ptr{T}(first(workspace_buffers(ws)))
            gemm_packed_b!(alg, fa, tile_scalar(T, αd), A, b, tile_scalar(T, βd),
                           ColumnAddress(C), a, m, n, k)
        else
            P = PackedBMatrix(alg, b, k, n)
            reference_blocks!(alg.kc, layout(A, P, C), fa, NoTrans(), αd, A, P, βd, C, m, n, k)
        end
    end
    return C
end

@noinline throw_packed_b_type(T::Type, TA::Type, TC::Type) =
    throw(ArgumentError("gemm!: A has element type $TA and C has $TC; both must have the " *
                        "element type $T of the packed operand"))

# The loops of `gemm_packed!` with the blocks of op(B) read in place.
function gemm_packed_b!(alg::Packed{W,R,NR,KU}, fa::OpFlag, α, A::AbstractMatrix{T},
                        b0::Ptr{T}, β, c::Union{ColumnPanel{T},ColumnAddress{T}},
                        a::Ptr{T}, m::Int, n::Int,
                        k::Int) where {W,R,NR,KU,T}
    MR = R * W
    jc = 1
    while jc <= n
        nb = min(alg.nc, n - jc + 1)
        for (pc, kb, βp) in ProductBlocks(k, alg.kc, β, tile_scalar(T, one(real(T))))
            b = b0 + packed_b_offset(alg, k, jc, pc, nb) * sizeof(T)
            ic = 1
            while ic <= m
                mb = min(alg.mc, m - ic + 1)
                pack_a!(Val(MR), fa, A, a, ic, pc, mb, kb)
                gemm_macro!(Val(W), Val(R), Val(NR), Val(KU), kb, α, a, b, βp, c, ic, jc,
                            mb, nb)
                ic += mb
            end
        end
        jc += nb
    end
    return nothing
end

# The packed operand as a matrix, element by element, for the loops of the
# reference kernel: element (p, j) lies in the block of its columns and
# steps, in the micro-panel of its column, at row p of the block.
struct PackedBMatrix{T,P<:Packed} <: AbstractMatrix{T}
    alg::P
    p::Ptr{T}
    k::Int
    n::Int
end
Base.size(P::PackedBMatrix) = (P.k, P.n)
@inline function Base.getindex(P::PackedBMatrix{T,<:Packed{W,R,NR}}, p::Int,
                               j::Int) where {T,W,R,NR}
    @boundscheck checkbounds(P, p, j)
    alg = P.alg
    jc = fld(j - 1, alg.nc) * alg.nc + 1
    pc = fld(p - 1, alg.kc) * alg.kc + 1
    nb = min(alg.nc, P.n - jc + 1)
    kb = min(alg.kc, P.k - pc + 1)
    jj = j - jc
    offset = packed_b_offset(alg, P.k, jc, pc, nb) + fld(jj, NR) * NR * kb +
             (p - pc) * NR + rem(jj, NR)
    return unsafe_load(P.p, offset + 1)
end
