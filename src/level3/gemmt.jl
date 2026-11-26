"""
    InnerBLAS.gemmt!(uplo, transA, transB, α, A, B, β, C[, ws][, alg]) -> C

Overwrite the triangle `uplo` of the `n × n` matrix `C` with that of
`α*op(A)*op(B) + β*C`, where `op(A)` is `n × k` and `op(B)` is `k × n`: the
`gemmt` extension of the BLAS. The other triangle of `C` is neither read nor
written. `uplo` is `'U'` for the upper triangle, `i <= j`, or `'L'` for the
lower one; `transA` and `transB` are `'N'`, `'T'` or `'C'` as in
[`gemm!`](@ref), for real and complex types alike. Lowercase letters are
accepted.

Each element of the triangle receives the operations of `gemm!` with the
same flags, scalars, algorithm and workspace, so it has the bits of that
element of `gemm!(transA, transB, α, A, B, β, C)`. The contract of `gemm!`
holds in every other respect: the compute type and the conversion of the
scalars, `β == 0` without reading `C`, the quick path for `k == 0` or
`α == 0`, which scales the triangle by `β` without reading `A` or `B`, and
the reference loops for other layouts. `gemmt!` neither makes the diagonal
real nor assumes any symmetry of the result.

A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(gemmt!, A, B, C)`](@ref
default_algorithm): for arrays of one BLAS element type the
[`BySize`](@ref) of `gemm!`; other types take [`Reference`](@ref). The drivers
are those of [`syrk!`](@ref): with a workspace `ws` of
[`gemmt_workspace_size`](@ref) bytes, `BySize` packs the products that reach
its threshold for the flag of `op(A)` (`rank_k`, and for `op(A)` transposed
`rank_k_small` in a small triangle with `op(B) = B` and `rank_k_transposed`
otherwise), and otherwise runs the unpacked driver on the same blocks of
`kc` steps.
[`Unpacked`](@ref) takes the whole of `k`, and [`Packed`](@ref) requires a
workspace. With both flags transposed, the unpacked driver computes the other
triangle of `transpose(C) = op(B)ᵀ op(A)ᵀ`, as `gemm!` computes the whole of
it, with the same bits.

Raises a `DimensionMismatch` if `C` is not square with the rows of `op(A)`
or `op(B)` does not have the columns of `C` and the columns of `op(A)` as its
rows, and an `ArgumentError` for an invalid flag, for arrays with offset axes
or with element types that are not concrete, for a complex scalar with a
nonzero imaginary part when `T` is real, for a `C` that cannot hold values of
`T`, and for an algorithm that `gemm!` does not accept or for
[`Vectorized`](@ref). `C` must not alias
`A` or `B`. A supplied workspace must not alias any array and must be
exclusive to this call.
"""
function gemmt!(uplo::AbstractChar, transA::AbstractChar, transB::AbstractChar, α::Number,
                A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        n = size(C, 1)
        dims = (n, length(A) ÷ max(n, 1))
        takes_task_workspace(gemmt!, alg, dims, A, B, C) &&
            return with_task_workspace(gemmt!, alg, eltype(C), dims, uplo, transA, transB,
                                       α, A, B, β, C)
    end
    return gemmt_flag_a!(uplo_flag(uplo), transA, transB, α, A, B, β, C, nothing, alg)
end
function gemmt!(uplo::AbstractChar, transA::AbstractChar, transB::AbstractChar, α::Number,
                A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix)
    a = plain_scalar(:gemmt!, :α, α, A, B, C)
    b = plain_scalar(:gemmt!, :β, β, A, B, C)
    plain_kernel_wide(gemmt!, nothing,
                      (plain_transposed(transA) | plain_transposed(transB), size(C, 1),
                              plain_inner(transA, A)), A, B, C) &&
        return plain_wide!(gemmt!, eltype(C), uplo, transA, transB, a, A, B, b, C)
    return gemmt!(uplo, transA, transB, a, A, B, b, C, PLAIN_FAST)
end
function gemmt!(uplo::AbstractChar, transA::AbstractChar, transB::AbstractChar, α::Number,
                A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                ws::Workspace)
    a = plain_scalar(:gemmt!, :α, α, A, B, C)
    b = plain_scalar(:gemmt!, :β, β, A, B, C)
    plain_kernel_wide(gemmt!, ws,
                      (plain_transposed(transA) | plain_transposed(transB), size(C, 1),
                              plain_inner(transA, A)), A, B, C) &&
        return plain_wide!(gemmt!, eltype(C), uplo, transA, transB, a, A, B, b, C, ws)
    return gemmt!(uplo, transA, transB, a, A, B, b, C, ws, PLAIN_FAST)
end
function gemmt!(uplo::AbstractChar, transA::AbstractChar, transB::AbstractChar, α::Number,
                A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
                ws::Workspace, alg::Algorithm)
    return gemmt_flag_a!(uplo_flag(uplo), transA, transB, α, A, B, β, C, ws, alg)
end

# The flags one at a time, as `gemm!` resolves them, so that each union split
# has two or three alternatives.
gemmt_flag_a!(uplo::UpLo, transA::AbstractChar, transB::AbstractChar, α::Number,
              A::AbstractMatrix, B::AbstractMatrix, β::Number, C::AbstractMatrix,
              ws::Union{Workspace,Nothing}, alg::Algorithm) =
    gemmt_flag_b!(uplo, op_flag(transA, eltype(A)), transB, α, A, B, β, C, ws, alg)
gemmt_flag_b!(uplo::UpLo, fa::OpFlag, transB::AbstractChar, α::Number, A::AbstractMatrix,
              B::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Union{Workspace,Nothing},
              alg::Algorithm) =
    gemmt_checked!(uplo, fa, op_flag(transB, eltype(B)), α, A, B, β, C, ws, alg)

# The checks of the entry point before the workspace, as `gemm_entry`. The
# `Tuned` overload (`src/tuned.jl`) runs them before it resolves the
# algorithm.
function gemmt_entry(fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                     β::Number, C::AbstractMatrix, alg::Union{Algorithm,Nothing})
    check_arrays(:gemmt!, A, B, C)
    n, k = op_size(fa, A)
    kb, nb = op_size(fb, B)
    (kb == k && nb == n && size(C) == (n, n)) || throw_gemmt_dims((n, k), (kb, nb), size(C))
    alg === nothing || check_rank_k_algorithm(:gemmt!, alg, A, B, C)
    T = alg === nothing ? compute_type(A, B, C) : compute_type(alg, A, B, C)
    check_result_type(:gemmt!, T, C, :C)
    αT = convert_scalar(:gemmt!, :α, T, α)
    βT = convert_scalar(:gemmt!, :β, T, β)
    return (n, k, T, αT, βT)
end

function gemmt_checked!(uplo::UpLo, fa::OpFlag, fb::OpFlag, α::Number, A::AbstractMatrix,
                        B::AbstractMatrix, β::Number, C::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Algorithm)
    n, k, T, αT, βT = gemmt_entry(fa, fb, α, A, B, β, C, alg)
    requires_workspace(alg) && ws === nothing && throw_gemmt_workspace(alg)
    ws === nothing || check_workspace(:gemmt!, ws, gemmt_workspace_size(T, n, k, alg))
    return gemmt_run!(uplo, fa, fb, αT, A, B, βT, C, ws, alg, T, n, k)
end

# The product of `gemmt_checked!` after the entry checks and the check of
# the workspace, with the converted scalars.
@inline function gemmt_run!(uplo::UpLo, fa::OpFlag, fb::OpFlag, αT, A::AbstractMatrix,
                            B::AbstractMatrix, βT, C::AbstractMatrix,
                            ws::Union{Workspace,Nothing}, alg::Algorithm, ::Type{T}, n::Int,
                            k::Int) where {T}
    # Views and matrices in a workspace run on canonical matrices
    # (`runs_canonical`), so that they share one compiled driver.
    if runs_canonical(A, B, C)
        GC.@preserve A B C begin
            a, b, c = canonical_matrix(A), canonical_matrix(B), canonical_matrix(C)
            gemmt_arrays!(uplo, fa, fb, αT, a, b, βT, c, ws, alg, T, n, k)
        end
    else
        gemmt_arrays!(uplo, fa, fb, αT, A, B, βT, C, ws, alg, T, n, k)
    end
    return C
end

# The body of `gemmt_run!` on the arrays that it passes.
function gemmt_arrays!(uplo::UpLo, fa::OpFlag, fb::OpFlag, αT, A::AbstractMatrix,
                       B::AbstractMatrix, βT, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm, ::Type{T}, n::Int,
                       k::Int) where {T}
    n == 0 && return C
    if k == 0 || exact_zero(αT)
        scale_triangle!(alg, Val(false), uplo, C, βT, n)
        return C
    end
    rank_k_kernel!(alg, layout(A, B, C), Val(false), uplo, fa, fb, driver_scalar(alg, T, αT),
                   A, B, driver_scalar(alg, T, βT), C, n, k, ws)
    return C
end

@noinline throw_gemmt_workspace(alg::Algorithm) =
    throw(ArgumentError("gemmt!: $(nameof(typeof(alg))) needs a workspace of gemmt_workspace_size bytes"))
@noinline throw_gemmt_workspace_dims(n, k) =
    throw(ArgumentError("gemmt_workspace_size: dimensions must be nonnegative and the byte " *
                        "count must fit Int; got n=$n, k=$k"))
@noinline throw_gemmt_dims(sa, sb, sc) =
    throw(DimensionMismatch("gemmt!: op(A) has size $(sa[1]) × $(sa[2]), op(B) has size " *
                            "$(sb[1]) × $(sb[2]), C has size $(sc[1]) × $(sc[2]); C must " *
                            "be square with the rows of op(A) and the columns of op(B)"))

"""
    gemmt_workspace_size(T, n, k[, alg]) -> Int

The number of bytes of workspace that `gemmt!` with the algorithm `alg` needs
for `op(A)` of size `n × k` and `op(B)` of size `k × n` in the compute type
`T`: that of [`syrk_workspace_size`](@ref)`(T, n, k, alg)`, whose drivers
`gemmt!` shares. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of
element type `T`. A call with a smaller workspace raises an `ArgumentError`.
The rules of `gemm_workspace_size` apply, with the checks of `gemmt!`.
"""
gemmt_workspace_size(::Type{T}, n::Integer, k::Integer) where {T} =
    plain_products_bytes(alg -> gemmt_workspace_size(T, n, k, alg), T)
function gemmt_workspace_size(::Type{T}, n::Integer, k::Integer,
                              alg::Algorithm) where {T}
    (n >= 0 && k >= 0) || throw_gemmt_workspace_dims(n, k)
    check_rank_k_algorithm(:gemmt!, alg, NoElements{T}())
    bytes = product_workspace_size(:gemmt_workspace_size, T, n, n, k,
                                   alg isa BySize ? alg.packed : alg)
    return alg isa BySize && !rank_k_packs_some(alg, n, k) ? 0 : bytes
end

default_algorithm(::typeof(gemmt!), A::AbstractMatrix{T}, B::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

# The depth and the weight of gemm! for an n × n product with inner dimension
# k, on the blocks of the algorithm, as for syrk!.
function rounding_depth(::typeof(gemmt!), alg::Algorithm, ::Type{T}, n::Integer,
                        k::Integer) where {T<:Number}
    check_dims(n, k)
    return rounding_depth(gemm!, rank_k_depth_algorithm(alg), T, n, n, k)
end
function underflow_weight(::typeof(gemmt!), alg::Algorithm, ::Type{T}, α::Number, n::Integer,
                          k::Integer) where {T<:Number}
    check_dims(n, k)
    return underflow_weight(gemm!, rank_k_depth_algorithm(alg), T,
                            convert_scalar(:gemmt!, :α, T, α), n, n, k)
end
