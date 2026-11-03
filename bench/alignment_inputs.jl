# A vector of n elements of T that starts `off` elements past a multiple of
# 64 bytes.
function placed(rng, ::Type{T}, n::Int, off::Int) where {T}
    buf = randn(rng, T, n + 64)
    first = Int((-UInt(pointer(buf))) & UInt(63)) ÷ sizeof(T) + off
    return view(buf, (first + 1):(first + n))
end
offsets(::Type{T}) where {T} = unique([1, 32 ÷ sizeof(T), 64 ÷ sizeof(T) - 1])

