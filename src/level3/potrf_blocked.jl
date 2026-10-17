# The blocked kernel of `potrf!`: the composition of the panel, `trsm!` and
# `herk!` over block columns of `nb` columns, on disjoint views of `A`. The
# bits are those of `potrf_reference!` with the same `nb` for every accepted
# inner algorithm: every algorithm of `trsm!` gives the bits of its
# reference, and `herk!` gives the bits of its reference for `k <= kc`,
# which `check_potrf_algorithm` ensures for the block width.

function potrf_kernel!(alg::Blocked, uplo::UpLo, A::AbstractMatrix, n::Int,
                       ws::Union{Workspace,Nothing})
    T = eltype(A)
    lower = uplo isa Lower
    nb = alg.nb
    j0 = 1
    while j0 <= n
        j1 = min(j0 + nb - 1, n)
        info = potrf_panel!(uplo, A, j0, j1)
        info == 0 || return info
        j1 == n && break
        block, rest = j0:j1, (j1 + 1):n
        diagonal = view(A, block, block)
        trailing = view(A, rest, rest)
        if lower
            panel = view(A, rest, block)
            compose_trsm!('R', 'L', diagonal, panel, ws, alg.solve)
            compose_herk!('L', 'N', panel, trailing, ws, alg.update)
        else
            panel = view(A, block, rest)
            compose_trsm!('L', 'U', diagonal, panel, ws, alg.solve)
            compose_herk!('U', 'C', panel, trailing, ws, alg.update)
        end
        j0 = j1 + 1
    end
    return 0
end

# The composed calls, with the workspace when the caller passed one. The
# conjugate transpose of a real type is its transpose.
@inline function compose_trsm!(side::Char, uplo::Char, A::AbstractMatrix{T}, B::AbstractMatrix{T},
                               ws::Union{Workspace,Nothing}, alg::Algorithm) where {T}
    trans = T <: Complex ? 'C' : 'T'
    ws === nothing && return trsm!(side, uplo, trans, 'N', one(real(T)), A, B, alg)
    return trsm!(side, uplo, trans, 'N', one(real(T)), A, B, ws, alg)
end
@inline function compose_herk!(uplo::Char, trans::Char, A::AbstractMatrix{T},
                               C::AbstractMatrix{T}, ws::Union{Workspace,Nothing},
                               alg::Algorithm) where {T}
    t = trans == 'N' ? 'N' : T <: Complex ? 'C' : 'T'
    ws === nothing && return herk!(uplo, t, -one(real(T)), A, one(real(T)), C, alg)
    return herk!(uplo, t, -one(real(T)), A, one(real(T)), C, ws, alg)
end

# `Tuned()` as an inner algorithm stands for the profile's algorithm of the
# kernel, resolved once at the entry as the kernels resolve it
# (`src/tuned.jl`); a `Tuned` side of a `Sided` solve resolves in `trsm!`.
resolve_tuned(alg::Algorithm, ::Type{T}) where {T} = alg
resolve_tuned(alg::Blocked, ::Type{T}) where {T} =
    Blocked(alg.nb, alg.update isa Tuned ? tuned_algorithm(T) : alg.update,
            alg.solve isa Tuned ? tuned_trsm(T) : alg.solve, alg.panel)
check_solve_algorithm(::Tuned, A::AbstractMatrix) = nothing

# The default algorithm: the blocks of DEFAULT_FACTORIZATION_NB columns with the
# defaults of herk! and trsm!, and the reference for other element types.
default_algorithm(::typeof(potrf!), A::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_potrf(T)
function default_potrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_FACTORIZATION_NB, default_gemm(T), default_trsm(T))
end
