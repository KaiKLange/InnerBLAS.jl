@testitem "Structured profile selection and workspace" tags = [:structured, :allocation] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    function verify(f::F, ::Type{T}, alg::G) where {F,T,G}
        rng = Xoshiro(177)
        m, n = 17, 13
        dense = f === IB.symm! || f === IB.hemm!
        A = randn(rng, T, m, dense ? m : n)
        B = randn(rng, T, m, n)
        C = fill(T(NaN), m, dense ? n : m)
        if dense
            for j in 1:m, i in 1:(j - 1)
                A[i, j] = T(NaN)
            end
            f === IB.hemm! && (A[diagind(A)] .= complex.(real.(diag(A)), NaN))
        end
        bytes = dense ? IB.symm_workspace_size(T, 'L', m, n, alg) :
                        IB.syrk_workspace_size(T, m, n, alg)
        ws = zeros(UInt8, bytes)
        call() = dense ? f('L', 'L', 1, A, B, 0, C, ws, alg) :
                         f('L', 'N', 1, A, 0, C, ws, alg)
        @test call() === C
        @test (@allocated call()) == 0
        ref = fill(T(NaN), size(C))
        if dense
            f('L', 'L', 1, A, B, 0, ref, IB.Reference())
        else
            f('L', 'N', 1, A, 0, ref, IB.Reference())
        end
        @test isequal(C, ref)
    end
    for f in (IB.symm!, IB.hemm!, IB.syrk!, IB.herk!)
        files = (:default, :neon, :default)
        p, times = IB.measure_structured_profile(f, ComplexF64, 17, 13;
                                                 register_files=files, rounds=2)
        @test first.(times) == [:default, :neon]
        @test all(t -> isfinite(t) && t > 0, last.(times))
        @test p === IB.gemm_profile(ComplexF64, first(times[IB.within_margin(last.(times))]))
        verify(f, ComplexF64, IB.Fast(p))
    end
    @test_throws ArgumentError IB.measure_structured_profile(IB.herk!, Float64, 8, 8)
    @test_throws ArgumentError IB.measure_structured_profile(IB.herk!, ComplexF32, 0, 8)
    @test_throws ArgumentError IB.measure_structured_profile(IB.herk!, ComplexF32, 8, -1)
    @test_throws ArgumentError IB.measure_structured_profile(IB.herk!, ComplexF32, 8, 8; rounds=0)
    for files in ((), (:unknown,), [:default, 1])
        @test_throws ArgumentError IB.measure_structured_profile(IB.herk!, ComplexF32, 8, 8;
                                                                 register_files=files)
    end
end

@testitem "Structured profile candidate sweep" tags = [:structured, :sweep] begin
    const IB = InnerBLAS
    for T in (ComplexF32, ComplexF64), f in (IB.symm!, IB.hemm!, IB.syrk!, IB.herk!)
        files = (:default, :avx2, :neon, :avx512)
        p, times = IB.measure_structured_profile(f, T, 9, 7; register_files=files, rounds=1)
        @test Tuple(first.(times)) == files
        @test p.register_file == files[IB.within_margin(last.(times))]
    end
end
