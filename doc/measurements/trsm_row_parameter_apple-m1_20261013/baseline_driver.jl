# Baseline driver body, evaluated only by warm_compare.jl in its fresh process.
@noinline function measurement_baseline_trsm!(::Unpacked{W,R,NR,KU}, lay::Layout, flags::TrsmFlags,
                                fa::OpFlag, α::Number, A::AbstractMatrix{T},
                                B::AbstractMatrix, m::Int, n::Int,
                                ws=nothing) where {W,R,NR,KU,T}
    check_vectorized(:trsm!, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    if T <: BlasFloat && lay isa UnitStride
        GC.@preserve A B begin
            pa, lda = first_address(A), stride(A, 2)
            pb, ldb = first_address(B), stride(B, 2)
            if is_left(flags)
                trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                           tile_product(T, fa, NoTrans(), Val(false)), flags.unit, fa,
                           tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            else
                trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                            tile_product(T, NoTrans(), fa, Val(false)), flags.unit, fa,
                            tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            end
        end
    else
        trsm_kernel!(Reference(), lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end
