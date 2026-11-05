"""
    InnerBLAS.gemm!(transA, transB, α, A, B, β, C[, ws][, alg]) -> C
    InnerBLAS.gemm!(α, opA, opB, β, C[, ws][, alg]) -> C

Overwrite `C` with `α*op(A)*op(B) + β*C`.

In the first form `transA` and `transB` are BLAS characters: `'N'` for the
matrix as stored, `'T'` for its transpose and `'C'` for its adjoint;
lowercase letters are accepted. In the second form `opA` and `opB` are
matrices or `transpose` and `adjoint` wrappers of them. Both forms compute
the same result with the same operations.

The kernel computes in `T`, the promotion of the element types of `A`, `B`
and `C`. `α` and `β` are each converted to `real(T)` if real and to `T`
otherwise. `Reference` and `Unpacked` accumulate each inner product from zero
in increasing inner-index order with explicit `fma`, then store
`α*s + β*C[i,j]` in the order used by `gemv!`. `Packed` and `BySize` apply
that evaluation to blocks of `kc` inner steps, as described below.

With `β == 0` after conversion, `C` is written without being read, so NaN or
uninitialized values in `C` do not propagate. If the inner dimension is zero
or `α == 0`, the result is `β*C` and `A` and `B` are not read. If `C` is
empty, nothing is read or written. `C` must not alias `A` or `B`.

Raises a `DimensionMismatch` if the sizes do not fit, and an `ArgumentError`
for an invalid flag, for arrays with offset axes or with element types that
are not concrete, for conjugation without transposition, for a complex scalar
with a nonzero imaginary part when `T` is real, and for a `C` that cannot hold
values of `T` (`check_result_type`), for an unsupported algorithm, and for
`Packed` without a workspace. `alg` defaults to
[`default_algorithm(gemm!, A, B, C)`](@ref default_algorithm): for arrays of
one BLAS element type, [`BySize`](@ref) with the budget tile, one vector of 64
bytes by 6 columns for a real type and, for a complex type, vectors of 32
bytes of real and of imaginary parts by 6 columns (`narrow_width`), which
reads the rows of `A` in the blocks of `:default` in
[`GEMM_ROW_BLOCK_BYTES`](@ref), `kc = PROFILE_KC = 256`, and the thresholds of `:default` in
[`GEMM_THRESHOLDS`](@ref); [`Reference`](@ref) otherwise.

The default packs the large products of a call with a workspace `ws`, a
`Vector{UInt8}` or a `Memory{UInt8}`, or a range view of either, with at least
[`gemm_workspace_size`](@ref)`(T, m, n, k)` bytes, which an `ArgumentError`
requires before anything is written. The workspace must be exclusive to the
call and must not alias `A`, `B` or `C`. Selection uses the element-type and
operand-form entries of [`GEMM_THRESHOLDS`](@ref).
Without a workspace it computes unpacked, with the
same bits: the bits of the reference kernel applied to blocks of 256 steps of
the inner dimension, the reference kernel itself for `k <= 256`.

[`Unpacked`](@ref) gives the bits of the reference kernel for every tile.
Unit-stride columns of `A`, `B` and `C` take register tiles for every pair of
flags. A transposed vector operand uses row loads, with blocks transposed in
registers where the tile supports them; a strided `C` whose rows are not
contiguous takes the same tiles, which load and store its elements one at a
time; other layouts run the loops of the reference kernel.
[`Packed{W,R,NR,KU}`](@ref Packed)`(mc, kc, nc)` copies the operands into
micro-panels in a workspace that it requires and adds blocks of `kc` steps
of the inner dimension to `C`, which gives the bits of the reference kernel
applied block by block, and the reference kernel itself when `kc` is at
least the inner dimension; it takes the tiles for every strided `C`.
[`Vectorized{W,U}`](@ref Vectorized) computes each element as `gemv!` with
`'T'` or `'C'` computes an element, with other bits: the inner product of
row `i` of `op(A)` with column `j` of `op(B)` over the whole inner dimension
in `W` lanes by `fma`, the lanes summed by a tree of halves (`hsum`), the
steps after the last full vector added one at a time from zero to that sum,
and `α*s + β*C[i,j]` stored as `gemv!` stores it; for `op(B) = Bᴴ` the
conjugate of that sum with the conjugation of `op(A)` exchanged. `U`
elements of a column take the lanes together, which changes the speed only.
Each element runs `W` independent chains where the tiles run one, so it
suits outputs smaller than a tile with a long inner dimension, most with
`op(A)` transposed, whose rows are contiguous; on a Xeon W-2145 a Float64
product of one element and `k = 4096` with `op(A)` transposed took about
one seventh of the time of the default, and 4 × 4 elements one seventh.
[`Widened{F}`](@ref Widened) over `Unpacked`, `Packed` or `BySize` computes
in `promote_type(F, T)` for arrays of `Float16`, `ComplexF16` or a BLAS
type narrower than the compute type, and of `BFloat16` with `F = Float32`,
converting the operands while it packs or loads them, and rounds each
block's store into `C`.
A call with another algorithm accepts a workspace and does not use it.
"""
function gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix,
               alg::Algorithm=default_algorithm(gemm!, A, B, C))
    return gemm_flag_b!(op_flag(transA, eltype(A)), transB, α, A, B, β, C, nothing, alg)
end
function gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm=default_algorithm(gemm!, A, B, C))
    return gemm_flag_b!(op_flag(transA, eltype(A)), transB, α, A, B, β, C, ws, alg)
end

# The flags one at a time: a call with both of them, each one of three types,
# has nine combinations. Resolving one flag per call keeps each union split
# to three alternatives and avoids dynamic dispatch in the checked entry point.
gemm_flag_b!(fa::OpFlag, transB::AbstractChar, α::Number, A::AbstractMatrix,
             B::AbstractMatrix, β::Number, C::AbstractMatrix,
             ws::Union{Workspace,Nothing}, alg::Algorithm) =
    gemm_checked!(fa, op_flag(transB, eltype(B)), α, A, B, β, C, ws, alg)

function gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number,
               C::AbstractMatrix, alg::Algorithm=default_algorithm(gemm!, opA, opB, C))
    fa, A = unwrap_op(opA)
    fb, B = unwrap_op(opB)
    return gemm_checked!(fa, fb, α, A, B, β, C, nothing, alg)
end
function gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number,
               C::AbstractMatrix, ws::Workspace,
               alg::Algorithm=default_algorithm(gemm!, opA, opB, C))
    fa, A = unwrap_op(opA)
    fb, B = unwrap_op(opB)
    return gemm_checked!(fa, fb, α, A, B, β, C, ws, alg)
end

# The checks of the entry point before the workspace: the arrays, the
# dimensions, the algorithm when it is known, the compute type, the result
# type and the scalars, which it returns converted. The `Tuned` overload
# (`src/tuned.jl`) runs them before it resolves the algorithm.
function gemm_entry(fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix,
                    B::AbstractMatrix, β::Number, C::AbstractMatrix,
                    alg::Union{Algorithm,Nothing})
    check_arrays(:gemm!, A, B, C)
    m, n, k = check_gemm_dims(fa, fb, A, B, C)
    alg === nothing || check_gemm_algorithm(alg, A, B, C)
    T = alg === nothing ? compute_type(A, B, C) : compute_type(alg, A, B, C)
    check_result_type(:gemm!, T, C, :C)
    αT = convert_scalar(:gemm!, :α, T, α)
    βT = convert_scalar(:gemm!, :β, T, β)
    return (m, n, k, T, αT, βT)
end

function gemm_checked!(fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix,
                       B::AbstractMatrix, β::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    m, n, k, T, αT, βT = gemm_entry(fa, fb, α, A, B, β, C, alg)
    requires_workspace(alg) && ws === nothing && throw_no_workspace(alg)
    ws === nothing || check_workspace(:gemm!, ws, gemm_minimum_workspace(T, m, n, k, alg))
    (m == 0 || n == 0) && return C
    if k == 0 || exact_zero(αT)
        scale_columns!(alg, C, βT, m, n)
        return C
    end
    gemm_kernel!(alg, layout(A, B, C), fa, fb, driver_scalar(alg, T, αT), A, B,
                 driver_scalar(alg, T, βT), C, m, n, k, ws)
    return C
end

# The algorithms of `gemm!` that run only with a workspace.
requires_workspace(::Algorithm) = false
requires_workspace(::Packed) = true
requires_workspace(::Widened{F,<:Packed}) where {F} = true

@noinline throw_no_workspace(alg::Algorithm) =
    throw(ArgumentError("gemm!: $(nameof(typeof(alg))) needs a workspace of gemm_workspace_size bytes"))

"""
    gemm_workspace_size(T, m, n, k[, alg]) -> Int

The number of bytes of workspace that `gemm!` with the algorithm `alg` needs
for `op(A)` of size `m × k` and `op(B)` of size `k × n` in the compute type
`T`. For [`Packed{W,R,NR,KU}`](@ref Packed)`(mc, kc, nc)`, the packed block of
`op(A)`, `min(r, m)` rows rounded up to a multiple of `R W` by `min(kc, k)`
columns, and the packed block of `op(B)`, `min(kc, k)` rows by `min(nc, n)`
columns rounded up to a multiple of `NR`, each at a 64-byte boundary, so
with 63 bytes of slack each. `r` is `mc`, and for `k < kc` and
`min(nc, n) >= PACKED_WIDE_COLUMNS` (96) the largest multiple of `R W`, at
least `mc`, whose `k` columns hold no more than the `mc kc` elements of a
block of `kc` columns, so that the query never exceeds the one for
`k >= kc`. A call also accepts a workspace with `min(mc, m)` rows
in the block of `op(A)`, and packs as many rows at a time as the workspace
holds; the rows change the speed only. For [`BySize`](@ref), that of its packed
algorithm for a product that takes it with some pair of flags, and 0
otherwise, or the copy of `op(A)` with 63 bytes of slack when that is
larger and a product with `op(A)` transposed and `op(B) = B` copies it
([`BySize`](@ref)); 0 for the reference and the unpacked algorithms. `alg` defaults
to the default algorithm of `gemm!` for arrays of element type `T`. A call
with a workspace smaller than that of `mc` rows raises an `ArgumentError`. Negative dimensions
raise an `ArgumentError`, as does a size that exceeds `typemax(Int)`, and
an algorithm that `gemm!` rejects for arrays of element type `T` raises the
`ArgumentError` of `gemm!`.
"""
function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                             alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0 && k >= 0) || throw_gemm_workspace_dims(m, n, k)
    check_gemm_algorithm(alg, NoElements{T}())
    bytes = product_workspace_size(:gemm_workspace_size, T, m, n, k, alg, Val(true))
    alg isa BySize && return max(bytes, copy_a_bytes(alg, T, m, n, k))
    return bytes
end

# The least workspace that a call of `gemm!` with `alg` accepts, that of the
# packed driver for the products that take it: a `BySize` call also copies a
# small transposed `op(A)` when the workspace holds it, which the query
# includes.
gemm_minimum_workspace(::Type{T}, m::Integer, n::Integer, k::Integer,
                       alg::Algorithm) where {T} =
    product_workspace_size(:gemm!, T, m, n, k, alg)
gemm_minimum_workspace(::Type{T}, m::Integer, n::Integer, k::Integer,
                       alg::Widened) where {T} =
    gemm_minimum_workspace(widened(alg, T), m, n, k, alg.inner)

# The caller checks its own dimensions and supplies its public name for errors.
# With `Val(true)`, the block of op(A) of `gemm!` for products with fewer than
# `kc` steps (`gemm_packed_lengths`), and otherwise the least workspace.
function product_workspace_size(kernel::Symbol, ::Type{T}, m::Integer, n::Integer,
                                k::Integer, alg::Algorithm,
                                rows::Val=Val(false)) where {T}
    alg isa BySize &&
        return packs_some(alg, m, n, k) ?
               product_workspace_size(kernel, T, m, n, k, alg.packed, rows) : 0
    alg isa Packed || return 0
    a, b = rows === Val(true) ? gemm_packed_lengths(alg, m, n, k) :
           packed_lengths(alg, m, n, k)
    # Each length is at most 2^126, so the sum below is checked one by one.
    (a <= typemax(Int) && b <= typemax(Int)) || throw_product_workspace_overflow(kernel)
    total = (a + b) * sizeof(T) + 2 * 63
    total <= typemax(Int) || throw_product_workspace_overflow(kernel)
    return Int(total)
end

@noinline throw_product_workspace_overflow(kernel::Symbol) =
    throw(ArgumentError("$kernel: workspace byte count must fit Int"))

@noinline throw_gemm_workspace_dims(m, n, k) =
    throw(ArgumentError("gemm_workspace_size: m, n and k must be nonnegative and the " *
                        "size must fit Int; got m = $m, n = $n, k = $k"))

# The numbers of elements of the packed blocks of op(A) and op(B), as Int128:
# min(mc, m) rows rounded up to MR and min(nc, n) columns rounded up to NR, by
# min(kc, k) steps (`block_elements`).
function packed_lengths(alg::Packed{W,R,NR}, m::Integer, n::Integer,
                        k::Integer) where {W,R,NR}
    depth = Int128(min(alg.kc, k))
    return (block_elements(AColumns(), Int128(min(alg.mc, m)), R * W, depth),
            block_elements(BRows(), Int128(min(alg.nc, n)), NR, depth))
end
# Those of `gemm!`, whose block of op(A) for fewer than `kc` steps and at
# least `PACKED_WIDE_COLUMNS` columns holds the rows of `packed_rows`.
function gemm_packed_lengths(alg::Packed{W,R,NR}, m::Integer, n::Integer,
                             k::Integer) where {W,R,NR}
    la, lb = packed_lengths(alg, m, n, k)
    (k > 0 && min(alg.nc, n) >= PACKED_WIDE_COLUMNS) || return (la, lb)
    depth = Int128(min(alg.kc, k))
    rows = Int128(min(packed_rows(alg, min(alg.kc, k)), m))
    return (max(la, block_elements(AColumns(), rows, R * W, depth)), lb)
end

"""
    check_gemm_dims(fa, fb, A, B, C) -> (m, n, k)

Raise a `DimensionMismatch` unless `op(A)` is `m × k`, `op(B)` is `k × n` and
`C` is `m × n`, and return `(m, n, k)`.
"""
function check_gemm_dims(fa::OpFlag, fb::OpFlag, A::AbstractMatrix, B::AbstractMatrix,
                         C::AbstractMatrix)
    m, k = op_size(fa, A)
    kb, n = op_size(fb, B)
    k == kb && size(C) == (m, n) && return (m, n, k)
    throw_gemm_dims((m, k), (kb, n), size(C))
end

@noinline throw_gemm_dims(sa, sb, sc) =
    throw(DimensionMismatch("gemm!: op(A) has size $(sa[1]) × $(sa[2]), op(B) has size " *
                            "$(sb[1]) × $(sb[2]), C has size $(sc[1]) × $(sc[2])"))

# Concrete native GEMM algorithms: `Reference`, and `Vectorized`, `Unpacked`,
# `Packed` and `BySize` for one BLAS element type. An entry point calls this before its quick paths, so
# that an unsupported algorithm raises an error for empty arrays as well.
check_gemm_algorithm(alg::ReferenceAlgorithm, arrays::AbstractArray...) =
    check_reference_elements(alg, arrays...)
check_gemm_algorithm(::Union{Vectorized,Unpacked,Packed,BySize}, arrays::AbstractArray...) =
    check_vectorized(:gemm!, arrays...)
check_gemm_algorithm(alg::WidenedTiled, arrays::AbstractArray...) =
    check_tiled(:gemm!, compute_type(alg, arrays...), arrays...)
check_gemm_algorithm(alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(:gemm!, alg)

# The quick path: `C = β*C` column by column (`scale_output!`), by the
# elementwise kernels of `Vectorized` for the tiled algorithms; results do not
# depend on their parameters.
@noinline function scale_columns!(alg::Algorithm, C::AbstractMatrix, β::Number, m::Int, n::Int)
    loop = scale_algorithm(alg)
    for j in 1:n
        scale_output!(loop, kernel_view(C, :, j), β, m)
    end
    return nothing
end
scale_algorithm(alg::ReferenceAlgorithm) = alg
scale_algorithm(alg::Vectorized) = alg
scale_algorithm(::Union{Unpacked{W},Packed{W}}) where {W} = Vectorized{W,2}()
scale_algorithm(alg::BySize) = scale_algorithm(alg.unpacked)
scale_algorithm(::Widened{F,<:Union{Vectorized,Unpacked,Packed,BySize}}) where {F} =
    Widened{F}(Reference())

"""
    gemm_kernel!(alg, layout, fa, fb, α, A, B, β, C, m, n, k[, ws])

Overwrite nonempty `C` of size `m × n` with `α*op(A)*op(B) + β*C` for an inner
dimension `k >= 1` and nonzero `α`, where `fa` and `fb` give `op`, and `α` and
`β` are converted to the compute type. With `β == 0` it must not read `C`.
`ws` is a checked workspace of `gemm_workspace_size` bytes or `nothing`.
Methods are defined per algorithm; an algorithm without a workspace has a
method without `ws`.
"""
function gemm_kernel! end
gemm_kernel!(alg::Union{ReferenceAlgorithm,Unpacked}, lay::Layout, fa::OpFlag, fb::OpFlag, α,
             A::AbstractMatrix, B::AbstractMatrix, β, C::AbstractMatrix, m::Int,
             n::Int, k::Int, ws::Union{Workspace,Nothing}) =
    gemm_kernel!(alg, lay, fa, fb, α, A, B, β, C, m, n, k)
