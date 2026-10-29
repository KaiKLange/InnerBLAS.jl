# Resolve the triangular-product role of a matrix-product algorithm.
triangular_product_algorithm(alg::Union{ReferenceAlgorithm,Vectorized}, ::Type) = alg
triangular_product_algorithm(::Union{Unpacked,Packed,BySize}, ::Type{T}) where {T} =
    default_triangular(T)

