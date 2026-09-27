# Reference kernels of `copy!`, `swap!` and `fill!`: one element at a time in
# increasing index order. Copying and exchanging equal element types is
# exact. A mixed-type copy rounds only when converting to the output type;
# fill! converts its value once at entry.

function copy_kernel!(::Reference, ::Layout, y::AbstractVector, x::AbstractVector)
    @inbounds for i in eachindex(y, x)
        y[i] = x[i]
    end
    return y
end

function swap_kernel!(::Reference, ::Layout, x::AbstractVector, y::AbstractVector)
    @inbounds for i in eachindex(x, y)
        t = x[i]
        x[i] = y[i]
        y[i] = t
    end
    return x
end

function fill_kernel!(::Reference, ::Layout, a, x::AbstractVector)
    @inbounds for i in eachindex(x)
        x[i] = a
    end
    return x
end
