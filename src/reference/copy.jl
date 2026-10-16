# Reference kernels of `copy!`, `swap!` and `fill!`: one element at a time in
# increasing index order. Copying and exchanging equal element types is
# exact. A mixed-type copy rounds only when converting to the output type;
# fill! converts its value once at entry.

function copy_kernel!(::ReferenceAlgorithm, ::Layout, y::AbstractVector, x::AbstractVector, n::Int)
    @inbounds for i in 1:n
        y[i] = x[i]
    end
    return nothing
end

function swap_kernel!(::ReferenceAlgorithm, ::Layout, x::AbstractVector, y::AbstractVector, n::Int)
    @inbounds for i in 1:n
        t = x[i]
        x[i] = y[i]
        y[i] = t
    end
    return nothing
end

function fill_kernel!(::ReferenceAlgorithm, ::Layout, a, x::AbstractVector, n::Int)
    @inbounds for i in 1:n
        x[i] = a
    end
    return nothing
end
