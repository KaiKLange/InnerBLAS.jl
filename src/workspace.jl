# Caller-owned scratch memory. A kernel that needs scratch memory takes a
# unit-stride vector of bytes and has a companion function
# `<kernel>_workspace_size(T, dims..., params)` that returns a sufficient length
# in bytes, including optional copies where documented. The mandatory length
# is checked before use. Sizes include `align - 1` bytes per aligned buffer,
# so a buffer of the queried length works at any address.

"""
    Workspace

Byte-vector storage for workspace: a `Vector{UInt8}` or a `Memory{UInt8}`, or
a range view of either. `check_workspace` requires one-based axes and stride
one before use.
"""
const Workspace = Union{Vector{UInt8},Memory{UInt8},
                        SubArray{UInt8,1,Vector{UInt8},<:Tuple{AbstractRange},true},
                        SubArray{UInt8,1,Memory{UInt8},<:Tuple{AbstractRange},true}}

"""
    TASK_WORKSPACE_WORK = 262144

Work threshold for borrowing task-local scratch in Level 3 kernels on arrays
of one BLAS element type. GEMM counts `m*n*k` products. Triangle products
use eight times this threshold. See [`task_workspace`](@ref).
"""
const TASK_WORKSPACE_WORK = 262144

"""
    task_workspace(bytes) -> Vector{UInt8}

Return the workspace of the current task with at least `bytes` bytes. The
vector lives in the task's local storage, is created on first use and grows
when a call needs more; it never shrinks, so a task keeps the largest size it
used. Each task has its own vector, so concurrent callers do not share it.

The level 3 kernels with an optional workspace (`gemm!`, `symm!`, `hemm!`,
`syrk!`, `herk!`, `gemmt!`, `syr2k!`, `her2k!`, `trsm!`, `trmm!`, `potrf!`,
`getrf!`, `geqrf!`, `trtri!`, `potri!`, `potrs!` and `getrs!`), called
without a workspace and without an algorithm or with [`Fast`](@ref) on arrays
of one BLAS type, take this vector when their work reaches
`TASK_WORKSPACE_WORK`, eight times that for the products on a triangle, and
then run with the acquired workspace. So does a call of `symm!`, `hemm!`,
`syrk!`, `herk!`, `gemmt!`, `syr2k!`, `her2k!`, `trsm!` or `trmm!` with
[`Widened{F}`](@ref Widened)`(Fast())` on arrays of one BLAS type that the
widening keeps, which runs the selection of `Fast`. First use creates the vector, and
a call that exceeds its current capacity can allocate again. A supplied
workspace bypasses task-local storage. Code that holds the vector must not call
such a kernel while it uses the vector.

`symm!` and `hemm!` with unprofiled `Fast` also borrow below that work, on
`Matrix` operands and, on AArch64, on strided matrices with row stride two.
On `Matrix` operands on x86-64 they borrow from order 8 of the symmetric matrix
(12 for Float32 on the right) when the other dimension of the product is at
least that order, and from order 12 when it is at least half the order. On
other architectures they borrow for square products from order 16 on the
left, and on the right from 24 for Float32, 48 for ComplexF32 and 16 for
Float64 and ComplexF64. On AArch64, unprofiled Fast also borrows from
order 16 when the other dimension reaches twice the order for dense matrices,
or half the order for three strided matrices with row stride two.
"""
@noinline function task_workspace(bytes::Integer)
    ws = get!(() -> UInt8[], task_local_storage(), :InnerBLAS_task_workspace)::Vector{UInt8}
    length(ws) < bytes && resize!(ws, bytes)
    return ws
end
# Whether a product of `work` elementary products takes the task's workspace.
@inline task_work(m::Integer, n::Integer, k::Integer,
                   least::Integer=TASK_WORKSPACE_WORK) =
    Float64(m) * Float64(n) * Float64(k) >= least
# The products on a triangle take the workspace from eight times the work:
# below, their unpacked forms are faster (order 96: 1.1 to 1.2 times).
const TASK_WORKSPACE_TRIANGLE_WORK = 8 * TASK_WORKSPACE_WORK
"""
    check_workspace(kernel::Symbol, ws, required::Integer)

Require one-based axes, stride one and at least `required` bytes. Raise an
`ArgumentError` for invalid axes, stride or insufficient space. A kernel calls this before
writing its output or workspace.
"""
function check_workspace(kernel::Symbol, ws::Workspace, required::Integer)
    Base.has_offset_axes(ws) && throw_workspace_axes(kernel)
    stride(ws, 1) == 1 || throw_workspace_stride(kernel)
    length(ws) >= required && return nothing
    throw_workspace_size(kernel, length(ws), required)
end

@noinline throw_workspace_axes(kernel::Symbol) =
    throw(ArgumentError("$kernel: workspace must have one-based axes"))
@noinline throw_workspace_stride(kernel::Symbol) =
    throw(ArgumentError("$kernel: workspace must have stride one"))
@noinline function throw_workspace_size(kernel::Symbol, available::Integer, required::Integer)
    throw(ArgumentError("$kernel: workspace has $available bytes, " *
                        "$required are required"))
end

"""
    bytes_product(factors...) -> Int128

The product of nonnegative integer factors of a byte count, capped at
`2^63`, one more than `typemax(Int)`: each factor is capped before its
conversion to `Int128`, so a factor of any `Integer` type, such as a
`BigInt` beyond `Int128`, converts without an `InexactError`, and each
multiplication is checked, so a count of extreme dimensions exceeds
`typemax(Int)`, which the queries reject, instead of wrapping around, and a
sum of a few capped terms does not overflow `Int128`.
"""
@inline function bytes_product(a::Integer, b::Integer...)
    # Queries need only distinguish representable byte counts from overflow.
    # Capping before conversion also accepts dimensions wider than Int128.
    cap = Int128(1) << 63
    r = Int128(min(a, cap))
    for x in b
        r, o = mul_with_overflow_128(r, Int128(min(x, cap)))
        (o || r > cap) && return cap
    end
    return r
end

# Multiply Int128 dimensions without overflow. Magnitudes at most 2^63
# produce a magnitude at most 2^126, so this common case can use ordinary
# multiplication. Larger operands require Base's checked multiplication.
@inline function mul_with_overflow_128(x::Int128, y::Int128)
    c = Int128(1) << 63
    (-c <= x <= c && -c <= y <= c) && return (x * y, false)
    return Base.Checked.mul_with_overflow(x, y)
end

"""
    aligned_offset(p::UInt, align::Integer) -> Int

The number of bytes from address `p` to the next multiple of `align`, which must
be a power of two. The result is between `0` and `align - 1`.
"""
function aligned_offset(p::UInt, align::Integer)
    ispow2(align) || throw(ArgumentError("alignment must be a power of two, got $align"))
    # Unsigned wraparound computes the distance even at an aligned address.
    return Int((-p) & UInt(align - 1))
end


# The `m × n` matrix of `T` on the bytes of the workspace from `offset`, as
# a `CanonicalMatrix` with the leading dimension `m`, the operand type of the
# drivers, so that a matrix in the workspace shares their compiled
# instances with matrices and views. Every caller places it at a 64-byte
# boundary or at a multiple of the size of `T` after one; the components are
# aligned (`aligned_by_type`). The caller keeps `ws` alive with
# `GC.@preserve` while the matrix is used.
@inline function workspace_matrix(::Type{T}, ws::Workspace, offset::Int, m::Int,
                                  n::Int) where {T}
    # The byte workspace holds bits types only; another type, such as
    # BigFloat, whose arithmetic allocates on every operation, takes an
    # array of its own.
    isbitstype(T) || return zeros(T, m, n)
    checkbounds(ws, (offset + 1):(offset + m * n * sizeof(T)))
    p = Ptr{T}(pointer(ws, firstindex(ws)) + offset)
    UInt(p) % Base.datatype_alignment(T) == 0 || throw_workspace_alignment(T)
    return canonical_matrix(p, m, n, m)
end

@noinline throw_workspace_alignment(::Type{T}) where {T} =
    throw(ArgumentError("a matrix of $T in the workspace is not aligned to its components"))

# A matrix W, k × n of the compute type, at the first 64-byte
# boundary of the workspace, and the rest of the workspace after it.
@inline function workspace_buffer(::Type{T}, ws::Workspace, k::Int, n::Int) where {T}
    isbitstype(T) || return (zeros(T, k, n), ws)
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
    W = workspace_matrix(T, ws, offset, k, n)
    return (W, view(ws, (offset + k * n * sizeof(T) + 1):lastindex(ws)))
end

# Non-bits intermediates own typed storage outside the byte workspace.
@inline intermediate_bytes(T, m, n) = isbitstype(T) ? bytes_product(m, n, sizeof(T)) + 63 : Int128(0)
