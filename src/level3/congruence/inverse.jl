"""
    InnerBLAS.pocong!(uploC, uploF, α, F, U, β, C, ws[, alg]) -> C

The inverse congruence of the triangle `uploC` of `C`,
`α*adjoint(U)*inv(A)*U + β*C`, for the Hermitian positive definite `A`
given by its Cholesky factor `F` in the triangle `uploF` of an `m × m`
matrix, as [`potrf!`](@ref) leaves it: `A = F*adjoint(F)` for `'L'` and
`A = adjoint(F)*F` for `'U'`. `U` is `m × n` and `C` is `n × n`; for a
real type the adjoints are transposes. This is the Schur-complement update
`C - Uᴴ A⁻¹ U` when `α = -1` and `β = 1`. The inverse is never formed.

The update is `Y = F⁻¹ U` (`'L'`) or `Y = F⁻ᴴ U` (`'U'`) by
[`trsm!`](@ref) on a copy of `U` in the compute type in the workspace,
and the triangle of `α*Yᴴ*Y + β*C` by [`herk!`](@ref) with the algorithm
`alg`, so each element has the bits of these calls; `α` and `β` are real,
the diagonal of `C` is real, and only the triangle `uploC` is written.
With `β == 0`, `C` is not read; with `α == 0` or `m == 0`, the triangle is
`β*C` and `F` and `U` are not read. The workspace, of at least
[`pocong_workspace_size`](@ref)`(T, m, n, alg)` bytes, holds `Y` and the
workspaces of the two kernels; it is required and must be exclusive to the
call. Use the same algorithm for both kernels. Options include `Reference()`,
`Widened{F}(Reference())`, `Widened{F}(Fast())`, `Unpacked`, `Packed`,
`BySize` and [`Fast`](@ref). Omitting the algorithm selects `Fast()`.
The reproducible choice [`default_algorithm(pocong!, F, U, C)`](@ref default_algorithm)
uses the GEMM default. The depth is the sum of the solve and product depths
([`rounding_depth`](@ref)`(pocong!, alg, T, m, n)`). With `m == 0` and
`n > 0`, only the scaling by real `β` contributes to the depth.

Incompatible shapes raise `DimensionMismatch` and a short workspace raises
`ArgumentError`. The checks of `trsm!` and `herk!` also apply. For a
non-bits compute type such as `BigFloat`, the call allocates a separate
typed matrix for the intermediate.
"""
function pocong!(uploC::AbstractChar, uploF::AbstractChar, α::Number, F::AbstractMatrix,
                 U::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:pocong!, :α, α, F, U, C)
    b = plain_scalar(:pocong!, :β, β, F, U, C)
    return pocong!(uploC, uploF, a, F, U, b, C, ws, plain_algorithm(pocong!, F, U, C))
end
function pocong!(uploC::AbstractChar, uploF::AbstractChar, α::Number, F::AbstractMatrix,
                 U::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
                 alg::Algorithm)
    alg, policy = congruence_algorithms(pocong!, alg, F, U, C)
    lowerC = uplo_flag(uploC) isa Lower
    lowerF = uplo_flag(uploF) isa Lower
    check_arrays(:pocong!, F, U, C)
    m, n = check_congruence_dims(:pocong!, true, F, U, C)
    check_congruence_algorithm(:pocong!, alg, F, U, C)
    T = compute_type(alg, F, U, C)
    solve_supported(T) || throw_solve_type(:pocong!, T)
    check_result_type(:pocong!, T, C, :C)
    αT = product_scalar(:pocong!, :α, T, α)
    βT = product_scalar(:pocong!, :β, T, β)
    check_workspace(:pocong!, ws, pocong_workspace_size(T, m, n, policy))
    n == 0 && return C
    h = T <: Real ? Val(false) : Val(true)
    uc = lowerC ? Lower() : Upper()
    if m == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uc, C, βT, n)
        return C
    end
    GC.@preserve F U C ws begin
        f, c = canonical_matrix(F), canonical_matrix(C)
        Y, rest = congruence_buffers(T, ws, m, n, true)
        copy_converted!(Y, U, m, n)
        t = T <: Complex ? 'C' : 'T'
        if lowerF
            trsm!('L', 'L', 'N', 'N', one(real(T)), f, Y, rest, solve_algorithm(alg))
        else
            trsm!('L', 'U', t, 'N', one(real(T)), f, Y, rest, solve_algorithm(alg))
        end
        rank_k = T <: Complex ? herk! : syrk!
        rank_k(lowerC ? 'L' : 'U', t, αT, Y, βT, c, rest, alg)
    end
    return C
end

# The algorithm of trsm! with the parameters of a product algorithm: the
# same algorithm for one side.
solve_algorithm(alg::Algorithm) = alg

"""
    pocong_workspace_size(T, m, n[, alg]) -> Int

The bytes of workspace of `pocong!` for a factor of order `m` and `C` of
order `n` in the compute type `T`: the copy `Y` of `U`, `m n` elements of
`T` at a 64-byte boundary, and after it the larger of the workspaces of
`trsm!` for the left side (`trsm_workspace_size`) and of `herk!`
(`syrk_workspace_size`). The rules of `sycong_workspace_size` apply.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function pocong_workspace_size(::Type{T}, m::Integer, n::Integer,
                               alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:pocong_workspace_size, m, n)
    check_congruence_algorithm(:pocong!, alg, NoElements{T}())
    inner = max(trsm_workspace_size(T, 'L', m, n, solve_algorithm(alg)),
                syrk_workspace_size(T, n, m, alg))
    total = intermediate_bytes(T, m, n) + inner
    total <= typemax(Int) || throw_workspace_dims(:pocong_workspace_size, m, n)
    return Int(total)
end

default_algorithm(::typeof(pocong!), ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) =
    Reference()
default_algorithm(::typeof(pocong!), F::AbstractMatrix{T}, U::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::typeof(pocong!)) = (:matrix, :matrix, :matrix)

function rounding_depth(::typeof(pocong!), alg::Algorithm, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return congruence_scale_depth(pocong!, T, n)
    return checked_depth_sum(rounding_depth(trsm!, solve_algorithm(alg), T, m),
                             rounding_depth(syrk!, alg, T, n, m))
end
