# The flag as an uppercase letter, checked.
function pullback_flag(c::AbstractChar)
    op_flag(c, Float64)
    return uppercase(c)
end

# A finite component above half the range cannot be doubled in this type.
@inline doubling_overflows(x) = false
@inline doubling_overflows(x::R) where {R<:AbstractFloat} =
    isfinite(x) && abs(x) > floatmax(R) / 2
@inline doubling_overflows(x::Complex) =
    doubling_overflows(real(x)) || doubling_overflows(imag(x))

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

# A triangular product of the pullback of a factorization, an inverse or a
# factor solve. `Fast` runs the Fast product with the workspace. Another
# algorithm runs `triangular_product_algorithm`, with the workspace for a
# product from the left with `op(A) = A`, which packs a large one with the
# same bits, and without it otherwise: the transposed products from the left
# do not pack for a real type and gain nothing for a complex one, and those
# from the right pack only above order 256.
@inline function pullback_trmm!(side::Char, uplo::Char, trans::Char, diag::Char, α::Real,
                                A::AbstractMatrix, B::AbstractMatrix, ws::Workspace,
                                alg::Algorithm, ::Type{T}) where {T}
    alg isa Fast && return trmm!(side, uplo, trans, diag, α, A, B, ws, alg)
    p = triangular_product_algorithm(alg, T)
    pullback_trmm_workspace(side, trans, p) &&
        return trmm!(side, uplo, trans, diag, α, A, B, ws, p)
    return trmm!(side, uplo, trans, diag, α, A, B, p)
end
pullback_trmm_workspace(side::Char, trans::Char, p::Algorithm) =
    side == 'L' && trans == 'N' && p isa Union{Vectorized,BySize}

# The bytes of workspace of a call of `pullback_trmm!` with `B` of size m × n.
function pullback_trmm_workspace_size(::Type{T}, side::Char, trans::Char, m::Integer,
                                      n::Integer, alg::Algorithm) where {T}
    alg isa Fast && return trmm_workspace_size(T, side, m, n, alg)
    p = triangular_product_algorithm(alg, T)
    pullback_trmm_workspace(side, trans, p) || return 0
    return trmm_workspace_size(T, side, m, n, p)
end

# The strictly upper triangle of the order-n matrix W from the conjugates of
# the strictly lower one (`lower`), or the reverse. The writes run along the
# columns and the reads along the rows, which is faster than the reverse
# once the matrix leaves the L1 cache. Each element is a copy, so the order
# does not change the result. A matrix of a BLAS type with columns of unit
# stride is copied by blocks transposed in registers (`mirror_lower_conj!`).
function mirror_conj!(W::AbstractMatrix{T}, n::Int, lower::Bool) where {T}
    if T <: BlasFloat && layout(W) isa UnitStride
        P = Val(DEFAULT_VECTOR_BYTES ÷ sizeof(T))
        GC.@preserve W begin
            w = ColumnAddress(W)
            lower ? mirror_lower_conj!(P, w, n) : mirror_upper_conj!(P, w, n)
        end
        return W
    end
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
