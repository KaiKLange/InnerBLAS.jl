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
        info = potrf_block_panel!(uplo, A, j0, j1)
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

# The diagonal block of the blocked form. For the lower triangle of a matrix
# of a BLAS type with unit-stride columns, the elements below the pivot of
# each column run by vectors of rows (`potrf_panel_lower!`); otherwise the
# scalar panel of the reference.
@inline function potrf_block_panel!(uplo::UpLo, A::AbstractMatrix{T}, j0::Int,
                                    j1::Int) where {T}
    uplo isa Lower && T <: BlasFloat && layout(A) isa UnitStride &&
        return potrf_panel_lower!(Val(default_width(T)), A, j0, j1)
    return potrf_panel!(uplo, A, j0, j1)
end

# The scalar panel of the lower triangle with the elements below each pivot
# by vectors of W rows: each element starts from its value, subtracts
# `L[i, p] conj(L[j, p])` for increasing p by `fma` on components with the
# negated element of the column, as `fma_dot`, and is divided by the
# conjugated pivot as `divide` divides (`left_divide` for a complex type),
# the operations of the scalar panel, so the bits are the same. At order 64
# a Float64 factorization took 15 us against 39 us.
@noinline function potrf_panel_lower!(::Val{W}, A::AbstractMatrix{T}, j0::Int,
                                      j1::Int) where {W,T}
    R = real(T)
    a = ColumnAddress(A)
    GC.@preserve A begin
        @inbounds for j in j0:j1
            s = zero(T)
            for p in j0:(j - 1)
                s = fma_dot(s, a[j, p], conj(a[j, p]))
            end
            d = fma(-one(R), real(s), real(a[j, j]))
            branch_value(d) > 0 || return j
            pivot = T(sqrt(d))
            unsafe_store!(pointer(a, j, j), pivot)
            c = conj(pivot)
            i = j + 1
            while i + W - 1 <= j1
                potrf_panel_rows!(Val(W), a, i, j, j0, c)
                i += W
            end
            while i <= j1
                t = a[i, j]
                for p in j0:(j - 1)
                    t = fma_dot(t, -a[i, p], conj(a[j, p]))
                end
                unsafe_store!(pointer(a, i, j), divide(t, c))
                i += 1
            end
        end
    end
    return 0
end
@inline function potrf_panel_rows!(::Val{W}, a::ColumnAddress{T}, i::Int, j::Int, j0::Int,
                                   c::T) where {W,T<:Real}
    V = Vec{W,T}
    t = aget(UnitStride(), V, a, i, j)
    for p in j0:(j - 1)
        t = fma(-aget(UnitStride(), V, a, i, p), V(@inbounds(a[j, p])), t)
    end
    store_lanes(t / V(c), pointer(a, i, j))
    return nothing
end
@inline function potrf_panel_rows!(::Val{W}, a::ColumnAddress{Complex{F}}, i::Int, j::Int,
                                   j0::Int, c::Complex{F}) where {W,F}
    V = Vec{W,F}
    tr, ti = asget(UnitStride(), V, a, i, j)
    for p in j0:(j - 1)
        ar, ai = asget(UnitStride(), V, a, i, p)
        b = conj(@inbounds(a[j, p]))
        tr, ti = split_fma(Val(false), tr, ti, -ar, -ai, V(real(b)), V(imag(b)))
    end
    tr, ti = left_divide(tr, ti, c)
    ysput!(UnitStride(), Contiguous{Complex{F}}(pointer(a, 1, j)), i, tr, ti)
    return nothing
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
