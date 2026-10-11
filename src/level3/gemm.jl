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
otherwise, and the kernel computes with the converted values. Each element
of `C` is the inner product of a row of `op(A)` and a column of `op(B)`,
accumulated from zero in the order of the inner index with explicit `fma`,
and then stored as `α*s + β*C[i, j]`, as `gemv!` computes each element of
its output.

With `β == 0` after conversion, `C` is written without being read, so NaN or
uninitialized values in `C` do not propagate. If the inner dimension is zero
or `α == 0`, the result is `β*C` and `A` and `B` are not read. If `C` is
empty, nothing is read or written. `C` must not alias `A` or `B`.

Raises a `DimensionMismatch` if the sizes do not fit, and an `ArgumentError`
for an invalid flag, for arrays with offset axes or with element types that
are not concrete, for conjugation without transposition, for a complex scalar
with a nonzero imaginary part when `T` is real, and for a `C` that cannot hold
values of `T` (`check_result_type`). `alg` defaults to
[`default_algorithm(gemm!, A, B, C)`](@ref default_algorithm): for arrays of
one BLAS element type, [`BySize`](@ref) with the budget tile, one vector of 64
bytes by 6 columns for a real type and, for a complex type, vectors of 32
bytes of real and of imaginary parts by 6 columns (`narrow_width`), which
reads the rows of `A` in the blocks of `:default` in
[`GEMM_ROW_BLOCK_BYTES`](@ref), `kc = PROFILE_KC = 256`, and the thresholds of `:default` in
[`GEMM_THRESHOLDS`](@ref); [`Reference`](@ref) otherwise.

The default packs the large products of a call with a workspace `ws`, a
`Vector{UInt8}` or a range view of one with at least
[`gemm_workspace_size`](@ref)`(T, m, n, k)` bytes, which an `ArgumentError`
requires before anything is written, by thresholds that depend on the type
and the flags: in Float64, with `op(A) = A`, from 24 rows and 16 columns of
`C` and `64^3` multiply-adds; with `op(A)` transposed and `op(B) = B`, from
12 rows, 8 columns and `16^3` multiply-adds; with both transposed, from 32
columns and 16 rows of `C`. Without a workspace it computes unpacked, with the
same bits: the bits of the reference kernel applied to blocks of 256 steps of
the inner dimension, the reference kernel itself for `k <= 256`.

[`Unpacked`](@ref) gives the bits of the reference kernel for every tile.
Unit-stride columns of `A`, `B` and `C` take register tiles for every pair of
flags, `transpose(A)*B` at 1.2 to 1.4 times the time of `A*B` for a real
type, because it reads the rows of `A` in blocks transposed in registers;
other layouts run
the loops of the reference kernel. [`Packed{W,R,NR,KU}`](@ref
Packed)`(mc, kc, nc)` copies the operands into micro-panels in a workspace
that it requires and adds blocks of `kc` steps of the inner dimension to
`C`, which gives the bits of the reference kernel applied block by block,
and the reference kernel itself when `kc` is at least the inner dimension.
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
# has nine combinations, more than Julia splits, and allocated; one call per
# flag splits three.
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

function gemm_checked!(fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix,
                       B::AbstractMatrix, β::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    check_arrays(:gemm!, A, B, C)
    m, n, k = check_gemm_dims(fa, fb, A, B, C)
    check_gemm_algorithm(alg, A, B, C)
    T = compute_type(A, B, C)
    check_result_type(:gemm!, T, C, :C)
    αT = convert_scalar(:gemm!, :α, T, α)
    βT = convert_scalar(:gemm!, :β, T, β)
    alg isa Packed && ws === nothing && throw_no_workspace(alg)
    ws === nothing || check_workspace(:gemm!, ws, gemm_workspace_size(T, m, n, k, alg))
    (m == 0 || n == 0) && return C
    if k == 0 || iszero(αT)
        scale_columns!(alg, C, βT, m, n)
        return C
    end
    gemm_kernel!(alg, layout(A, B, C), fa, fb, driver_scalar(alg, T, αT), A, B,
                 driver_scalar(alg, T, βT), C, m, n, k, ws)
    return C
end

@noinline throw_no_workspace(alg::Algorithm) =
    throw(ArgumentError("gemm!: $alg needs a workspace of gemm_workspace_size bytes"))

"""
    gemm_workspace_size(T, m, n, k[, alg]) -> Int

The number of bytes of workspace that `gemm!` with the algorithm `alg` needs
for `op(A)` of size `m × k` and `op(B)` of size `k × n` in the compute type
`T`. For [`Packed{W,R,NR}`](@ref Packed)`(mc, kc, nc)`, the packed block of
`op(A)`, `min(mc, m)` rows rounded up to a multiple of `R W` by `min(kc, k)`
columns, and the packed block of `op(B)`, `min(kc, k)` rows by `min(nc, n)`
columns rounded up to a multiple of `NR`, each at a 64-byte boundary, so
with 63 bytes of slack each. For [`BySize`](@ref), that of its packed
algorithm for a product that takes it with some pair of flags, and 0
otherwise; 0 for other
algorithms. `alg` defaults to the default algorithm of `gemm!` for arrays of
element type `T`. A call with a smaller workspace raises an `ArgumentError`.
Negative dimensions raise an `ArgumentError`, as does a size that exceeds
`typemax(Int)`.
"""
function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                             alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0 && k >= 0) || throw_gemm_workspace_dims(m, n, k)
    alg isa BySize &&
        return packs_some(alg, m, n, k) ? gemm_workspace_size(T, m, n, k, alg.packed) : 0
    alg isa Packed || return 0
    a, b = packed_lengths(alg, m, n, k)
    # Each length is at most 2^126, so the sum below is checked one by one.
    (a <= typemax(Int) && b <= typemax(Int)) || throw_gemm_workspace_dims(m, n, k)
    total = (a + b) * sizeof(T) + 2 * 63
    total <= typemax(Int) || throw_gemm_workspace_dims(m, n, k)
    return Int(total)
end

@noinline throw_gemm_workspace_dims(m, n, k) =
    throw(ArgumentError("gemm_workspace_size: m, n and k must be nonnegative and the " *
                        "size must fit Int; got m = $m, n = $n, k = $k"))

# The numbers of elements of the packed blocks of op(A) and op(B), as Int128.
function packed_lengths(alg::Packed{W,R,NR}, m::Integer, n::Integer,
                        k::Integer) where {W,R,NR}
    MR = R * W
    rows = cld(Int128(min(alg.mc, m)), MR) * MR
    cols = cld(Int128(min(alg.nc, n)), NR) * NR
    depth = Int128(min(alg.kc, k))
    return (rows * depth, depth * cols)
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

# The algorithms of `gemm!`: `Reference`, and `Unpacked` for arrays of one
# BLAS element type. An entry point calls this before its quick paths, so
# that an unsupported algorithm raises an error for empty arrays as well.
check_gemm_algorithm(::Reference, arrays::AbstractArray...) = nothing
check_gemm_algorithm(::Union{Unpacked,Packed,BySize}, arrays::AbstractArray...) =
    check_vectorized(:gemm!, arrays...)
check_gemm_algorithm(alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(:gemm!, alg)

# The quick path: `C = β*C` column by column (`scale_output!`), by the
# elementwise kernels of `Vectorized` for `Unpacked`, whose results do not
# depend on their parameters.
function scale_columns!(alg::Algorithm, C::AbstractMatrix, β::Number, m::Int, n::Int)
    loop = scale_algorithm(alg)
    for j in 1:n
        scale_output!(loop, view(C, :, j), β, m)
    end
    return nothing
end
scale_algorithm(alg::Reference) = alg
scale_algorithm(::Union{Unpacked{W},Packed{W}}) where {W} = Vectorized{W,2}()
scale_algorithm(alg::BySize) = scale_algorithm(alg.unpacked)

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
gemm_kernel!(alg::Union{Reference,Unpacked}, lay::Layout, fa::OpFlag, fb::OpFlag, α,
             A::AbstractMatrix, B::AbstractMatrix, β, C::AbstractMatrix, m::Int,
             n::Int, k::Int, ws::Union{Workspace,Nothing}) =
    gemm_kernel!(alg, lay, fa, fb, α, A, B, β, C, m, n, k)
