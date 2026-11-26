"""
    InnerBLAS.syr2k!(uplo, trans, α, A, B, β, C[, ws][, alg]) -> C
    InnerBLAS.her2k!(uplo, trans, α, A, B, β, C[, ws][, alg]) -> C

Overwrite the triangle `uplo` of the `n × n` matrix `C` with that of
`α*op(A)*transpose(op(B)) + α*op(B)*transpose(op(A)) + β*C` (`syr2k!`) or
`α*op(A)*adjoint(op(B)) + conj(α)*op(B)*adjoint(op(A)) + β*C` (`her2k!`),
where `op(A)` and `op(B)` are `n × k`. The other triangle is neither read nor
written.

`uplo` is `'U'` for the upper triangle, `i <= j`, or `'L'` for the lower one;
`trans` is `'N'` for `op(A) = A` and `op(B) = B`, and `'T'` for `syr2k!` or
`'C'` for `her2k!` for their transposes or adjoints, `A` and `B` then
`k × n`. For a real type both kernels accept `'N'`, `'T'` and `'C'`, `'T'` and
`'C'` being the same; for a complex type, `syr2k!` with `'C'` and `her2k!`
with `'T'` raise an `ArgumentError`. Lowercase letters are accepted.

The result is the composition of two calls of [`gemmt!`](@ref) with the same
algorithm and workspace: for `trans == 'N'`,
`gemmt!(uplo, 'N', t, α, A, B, β, C)` and then
`gemmt!(uplo, 'N', t, α₂, B, A, 1, C)`, with `t` the flag `'T'` for `syr2k!`
and `'C'` for `her2k!` and `α₂ = α` for `syr2k!` and `conj(α)` for `her2k!`;
for the transposed flag, `gemmt!(uplo, t, 'N', α, A, B, β, C)` and
`gemmt!(uplo, t, 'N', α₂, B, A, 1, C)`. Each element of the triangle has the
bits of these two calls. For a complex type `her2k!` then makes the diagonal
real: an element of the diagonal is the real part of the composed value,
which depends only on the real part of `C[i,i]`, and its imaginary part is
zero, as in the BLAS. `her2k!` takes a real `β`; `syr2k!` converts both
scalars as `gemm!` does, and `her2k!` converts `α` so. With `β == 0`, `C` is
written without being read. If `k == 0` or `α == 0`, the triangle is `β*C`,
with a real diagonal for `her2k!`, and `A` and `B` are not read.

A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(syr2k!, A, B, C)`](@ref
default_algorithm), that of `gemmt!`, and the workspace is that of
`gemmt!`: [`gemmt_workspace_size`](@ref)`(T, n, k, alg)` bytes, which both
calls use in turn. [`Packed`](@ref) requires a workspace.

Raises a `DimensionMismatch` if `A` and `B` differ in size or `C` is not
square with the rows of `op(A)`, and an `ArgumentError` for an invalid flag,
for arrays with offset axes or with element types that are not concrete, for
a complex scalar with a nonzero imaginary part when `T` is real or for `β`
of `her2k!`, for a `C` that cannot hold values of `T`, and for an algorithm
that `gemm!` does not accept or for [`Vectorized`](@ref). `C` must not alias `A` or `B`. A supplied
workspace must not alias any array and must be exclusive to this call.
"""
function syr2k!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                B::AbstractMatrix, β::Number, C::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        n = size(C, 1)
        dims = (n, length(A) ÷ max(n, 1))
        takes_task_workspace(syr2k!, alg, dims, A, B, C) &&
            return with_task_workspace(syr2k!, alg, eltype(C), dims, uplo, trans, α, A, B,
                                       β, C)
    end
    return rank_2k!(:syr2k!, Val(false), uplo_flag(uplo),
                    rank_k_flag(:syr2k!, Val(false), trans, promote_type(eltype(A), eltype(B))),
                    α, A, B, β, C, nothing, alg)
end
function syr2k!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                B::AbstractMatrix, β::Number, C::AbstractMatrix)
    a = plain_scalar(:syr2k!, :α, α, A, B, C)
    b = plain_scalar(:syr2k!, :β, β, A, B, C)
    plain_kernel_wide(syr2k!, nothing,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, B, C) &&
        return plain_wide!(syr2k!, eltype(C), uplo, trans, a, A, B, b, C)
    return syr2k!(uplo, trans, a, A, B, b, C, PLAIN_FAST)
end
function syr2k!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                B::AbstractMatrix, β::Number, C::AbstractMatrix,
                ws::Workspace)
    a = plain_scalar(:syr2k!, :α, α, A, B, C)
    b = plain_scalar(:syr2k!, :β, β, A, B, C)
    plain_kernel_wide(syr2k!, ws,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, B, C) &&
        return plain_wide!(syr2k!, eltype(C), uplo, trans, a, A, B, b, C, ws)
    return syr2k!(uplo, trans, a, A, B, b, C, ws, PLAIN_FAST)
end
function syr2k!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
                alg::Algorithm)
    return rank_2k!(:syr2k!, Val(false), uplo_flag(uplo),
                    rank_k_flag(:syr2k!, Val(false), trans, promote_type(eltype(A), eltype(B))),
                    α, A, B, β, C, ws, alg)
end

@doc (@doc syr2k!) function her2k!(uplo::AbstractChar, trans::AbstractChar, α::Number,
                                   A::AbstractMatrix, B::AbstractMatrix, β::Number,
                                   C::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        n = size(C, 1)
        dims = (n, length(A) ÷ max(n, 1))
        takes_task_workspace(her2k!, alg, dims, A, B, C) &&
            return with_task_workspace(her2k!, alg, eltype(C), dims, uplo, trans, α, A, B,
                                       β, C)
    end
    return rank_2k!(:her2k!, Val(true), uplo_flag(uplo),
                    rank_k_flag(:her2k!, Val(true), trans, promote_type(eltype(A), eltype(B))),
                    α, A, B, β, C, nothing, alg)
end
function her2k!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                B::AbstractMatrix, β::Number, C::AbstractMatrix)
    a = plain_scalar(:her2k!, :α, α, A, B, C)
    b = plain_scalar(:her2k!, :β, β, A, B, C)
    plain_kernel_wide(her2k!, nothing,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, B, C) &&
        return plain_wide!(her2k!, eltype(C), uplo, trans, a, A, B, b, C)
    return her2k!(uplo, trans, a, A, B, b, C, PLAIN_FAST)
end
function her2k!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                B::AbstractMatrix, β::Number, C::AbstractMatrix,
                ws::Workspace)
    a = plain_scalar(:her2k!, :α, α, A, B, C)
    b = plain_scalar(:her2k!, :β, β, A, B, C)
    plain_kernel_wide(her2k!, ws,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, B, C) &&
        return plain_wide!(her2k!, eltype(C), uplo, trans, a, A, B, b, C, ws)
    return her2k!(uplo, trans, a, A, B, b, C, ws, PLAIN_FAST)
end
function her2k!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
                B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
                alg::Algorithm)
    return rank_2k!(:her2k!, Val(true), uplo_flag(uplo),
                    rank_k_flag(:her2k!, Val(true), trans, promote_type(eltype(A), eltype(B))),
                    α, A, B, β, C, ws, alg)
end

const Rank2kKernel = Union{typeof(syr2k!),typeof(her2k!)}

# The checks of the entry point before the workspace, as `gemm_entry`; her2k!
# takes a real β.
function rank_2k_entry(kernel::Symbol, herm::Val, fa::OpFlag, α::Number, A::AbstractMatrix,
                       B::AbstractMatrix, β::Number, C::AbstractMatrix,
                       alg::Union{Algorithm,Nothing})
    check_arrays(kernel, A, B, C)
    n, k = op_size(fa, A)
    (size(B) == size(A) && size(C) == (n, n)) || throw_rank_2k_dims(kernel, size(A), size(B),
                                                                   size(C))
    alg === nothing || check_rank_k_algorithm(kernel, alg, A, B, C)
    T = alg === nothing ? compute_type(A, B, C) : compute_type(alg, A, B, C)
    check_result_type(kernel, T, C, :C)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, herm === Val(true) ? real(T) : T, β)
    return (n, k, T, αT, βT)
end

function rank_2k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, α::Number,
                  A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                  ws::Union{Workspace,Nothing}, alg::Algorithm)
    n, k, T, αT, βT = rank_2k_entry(kernel, herm, fa, α, A, B, β, C, alg)
    requires_workspace(alg) && ws === nothing && throw_rank_2k_workspace(kernel, alg)
    ws === nothing || check_workspace(kernel, ws, gemmt_workspace_size(T, n, k, alg))
    return rank_2k_run!(herm, uplo, fa, αT, A, B, βT, C, ws, alg, T, n, k)
end

# The products of `rank_2k!` after the entry checks and the check of the
# workspace, with the converted scalars.
@inline function rank_2k_run!(herm::Val, uplo::UpLo, fa::OpFlag, αT, A::AbstractMatrix,
                              B::AbstractMatrix, βT, C::AbstractMatrix,
                              ws::Union{Workspace,Nothing}, alg::Algorithm, ::Type{T},
                              n::Int, k::Int) where {T}
    # Views and matrices in a workspace run on canonical matrices
    # (`runs_canonical`), so that they share one compiled driver.
    if runs_canonical(A, B, C)
        GC.@preserve A B C begin
            a, b, c = canonical_matrix(A), canonical_matrix(B), canonical_matrix(C)
            rank_2k_arrays!(herm, uplo, fa, αT, a, b, βT, c, ws, alg, T, n, k)
        end
    else
        rank_2k_arrays!(herm, uplo, fa, αT, A, B, βT, C, ws, alg, T, n, k)
    end
    return C
end

# The body of `rank_2k_run!` on the arrays that it passes.
function rank_2k_arrays!(herm::Val, uplo::UpLo, fa::OpFlag, αT, A::AbstractMatrix,
                         B::AbstractMatrix, βT, C::AbstractMatrix,
                         ws::Union{Workspace,Nothing}, alg::Algorithm, ::Type{T}, n::Int,
                         k::Int) where {T}
    n == 0 && return C
    # For a real type her2k! is syr2k!.
    h = T <: Real ? Val(false) : herm
    if k == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uplo, C, βT, n)
        return C
    end
    # The two products of gemmt!, the second with β = 1 on the stored first.
    fb = second_flag(h, fa)
    α2 = h === Val(true) ? conj(αT) : αT
    lay = layout(A, B, C)
    rank_k_kernel!(alg, lay, Val(false), uplo, fa, fb, driver_scalar(alg, T, αT), A, B,
                   driver_scalar(alg, T, βT), C, n, k, ws)
    rank_k_kernel!(alg, lay, Val(false), uplo, fa, fb, driver_scalar(alg, T, α2), B, A,
                   driver_scalar(alg, T, one(real(T))), C, n, k, ws)
    h === Val(true) && real_diagonal!(C, n)
    return C
end

@noinline throw_rank_2k_workspace(kernel::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel: $(nameof(typeof(alg))) needs a workspace of gemmt_workspace_size bytes"))
@noinline throw_rank_2k_dims(kernel, sa, sb, sc) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]), C has size $(sc[1]) × $(sc[2]); A and B " *
                            "must have one size and C must be square with the rows of op(A)"))

default_algorithm(::Rank2kKernel, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

# The depth: that of each gemmt! call, and for the terms of the first call
# the store of the second, once per block of steps, with C as its β = 1
# term (one rounding for a real type, two for a complex one). The weight:
# the sum of the weights of the two calls.
function rounding_depth(::Rank2kKernel, alg::Algorithm, ::Type{T}, n::Integer,
                        k::Integer) where {T<:Number}
    check_dims(n, k)
    inner = rank_k_depth_algorithm(alg)
    D = rounding_depth(gemm!, inner, T, n, n, k)
    (n == 0 || k == 0) && return D
    return D + (T <: Complex ? 2 : 1) * product_store_blocks(inner, k)
end
function underflow_weight(f::Rank2kKernel, alg::Algorithm, ::Type{T}, α::Number, n::Integer,
                          k::Integer) where {T<:Number}
    check_dims(n, k)
    αT = convert_scalar(f === her2k! ? :her2k! : :syr2k!, :α, T, α)
    μ = underflow_weight(gemm!, rank_k_depth_algorithm(alg), T, αT, n, n, k)
    return add_up(Float64(μ), Float64(μ))
end
product_store_blocks(alg::Widened, k::Integer) = storage_blocks(alg.inner, k)
product_store_blocks(alg::Algorithm, k::Integer) = storage_blocks(alg, k)
