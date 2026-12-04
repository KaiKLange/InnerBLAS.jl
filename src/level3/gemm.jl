"""
    InnerBLAS.gemm!(transA, transB, α, A, B, β, C[, ws][, alg]) -> C
    InnerBLAS.gemm!(α, opA, opB, β, C[, ws][, alg]) -> C

Overwrite `C` with `α*op(A)*op(B) + β*C`.

Flags `'N'`, `'T'` and `'C'` select the stored matrix, transpose and adjoint;
lowercase is accepted. The wrapper form accepts matrices and their
`transpose` or `adjoint` wrappers with the same arithmetic as the flag form.
Conjugation without transposition is unsupported.

The compute type `T` promotes the element types of `A`, `B` and `C`. Real
scalars convert to `real(T)` and complex scalars to `T`. After conversion,
`β == 0` prevents reads of `C`; `α == 0` or a zero inner dimension scales
`C` by `β` without reading `A` or `B`. An empty output is untouched.
`C` must not alias either input.

[`Reference`](@ref) and [`Unpacked`](@ref) accumulate each inner product
from zero in increasing inner-index order with explicit `fma`, then store
`α*s + β*C[i,j]` in the order of [`gemv!`](@ref). Register tiles group
independent sums without changing that order. Unit-stride operands use the
tiled driver; other layouts use strided stores or reference loops as needed.

[`Packed`](@ref) requires a byte workspace and applies the same arithmetic
one `kc`-sized inner block at a time. [`BySize`](@ref) selects packed or
unpacked access with the same inner blocks, so supplying a workspace does
not change its bits. These algorithms match Reference when `kc >= k`;
otherwise their blockwise accumulation defines a different association.
A call without an algorithm runs [`Fast`](@ref). The reproducible default for arrays of one BLAS element type is BySize with the default
register tile, row blocks, [`GEMM_THRESHOLDS`](@ref) and
`kc = PROFILE_KC = 256`; other types use Reference. See
[`default_algorithm`](@ref).

[`Vectorized{W,U}`](@ref Vectorized) uses `W` independent inner-product
chains over the whole inner dimension. It reduces lanes with the `hsum`
tree, adds the scalar remainder, and stores as `gemv!`. With `op(B) = Bᴴ`,
it conjugates the sum and exchanges the conjugation of `op(A)`. This
association differs from Reference; `U` only groups independent outputs.
It is useful for small outputs with long inner dimensions.

[`Widened{F}`](@ref Widened) over Unpacked, Packed or BySize computes in
`promote_type(F, T)` and rounds each inner block's store to the storage
type of `C`. It supports Float16, ComplexF16 and narrower BLAS storage
types, plus BFloat16 with `F = Float32`. [`Fast`](@ref) permits the
alternative associations described by that policy.

A call without an algorithm and without a workspace takes the workspace of
its task ([`task_workspace`](@ref)) from `TASK_WORKSPACE_WORK` elementary
products for arrays of one BLAS type, and then runs as the call with a
workspace does. Creating or growing the vector can allocate. To avoid this
cost, pass a sufficient workspace and a concrete algorithm at the call site.

On x86-64, a call without an algorithm can run `Fast()` with a second tile
for 32 registers of 64 bytes. Its use depends on the measured gain and the
shape rules of [`PLAIN_WIDE_TILE`](@ref). Both tiles give the same bits. The first call
without an algorithm and without a workspace of a process, for each BLAS
element type, runs the timing and allocates its operands; a call with a
workspace never times. Supplying an algorithm bypasses this tile decision.

Size the optional workspace with [`gemm_workspace_size`](@ref), using the
promoted array element type, dimensions and algorithm. It must be exclusive to the
call and must not alias any operand. Algorithms that do not need it ignore
it. A missing workspace for Packed or a short supplied workspace raises an
`ArgumentError` before output is written.

Raises `DimensionMismatch` for incompatible sizes, and `ArgumentError` for
invalid flags, offset axes, nonconcrete element types, unsupported algorithms,
a complex scalar with a nonzero imaginary part in a real computation, or
an output type that cannot represent the kind of result.
"""
function gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, alg::Algorithm)
    return gemm_flag_b!(op_flag(transA, eltype(A)), transB, α, A, B, β, C, nothing, alg)
end
function gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix)
    a, b = plain_scalar(:gemm!, :α, α, A, B, C), plain_scalar(:gemm!, :β, β, A, B, C)
    plain_gemm_wide(plain_transposed(transA), plain_transposed(transB),
                    plain_inner(transA, A), A, B, C, true) &&
        return gemm_wide!(eltype(C), transA, transB, a, A, B, b, C)
    return gemm!(transA, transB, a, A, B, b, C, PLAIN_FAST)
end
function gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace)
    a, b = plain_scalar(:gemm!, :α, α, A, B, C), plain_scalar(:gemm!, :β, β, A, B, C)
    plain_gemm_wide(plain_transposed(transA), plain_transposed(transB),
                    plain_inner(transA, A), A, B, C, false) &&
        return gemm_wide!(eltype(C), transA, transB, a, A, B, b, C, ws)
    return gemm!(transA, transB, a, A, B, b, C, ws, PLAIN_FAST)
end
function gemm!(transA::AbstractChar, transB::AbstractChar, α::Number, A::AbstractMatrix,
               B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm)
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
               C::AbstractMatrix, alg::Algorithm)
    fa, A = unwrap_op(opA)
    fb, B = unwrap_op(opB)
    return gemm_checked!(fa, fb, α, A, B, β, C, nothing, alg)
end
function gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number,
               C::AbstractMatrix)
    a = plain_scalar(:gemm!, :α, α, opA, opB, C)
    b = plain_scalar(:gemm!, :β, β, opA, opB, C)
    plain_gemm_wide(plain_transposed(opA), plain_transposed(opB), plain_inner(opA), opA, opB,
                    C, true) &&
        return gemm_wide!(eltype(C), a, opA, opB, b, C)
    return gemm!(a, opA, opB, b, C, PLAIN_FAST)
end
function gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number,
               C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:gemm!, :α, α, opA, opB, C)
    b = plain_scalar(:gemm!, :β, β, opA, opB, C)
    plain_gemm_wide(plain_transposed(opA), plain_transposed(opB), plain_inner(opA), opA, opB,
                    C, false) &&
        return gemm_wide!(eltype(C), a, opA, opB, b, C, ws)
    return gemm!(a, opA, opB, b, C, ws, PLAIN_FAST)
end
function gemm!(α::Number, opA::AbstractMatrix, opB::AbstractMatrix, β::Number,
               C::AbstractMatrix, ws::Workspace, alg::Algorithm)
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
    return gemm_run!(fa, fb, αT, A, B, βT, C, ws, alg, m, n, k, T)
end

# The call after the checks of the entry point and of the workspace, with the
# scalars converted to the compute type `T`: the quick paths and the kernel.
# The `Fast` overload (`src/fast_level3.jl`) checks once and calls it.
@inline function gemm_run!(fa::OpFlag, fb::OpFlag, αT::Number, A::AbstractMatrix,
                           B::AbstractMatrix, βT::Number, C::AbstractMatrix,
                           ws::Union{Workspace,Nothing}, alg::Algorithm, m::Int, n::Int,
                           k::Int, ::Type{T}) where {T}
    # Views and matrices in a workspace run on canonical matrices
    # (`runs_canonical`), so that they share one compiled driver.
    if runs_canonical(A, B, C)
        GC.@preserve A B C begin
            a, b, c = canonical_matrix(A), canonical_matrix(B), canonical_matrix(C)
            gemm_arrays!(fa, fb, αT, a, b, βT, c, ws, alg, m, n, k, T)
        end
    else
        gemm_arrays!(fa, fb, αT, A, B, βT, C, ws, alg, m, n, k, T)
    end
    return C
end

# The body of `gemm_run!` on the arrays that it passes.
function gemm_arrays!(fa::OpFlag, fb::OpFlag, αT::Number, A::AbstractMatrix,
                      B::AbstractMatrix, βT::Number, C::AbstractMatrix,
                      ws::Union{Workspace,Nothing}, alg::Algorithm, m::Int, n::Int,
                      k::Int, ::Type{T}) where {T}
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
([`BySize`](@ref)); the query does not see strides, so a product that packs
only by the strides of its operands ([`StrideThreshold`](@ref)) needs the
workspace of the packed algorithm, as the query without dimensions gives.
It is 0 for the reference and the unpacked algorithms. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm of `gemm!` for arrays of element type `T`. A call
with a workspace smaller than that of `mc` rows raises an `ArgumentError`. Negative dimensions
raise an `ArgumentError`, as does a size that exceeds `typemax(Int)`, and
an algorithm that `gemm!` rejects for arrays of element type `T` raises the
`ArgumentError` of `gemm!`.
"""
gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer) where {T} =
    plain_gemm_bytes(alg -> gemm_workspace_size(T, m, n, k, alg), T)
function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                             alg::Algorithm) where {T}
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

# Concrete native GEMM algorithms: the reference algorithms
# (`ReferenceAlgorithm`); `Vectorized`, `Unpacked`, `Packed` and `BySize` for
# one BLAS element type; and `Widened{F}` over `Unpacked`, `Packed` or
# `BySize` for the arrays of `check_tiled`. An entry point calls this before its quick paths, so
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
