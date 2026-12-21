import InnerBLAS as IB
import JET
using Test

# Keep the compiler analysis separate from the numerical tests. Concrete
# signatures exercise the public entry checks and the selected driver.
@testset "JET analysis of dense kernels" begin
    T = Float64
    V, M, W = Vector{T}, Matrix{T}, Vector{UInt8}
    for (f, args) in ((IB.axpy!, (T, V, V)),
                      (IB.dot, (V, V)),
                      (IB.gemv!, (Char, T, M, V, T, V, W)),
                      (IB.gemm!, (Char, Char, T, M, M, T, M, W)),
                      (IB.trsm!, (Char, Char, Char, Char, T, M, M, W)),
                      (IB.potrf!, (Char, M, W)))
        @testset "$f" begin
            alg = typeof(IB.default_algorithm(f, T))
            # Julia 1.13.0's compiler throws in intrinsic_exct while JET
            # analyzes the blocked Cholesky driver. Check its reference
            # entry for errors and retain the optimized driver below.
            checked = f === IB.potrf! ? IB.Reference : alg
            JET.test_call(f, (args..., checked))
            # Error formatting in Base.show can dispatch on arbitrary values.
            JET.test_opt(f, (args..., alg); target_modules=(IB,))
        end
    end
end
