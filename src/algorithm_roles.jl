# Resolve the triangular-product role of a matrix-product algorithm.
triangular_product_algorithm(alg::Union{ReferenceAlgorithm,Vectorized}, ::Type) = alg
triangular_product_algorithm(::Union{Unpacked,Packed,BySize}, ::Type{T}) where {T} =
    default_triangular(T)

# Resolve only the selected side. Keep it as a type so heterogeneous sides
# do not box an algorithm at the execution boundary.
@inline trsm_side_algorithm(alg::Algorithm, ::Val) = alg
@inline trsm_side_algorithm(alg::Sided, side::Val{true}) =
    trsm_side_algorithm(alg.left, side)
@inline trsm_side_algorithm(alg::Sided, side::Val{false}) =
    trsm_side_algorithm(alg.right, side)
@inline trsm_side_algorithm(alg::Widened{F,<:Sided}, side::Val) where {F} =
    trsm_side_algorithm(Widened{F}(trsm_side_algorithm(alg.inner, side)), side)
