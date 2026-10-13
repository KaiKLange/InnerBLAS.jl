# Run from the repository root with julia --project=bench --compiled-modules=existing.
using InnerBLAS, LinearAlgebra, InteractiveUtils
const IB = InnerBLAS
BLAS.set_num_threads(1)
versioninfo()
function allocation_probe(::Type{T}, slot) where {T}
    IB.cached_profile!(() -> IB.gemm_profile(T, :neon), slot)
    A = Matrix{T}(I, 8, 8)
    C = similar(A)
    alpha, beta = Ref(real(T)(0.75)), Ref(real(T)(0.25))
    gemm() = IB.gemm!(alpha[], A, A, beta[], C, IB.Tuned())
    trsm() = IB.trsm!('L', 'L', 'N', 'N', alpha[], A, C, IB.Tuned())
    workspace() = IB.gemm_workspace_size(T, 8, 8, 8, IB.Tuned())
    for (name, f) in (("gemm", gemm), ("trsm", trsm), ("workspace", workspace))
        f(); f()
        bytes = minimum(@allocated(f()) for _ in 1:10)
        println("allocation\t", T, '\t', name, '\t', bytes)
    end
end
allocation_probe(Float64, IB.TUNED_PROFILES.f64())
allocation_probe(ComplexF64, IB.TUNED_PROFILES.c64())
function rank_k_probe()
    T = ComplexF64
    A = fill(T(0.125, 0.25), 12, 12)
    C = similar(A)
    alg = IB.Unpacked{2,1,3,1}()
    for herm in (false, true), trans in (false, true)
        flag = trans ? (herm ? 'C' : 'T') : 'N'
        scalars = herm ? (0.75,) : (0.75, T(0.75, 0.125))
        for alpha in scalars, beta in scalars
            f = herm ? IB.herk! : IB.syrk!
            result = @timed f('L', flag, alpha, A, beta, C, alg)
            println("rank_k_first_call\t", herm, '\t', flag, '\t', typeof(alpha),
                    '\t', typeof(beta), '\t', result.time, '\t', result.compile_time)
        end
    end
    for method in methods(IB.rank_k_blocks!)
        signatures = [mi.specTypes for mi in Base.specializations(method)
                      if mi !== nothing && any(t -> t == Matrix{ComplexF64}, mi.specTypes.parameters)]
        println("rank_k_driver_specializations\t", length(signatures))
    end
end
rank_k_probe()
