using Test, InnerBLAS
include("guard_pages.jl")
using .GuardPages
const IB = InnerBLAS

# A value comparison cannot detect writing an identical value. Read-only pages
# make even a redundant store fail, so these cases verify no-write quick paths.
@testset "quick paths: read-only output storage" begin
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for n in (1, 3, 65), step in (1, 2, -1), edge in (:start, :end)
            with_guarded_vector(T, n; step, edge, writable=false) do y
                x = fill(T(NaN), n)
                for alg in (IB.Reference(), IB.default_algorithm(IB.scal!, y))
                    @test IB.scal!(one(T), y, alg) === y
                end
                for alg in (IB.Reference(), IB.default_algorithm(IB.axpby!, x, y))
                    @test IB.axpby!(zero(T), x, one(T), y, alg) === y
                end
                for trans in ('N', 'T', 'C'), k in (0, 7)
                    A = fill(T(NaN), trans == 'N' ? (n, k) : (k, n))
                    input = fill(T(NaN), k)
                    for alg in (IB.Reference(), IB.default_algorithm(IB.gemv!, A, input, y))
                        alpha = k == 0 ? one(T) : zero(T)
                        @test IB.gemv!(trans, alpha, A, input, one(T), y, alg) === y
                    end
                end
            end
        end
        m, n = 17, 9
        with_guarded_vector(T, m * n; writable=false) do storage
            C = unsafe_wrap(Matrix{T}, pointer(storage), (m, n); own=false)
            for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'), k in (0, 7)
                A = fill(T(NaN), ta == 'N' ? (m, k) : (k, m))
                B = fill(T(NaN), tb == 'N' ? (k, n) : (n, k))
                default = IB.default_algorithm(IB.gemm!, A, B, C)
                alpha = k == 0 ? one(T) : zero(T)
                for alg in (IB.Reference(), default.unpacked, default.packed, default)
                    ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                    @test IB.gemm!(ta, tb, alpha, A, B, one(T), C, ws, alg) === C
                    alg isa IB.Packed ||
                        @test IB.gemm!(ta, tb, alpha, A, B, one(T), C, alg) === C
                end
            end
        end
    end
end
