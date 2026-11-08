# The flag as an uppercase letter, checked.
function pullback_flag(c::AbstractChar)
    op_flag(c, Float64)
    return uppercase(c)
end

# dest[j, i] = src[i, j] for the r × c matrix src.
function transpose_copy!(dest::AbstractMatrix, src::AbstractMatrix, r::Int, c::Int)
    @inbounds for i in 1:r, j in 1:c
        dest[j, i] = src[i, j]
    end
    return nothing
end

# The algorithms of the pullbacks: those of the products they compose.
check_pullback_algorithm(kernel::Symbol, alg::ReferenceAlgorithm, arrays::AbstractArray...) =
    check_reference_elements(alg, arrays...)
check_pullback_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize},
                         arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
check_pullback_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)
# The pullbacks of the products (`gemm!`, `symm!`, `hemm!`, the rank-k
# products, `trsm!` and `trmm!`) also take the widened tiled algorithms, on
# arrays of one storage type; the intermediates of their compositions are in
# the compute type (`check_tiled`).
check_product_pullback_algorithm(kernel::Symbol, alg::WidenedTiled, arrays::AbstractArray...) =
    check_vectorized(kernel, compute_type(alg, arrays...), arrays...)
check_product_pullback_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    check_pullback_algorithm(kernel, alg, arrays...)
# The pullbacks of `gemm!`, one call of `gemm!` each, also take `Vectorized`.
check_gemm_pullback_algorithm(kernel::Symbol, ::Vectorized, arrays::AbstractArray...) =
    check_vectorized(kernel, arrays...)
check_gemm_pullback_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    check_product_pullback_algorithm(kernel, alg, arrays...)

# The algorithm of the steps of a pullback whose kernels read only some of
# its arrays: for arrays of more than one element type or a widened reference
# algorithm, the reference algorithm widened to the compute type `T` of the
# pullback, so that every step computes in `T` and rounds once into its
# output; the algorithm itself otherwise, which then has one element type.
@inline step_algorithm(alg::Algorithm, ::Type{T}, arrays::AbstractArray...) where {T} = alg
@inline function step_algorithm(alg::ReferenceAlgorithm, ::Type{T},
                                arrays::AbstractArray...) where {T}
    real(T) <: AbstractFloat || return alg
    (alg isa Widened || !same_eltype(T, arrays...)) && return Widened{real(T)}(Reference())
    return alg
end
@inline same_eltype(::Type{T}) where {T} = true
@inline same_eltype(::Type{T}, a::AbstractArray, rest::AbstractArray...) where {T} =
    eltype(a) === T && same_eltype(T, rest...)

# The strictly upper triangle of the order-n matrix W from the conjugates of
# the strictly lower one (`lower`), or the reverse. The writes run along the
# columns and the reads along the rows, which is faster than the reverse
# once the matrix leaves the L1 cache. Each element is a copy, so the order
# does not change the result.
function mirror_conj!(W::AbstractMatrix, n::Int, lower::Bool)
    @inbounds if lower
        for i in 2:n, j in 1:(i - 1)
            W[j, i] = conj(W[i, j])
        end
    else
        for j in 1:(n - 1), i in (j + 1):n
            W[i, j] = conj(W[j, i])
        end
    end
    return W
end
