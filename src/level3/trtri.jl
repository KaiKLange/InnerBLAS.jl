"""
    InnerBLAS.trtri!(uplo, diag, A[, ws][, alg]) -> (A, info)

Overwrite the triangle `uplo` of the triangular `A` with that of its
inverse, the `trtri` of LAPACK: `'U'` for an upper and `'L'` for a lower
triangular `A`, and `diag == 'U'` for an implicit unit diagonal, which is
not read or written, as that of the inverse is one. The other triangle is
not read or written. `info` is 0 when the inverse was computed, and
otherwise, for `diag == 'N'`, the index of the first diagonal element that
is exactly zero; `A` is then unchanged.

The element type `T` of `A` must satisfy [`factorization_supported`](@ref):
Float16, Float32, Float64 and their complex types, and with the ForwardDiff
extension real dual numbers of these, whose branches read their values. The
inverse is computed in `T` in the stated order of LAPACK's `trti2`. For an
upper triangular `A` the columns are taken in increasing order: for column
`j`, the diagonal element becomes `x = divide(1, A[j, j])` and each element
`i < j`, in increasing `i`, becomes `scale(-x, s)`, with `s` the product of
row `i` of the inverse of the leading block computed so far with the column
of `A` above the diagonal, accumulated from zero with `fma_dot` from the
diagonal outward, the order of the reference [`trmv!`](@ref); with a unit
diagonal `x` is one. A lower triangular `A` takes the columns in decreasing
order, with the inverse of the trailing block and the elements in decreasing
order. [`Reference`](@ref) is this order with scalar loops, and
[`Vectorized`](@ref) computes the products with the vectorized `trmv!`
and the scaling with `scal!`, which give the same bits.

The blocked algorithm [`Blocked`](@ref)`(nb, update, solve, panel)`, the
`trtri` of LAPACK, takes the block columns of `nb` columns in the same
order: for an upper `A`, the block column above the diagonal block becomes
the product of the inverse of the leading block with it, by
[`trmm!`](@ref) with `α = 1` and the algorithm `panel`, and then the
solution of `X * A22 = -W` with the diagonal block `A22`, by
[`trsm!`](@ref) with `α = -1` and the algorithm `solve`; the diagonal
block is then inverted in the order above with `panel`. A `panel` that is a
[`BySize`](@ref) of `gemm!`, or [`Tuned`](@ref)`()`, which stands for the
`BySize` of [`tuned_profile`](@ref), serves the products of `trmm!` with its
tile, with the bits of the default `Vectorized`, and the diagonal blocks are
inverted by that `Vectorized`. A lower `A` takes the block columns from the
last, with the trailing block. `update` is not
used; it is the algorithm of the product of [`potri!`](@ref), which takes
the same `Blocked`. The bits are those of the composition: every algorithm
of `trsm!` gives the bits of its reference, and those of `trmm!` and
`trmv!` that `panel` names give the reference order for these products, so
the bits depend on `nb` only, and `nb >= n` gives the bits of the
reference.

The bound of the residual is that of the theory, chapter "Factorizations,
inverses and solves": `|X A - I| <= K γ(D) |X| |A|` elementwise, with `D`
of [`rounding_depth`](@ref). The workspace holds the buffers of `trsm!`,
[`trtri_workspace_size`](@ref) bytes; a `solve` that needs one, such as
[`Packed`](@ref), raises an `ArgumentError` without it. The products by
`trmm!` take the workspace when it also holds their packed blocks,
[`trmm_workspace_size`](@ref)`(T, 'L', rows, nb, panel)` bytes for the
rows beside a block, with the same bits; on the Xeon, with `Tuned()`, a
workspace of `trmm_workspace_size(T, 'L', n, nb, tuned_profile(T).bysize)`
bytes took the complex inverses of order 1024 from 0.92 to 1.2 times LAPACK
to 0.72 to 0.9 times. An empty `A`
returns `(A, 0)`. Raises a `DimensionMismatch` if `A` is not square, and
an `ArgumentError` for an invalid flag, for arrays with offset axes, for
an unsupported element type, for an algorithm other than these, for
inner algorithms that `trsm!` or `trmm!` do not accept, and for a
workspace of fewer bytes than the query. `alg` defaults to
[`default_algorithm(trtri!, A)`](@ref default_algorithm).
[`Fast`](@ref) selects this default, retaining its singularity preflight,
workspace requirements and arithmetic.
"""
function trtri!(uplo::AbstractChar, diag::AbstractChar, A::AbstractMatrix,
                alg::Algorithm=default_algorithm(trtri!, A))
    return trtri_checked!(uplo_flag(uplo), diag_flag(diag), A, nothing, alg)
end
function trtri!(uplo::AbstractChar, diag::AbstractChar, A::AbstractMatrix, ws::Workspace,
                alg::Algorithm=default_algorithm(trtri!, A))
    return trtri_checked!(uplo_flag(uplo), diag_flag(diag), A, ws, alg)
end

function trtri_checked!(uplo::UpLo, unit::Bool, A::AbstractMatrix,
                        ws::Union{Workspace,Nothing}, alg::Algorithm)
    check_arrays(:trtri!, A)
    n = check_square(:trtri!, A)
    T = eltype(A)
    factorization_supported(T) || throw_factorization_type(:trtri!, T)
    alg = resolve_tuned_panel(resolve_tuned(alg, T), T)
    alg = resolve_factorization(trtri!, alg, T)
    check_trtri_algorithm(:trtri!, alg, A)
    ws === nothing && trtri_needs_workspace(alg) &&
        throw_factorization_workspace(:trtri!, alg)
    ws === nothing || check_workspace(:trtri!, ws, trtri_workspace_size(T, n, alg))
    n == 0 && return (A, 0)
    info = unit ? 0 : zero_diagonal(A, n)
    info == 0 || return (A, info)
    trtri_kernel!(alg, uplo isa Lower, unit, A, n, ws)
    return (A, 0)
end

function check_square(kernel::Symbol, A::AbstractMatrix)
    m, n = size(A)
    m == n && return n
    throw(DimensionMismatch("$kernel: A has size $m × $n; A must be square"))
end

# The index of the first diagonal element that is exactly zero, or 0; the
# value of a dual number decides.
function zero_diagonal(A::AbstractMatrix, n::Int)
    @inbounds for j in 1:n
        iszero(branch_value(A[j, j])) && return j
    end
    return 0
end

check_trtri_algorithm(::Symbol, ::Reference, A::AbstractMatrix) = nothing
check_trtri_algorithm(kernel::Symbol, alg::Vectorized, A::AbstractMatrix) =
    check_algorithm(kernel, alg, A)
function check_trtri_algorithm(kernel::Symbol, alg::Blocked, A::AbstractMatrix)
    check_native(kernel, alg)
    check_solve_algorithm(alg.solve, A)
    if alg.panel isa BySize
        check_vectorized(kernel, A)
    else
        alg.panel isa Union{Reference,Vectorized} || throw_algorithm(kernel, alg.panel)
        check_trtri_algorithm(kernel, alg.panel, A)
    end
    return nothing
end

# A `BySize` panel of `trtri!` and `potri!` serves the products of `trmm!`,
# which it gives the bits of the default `Vectorized`; the diagonal blocks
# are inverted by that `Vectorized`. A `Tuned()` panel stands for the
# `BySize` of the profile.
inversion_panel(alg::BySize, ::Type{T}) where {T} = default_triangular(T)
inversion_panel(alg::Algorithm, ::Type) = alg
resolve_tuned_panel(alg::Algorithm, ::Type) = alg
resolve_tuned_panel(alg::Blocked, ::Type{T}) where {T} =
    alg.panel isa Tuned ?
    Blocked(alg.nb, alg.update, alg.solve, tuned_algorithm(T); crossover=alg.crossover) : alg
check_trtri_algorithm(kernel::Symbol, alg::Algorithm, A::AbstractMatrix) =
    throw_algorithm(kernel, alg)

trtri_needs_workspace(alg::Blocked) = needs_workspace(alg.solve)
trtri_needs_workspace(::Algorithm) = false

"""
    trtri_workspace_size(T, n[, alg]) -> Int

The number of bytes of workspace that `trtri!` with the algorithm `alg` can
use for `A` of order `n` and element type `T`: the maximum over the block
columns of the [`Blocked`](@ref) algorithm of [`trsm_workspace_size`](@ref)
for the solve from the right with the diagonal block and of
[`trmm_workspace_size`](@ref) for the product from the left with the inverse
beside it, whose packed blocks give the same bits, and 0 for the unblocked
algorithms. The rules of [`gemm_workspace_size`](@ref) apply,
with the checks of `trtri!`.
"""
function trtri_workspace_size(::Type{T}, n::Integer, alg::Algorithm=default_trtri(T)) where {T}
    n >= 0 || throw_workspace_dims(:trtri_workspace_size, n, n)
    alg = resolve_tuned_panel(resolve_tuned(alg, T), T)
    alg = resolve_factorization(trtri!, alg, T)
    check_trtri_algorithm(:trtri!, alg, NoElements{T}())
    alg isa Blocked || return 0
    n <= typemax(Int) || throw_workspace_dims(:trtri_workspace_size, n, n)
    n = Int(n)
    bytes = 0
    j0 = 1
    while j0 <= n
        j1 = block_end(j0, alg.nb, n)
        rows = max(j0 - 1, n - j1)
        if rows > 0
            b = j1 - j0 + 1
            bytes = max(bytes, trsm_workspace_size(T, 'R', rows, b, alg.solve),
                        trmm_workspace_size(T, 'L', j0 - 1, b, alg.panel),
                        trmm_workspace_size(T, 'L', n - j1, b, alg.panel))
        end
        j1 == n && break
        j0 = j1 + 1
    end
    return bytes
end

# The last index of the block of `nb` indices from `j0` among `1:n`, without
# overflow for an `nb` or an `n` near `typemax(Int)`; the loops of the
# queries end after the block that ends at `n`, whose successor `n + 1`
# would overflow for `n = typemax(Int)`.
@inline block_end(j0::Int, nb::Int, n::Int) = j0 - 1 + min(nb, n - j0 + 1)

"""
    trtri_kernel!(alg, lower, unit, A, n, ws)

Invert the triangle of the nonempty `A` of order `n` in place, after the
check of the diagonal. Methods are defined per algorithm; the unblocked
kernels are in `src/reference/trtri.jl`.
"""
function trtri_kernel! end

# The blocked kernel: the block columns in the order of LAPACK's trtri, on
# disjoint views of A. For an upper A, block column j0:j1 above the diagonal
# block is multiplied by the inverse of the leading block from the left and
# solved with the diagonal block from the right; then the diagonal block is
# inverted. A lower A takes the blocks from the last, with the trailing
# block.
function trtri_kernel!(alg::Blocked, lower::Bool, unit::Bool, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    nb = alg.nb
    d = unit ? 'U' : 'N'
    blocks = cld(n, nb)
    for s in 1:blocks
        b = lower ? blocks - s + 1 : s
        j0 = (b - 1) * nb + 1
        j1 = min(b * nb, n)
        block = j0:j1
        D = view(A, block, block)
        rest = lower ? ((j1 + 1):n) : (1:(j0 - 1))
        if !isempty(rest)
            X = view(A, rest, rest)
            W = view(A, rest, block)
            compose_trtri_product!(lower ? 'L' : 'U', d, X, W, ws, alg.panel)
            compose_trtri_solve!(lower ? 'L' : 'U', d, D, W, ws, alg.solve)
        end
        trtri_kernel!(inversion_panel(alg.panel, T), lower, unit, D, j1 - j0 + 1, nothing)
    end
    return nothing
end

# The product of the block column by the inverse of the blocks beside it,
# with the workspace when it holds the packed blocks of `trmm!`, which give
# the same bits.
@inline function compose_trtri_product!(uplo::Char, diag::Char, X::AbstractMatrix{T},
                                        W::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                                        alg::Algorithm) where {T}
    o = one(real(T))
    (ws === nothing || length(ws) < trmm_workspace_size(T, 'L', size(W)..., alg)) &&
        return trmm!('L', uplo, 'N', diag, o, X, W, alg)
    return trmm!('L', uplo, 'N', diag, o, X, W, ws, alg)
end
@inline function compose_trtri_solve!(uplo::Char, diag::Char, A::AbstractMatrix{T},
                                      B::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                                      alg::Algorithm) where {T}
    ws === nothing && return trsm!('R', uplo, 'N', diag, -one(real(T)), A, B, alg)
    return trsm!('R', uplo, 'N', diag, -one(real(T)), A, B, ws, alg)
end

# The default algorithm: the blocks of DEFAULT_FACTORIZATION_NB columns with
# the defaults of gemm! (for potri!), trsm! and the triangular products.
default_algorithm(::typeof(trtri!), A::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_trtri(T)
default_algorithm(::typeof(trtri!), A::AbstractMatrix) = Reference()
function default_trtri(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T),
                   default_triangular(T))
end

# The depth (theory, chapter "Factorizations, inverses and solves"): for the
# unblocked algorithms, the depth Dy of the product of order n - 1, then
# max(Dy, 2) for a real type, the reciprocal and the scaling, and Dy + 6 for
# a complex one, the bound of the Smith reciprocal and of the complex
# scaling. For Blocked, the largest over the block columns of the depth of
# the unblocked inverse of the diagonal block and of the sum of the depths
# of the product with the inverse of the leading or trailing block and of
# the solve with the diagonal block. The underflow weight is that of the
# product, or of the product and the solve for a block column. For a complex
# type the weight of the product is multiplied by √2: the bounds of the
# scaling or of the solve contain the modulus of the computed product, which
# carries its allowance, and (1 + √2 γ(c)) (1 + γ(a)) <= √2 (1 + γ(D)) for
# the depth a of the product and the depth c that follows it. The tests add
# the error of the scaling or the division, which reaches the residual
# multiplied by the diagonal element: max |A[j, j]| for a real type and
# 2√2 max |A[j, j]| for a complex one.
function rounding_depth(::typeof(trtri!), alg::Union{Reference,Vectorized}, ::Type{T},
                        n::Integer) where {T<:Number}
    check_dims(n)
    n == 0 && return 0
    Dy = rounding_depth(trmv!, alg, T, Int(n) - 1)
    return T <: Complex ? Dy + 6 : max(Dy, 2)
end
# A `BySize` or `Tuned()` panel inverts the diagonal blocks with the default
# `Vectorized`, or the reference for other element types.
panel_inversion(::Type{T}) where {T} = is_blas_type(T) ? default_triangular(T) : Reference()
rounding_depth(f::typeof(trtri!), ::Union{BySize,Tuned}, ::Type{T},
               n::Integer) where {T<:Number} = rounding_depth(f, panel_inversion(T), T, n)
underflow_weight(f::typeof(trtri!), ::Union{BySize,Tuned}, ::Type{T},
                 n::Integer) where {T<:Number} = underflow_weight(f, panel_inversion(T), T, n)
function rounding_depth(::typeof(trtri!), alg::Blocked, ::Type{T}, n::Integer) where {T<:Number}
    alg = resolve_factorization(trtri!, alg, T)
    check_dims(n)
    D = 0
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, Int(n))
        b = j1 - j0 + 1
        D = max(D, rounding_depth(trtri!, alg.panel, T, b))
        rows = max(j0 - 1, Int(n) - j1)
        rows == 0 || (D = max(D, rounding_depth(trmm!, alg.panel, T, rows) +
                                 rounding_depth(trsm!, Reference(), T, b)))
        j0 = j1 + 1
    end
    return D
end

function underflow_weight(::typeof(trtri!), alg::Union{Reference,Vectorized}, ::Type{T},
                          n::Integer) where {T<:Number}
    check_dims(n)
    n <= 1 && return 0
    w = underflow_weight(trmv!, alg, T, Int(n) - 1)
    return T <: Complex ? mul_up(SQRT2_UP, up(w)) : w
end
function underflow_weight(::typeof(trtri!), alg::Blocked, ::Type{T},
                          n::Integer) where {T<:Number}
    alg = resolve_factorization(trtri!, alg, T)
    check_dims(n)
    μ = 0.0
    j0 = 1
    while j0 <= n
        j1 = min(j0 + alg.nb - 1, Int(n))
        b = j1 - j0 + 1
        μ = max(μ, Float64(underflow_weight(trtri!, alg.panel, T, b)))
        rows = max(j0 - 1, Int(n) - j1)
        if rows > 0
            p = up(underflow_weight(trmm!, alg.panel, T, one(real(T)), rows))
            T <: Complex && (p = mul_up(SQRT2_UP, p))
            w = add_up(p, up(underflow_weight(trsm!, Reference(), T, -one(real(T)), b)))
            μ = max(μ, w)
        end
        j0 = j1 + 1
    end
    return μ
end
