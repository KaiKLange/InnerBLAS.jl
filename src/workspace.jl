# Caller-owned scratch memory. A kernel that needs scratch memory takes a
# unit-stride vector of bytes and has a companion function
# `<kernel>_workspace_size(T, dims..., params)` that returns the required length
# in bytes. The required length includes `align - 1` bytes per buffer, so any
# buffer of that length works at any address.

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
`2^63`, one more than `typemax(Int)`: each multiplication is checked, so a
count of extreme dimensions exceeds `typemax(Int)`, which the queries reject,
instead of wrapping around, and a sum of a few capped terms does not
overflow `Int128`.
"""
@inline function bytes_product(a::Integer, b::Integer...)
    cap = Int128(1) << 63
    r = min(Int128(a), cap)
    for x in b
        r, o = Base.mul_with_overflow(r, Int128(x))
        (o || r > cap) && return cap
    end
    return r
end

"""
    aligned_offset(p::UInt, align::Integer) -> Int

The number of bytes from address `p` to the next multiple of `align`, which must
be a power of two. The result is between `0` and `align - 1`.
"""
function aligned_offset(p::UInt, align::Integer)
    ispow2(align) || throw(ArgumentError("alignment must be a power of two, got $align"))
    return Int((-p) & UInt(align - 1))
end

