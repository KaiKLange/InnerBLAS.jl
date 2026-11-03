# Benchmark-only schedules for homogeneous BLAS types and nonaliasing inputs.
# Parameters are explicit; none of these functions changes public selection.

struct StudyVector{T,A<:AbstractVector{T}} <: AbstractVector{T}
    data::A
end
Base.size(x::StudyVector) = size(x.data)
Base.IndexStyle(::Type{<:StudyVector}) = IndexLinear()
Base.getindex(x::StudyVector, i::Int) = x.data[i]

# More than one vector accumulator per output, reusing the existing dot
# implementation. Columns are independent; x is reread for each column.
function dot_columns!(trans, alpha, A, x, beta, y, alg)
    for j in axes(A, 2)
        col = view(A, :, j)
        s = trans == 'C' ? IB.dotc(col, x, alg) : IB.dotu(col, x, alg)
        @inbounds y[j] = IB.finish(alpha, beta, s, IB.ElementLoad(y, j))
    end
    return y
end

@inline function symmetric_entry(A, i, j, upper, herm)
    stored = upper ? i <= j : i >= j
    @inbounds a = stored ? A[i, j] : A[j, i]
    return herm ? (i == j ? oftype(a, real(a)) : stored ? a : conj(a)) : a
end

# One row reduced across lanes. It reads only the specified triangle but
# visits each off-diagonal entry twice; gather traffic is part of the cost.
function lane_symv!(uplo, herm, alpha, A::AbstractMatrix{T}, x, beta, y,
                    ::Val{W}) where {T,W}
    n = length(y)
    V = SIMD.Vec{W,real(T)}
    for i in 1:n
        sr = si = zero(V)
        for j in 1:W:n
            av = ntuple(Val(W)) do lane
                k = j + lane - 1
                k <= n ? symmetric_entry(A, i, k, uplo == 'U', herm) : zero(T)
            end
            xv = ntuple(lane -> j + lane - 1 <= n ? @inbounds(x[j + lane - 1]) : zero(T), Val(W))
            ar, xr = V(map(real, av)), V(map(real, xv))
            if T <: Complex
                sr, si = IB.split_fma(Val(false), sr, si, ar, V(map(imag, av)),
                                      xr, V(map(imag, xv)))
            else
                sr = fma(ar, xr, sr)
            end
        end
        s = T <: Complex ? complex(IB.hsum(sr), IB.hsum(si)) : IB.hsum(sr)
        @inbounds y[i] = IB.finish(alpha, beta, s, IB.ElementLoad(y, i))
    end
    return y
end

# Both rounded rank-one updates in registers, followed by one store. The
# arithmetic and intermediate rounding are those of the public SYR2/HER2.
@inline function fused_rank2_step!(::Val{W}, ::Type{T}, alpha, alpha2, tx, ty,
                                  xl, yl, xa, ya, col, i) where {W,T}
    if W == 1
        col[i] = IB.fma_axpy(alpha2, IB.scale(tx, ya[i]),
                            IB.fma_axpy(alpha, IB.scale(ty, xa[i]), col[i]))
    else
        xv = IB.rget(xl, Val(W), T, xa, i)
        yv = IB.rget(yl, Val(W), T, ya, i)
        a = IB.rget(IB.UnitStride(), Val(W), T, col, i)
        a = IB.raw_axpy(alpha, IB.raw_scale(ty, xv), a)
        a = IB.raw_axpy(alpha2, IB.raw_scale(tx, yv), a)
        IB.rput!(IB.UnitStride(), col, i, a)
    end
    return nothing
end
function fused_rank2!(uplo, herm, alpha, x, y, A::AbstractMatrix{T},
                      alg::IB.Vectorized) where {T}
    iszero(alpha) && return A
    n = length(x)
    xl, yl = IB.layout(x), IB.layout(y)
    alpha2 = herm ? conj(alpha) : alpha
    GC.@preserve x y A begin
        xa, ya = IB.address(xl, x), IB.address(yl, y)
        a = IB.matrix_address(IB.UnitStride(), A)
        for j in 1:n
            first = uplo == 'L' ? j : 1
            rows = uplo == 'L' ? n - j + 1 : j
            tx, ty = herm ? (conj(x[j]), conj(y[j])) : (x[j], y[j])
            xx, yy = IB.vector_from(xl, xa, first), IB.vector_from(yl, ya, first)
            col = IB.triangle_column(IB.UnitStride(), a, j, first, rows)
            IB.foreach_vector(alg, rows) do w, i
                fused_rank2_step!(w, T, alpha, alpha2, tx, ty, xl, yl, xx, yy, col, i)
            end
        end
    end
    herm && T <: Complex && IB.real_diagonal!(A, n)
    return A
end
