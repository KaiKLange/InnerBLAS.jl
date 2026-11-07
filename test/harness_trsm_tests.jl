@testsetup module TrsmHarness
include(joinpath(@__DIR__, "..", "bench", "trsm_profiles.jl"))
end

@testitem "harness: TRSM residuals, flags, restoration and caller allocation" tags = [:other, :allocation] setup = [TrsmHarness] begin
    const H = TrsmHarness
    H.BLAS.set_num_threads(1)
    for T in (Float64, ComplexF64), side in ('L', 'R'), uplo in ('L', 'U'),
        trans in ('N', 'T', 'C'), diag in ('N', 'U'), order in (0, 1, 7), alpha in (0.0, 0.75)
        m, n = side == 'L' ? (order, 3) : (3, order)
        c = H.Case(H.TrsmKernel(side, uplo, trans, diag), T, m, n; alpha)
        o = H.make_operands(c, H.input_rng(1, 1))
        b = H.InnerBLASBackend()
        if diag == 'U'
            for i in 1:order
                o.A[i, i] = T(NaN)
            end
        end
        if iszero(alpha)
            fill!(o.A, T(NaN))
            fill!(o.B, T(NaN))
            fill!(o.B0, T(NaN))
        end
        result = copy(H.call!(b, c, o))
        @test H.check_results(b, c, o, [result]).passed
        expected = H.BLAS.trsm!(side, uplo, trans, diag, T(alpha), o.A, copy(o.B0))
        @test isapprox(result, expected; rtol=100eps(real(T)), atol=100eps(real(T)))
        fields = H.case_fields(c)
        @test fields["side"] == string(side) && fields["diag"] == string(diag)
        @test H.reads_output(c)
        copied = H.with_output_copy(c, o)
        @test !Base.mightalias(copied.B, o.B)
        @test isequal(H.restore!(c, o).B, o.B0)
        if order > 0
            bad = copy(result)
            bad[1, 1] += 1
            @test !H.check_results(b, c, o, [bad]).passed
            bad[1, 1] = T(NaN)
            @test !H.check_results(b, c, o, [bad]).passed
        end
    end
    for T in (Float64, ComplexF64), side in ('L', 'R')
        c = H.Case(H.TrsmKernel(side, 'L', 'T', 'N'), T, 7, 5; alpha=0.75)
        for (_, variants) in H.trsm_profile_cases(T, side, 'T'; orders=(7,), widths=(5,)),
            variant in variants
            alg = variant.alg
            b = H.FocusVariant("profile", alg, true)
            make = () -> H.variant_operands(b, c, 1)
            a, o = make(), make()
            @test !Base.mightalias(a.ws, o.ws) && !Base.mightalias(a.B, o.B)
            result = H.time_rounds(b, c, make, min(2, Threads.nthreads()); rounds=3)
            @test !result.allocated
            @test H.check_results(b, c, o, result.results).passed
        end
    end
end
