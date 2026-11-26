"""
    InnerBLAS.syrk!(uplo, trans, α, A, β, C[, ws][, alg]) -> C
    InnerBLAS.herk!(uplo, trans, α, A, β, C[, ws][, alg]) -> C

Overwrite the triangle `uplo` of the `n × n` matrix `C` with that of
`α*op(A)*transpose(op(A)) + β*C` (`syrk!`) or `α*op(A)*adjoint(op(A)) + β*C`
(`herk!`), where `op(A)` is `n × k`. The other triangle is neither read nor
written.

`uplo` is `'U'` for the upper triangle, `i <= j`, or `'L'` for the lower one;
`trans` is `'N'` for `op(A) = A`, and `'T'` for `syrk!` or `'C'` for `herk!`
for `op(A)` the transpose or adjoint of `A`, `A` then `k × n`. For real `A`
both kernels accept `'N'`, `'T'` and `'C'`, `'T'` and `'C'` being the same;
for complex `A`, `syrk!` with `'C'` and `herk!` with `'T'` raise an
`ArgumentError`. Lowercase letters are accepted.

Each element of the triangle receives the operations of `gemm!` with `B = A`
and the flags `('N','T')` or `('T','N')` for `syrk!`, and `('N','C')` or
`('C','N')` for `herk!`, with the same algorithm and the scalar values converted as this kernel
converts them, so it has the bits of that
element of `gemm!`. For a complex type, `herk!` computes a real diagonal: an
element of the diagonal is the real part of that of `gemm!`, with `β`
applied to the real part of `C[i,i]`, and its imaginary part is zero, as in
the BLAS. `herk!` takes real `α` and `β`; `syrk!` converts them as `gemm!`
does. With `β == 0`, `C` is written without being read. If `k == 0` or
`α == 0`, the triangle is `β*C`, with a real diagonal for `herk!`, and `A`
is not read.

A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(syrk!, A, C)`](@ref default_algorithm):
for arrays of one BLAS element type the [`BySize`](@ref) of `gemm!`, with the
bits of `gemm!`'s default, those of the reference kernel on blocks of
`kc = 256` steps of `k`; other types take [`Reference`](@ref). With a
workspace `ws` of [`syrk_workspace_size`](@ref) bytes, `BySize` packs the
products that reach its threshold for the flag of `op(A)` (`rank_k`, and for
`op(A)` transposed `rank_k_small` in a small triangle and `rank_k_transposed`
otherwise, from [`GEMM_THRESHOLDS`](@ref)); without one it runs the unpacked
driver. [`Unpacked`](@ref) takes the whole of `k`, with the
bits of the reference kernel, and [`Packed`](@ref) requires a workspace.

The drivers are those of `gemm!` restricted to the triangle: the tiles of
`gemm!` compute the blocks of rows outside the diagonal, and tiles that store
only the elements of the triangle compute the diagonal blocks: tiles of one
vector, or in the packed driver the whole tile when its last vector has rows
of the micro-panel, for a complex tile of two vectors and a real tile of
several; the packed driver skips the micro-tiles outside the
triangle.

Raises a `DimensionMismatch` if `C` is not square or `op(A)` does not have
its rows, and an `ArgumentError` for an invalid flag, for arrays with offset
axes or with element types that are not concrete, for a complex scalar with a
nonzero imaginary part when `T` is real or for `herk!`, and for a `C` that
cannot hold values of `T`. `C` must not alias `A`. A supplied workspace
must not alias either array and must be exclusive to this call.
"""
function syrk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
               β::Number, C::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        n = size(C, 1)
        dims = (n, length(A) ÷ max(n, 1))
        takes_task_workspace(syrk!, alg, dims, A, C) &&
            return with_task_workspace(syrk!, alg, eltype(C), dims, uplo, trans, α, A, β, C)
    end
    return rank_k!(:syrk!, Val(false), uplo_flag(uplo),
                   rank_k_flag(:syrk!, Val(false), trans, eltype(A)), α, A, β, C, nothing,
                   alg)
end
function syrk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
               β::Number, C::AbstractMatrix)
    a = plain_scalar(:syrk!, :α, α, A, C)
    b = plain_scalar(:syrk!, :β, β, A, C)
    plain_kernel_wide(syrk!, nothing,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, C) &&
        return plain_wide!(syrk!, eltype(C), uplo, trans, a, A, b, C)
    return syrk!(uplo, trans, a, A, b, C, PLAIN_FAST)
end
function syrk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
               β::Number, C::AbstractMatrix,
               ws::Workspace)
    a = plain_scalar(:syrk!, :α, α, A, C)
    b = plain_scalar(:syrk!, :β, β, A, C)
    plain_kernel_wide(syrk!, ws,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, C) &&
        return plain_wide!(syrk!, eltype(C), uplo, trans, a, A, b, C, ws)
    return syrk!(uplo, trans, a, A, b, C, ws, PLAIN_FAST)
end
function syrk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
               β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm)
    return rank_k!(:syrk!, Val(false), uplo_flag(uplo),
                   rank_k_flag(:syrk!, Val(false), trans, eltype(A)), α, A, β, C, ws, alg)
end

@doc (@doc syrk!) function herk!(uplo::AbstractChar, trans::AbstractChar, α::Number,
                                 A::AbstractMatrix, β::Number, C::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        n = size(C, 1)
        dims = (n, length(A) ÷ max(n, 1))
        takes_task_workspace(herk!, alg, dims, A, C) &&
            return with_task_workspace(herk!, alg, eltype(C), dims, uplo, trans, α, A, β, C)
    end
    return rank_k!(:herk!, Val(true), uplo_flag(uplo),
                   rank_k_flag(:herk!, Val(true), trans, eltype(A)), α, A, β, C, nothing,
                   alg)
end
function herk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
               β::Number, C::AbstractMatrix)
    a = plain_scalar(:herk!, :α, α, A, C)
    b = plain_scalar(:herk!, :β, β, A, C)
    plain_kernel_wide(herk!, nothing,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, C) &&
        return plain_wide!(herk!, eltype(C), uplo, trans, a, A, b, C)
    return herk!(uplo, trans, a, A, b, C, PLAIN_FAST)
end
function herk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
               β::Number, C::AbstractMatrix,
               ws::Workspace)
    a = plain_scalar(:herk!, :α, α, A, C)
    b = plain_scalar(:herk!, :β, β, A, C)
    plain_kernel_wide(herk!, ws,
                      (plain_transposed(trans), size(C, 1), plain_inner(trans, A)), A, C) &&
        return plain_wide!(herk!, eltype(C), uplo, trans, a, A, b, C, ws)
    return herk!(uplo, trans, a, A, b, C, ws, PLAIN_FAST)
end
function herk!(uplo::AbstractChar, trans::AbstractChar, α::Number, A::AbstractMatrix,
               β::Number, C::AbstractMatrix, ws::Workspace,
               alg::Algorithm)
    return rank_k!(:herk!, Val(true), uplo_flag(uplo),
                   rank_k_flag(:herk!, Val(true), trans, eltype(A)), α, A, β, C, ws, alg)
end

"""
    syrk_workspace_size(T, n, k[, alg]) -> Int

The number of bytes of workspace that `syrk!` and `herk!` with the algorithm
`alg` need for `op(A)` of size `n × k` in the compute type `T`: that of
`gemm!` for an `n × n` product with inner dimension `k`,
[`gemm_workspace_size`](@ref)`(T, n, n, k, alg)`, except that a
[`BySize`](@ref) needs that of its packed algorithm for the products that
reach one of its thresholds `rank_k`, `rank_k_transposed` and `rank_k_small`,
and none for others.
Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of element type `T`. The
rules of `gemm_workspace_size` apply, with the checks of `syrk!`.
"""
syrk_workspace_size(::Type{T}, n::Integer, k::Integer) where {T} =
    plain_products_bytes(alg -> syrk_workspace_size(T, n, k, alg), T)
function syrk_workspace_size(::Type{T}, n::Integer, k::Integer,
                             alg::Algorithm) where {T}
    (n >= 0 && k >= 0) || throw_rank_k_workspace_dims(n, k)
    check_rank_k_algorithm(:syrk!, alg, NoElements{T}())
    bytes = product_workspace_size(:syrk_workspace_size, T, n, n, k,
                                   alg isa BySize ? alg.packed : alg)
    return alg isa BySize && !rank_k_packs_some(alg, n, k) ? 0 : bytes
end

# The transpose flag of a rank-k or rank-2k update: for a complex type the
# symmetric kernels take 'N' and 'T', the Hermitian ones 'N' and 'C'; for a
# real type all take all three.
function rank_k_flag(kernel::Symbol, ::Val{herm}, c::AbstractChar,
                     ::Type{T}) where {herm,T}
    f = op_flag(c, T)
    T <: Complex && f isa (herm ? Trans : ConjTrans) && throw_rank_k_flag(kernel, c, herm)
    return f
end

@noinline throw_rank_k_flag(kernel::Symbol, c::AbstractChar, herm::Bool) =
    throw(ArgumentError("$kernel: the transpose flag $(repr(c)) is not defined for a " *
                        "complex type; use 'N' or $(herm ? "'C'" : "'T'")"))

# The flag of the second factor, op(A)ᵀ or op(A)ᴴ, as an operand B = A of
# gemm!: transposed for op(A) = A, and as stored otherwise; conjugated with
# op(A) = A for herk!.
second_flag(::Val{herm}, ::NoTrans) where {herm} = herm ? ConjTrans() : Trans()
second_flag(::Val{herm}, ::Union{Trans,ConjTrans}) where {herm} = NoTrans()

# The checks of the entry point before the workspace, as `gemm_entry`; herk!
# takes real scalars.
function rank_k_entry(kernel::Symbol, herm::Val, fa::OpFlag, α::Number, A::AbstractMatrix,
                      β::Number, C::AbstractMatrix, alg::Union{Algorithm,Nothing})
    check_arrays(kernel, A, C)
    n, k = op_size(fa, A)
    size(C) == (n, n) || throw_rank_k_dims(kernel, (n, k), size(C))
    alg === nothing || check_rank_k_algorithm(kernel, alg, A, C)
    T = alg === nothing ? compute_type(A, C) : compute_type(alg, A, C)
    check_result_type(kernel, T, C, :C)
    S = herm === Val(true) ? real(T) : T
    αT = convert_scalar(kernel, :α, S, α)
    βT = convert_scalar(kernel, :β, S, β)
    return (n, k, T, αT, βT)
end

function rank_k!(kernel::Symbol, herm::Val, uplo::UpLo, fa::OpFlag, α::Number,
                 A::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Union{Workspace,Nothing}, alg::Algorithm)
    n, k, T, αT, βT = rank_k_entry(kernel, herm, fa, α, A, β, C, alg)
    requires_workspace(alg) && ws === nothing && throw_rank_k_workspace(kernel, alg)
    ws === nothing || check_workspace(kernel, ws, syrk_workspace_size(T, n, k, alg))
    return rank_k_run!(herm, uplo, fa, αT, A, βT, C, ws, alg, T, n, k)
end

# The product of `rank_k!` after the entry checks and the check of the
# workspace, with the converted scalars.
@inline function rank_k_run!(herm::Val, uplo::UpLo, fa::OpFlag, αT, A::AbstractMatrix, βT,
                             C::AbstractMatrix, ws::Union{Workspace,Nothing},
                             alg::Algorithm, ::Type{T}, n::Int, k::Int) where {T}
    # Views and matrices in a workspace run on canonical matrices
    # (`runs_canonical`), so that they share one compiled driver.
    if runs_canonical(A, C)
        GC.@preserve A C begin
            a, c = canonical_matrix(A), canonical_matrix(C)
            rank_k_arrays!(herm, uplo, fa, αT, a, βT, c, ws, alg, T, n, k)
        end
    else
        rank_k_arrays!(herm, uplo, fa, αT, A, βT, C, ws, alg, T, n, k)
    end
    return C
end

# The body of `rank_k_run!` on the arrays that it passes.
function rank_k_arrays!(herm::Val, uplo::UpLo, fa::OpFlag, αT, A::AbstractMatrix, βT,
                        C::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Algorithm,
                        ::Type{T}, n::Int, k::Int) where {T}
    n == 0 && return C
    # For a real type herk! is syrk!, and compiles to the same methods.
    h = T <: Real ? Val(false) : herm
    if k == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uplo, C, βT, n)
        return C
    end
    rank_k_kernel!(alg, layout(A, C), h, uplo, fa, second_flag(h, fa),
                   driver_scalar(alg, T, αT), A, A, driver_scalar(alg, T, βT), C, n, k, ws)
    return C
end

@noinline throw_rank_k_workspace(kernel::Symbol, alg::Algorithm) =
    throw(ArgumentError("$kernel: $(nameof(typeof(alg))) needs a workspace of syrk_workspace_size bytes"))

@noinline throw_rank_k_dims(kernel, sa, sc) =
    throw(DimensionMismatch("$kernel: op(A) has size $(sa[1]) × $(sa[2]), C has size " *
                            "$(sc[1]) × $(sc[2]); C must be square with the rows of op(A)"))

check_rank_k_algorithm(kernel::Symbol, alg::ReferenceAlgorithm, arrays::AbstractArray...) =
    check_reference_elements(alg, arrays...)
check_rank_k_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize},
                       arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
check_rank_k_algorithm(kernel::Symbol, alg::WidenedTiled, arrays::AbstractArray...) =
    check_tiled(kernel, compute_type(alg, arrays...), arrays...)
check_rank_k_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

# The quick path: the triangle times β, column by column (`scale_output!`),
# and for herk! of a complex type a real diagonal, β times its real part.
@noinline function scale_triangle!(alg::Algorithm, ::Val{herm}, uplo::UpLo, C::AbstractMatrix,
                         β::Number, n::Int) where {herm}
    loop = scale_algorithm(alg)
    for j in 1:n
        rows = triangle_rows(uplo, j, n)
        scale_output!(loop, kernel_view(C, rows, j), β, length(rows))
    end
    herm && eltype(C) <: Complex && real_diagonal!(C, n)
    return nothing
end

"""
    rank_k_kernel!(alg, layout, herm, uplo, fa, fb, α, A, B, β, C, n, k, ws)

Overwrite the triangle `uplo` of nonempty `C` (`n × n`) with that of
`α*op(A)*op(B) + β*C`, `op(A)` of `n × k` and `op(B)` of `k × n`, making the
diagonal real for `herm = Val(true)`, for `k >= 1` and nonzero `α` converted
to the compute type, with the checked workspace `ws` or `nothing`; each
element receives the operations of `gemm!` with the flags `fa` and `fb`.
`syrk!` and `herk!` pass `B = A` with the flag `second_flag`. With `β == 0`
it must not read `C`. Methods are defined per algorithm.
"""
function rank_k_kernel! end

default_algorithm(::Union{typeof(syrk!),typeof(herk!)}, A::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)

function rounding_depth(::Union{typeof(syrk!),typeof(herk!)}, alg::Algorithm, ::Type{T},
                        n::Integer, k::Integer) where {T<:Number}
    check_dims(n, k)
    return rounding_depth(gemm!, rank_k_depth_algorithm(alg), T, n, n, k)
end
function underflow_weight(f::Union{typeof(syrk!),typeof(herk!)}, alg::Algorithm,
                          ::Type{T}, α::Number, n::Integer, k::Integer) where {T<:Number}
    check_dims(n, k)
    αT = convert_scalar(f === herk! ? :herk! : :syrk!, :α, f === herk! ? real(T) : T, α)
    return underflow_weight(gemm!, rank_k_depth_algorithm(alg), T, αT, n, n, k)
end
# The blocks of BySize are those of its packed algorithm; the others take the
# whole of k.
rank_k_depth_algorithm(alg::BySize) = alg.packed
rank_k_depth_algorithm(alg::Algorithm) = alg

@noinline throw_rank_k_workspace_dims(n, k) =
    throw(ArgumentError("syrk_workspace_size: dimensions must be nonnegative and the byte count must fit Int; got n=$n, k=$k"))
