# Argument checks shared by the entry points. Each raises an explicit error
# that names the kernel and the sizes involved. Aliasing between arguments is
# unsupported and is not checked.

"""
    check_one_based(kernel::Symbol, arrays...)

Raise an `ArgumentError` if an array does not use 1-based indexing. The kernels
index from 1, as the BLAS does.
"""
function check_one_based(kernel::Symbol, arrays::AbstractArray...)
    Base.has_offset_axes(arrays...) &&
        throw(ArgumentError("$kernel: arrays with offset axes are not supported"))
    return nothing
end

"""
    check_lengths(kernel::Symbol, x::AbstractVector, y::AbstractVector)

Raise a `DimensionMismatch` if `x` and `y` differ in length.
"""
function check_lengths(kernel::Symbol, x::AbstractVector, y::AbstractVector)
    length(x) == length(y) ||
        throw(DimensionMismatch("$kernel: x has length $(length(x)), y has length $(length(y))"))
    return nothing
end

"""
    check_gemv_dims(flag::OpFlag, A::AbstractMatrix, x::AbstractVector, y::AbstractVector)

Raise a `DimensionMismatch` unless `op(A)` of size `m × n` fits `x` of length
`n` and `y` of length `m`.
"""
function check_gemv_dims(flag::OpFlag, A::AbstractMatrix, x::AbstractVector, y::AbstractVector)
    m, n = op_size(flag, A)
    length(x) == n && length(y) == m && return nothing
    throw(DimensionMismatch("gemv!: op(A) has size $m × $n, x has length " *
                            "$(length(x)), y has length $(length(y))"))
end

"""
    scale_output!(y::AbstractArray, β)

The quick path of a product whose other term vanishes: set `y = β*y`. With
`β == 0` the elements are set to zero without being read, so NaN or
uninitialized values in `y` do not propagate; with `β == 1`, `y` is not
written.
"""
function scale_output!(y::AbstractArray, β::Number)
    if iszero(β)
        z = zero(eltype(y))
        @inbounds for i in eachindex(y)
            y[i] = z
        end
    elseif !isone(β)
        @inbounds for i in eachindex(y)
            y[i] = β * y[i]
        end
    end
    return y
end
