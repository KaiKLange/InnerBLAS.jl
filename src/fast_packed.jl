# Resolve once: packed operands retain the concrete algorithm for every reuse.
packed_b_size(::Type{T}, k::Integer, n::Integer, ::Fast) where {T} =
    packed_b_size(T, k, n, default_packed(:packed_b_size, T))
pack_b(trans::AbstractChar, B::AbstractMatrix, buffer::Workspace, ::Fast) =
    pack_b(trans, B, buffer, default_packed(:pack_b, eltype(B)))
packed_triangle_size(::Type{T}, side::AbstractChar, k::Integer, ::Fast) where {T} =
    packed_triangle_size(T, side, k, default_trsm_packed(:packed_triangle_size, T, side))
function pack_triangle(::Val{side}, uplo::AbstractChar, trans::AbstractChar,
                        diag::AbstractChar, A::AbstractMatrix, buffer::Workspace, ::Fast) where {side}
    side isa AbstractChar || throw(ArgumentError("Fast triangle packing: side must be Val('L') or Val('R')"))
    # A type-level side makes the chosen packed representation concrete.
    return pack_triangle(side, uplo, trans, diag, A, buffer,
                          default_trsm_packed(:pack_triangle, eltype(A), side))
end
pack_triangle(side::AbstractChar, uplo::AbstractChar, trans::AbstractChar,
               diag::AbstractChar, A::AbstractMatrix, buffer::Workspace, ::Fast) =
    throw(ArgumentError("Fast triangle packing: use Val('L') or Val('R') for an allocation-free plan, or pass an explicit Packed algorithm"))
function packed_triangle_size(::Type{T}, ::Val{side}, k::Integer, alg::Fast) where {T,side}
    side isa AbstractChar || throw(ArgumentError("Fast triangle packing: side must be Val('L') or Val('R')"))
    return packed_triangle_size(T, side, k, alg)
end
