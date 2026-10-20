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
    aligned_offset(p::UInt, align::Integer) -> Int

The number of bytes from address `p` to the next multiple of `align`, which must
be a power of two. The result is between `0` and `align - 1`.
"""
function aligned_offset(p::UInt, align::Integer)
    ispow2(align) || throw(ArgumentError("alignment must be a power of two, got $align"))
    return Int((-p) & UInt(align - 1))
end

"""
    check_bits_intermediate(kernel, T)

Raise an `ArgumentError` unless the compute type `T` is a bits type: the
compositions keep their intermediates of the compute type in the byte
workspace, which cannot hold references, such as those of `BigFloat`. The
check runs before any write.
"""
@inline check_bits_intermediate(kernel::Symbol, ::Type{T}) where {T} =
    isbitstype(T) || throw_bits_intermediate(kernel, T)
@noinline throw_bits_intermediate(kernel::Symbol, T::Type) =
    throw(ArgumentError("$kernel: the compute type $T is not a bits type; the composition " *
                        "keeps its intermediate in the byte workspace, which holds bits types " *
                        "only"))
