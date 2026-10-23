# The Unblocked kernel of `geqrf!`: the composition of nrm2, scal!,
# gemv!('C') and gerc! with the inner algorithms, on views of `A`, with the
# products of each reflector in the workspace. With reference inner
# algorithms the bits are those of `geqrf_reference!`; without a workspace
# the reference runs.

function geqrf_kernel!(alg::Unblocked, A::AbstractMatrix, tau::AbstractVector, m::Int, n::Int,
                       ws::Union{Workspace,Nothing})
    ws === nothing && return geqrf_reference!(A, tau, m, n)
    T = eltype(A)
    R = real(T)
    one_r = one(R)
    GC.@preserve ws begin
        @inbounds for j in 1:min(m, n)
            tail = view(A, (j + 1):m, j)
            xnorm = m > j ? nrm2(tail, alg.norm) : zero(R)
            beta, t, s = householder(A[j, j], xnorm)
            tau[j] = t
            iszero(t) && continue
            m > j && scal!(s, tail, alg.update)
            A[j, j] = beta
            j < n || continue
            w = workspace_vector(T, ws, n - j)
            for c in (j + 1):n
                w[c - j] = conj(A[j, c])
            end
            right = view(A, (j + 1):m, (j + 1):n)
            m > j && gemv!('C', one_r, right, tail, one_r, w, alg.product)
            ct = conj(t)
            for c in (j + 1):n
                A[j, c] = fma_axpy(-ct, conj(w[c - j]), A[j, c])
            end
            m > j && gerc!(-ct, tail, w, right, alg.update)
        end
    end
    return nothing
end

# The first `len` elements of `T` of the workspace at a 64-byte boundary,
# as a strided vector that the kernels accept.
@inline function workspace_vector(::Type{T}, ws::Workspace, len::Int) where {T}
    p = UInt(pointer(ws))
    offset = Int((64 - p % 64) % 64)
    bytes = view(ws, (offset + 1):(offset + len * sizeof(T)))
    return view(reinterpret(T, bytes), 1:len)
end

# The default algorithm: the composition of the reference nrm2 and gemv!,
# whose vectorized forms accumulate in lanes, and the default gerc!, whose
# bits are those of its reference, so that a default call gives the bits of
# the reference with or without a workspace, as for every kernel; the
# reference for other element types. The blocked form needs a workspace for
# its triangular factor and products and runs the reference without one, so
# it is an explicit choice (`blocked_geqrf`), as is the vectorized panel
# (`vectorized_geqrf`).
default_algorithm(::typeof(geqrf!), A::AbstractMatrix{T},
                  ::AbstractVector{T}) where {T<:BlasFloat} = default_geqrf(T)
function default_geqrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Unblocked(Reference(), Reference(), default_ger(T))
end

"""
    vectorized_geqrf(T) -> Unblocked

The [`Unblocked`](@ref) algorithm of `geqrf!` for the BLAS element type `T`
with the default vectorized algorithms of `nrm2`, `gemv!` and `gerc!`: the
norms and the products accumulate in lanes, so its bits differ from the
reference and from the default, and a call with it needs a workspace,
without which the reference runs. The reference for other element types.
"""
function vectorized_geqrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Unblocked(default_nrm2(T), default_gemv(T), default_ger(T))
end

"""
    blocked_geqrf(T) -> Blocked

The [`Blocked`](@ref) algorithm of `geqrf!` for the BLAS element type `T`:
blocks of [`DEFAULT_QR_NB`](@ref) columns, the default algorithms of `gemm!`
and `trmv!` for the compact representation of each block and its
application, the panel of [`vectorized_geqrf`](@ref)`(T)`, and the
crossover [`DEFAULT_QR_CROSSOVER`](@ref), below which the panel factors the
trailing matrix. Its bits are
those of that composition, which differ from the reference and from the
default; a call with it needs a workspace of `geqrf_workspace_size(T, m, n,
blocked_geqrf(T))` bytes, without which the reference runs. The reference
for other element types.
"""
function blocked_geqrf(::Type{T}) where {T}
    is_blas_type(T) || return Reference()
    return Blocked(DEFAULT_QR_NB, default_gemm(T), default_triangular(T),
                   vectorized_geqrf(T); crossover=DEFAULT_QR_CROSSOVER)
end
