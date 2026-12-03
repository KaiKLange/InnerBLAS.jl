# A batch validates shared arguments once, then runs each problem on the
# calling thread. The batch index is last so each problem is a contiguous
# column or matrix slice. Reproducible algorithms match the corresponding
# standalone calls; Fast can select a different batch composition.
# The caller controls parallelism by dividing the batch into views.

"""
    InnerBLAS.ger_batch!(α, X, Y, A[, alg]) -> A
    InnerBLAS.gerc_batch!(α, X, Y, A[, alg]) -> A

The rank-one updates of [`ger!`](@ref) and [`gerc!`](@ref) for a batch of
`b` problems: `A[:, :, i]` becomes `A[:, :, i] + α*X[:, i]*transpose(Y[:,
i])`, with `adjoint(Y[:, i])` for `gerc_batch!`, for `i = 1, ..., b` in
this order, where `A` is `m × n × b`, `X` is `m × b` and `Y` is `n × b`.
Each problem gives the bits of `ger!(α, view(X, :, i), view(Y, :, i),
view(A, :, :, i), alg)`, or of `gerc!`. The arrays, the dimensions, the
algorithm, the compute type and `α` are checked once, before any write. `A`
must not alias `X` or `Y`. A call without `alg` runs [`Fast`](@ref). The reproducible default is the default of `ger!` for the
element types, [`default_algorithm(ger_batch!, X, Y, A)`](@ref
default_algorithm).

Raises the errors of `ger!`, with a `DimensionMismatch` unless the sizes
and the batch counts fit.
"""
function ger_batch!(α::Number, X::AbstractMatrix, Y::AbstractMatrix, A::AbstractArray{<:Any,3})
    a = plain_scalar(:ger_batch!, :α, α, X, Y, A)
    return ger_batch!(a, X, Y, A, plain_algorithm(ger_batch!, X, Y, A))
end
function ger_batch!(α::Number, X::AbstractMatrix, Y::AbstractMatrix, A::AbstractArray{<:Any,3},
                    alg::Algorithm)
    ger_batch_checked!(:ger_batch!, Val(false), α, X, Y, A, alg)
    return A
end
function gerc_batch!(α::Number, X::AbstractMatrix, Y::AbstractMatrix,
                     A::AbstractArray{<:Any,3})
    a = plain_scalar(:gerc_batch!, :α, α, X, Y, A)
    return gerc_batch!(a, X, Y, A, plain_algorithm(gerc_batch!, X, Y, A))
end
function gerc_batch!(α::Number, X::AbstractMatrix, Y::AbstractMatrix,
                     A::AbstractArray{<:Any,3},
                     alg::Algorithm)
    ger_batch_checked!(:gerc_batch!, Val(eltype(Y) <: Complex), α, X, Y, A, alg)
    return A
end

@doc (@doc ger_batch!) gerc_batch!

function ger_batch_checked!(kernel::Symbol, conj_y::Val, α::Number, X::AbstractMatrix,
                            Y::AbstractMatrix, A::AbstractArray{<:Any,3}, alg::Algorithm)
    check_arrays(kernel, X, Y, A)
    m, n, b = size(A)
    (size(X) == (m, b) && size(Y) == (n, b)) ||
        throw_ger_batch_dims(kernel, size(A), size(X), size(Y))
    check_algorithm(kernel, alg, X, Y, A)
    T = compute_type(alg, X, Y, A)
    check_result_type(kernel, T, A, :A)
    αT = convert_scalar(kernel, :α, T, α)
    (m == 0 || n == 0 || exact_zero(αT)) && return nothing
    for i in 1:b
        x, y, Ai = view(X, :, i), view(Y, :, i), view(A, :, :, i)
        ger_kernel!(alg, layout(Ai, x, y), conj_y, αT, x, y, Ai, m, n)
    end
    return nothing
end

# The messages are built out of line from the sizes, so that the entries set
# up no GC frame for them.
@noinline throw_batch_dims(kernel::Symbol, sizes::String) =
    throw(DimensionMismatch("$kernel: $sizes"))
@noinline throw_ger_batch_dims(kernel::Symbol, sa::Dims{3}, sx::Dims{2}, sy::Dims{2}) =
    throw_batch_dims(kernel, "A has size $(sa[1]) × $(sa[2]) × $(sa[3]), X has size " *
                             "$(sx[1]) × $(sx[2]), Y has size $(sy[1]) × $(sy[2])")
@noinline throw_trsv_batch_dims(sa::Dims{3}, sx::Dims{2}) =
    throw_batch_dims(:trsv_batch!, "A has size $(sa[1]) × $(sa[2]) × $(sa[3]), X has size " *
                                   "$(sx[1]) × $(sx[2]); each A must be " *
                                   "square with the order of its column of X")
@noinline throw_gemv_batch_dims(sa::Dims{2}, sx::Dims{2}, sy::Dims{2}) =
    throw_batch_dims(:gemv_batch!, "op(A) has size $(sa[1]) × $(sa[2]), X has size " *
                                   "$(sx[1]) × $(sx[2]), Y has size $(sy[1]) × $(sy[2])")
@noinline throw_nrm2_batch_dims(sx::Dims{2}, n::Int) =
    throw_batch_dims(:nrm2_batch!, "X has size $(sx[1]) × $(sx[2]), r has length $n")

"""
    InnerBLAS.trsv_batch!(uplo, trans, diag, A, X[, alg]) -> X

The triangular solves of [`trsv!`](@ref) for a batch of `b` problems:
`X[:, i]` becomes the solution of `op(A[:, :, i])*x = X[:, i]` for `i = 1,
..., b` in this order, where `A` is `n × n × b` and `X` is `n × b`, with
the flags of `trsv!` for every problem. Reproducible algorithms give the bits
of `trsv!(uplo, trans, diag, view(A, :, :, i), view(X, :, i), alg)`.
Fast resolves the batch default once; it does not select standalone TRSV's
blocked or narrower transposed routes. The
flags, the arrays, the dimensions, the algorithm and the compute type are
checked once, before any write. `X` must not alias `A`. A call without `alg` runs [`Fast`](@ref). The reproducible default is
the default of `trsv!` for the element types,
[`default_algorithm(trsv_batch!, A, X)`](@ref default_algorithm).
[`Widened`](@ref) is accepted over `Reference()` and over `Fast()`; a widened
`Vectorized` raises an `ArgumentError`, because the batch has no workspace
for the copy of `x` that it needs.

Raises the errors of `trsv!`, with a `DimensionMismatch` unless the sizes
and the batch counts fit.
"""
function trsv_batch!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
                     A::AbstractArray{<:Any,3}, X::AbstractMatrix,
                     alg::Algorithm=plain_algorithm(trsv_batch!, A, X))
    upper = uplo_flag(uplo) isa Upper
    fa = op_flag(trans, eltype(A))
    unit = diag_flag(diag)
    check_arrays(:trsv_batch!, A, X)
    n, n2, b = size(A)
    (n == n2 && size(X) == (n, b)) ||
        throw_trsv_batch_dims(size(A), size(X))
    check_algorithm(:trsv_batch!, alg, A, X)
    T = compute_type(alg, A, X)
    solve_supported(T) || throw_solve_type(:trsv_batch!, T)
    check_result_type(:trsv_batch!, T, X, :X)
    n == 0 && return X
    # The flags of the left side of trsm!: forward for a lower op(A).
    flags = TrsmFlags(Val(true), op_lower(upper, fa), unit)
    for i in 1:b
        Ai, x = view(A, :, :, i), view(X, :, i)
        trsv_kernel!(alg, layout(Ai, x), flags, fa, Ai, x, n)
    end
    return X
end

"""
    InnerBLAS.gemv_batch!(trans, α, A, X, β, Y[, ws][, alg]) -> Y

The products of [`gemv!`](@ref) with one matrix and several right-hand
sides: `Y[:, i]` becomes `α*op(A)*X[:, i] + β*Y[:, i]` for `i = 1, ...,
b` in this order, where `op(A)` is `m × n`, `X` is `n × b` and `Y` is
`m × b`. Reproducible algorithms give each column the bits of `gemv!(trans, α, A, view(X, :, i),
β, view(Y, :, i)[, ws], alg)`, with its quick paths: `β == 0` writes `Y`
without reading it, and `α == 0` or `n == 0` gives `β*Y` without reading
`A` or `X`. The arrays, the dimensions, the algorithm, the compute type, the
scalars and the workspace are checked once, before any write; the
workspace, of [`gemv_workspace_size`](@ref)`(T, m, n, alg)` bytes, serves
the columns in turn. `Y` must not alias `A` or `X`. A call without `alg` runs [`Fast`](@ref). The reproducible default is the
default of `gemv!` for the element types,
[`default_algorithm(gemv_batch!, A, X, Y)`](@ref default_algorithm).

With a `Vectorized` algorithm and unit-stride `A`, `X` and `Y`, the
columns are taken in pairs, each pair by one pass over `A` that loads each
vector of `A` once for both, except that `'N'` takes single columns where
`gemv!` takes its column form. The bits are those of the single calls.

With [`Fast`](@ref), eligible shared-matrix batches run as one GEMM, using
packing when the workspace sized by [`gemv_batch_workspace_size`](@ref) permits it. This route can
change the accumulation order. The policy's `gemv_batch_rows` field, matrix
shape, type, size, and finite-alpha checks determine eligibility; see
[Fast policy](@ref fast-policy). GEMV's Fast accuracy queries cover both routes.

Raises the errors of `gemv!`, with a `DimensionMismatch` unless the sizes
and the column counts fit.
"""
function gemv_batch!(trans::AbstractChar, α::Number, A::AbstractMatrix, X::AbstractMatrix,
                     β::Number, Y::AbstractMatrix)
    a = plain_scalar(:gemv_batch!, :α, α, A, X, Y)
    b = plain_scalar(:gemv_batch!, :β, β, A, X, Y)
    return gemv_batch!(trans, a, A, X, b, Y, plain_algorithm(gemv_batch!, A, X, Y))
end
function gemv_batch!(trans::AbstractChar, α::Number, A::AbstractMatrix, X::AbstractMatrix,
                     β::Number, Y::AbstractMatrix,
                     alg::Algorithm)
    return gemv_batch_checked!(op_flag(trans, eltype(A)), α, A, X, β, Y, nothing, alg)
end
function gemv_batch!(trans::AbstractChar, α::Number, A::AbstractMatrix, X::AbstractMatrix,
                     β::Number, Y::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:gemv_batch!, :α, α, A, X, Y)
    b = plain_scalar(:gemv_batch!, :β, β, A, X, Y)
    return gemv_batch!(trans, a, A, X, b, Y, ws, plain_algorithm(gemv_batch!, A, X, Y))
end
function gemv_batch!(trans::AbstractChar, α::Number, A::AbstractMatrix, X::AbstractMatrix,
                     β::Number, Y::AbstractMatrix, ws::Workspace,
                     alg::Algorithm)
    return gemv_batch_checked!(op_flag(trans, eltype(A)), α, A, X, β, Y, ws, alg)
end

"""
    gemv_batch_workspace_size(T, m, n, b[, alg]) -> Int

Workspace in bytes for `gemv_batch!` with an `m × n` matrix after transposition
and `b` right-hand sides. Includes optional GEMM packing space when Fast can
select that route for either orientation. The smaller `gemv_workspace_size`
remains sufficient for column operations or an unpacked batch.
"""
function gemv_batch_workspace_size(::Type{T}, m::Integer, n::Integer, b::Integer,
                                   alg::Algorithm=plain_algorithm()) where {T}
    check_batch_workspace_dims(m, n, b)
    return gemv_workspace_size(T, m, n, alg)
end

function check_batch_workspace_dims(m, n, b)
    all(x -> 0 <= x <= typemax(Int), (m, n, b)) ||
        throw_named_workspace_dims(:gemv_batch_workspace_size, :m => m, :n => n, :b => b)
end

# The dimensions of op(A) and the number of columns, checked against X and Y.
function check_gemv_batch_dims(flag::OpFlag, A::AbstractMatrix, X::AbstractMatrix,
                               Y::AbstractMatrix)
    m, n = op_size(flag, A)
    b = size(X, 2)
    (size(X, 1) == n && size(Y) == (m, b)) ||
        throw_gemv_batch_dims((m, n), size(X), size(Y))
    return m, n, b
end

function gemv_batch_checked!(flag::OpFlag, α::Number, A::AbstractMatrix, X::AbstractMatrix,
                             β::Number, Y::AbstractMatrix, ws::Union{Workspace,Nothing},
                             alg::Algorithm)
    check_arrays(:gemv_batch!, A, X, Y)
    m, n, b = check_gemv_batch_dims(flag, A, X, Y)
    check_algorithm(:gemv_batch!, alg, A, X, Y)
    T = compute_type(alg, A, X, Y)
    check_result_type(:gemv_batch!, T, Y)
    αT = convert_scalar(:gemv_batch!, :α, T, α)
    βT = convert_scalar(:gemv_batch!, :β, T, β)
    ws === nothing || check_workspace(:gemv_batch!, ws, gemv_workspace_size(T, m, n, alg))
    (m == 0 || b == 0) && return Y
    k = 1
    if !(n == 0 || exact_zero(αT))
        while k < b && gemv_pair!(alg, flag, αT, A, X, βT, Y, k, m, n, ws)
            k += 2
        end
    end
    # Finish an odd last column, or every column when the pair path declines.
    # Shared validation above still precedes every possible output write.
    for i in k:b
        x, y = view(X, :, i), view(Y, :, i)
        if n == 0 || exact_zero(αT)
            scale_output!(alg, y, βT, m)
        else
            gemv_kernel!(alg, kernel_layout(alg, A, x, y), flag, αT, A, x, βT, y, m, n, ws)
        end
    end
    return Y
end

"""
    InnerBLAS.nrm2_batch!(r, X[, alg]) -> r

The Euclidean norms of [`nrm2`](@ref) for the columns of `X`: `r[j]`
becomes the norm of `X[:, j]` for `j = 1, ..., b` in this order, where `X`
is `m × b` and `r` has length `b`. Each gives the bits of
`nrm2(view(X, :, j), alg)`, zero for `m == 0`, and its error bound. The
arrays, the dimensions, the algorithm, the element type and the type of `r`
are checked once, before any write. `r` must not alias `X`, and it holds
the real result type of `nrm2`, or a floating-point type to which the
results are rounded. A call without `alg` runs [`Fast`](@ref). The reproducible default is the default of `nrm2` for the
element type of `X` when `r` has its real type, and to `Reference()`
otherwise, [`default_algorithm(nrm2_batch!, r, X)`](@ref
default_algorithm). With `Fast()`, the batch selects that default once;
the single-column bit comparison uses the selected algorithm. In particular,
a different output type selects `Reference()` even if standalone
`nrm2(x, Fast())` would select a vector algorithm.

Raises the errors of `nrm2`, with a `DimensionMismatch` unless the length
of `r` is the number of columns of `X`, and an `ArgumentError` for an `r`
that cannot hold the norms.
"""
function nrm2_batch!(r::AbstractVector, X::AbstractMatrix,
                     alg::Algorithm=plain_algorithm(nrm2_batch!, r, X))
    check_arrays(:nrm2_batch!, r, X)
    m, b = size(X)
    vector_length(r) == b ||
        throw_nrm2_batch_dims(size(X), length(r))
    if alg isa Nrm2Sequential
        check_vectorized(:nrm2_batch!, X)
    else
        check_algorithm(:nrm2_batch!, alg, X)
    end
    norm_supported(eltype(X)) || throw_norm_type(:nrm2_batch!, eltype(X))
    R = nrm2_result_type(alg, X)
    check_result_type(:nrm2_batch!, R, r, :r)
    for j in 1:b
        x = view(X, :, j)
        @inbounds r[j] = m == 0 ? zero(R) : nrm2_kernel(alg, layout(x), x, m, NormResult())
    end
    return r
end

# The defaults: those of the single kernels for the element types.
default_algorithm(::Union{typeof(ger_batch!),typeof(gerc_batch!)}, X::AbstractMatrix,
                  Y::AbstractMatrix, A::AbstractArray{<:Any,3}) =
    default_algorithm(ger!, NoElementsVector{eltype(X)}(), NoElementsVector{eltype(Y)}(),
                      NoElements{eltype(A)}())
default_algorithm(::typeof(trsv_batch!), A::AbstractArray{<:Any,3}, X::AbstractMatrix) =
    default_algorithm(trsv!, NoElements{eltype(A)}(), NoElementsVector{eltype(X)}())
default_algorithm(::typeof(gemv_batch!), A::AbstractMatrix, X::AbstractMatrix,
                  Y::AbstractMatrix) =
    default_algorithm(gemv!, NoElements{eltype(A)}(), NoElementsVector{eltype(X)}(),
                      NoElementsVector{eltype(Y)}())

# The norms take the real type of the matrix: other types of `r` are mixed.
default_algorithm(::typeof(nrm2_batch!), r::AbstractVector, X::AbstractMatrix) =
    eltype(r) === real(eltype(X)) ? default_algorithm(nrm2, NoElementsVector{eltype(X)}()) :
    Reference()

array_kinds(::Union{typeof(ger_batch!),typeof(gerc_batch!)}) = (:matrix, :matrix, :array3)
array_kinds(::typeof(trsv_batch!)) = (:array3, :matrix)
array_kinds(::typeof(gemv_batch!)) = (:matrix, :matrix, :matrix)
array_kinds(::typeof(nrm2_batch!)) = (:real_vector, :matrix)
