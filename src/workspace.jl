# Caller-owned scratch memory. A kernel that needs scratch memory takes a
# unit-stride vector of bytes and has a companion function
# `<kernel>_workspace_size(T, dims..., params)` that returns the required length
# in bytes. The required length includes `align - 1` bytes per buffer, so any
# buffer of that length works at any address.

"""
    Workspace

Byte-vector storage for workspace: a `Vector{UInt8}` or a range view of one.
`check_workspace` requires stride one before a kernel uses the storage.
"""
const Workspace = Union{Vector{UInt8},
                        SubArray{UInt8,1,Vector{UInt8},<:Tuple{AbstractRange},true}}

"""
    check_workspace(kernel::Symbol, ws, required::Integer)

Require stride one and at least `required` bytes. Raise an `ArgumentError`
for an invalid stride or insufficient space. A kernel calls this before
writing its output or workspace.
"""
function check_workspace(kernel::Symbol, ws::Workspace, required::Integer)
    stride(ws, 1) == 1 || throw(ArgumentError("$kernel: workspace must have stride one"))
    length(ws) >= required && return nothing
    throw(ArgumentError("$kernel: workspace has $(length(ws)) bytes, " *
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
