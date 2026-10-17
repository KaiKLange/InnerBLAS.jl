# The Vectorized kernel of `symv!` and `hemv!`.
#
# Evaluation: the stored triangle is taken column by column, j = 1, ..., n,
# with one accumulator per element of `y`, which start at zero. For the
# upper triangle, column j first gives its own element the sum over rows
# i < j of `M[j, i] x[i]`, the stored `A[i, j]` conjugated for `hemv!`, one
# at a time in increasing i, then the diagonal term; then the rows i < j of
# the column update their accumulators by `fma(A[i, j], x[j], acc[i])` as
# the column form of `gemv!` does (`gemv_columns_group!`). For the lower
# triangle, column j continues its own accumulator, which holds the terms of
# the columns before it, with the diagonal term and then the rows i > j one
# at a time, and the rows i > j update their accumulators. Each element thus
# collects its terms in the order of the columns of the dense matrix from
# zero, as the reference kernel does, and is then stored as `fma_axpy(α, acc,
# scale(β, y))` with `-0.0` in place of `β*y` when `β == 0` (the store of
# `gemv!`), so the results are the bits of the reference kernel and of
# `gemv!('N')` on the dense matrix for every `W`, `U` and layout, except for
# the sign and payload of NaN results. The sequential sum of a column keeps
# the order of decision 9 of the refactoring plan; a lane-grouped sum would
# be another algorithm.
#
# The accumulators are `y` itself when `β == 0`, `y` has unit stride and its
# element type is the compute type; otherwise the workspace, and without
# one the call runs the reference kernel. `A` is loaded by its own layout,
# `x` read one element at a time, and `y` stored by its layout. The default
# algorithm is that of `gemv!`.

default_algorithm(::SymvKernel, A::AbstractMatrix{T}, x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} = default_gemv(T)

@inline function symv_kernel!(alg::Union{Vectorized,Streaming}, lay::Layout, uplo::UpLo,
                              herm::Val, α::Number, A::AbstractMatrix, x::AbstractVector,
                              β::Number, y::AbstractVector, n::Int,
                              ws::Union{Workspace,Nothing})
    S = compute_type(alg, A, x, y)
    ylay = layout(y)
    if !(exact_zero(β) && ylay isa UnitStride && S === eltype(y)) && ws === nothing
        symv_kernel!(Reference(), lay, uplo, herm, α, A, x, β, y, n, ws)
        return nothing
    end
    symv_layout_kernel!(loop_algorithm(alg), layout(A), layout(x), ylay, uplo, herm, α, A, x,
                        β, y, n, ws, S)
    return nothing
end

@noinline function symv_layout_kernel!(alg::Vectorized{W,U}, alay::Layout, xlay::Layout,
                                       ylay::Layout, uplo::UpLo, herm::Val, α::Number,
                                       A::AbstractMatrix, x::AbstractVector, β::Number,
                                       y::AbstractVector, n::Int, ws::Union{Workspace,Nothing},
                                       ::Type{S}) where {W,U,S}
    check_vectorized(:symv!, A, x, y)
    check_vectorized_length(:symv!, n)
    GC.@preserve A x y ws begin
        a = GemvMatrix(alay, matrix_address(alay, A))
        xa = address(xlay, x)
        ya = address(ylay, y)
        if exact_zero(β) && ylay isa UnitStride && S === eltype(y)
            symv_columns!(Val(W), Val(U), alay, uplo, herm, S, a, xa, ya, n)
            foreach_vector(@inline((v, i) -> gemv_store_step!(ylay, v, α, ya, false, ya, i)),
                           Vectorized{W,U}(), n)
        else
            acc = workspace_address(S, ws)
            symv_columns!(Val(W), Val(U), alay, uplo, herm, S, a, xa, acc, n)
            if ylay isa UnitStride
                foreach_vector(@inline((v, i) -> gemv_store_step!(ylay, v, α, acc, β, ya, i)),
                               Vectorized{W,U}(), n)
            else
                @inbounds for i in 1:n
                    y[i] = finish(α, β, acc[i], ElementLoad(y, i))
                end
            end
        end
    end
    return nothing
end

# The accumulators `acc`, zeroed, then the columns of the triangle.
@inline function symv_columns!(::Val{W}, ::Val{U}, alay::Layout, uplo::UpLo, herm::Val,
                               ::Type{S}, A::GemvMatrix, x, acc, n::Int) where {W,U,S}
    lay = UnitStride()
    foreach_vector(@inline((v, i) -> fill_step!(lay, v, zero(S), acc, i)), Vectorized{W,U}(),
                   n)
    R = real(S)
    upper = uplo isa Upper
    @inbounds for j in 1:n
        xj = widen_to(R, x[j])
        d = widen_to(R, A[j, j])
        herm === Val(true) && (d = real(d))
        if upper
            s = zero(S)
            for i in 1:(j - 1)
                s = fma_dot(s, hermitian_conj(herm, widen_to(R, A[i, j])), widen_to(R, x[i]))
            end
            acc[j] = fma_dot(s, d, xj)
            j > 1 && gemv_columns_group!(Val(W), Val(1), lay, S, A, x, acc, j - 1, j)
        else
            s = fma_dot(widen_to(R, acc[j]), d, xj)
            for i in (j + 1):n
                s = fma_dot(s, hermitian_conj(herm, widen_to(R, A[i, j])), widen_to(R, x[i]))
            end
            acc[j] = s
            j < n && gemv_columns_group!(Val(W), Val(1), lay, S, below(alay, A, j),
                                         x, Contiguous{S}(pointer(acc, j + 1)), n - j, j)
        end
    end
    return nothing
end

@inline hermitian_conj(::Val{true}, a) = conj(a)
@inline hermitian_conj(::Val{false}, a) = a

# The matrix operand with its rows j + 1, ..., n as rows 1, ...: a shifted
# address for a strided matrix, a slice for a generic one.
@inline below(lay::Union{UnitStride,NonUnitStride}, A::GemvMatrix{<:Layout,ColumnAddress{T}},
              j::Int) where {T} =
    GemvMatrix(A.layout, ColumnAddress{T}(pointer(A.data, j + 1, 1), A.data.rs, A.data.cs))
@inline below(::GenericLayout, A::GemvMatrix, j::Int) =
    GemvMatrix(A.layout, kernel_view(A.data, (j + 1):size(A.data, 1), 1:size(A.data, 2)))

# The query of the Streaming algorithm, as for gemv!.
rounding_depth(f::SymvKernel, alg::Streaming, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, loop_algorithm(alg), T, n)
