# The Vectorized kernel of `syr!` and `her!`.
#
# Evaluation: each column of the triangle is one column update of `ger!`
# (`ger_column!`) on the rows of the column in the triangle, with the
# addresses of the column and of `x` offset to its first row: rows 1 to j
# for the upper triangle and j to n for the lower one. Each element thus
# receives the operations of the reference kernel, lane by lane, and the
# bits of `ger!` on the triangle for every `W`, `U` and layout, except for
# the sign and payload of NaN results (`Vectorized`); the depth and
# underflow weight are the reference kernel's. For a complex `her!` the
# diagonal is then made real, as in the reference kernel. The columns are
# taken one at a time.
#
# Layouts: the matrix and `x` are loaded by their own layouts, as in
# `ger!` (`strided_layout`); a strided or generic matrix takes one element per
# step. The default algorithm is that of `ger!`.

default_algorithm(f::SyrKernel, x::AbstractVector{T}, A::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_algorithm(ger!, x, x, A)

default_algorithm(f::Syr2Kernel, x::AbstractVector{T}, y::AbstractVector{T},
                  A::AbstractMatrix{T}) where {T<:BlasFloat} = default_algorithm(ger!, x, y, A)

@inline function syr_kernel!(alg::Vectorized, lay::Layout, uplo::UpLo, herm::Val, α::Number,
                             x::AbstractVector, A::AbstractMatrix, n::Int)
    if lay isa GenericLayout
        syr_layout_kernel!(alg, lay, lay, uplo, herm, α, x, A, n)
    else
        syr_layout_kernel!(alg, strided_layout(A), strided_layout(x), uplo, herm, α, x, A, n)
    end
    return nothing
end

@noinline function syr_layout_kernel!(alg::Vectorized, alay::Layout, xlay::Layout,
                                      uplo::UpLo, herm::Val, α::Number,
                                      x::AbstractVector{T}, A::AbstractMatrix,
                                      n::Int) where {T}
    check_vectorized(:syr!, x, A)
    check_vectorized_length(:syr!, n)
    shape = element_loop(alay, alg)
    C = compute_type(alg, x, A)
    GC.@preserve x A syr_columns!(shape, alay, xlay, C, uplo, herm, α, address(xlay, x),
                                  matrix_address(alay, A), n)
    herm === Val(true) && T <: Complex && hermitian_diagonal!(A, n)
    return nothing
end
@inline function syr_columns!(shape, alay::Layout, xlay::Layout, ::Type{C}, uplo::UpLo,
                              herm::Val, α::Number, xa, a, n::Int) where {C}
    lower = uplo isa Lower
    @inbounds for j in 1:n
        t = ger_scalar(C, herm, xa[j])
        range = triangle_rows(lower, j, n)
        first, rows = range.start, length(range)
        ger_column!(shape, alay, xlay, C, α, t, vector_from(xlay, xa, first),
                    triangle_column(alay, a, j, first, rows), rows)
    end
    return nothing
end

# The diagonal of a Hermitian update made real: zero imaginary parts stored
# by unordered atomic stores, which the compiler does not combine into
# hardware scatters, and the real parts not written, so the bits are those of
# `real_diagonal!`, whose stores of the diagonal the compiler turned into
# gathers and scatters. An atomic store needs an aligned address: a matrix
# whose components are not aligned, or whose type has no storage layout,
# takes `real_diagonal!`.
@inline function hermitian_diagonal!(A::StridedMatrix{Complex{R}}, n::Int) where {R}
    storage_layout(A) isa GenericLayout && return real_diagonal!(A, n)
    a = ColumnAddress(A)
    GC.@preserve A for i in 1:n
        unsafe_store!(Ptr{R}(pointer(a, i, i)) + sizeof(R), zero(R), :unordered)
    end
    return nothing
end
@inline hermitian_diagonal!(A::AbstractMatrix, n::Int) = real_diagonal!(A, n)

# Copy a strided vector into aligned workspace once when A has unit stride
# and both share the compute type. Every column can then reuse contiguous
# loads without changing the arithmetic. Component alignment is required by
# the address loads; unaligned components use the indexing-based layout path.
@inline copies_vectors(alg::Algorithm, A::AbstractMatrix, xs::AbstractVector...) = false
@inline copies_vectors(alg::Vectorized, A::StridedMatrix{T},
                       xs::StridedVector{T}...) where {T<:BlasFloat} =
    storage_layout(A) isa UnitStride && !any(x -> storage_layout(x) isa GenericLayout, xs) &&
    any(x -> storage_layout(x) isa NonUnitStride, xs)
# The address of the unit-stride copy of x, vector k of the workspace, or of
# x itself if it has unit stride.
@inline function copied_vector(x::StridedVector{T}, ws::Workspace, k::Int,
                               n::Int) where {T}
    storage_layout(x) isa UnitStride && return Contiguous(x)
    xc = workspace_vector(T, ws, k, n)
    copy_elements!(xc, Strided(x), n)
    return xc
end

@noinline function syr_copied!(alg::Vectorized, uplo::UpLo, herm::Val, α::Number,
                               x::StridedVector{T}, A::StridedMatrix{T}, n::Int,
                               ws::Workspace) where {T}
    check_vectorized(:syr!, x, A)
    check_vectorized_length(:syr!, n)
    lay = UnitStride()
    GC.@preserve x A ws syr_columns!(element_loop(lay, alg), lay, lay, T, uplo, herm, α,
                                     copied_vector(x, ws, 0, n), ColumnAddress(A), n)
    herm === Val(true) && T <: Complex && hermitian_diagonal!(A, n)
    return nothing
end

# The rank-two updates: each column of the triangle takes the column update
# of ger! twice, first with the element of y and the rows of x, then with
# the element of x and the rows of y, as the reference kernel does. The
# vector operands are loaded by their own layouts when every array is
# strided.
@inline function syr2_kernel!(alg::Vectorized, lay::Layout, uplo::UpLo, herm::Val, α::Number,
                              x::AbstractVector, y::AbstractVector, A::AbstractMatrix, n::Int)
    # The layout of `y` is resolved here: the column loop compiled for the
    # layouts of three arrays, of two outcomes each, has a dynamic call.
    if lay isa GenericLayout
        syr2_layout_kernel!(alg, lay, lay, lay, uplo, herm, α, x, y, A, n)
    elseif stride(y, 1) == 1
        syr2_layout_kernel!(alg, strided_layout(A), strided_layout(x), UnitStride(), uplo,
                            herm, α, x, y, A, n)
    else
        syr2_layout_kernel!(alg, strided_layout(A), strided_layout(x), NonUnitStride(), uplo,
                            herm, α, x, y, A, n)
    end
    return nothing
end

@noinline function syr2_layout_kernel!(alg::Vectorized, alay::Layout, xlay::Layout,
                                       ylay::Layout, uplo::UpLo, herm::Val, α::Number,
                                       x::AbstractVector{T}, y::AbstractVector,
                                       A::AbstractMatrix, n::Int) where {T}
    check_vectorized(:syr2!, x, y, A)
    check_vectorized_length(:syr2!, n)
    shape = element_loop(alay, alg)
    C = compute_type(alg, x, y, A)
    GC.@preserve x y A syr2_columns!(shape, alay, xlay, ylay, C, uplo, herm, α,
                                     address(xlay, x), address(ylay, y),
                                     matrix_address(alay, A), n)
    herm === Val(true) && T <: Complex && hermitian_diagonal!(A, n)
    return nothing
end
@inline function syr2_columns!(shape, alay::Layout, xlay::Layout, ylay::Layout, ::Type{C},
                               uplo::UpLo, herm::Val, α::Number, xa, ya, a,
                               n::Int) where {C}
    lower = uplo isa Lower
    α2 = herm === Val(true) ? conj(α) : α
    @inbounds for j in 1:n
        ty = ger_scalar(C, herm, ya[j])
        tx = ger_scalar(C, herm, xa[j])
        range = triangle_rows(lower, j, n)
        first, rows = range.start, length(range)
        col = triangle_column(alay, a, j, first, rows)
        ger_column!(shape, alay, xlay, C, α, ty, vector_from(xlay, xa, first), col, rows)
        ger_column!(shape, alay, ylay, C, α2, tx, vector_from(ylay, ya, first), col, rows)
    end
    return nothing
end

@noinline function syr2_copied!(alg::Vectorized, uplo::UpLo, herm::Val, α::Number,
                                x::StridedVector{T}, y::StridedVector{T},
                                A::StridedMatrix{T}, n::Int, ws::Workspace) where {T}
    check_vectorized(:syr2!, x, y, A)
    check_vectorized_length(:syr2!, n)
    lay = UnitStride()
    GC.@preserve x y A ws syr2_columns!(element_loop(lay, alg), lay, lay, lay, T, uplo,
                                        herm, α, copied_vector(x, ws, 0, n),
                                        copied_vector(y, ws, 1, n), ColumnAddress(A), n)
    herm === Val(true) && T <: Complex && hermitian_diagonal!(A, n)
    return nothing
end

# The rows from `first` on of a vector operand, and of column j of the matrix
# operand, with `rows` rows, as operands of their layouts.
@inline vector_from(::UnitStride, x::Contiguous{T}, first::Int) where {T} =
    Contiguous{T}(pointer(x, first))
@inline vector_from(::NonUnitStride, x::Strided{T}, first::Int) where {T} =
    Strided{T}(pointer(x, first), x.s)
@inline vector_from(::GenericLayout, x::AbstractVector, first::Int) =
    view(x, first:length(x))
@inline triangle_column(::UnitStride, A::ColumnAddress{T}, j::Int, first::Int,
                        rows::Int) where {T} = Contiguous{T}(pointer(A, first, j))
@inline triangle_column(::NonUnitStride, A::ColumnAddress{T}, j::Int, first::Int,
                        rows::Int) where {T} = Strided{T}(pointer(A, first, j), A.rs)
@inline triangle_column(::GenericLayout, A::AbstractMatrix, j::Int, first::Int, rows::Int) =
    kernel_view(A, first:(first + rows - 1), j)

# A Hermitian rank-two update needs both terms of the same output. Fuse the
# two column passes, but keep the distinct rounding rules of HER2 and HER2K.
# For K = 1, HER2K forms each product by accumulating from zero, whereas
# HER2 scales the vector by the conjugated entry of the other operand.
@noinline function hermitian_pair!(uplo, α, x, y, c, n, gemm::Val)
    V = Vec{2,Float64}
    lay = UnitStride()
    for j in 1:n
        u, v = conj(y[j]), conj(x[j])
        col = tile_column(c, j)
        rows = triangle_rows(uplo isa Lower, j, n)
        i = first(rows)
        if gemm === Val(true)
            while i <= last(rows) - 1
                xr, xi = load_split(V, x, i)
                yr, yi = load_split(V, y, i)
                cr, ci = load_split(V, col, i)
                pr, pi = split_fma(Val(false), zero(V), zero(V), xr, xi, V(real(u)), V(imag(u)))
                qr, qi = split_fma(Val(false), zero(V), zero(V), yr, yi, V(real(v)), V(imag(v)))
                tr, ti = split_axpy(α, pr, pi, cr, ci)
                store_split!(col, i, split_axpy(conj(α), qr, qi, tr, ti)...)
                i += 2
            end
        else
            # HER2 can multiply interleaved components in storage order.
            bu = scale_broadcasts(Vec{4,Float64}, u)
            bv = scale_broadcasts(Vec{4,Float64}, v)
            while i <= last(rows) - 1
                p = raw_scale(bu, rget(lay, Val(2), ComplexF64, x, i))
                q = raw_scale(bv, rget(lay, Val(2), ComplexF64, y, i))
                t = raw_axpy(α, p, rget(lay, Val(2), ComplexF64, col, i))
                rput!(lay, col, i, raw_axpy(conj(α), q, t))
                i += 2
            end
        end
        for r in i:last(rows)
            p = gemm === Val(true) ? fma_dot(zero(ComplexF64), x[r], u) : scale(u, x[r])
            q = gemm === Val(true) ? fma_dot(zero(ComplexF64), y[r], v) : scale(v, y[r])
            col[r] = fma_axpy(conj(α), q, fma_axpy(α, p, col[r]))
        end
    end
    return nothing
end
